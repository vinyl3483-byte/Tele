package realtime

import (
	"bufio"
	"bytes"
	"context"
	"crypto/sha1"
	"encoding/base64"
	"encoding/binary"
	"encoding/json"
	"errors"
	"io"
	"log"
	"net"
	"net/http"
	"strings"
	"sync"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/telefam/company/backend/go-gateway/internal/db"
)

const wsMagicGUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"

type AuthValidator interface {
	ParseAndValidateAccessToken(ctx context.Context, rawToken string) (uuid.UUID, uuid.UUID, string, error)
}

type OutboundEvent struct {
	Type           string `json:"type"`
	ConversationID string `json:"conversation_id,omitempty"`
	UserID         string `json:"user_id,omitempty"`
	MessageID      string `json:"message_id,omitempty"`
	Status         string `json:"status,omitempty"`
	IsTyping       bool   `json:"is_typing,omitempty"`
	IsOnline       bool   `json:"is_online,omitempty"`
	LastSeenMs     int64  `json:"last_seen_ms,omitempty"`
	ThemeID        string `json:"theme_id,omitempty"`
	BubbleColorHex string `json:"bubble_color_hex,omitempty"`
	Payload        any    `json:"payload,omitempty"`
	Data           any    `json:"data,omitempty"`
	TimestampMs    int64  `json:"timestamp_ms"`
}

type inboundFrame struct {
	Type           string `json:"type"`
	ConversationID string `json:"conversation_id"`
	MessageID      string `json:"message_id"`
	IsTyping       bool   `json:"is_typing"`
}

type wsClient struct {
	userID uuid.UUID
	conn   net.Conn
	br     *bufio.Reader
	sendCh chan []byte
	closed chan struct{}
	once   sync.Once
}

func (c *wsClient) close() {
	c.once.Do(func() {
		close(c.closed)
		_ = c.conn.Close()
	})
}

type Hub struct {
	pool    *pgxpool.Pool
	mu      sync.RWMutex
	clients map[uuid.UUID]map[*wsClient]struct{}
}

func NewHub(pool *pgxpool.Pool) *Hub {
	return &Hub{
		pool:    pool,
		clients: make(map[uuid.UUID]map[*wsClient]struct{}),
	}
}

func (h *Hub) IsUserOnline(userID uuid.UUID) bool {
	h.mu.RLock()
	defer h.mu.RUnlock()
	return len(h.clients[userID]) > 0
}

func (h *Hub) register(c *wsClient) int {
	h.mu.Lock()
	set, ok := h.clients[c.userID]
	if !ok {
		set = make(map[*wsClient]struct{})
		h.clients[c.userID] = set
	}
	set[c] = struct{}{}
	count := len(set)
	h.mu.Unlock()
	return count
}

func (h *Hub) unregister(c *wsClient) int {
	h.mu.Lock()
	count := 0
	if set, ok := h.clients[c.userID]; ok {
		delete(set, c)
		count = len(set)
		if count == 0 {
			delete(h.clients, c.userID)
		}
	}
	h.mu.Unlock()
	return count
}

func (h *Hub) SendToUser(userID uuid.UUID, ev OutboundEvent) {
	if ev.TimestampMs == 0 {
		ev.TimestampMs = time.Now().UTC().UnixMilli()
	}
	raw, err := json.Marshal(ev)
	if err != nil {
		return
	}
	h.mu.RLock()
	set := h.clients[userID]
	targets := make([]*wsClient, 0, len(set))
	for c := range set {
		targets = append(targets, c)
	}
	h.mu.RUnlock()

	for _, c := range targets {
		select {
		case c.sendCh <- raw:
		default:
			// Slow consumer dropped cleanly
		}
	}
}

func (h *Hub) SendToUsers(userIDs []uuid.UUID, ev OutboundEvent) {
	for _, uid := range userIDs {
		h.SendToUser(uid, ev)
	}
}

func (h *Hub) ServeWS(validator AuthValidator) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		rawToken := ""
		if authHdr := r.Header.Get("Authorization"); strings.HasPrefix(authHdr, "Bearer ") {
			rawToken = strings.TrimPrefix(authHdr, "Bearer ")
		} else if qTok := strings.TrimSpace(r.URL.Query().Get("token")); qTok != "" {
			rawToken = qTok
		}
		if rawToken == "" {
			http.Error(w, "unauthorized", http.StatusUnauthorized)
			return
		}
		uid, _, _, err := validator.ParseAndValidateAccessToken(r.Context(), rawToken)
		if err != nil {
			http.Error(w, "unauthorized", http.StatusUnauthorized)
			return
		}

		if !strings.EqualFold(r.Header.Get("Upgrade"), "websocket") {
			http.Error(w, "upgrade required", http.StatusUpgradeRequired)
			return
		}
		wsKey := strings.TrimSpace(r.Header.Get("Sec-WebSocket-Key"))
		if wsKey == "" {
			http.Error(w, "missing websocket key", http.StatusBadRequest)
			return
		}

		hj, ok := w.(http.Hijacker)
		if !ok {
			http.Error(w, "hijack unsupported", http.StatusInternalServerError)
			return
		}
		conn, rw, err := hj.Hijack()
		if err != nil {
			return
		}

		sum := sha1.Sum([]byte(wsKey + wsMagicGUID))
		accept := base64.StdEncoding.EncodeToString(sum[:])

		resp := "HTTP/1.1 101 Switching Protocols\r\n" +
			"Upgrade: websocket\r\n" +
			"Connection: Upgrade\r\n" +
			"Sec-WebSocket-Accept: " + accept + "\r\n\r\n"
		if _, err := rw.WriteString(resp); err != nil {
			_ = conn.Close()
			return
		}
		if err := rw.Flush(); err != nil {
			_ = conn.Close()
			return
		}
		_ = conn.SetDeadline(time.Time{})

		client := &wsClient{
			userID: uid,
			conn:   conn,
			br:     rw.Reader,
			sendCh: make(chan []byte, 64),
			closed: make(chan struct{}),
		}
		connCount := h.register(client)
		h.updatePresenceDB(uid, true, connCount)
		go h.notifyPresenceToPeers(uid, true)
		go h.writeLoop(client)
		h.readLoop(client)
	}
}

func (h *Hub) writeLoop(c *wsClient) {
	ticker := time.NewTicker(25 * time.Second)
	defer func() {
		ticker.Stop()
		c.close()
	}()
	for {
		select {
		case <-c.closed:
			return
		case msg := <-c.sendCh:
			if err := writeWSFrame(c.conn, 0x1, msg); err != nil {
				return
			}
		case <-ticker.C:
			if err := writeWSFrame(c.conn, 0x9, []byte("ping")); err != nil {
				return
			}
		}
	}
}

func (h *Hub) readLoop(c *wsClient) {
	defer func() {
		remaining := h.unregister(c)
		c.close()
		h.updatePresenceDB(c.userID, remaining > 0, remaining)
		if remaining == 0 {
			go h.notifyPresenceToPeers(c.userID, false)
		}
	}()

	var fragBuf bytes.Buffer
	for {
		_ = c.conn.SetReadDeadline(time.Now().Add(95 * time.Second))
		fin, opcode, payload, err := readWSFrame(c.br)
		if err != nil {
			return
		}
		switch opcode {
		case 0x8: // Close
			_ = writeWSFrame(c.conn, 0x8, nil)
			return
		case 0x9: // Ping
			_ = writeWSFrame(c.conn, 0xA, payload)
			continue
		case 0xA: // Pong
			continue
		case 0x0, 0x1:
			if fragBuf.Len()+len(payload) > 256*1024 {
				return
			}
			fragBuf.Write(payload)
			if !fin {
				continue
			}
			full := fragBuf.Bytes()
			var frame inboundFrame
			if json.Unmarshal(full, &frame) == nil {
				h.handleInbound(c.userID, frame)
			}
			fragBuf.Reset()
		}
	}
}

func (h *Hub) handleInbound(senderID uuid.UUID, frame inboundFrame) {
	ctx, cancel := context.WithTimeout(context.Background(), 4*time.Second)
	defer cancel()

	switch frame.Type {
	case "ping":
		h.SendToUser(senderID, OutboundEvent{Type: "pong"})
	case "typing":
		convID, err := uuid.Parse(frame.ConversationID)
		if err != nil {
			return
		}
		h.forwardTypingPrivacyAware(ctx, senderID, convID, frame.IsTyping)
	}
}

func (h *Hub) forwardTypingPrivacyAware(ctx context.Context, senderID, convID uuid.UUID, isTyping bool) {
	var peers []uuid.UUID
	err := db.WithUserRLS(ctx, h.pool, senderID, func(tx pgx.Tx) error {
		rows, err := tx.Query(ctx, `
			SELECT cm2.user_id
			FROM conversation_members cm1
			JOIN conversation_members cm2 ON cm1.conversation_id = cm2.conversation_id
			WHERE cm1.conversation_id = $1
			  AND cm1.user_id = $2
			  AND cm2.user_id <> $2
		`, convID, senderID)
		if err != nil {
			return err
		}
		defer rows.Close()
		for rows.Next() {
			var peerID uuid.UUID
			if rows.Scan(&peerID) == nil {
				peers = append(peers, peerID)
			}
		}
		return rows.Err()
	})
	if err != nil || len(peers) == 0 {
		return
	}

	for _, peerID := range peers {
		allowed := true
		_ = db.WithUserRLS(ctx, h.pool, peerID, func(tx pgx.Tx) error {
			var showTyping, showPeerTyping bool
			var dummy1, dummy2, dummy3, dummy4, dummy5, dummy6, dummy7, dummy8, dummy9 bool
			var themeID string
			if qErr := tx.QueryRow(ctx, `
				SELECT can_screenshot, show_online, show_typing, read_receipts,
				       can_forward, can_copy, can_save_media, allow_message_request,
				       can_call, can_change_theme, selected_theme_id
				FROM telefam_get_peer_privacy_flags($1, $2)
			`, peerID, senderID).Scan(
				&dummy1, &dummy2, &showTyping, &dummy3, &dummy4, &dummy5, &dummy6, &dummy7, &dummy8, &dummy9, &themeID,
			); qErr == nil {
				showPeerTyping = showTyping
			}
			allowed = showPeerTyping
			return nil
		})
		if allowed {
			h.SendToUser(peerID, OutboundEvent{
				Type:           "typing",
				ConversationID: convID.String(),
				UserID:         senderID.String(),
				IsTyping:       isTyping,
			})
		}
	}
}

func (h *Hub) updatePresenceDB(userID uuid.UUID, online bool, conns int) {
	ctx, cancel := context.WithTimeout(context.Background(), 3*time.Second)
	defer cancel()
	_ = db.WithUserRLS(ctx, h.pool, userID, func(tx pgx.Tx) error {
		_, err := tx.Exec(ctx, `
			INSERT INTO user_presence (user_id, is_online, last_seen_at, active_connections)
			VALUES ($1, $2, NOW(), $3)
			ON CONFLICT (user_id) DO UPDATE SET
				is_online = EXCLUDED.is_online,
				last_seen_at = NOW(),
				active_connections = EXCLUDED.active_connections
		`, userID, online, conns)
		return err
	})
}

func (h *Hub) notifyPresenceToPeers(userID uuid.UUID, online bool) {
	ctx, cancel := context.WithTimeout(context.Background(), 4*time.Second)
	defer cancel()
	var peers []uuid.UUID
	_ = db.WithUserRLS(ctx, h.pool, userID, func(tx pgx.Tx) error {
		rows, err := tx.Query(ctx, `
			SELECT DISTINCT cm2.user_id
			FROM conversation_members cm1
			JOIN conversation_members cm2 ON cm1.conversation_id = cm2.conversation_id
			WHERE cm1.user_id = $1 AND cm2.user_id <> $1
		`, userID)
		if err != nil {
			return err
		}
		defer rows.Close()
		for rows.Next() {
			var p uuid.UUID
			if rows.Scan(&p) == nil {
				peers = append(peers, p)
			}
		}
		return rows.Err()
	})

	nowMs := time.Now().UTC().UnixMilli()
	for _, peerID := range peers {
		if !h.IsUserOnline(peerID) {
			continue
		}
		showOnline := false
		_ = db.WithUserRLS(ctx, h.pool, peerID, func(tx pgx.Tx) error {
			var b1, b3, b4, b5, b6, b7, b8, b9, b10 bool
			var themeID string
			return tx.QueryRow(ctx, `
				SELECT can_screenshot, show_online, show_typing, read_receipts,
				       can_forward, can_copy, can_save_media, allow_message_request,
				       can_call, can_change_theme, selected_theme_id
				FROM telefam_get_peer_privacy_flags($1, $2)
			`, peerID, userID).Scan(&b1, &showOnline, &b3, &b4, &b5, &b6, &b7, &b8, &b9, &b10, &themeID)
		})
		if showOnline {
			h.SendToUser(peerID, OutboundEvent{
				Type:        "presence",
				UserID:      userID.String(),
				IsOnline:    online,
				LastSeenMs:  nowMs,
				TimestampMs: nowMs,
			})
		}
	}
}

func writeWSFrame(conn net.Conn, opcode byte, payload []byte) error {
	_ = conn.SetWriteDeadline(time.Now().Add(10 * time.Second))
	var header [10]byte
	header[0] = 0x80 | (opcode & 0x0f)
	n := len(payload)
	hLen := 2
	switch {
	case n <= 125:
		header[1] = byte(n)
	case n <= 65535:
		header[1] = 126
		binary.BigEndian.PutUint16(header[2:4], uint16(n))
		hLen = 4
	default:
		header[1] = 127
		binary.BigEndian.PutUint64(header[2:10], uint64(n))
		hLen = 10
	}
	if _, err := conn.Write(header[:hLen]); err != nil {
		return err
	}
	if n > 0 {
		if _, err := conn.Write(payload); err != nil {
			return err
		}
	}
	return nil
}

func readWSFrame(r *bufio.Reader) (bool, byte, []byte, error) {
	var b [2]byte
	if _, err := io.ReadFull(r, b[:]); err != nil {
		return false, 0, nil, err
	}
	fin := (b[0] & 0x80) != 0
	opcode := b[0] & 0x0f
	masked := (b[1] & 0x80) != 0
	length := uint64(b[1] & 0x7f)

	switch length {
	case 126:
		var ext [2]byte
		if _, err := io.ReadFull(r, ext[:]); err != nil {
			return false, 0, nil, err
		}
		length = uint64(binary.BigEndian.Uint16(ext[:]))
	case 127:
		var ext [8]byte
		if _, err := io.ReadFull(r, ext[:]); err != nil {
			return false, 0, nil, err
		}
		length = binary.BigEndian.Uint64(ext[:])
	}
	if length > 256*1024 {
		return false, 0, nil, errors.New("frame too large")
	}
	var maskKey [4]byte
	if masked {
		if _, err := io.ReadFull(r, maskKey[:]); err != nil {
			return false, 0, nil, err
		}
	}
	payload := make([]byte, length)
	if length > 0 {
		if _, err := io.ReadFull(r, payload); err != nil {
			return false, 0, nil, err
		}
		if masked {
			for i := range payload {
				payload[i] ^= maskKey[i%4]
			}
		}
	}
	if opcode == 0x8 {
		log.Printf("[ws] client close frame")
	}
	return fin, opcode, payload, nil
}
