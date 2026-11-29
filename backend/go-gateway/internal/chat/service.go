package chat

import (
	"context"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/telefam/company/backend/go-gateway/internal/config"
	"github.com/telefam/company/backend/go-gateway/internal/db"
	"github.com/telefam/company/backend/go-gateway/internal/push"
	"github.com/telefam/company/backend/go-gateway/internal/realtime"
	"github.com/telefam/company/backend/go-gateway/internal/security"
)

type Service struct {
	cfg     *config.Config
	pool    *pgxpool.Pool
	hub     *realtime.Hub
	pushSvc *push.Dispatcher
}

func NewService(cfg *config.Config, pool *pgxpool.Pool) *Service {
	return &Service{cfg: cfg, pool: pool}
}

func (s *Service) SetRealtime(hub *realtime.Hub) {
	s.hub = hub
}

func (s *Service) SetPush(p *push.Dispatcher) {
	s.pushSvc = p
}

type ConversationDTO struct {
	ID                    string          `json:"id"`
	Title                 string          `json:"title"`
	UpdatedAt             int64           `json:"updated_at"`
	IsDirect              bool            `json:"is_direct"`
	ThemeID               string          `json:"theme_id"`
	BubbleColorHex        string          `json:"bubble_color_hex"`
	PeerUserID            string          `json:"peer_user_id,omitempty"`
	PeerDisplayName       string          `json:"peer_display_name,omitempty"`
	PeerFullName          string          `json:"peer_full_name,omitempty"`
	PeerUsername          string          `json:"peer_username,omitempty"`
	PeerAvatarURL         string          `json:"peer_avatar_url,omitempty"`
	PeerIsOnline          bool            `json:"peer_is_online"`
	PeerOnline            bool            `json:"peer_online"`
	PeerLastSeenMs        int64           `json:"peer_last_seen_ms"`
	PeerCanScreenshot     bool            `json:"peer_can_screenshot"`
	AllowScreenshot       bool            `json:"allow_screenshot"`
	PeerShowOnline        bool            `json:"peer_show_online"`
	AllowOnline           bool            `json:"allow_online"`
	PeerShowTyping        bool            `json:"peer_show_typing"`
	AllowTypingIndicators bool            `json:"allow_typing_indicators"`
	PeerReadReceipts      bool            `json:"peer_read_receipts"`
	AllowReadReceipts     bool            `json:"allow_read_receipts"`
	PeerCanForward        bool            `json:"peer_can_forward"`
	AllowForward          bool            `json:"allow_forward"`
	PeerCanCopy           bool            `json:"peer_can_copy"`
	AllowCopy             bool            `json:"allow_copy"`
	PeerCanSaveMedia      bool            `json:"peer_can_save_media"`
	PeerCanCall           bool            `json:"peer_can_call"`
	PeerCanChangeTheme    bool            `json:"peer_can_change_theme"`
	CanChangeTheme        bool            `json:"can_change_theme"`
	PinOrder              int             `json:"pin_order"`
	IsPinned              bool            `json:"is_pinned"`
	IsMuted               bool            `json:"is_muted"`
	IsArchived            bool            `json:"is_archived"`
	IsMarkedUnread        bool            `json:"is_marked_unread"`
	UnreadCount           int             `json:"unread_count"`
	PinnedMessageID       string          `json:"pinned_message_id,omitempty"`
	PinnedMessagePreview  string          `json:"pinned_message_preview,omitempty"`
	LastMessageID         string          `json:"last_message_id,omitempty"`
	LastMessageSenderID   string          `json:"last_message_sender_id,omitempty"`
	LastMessagePreview    string          `json:"last_message_preview,omitempty"`
	LastMessageKind       string          `json:"last_message_kind,omitempty"`
	LastMessageStatus     string          `json:"last_message_status,omitempty"`
	LastMessageAt         int64           `json:"last_message_at"`
	LastMessageIsE2EE     bool            `json:"last_message_is_e2ee"`
	LastMessageE2EEHdr    json.RawMessage `json:"last_message_e2ee_header,omitempty"`
}

type MessageReactionDTO struct {
	UserID string `json:"user_id"`
	Emoji  string `json:"emoji"`
}

type MessageDTO struct {
	ID                string               `json:"id"`
	ConversationID    string               `json:"conversation_id"`
	SenderID          string               `json:"sender_id"`
	ClientMutationID  string               `json:"client_mutation_id"`
	Body              string               `json:"body"`
	Ciphertext        string               `json:"ciphertext,omitempty"`
	MessageKind       string               `json:"message_kind"`
	Kind              string               `json:"kind"`
	DeliveryStatus    string               `json:"delivery_status"`
	IsE2EE            bool                 `json:"is_e2ee"`
	E2EEVersion       int                  `json:"e2ee_version,omitempty"`
	E2EEHeader        json.RawMessage      `json:"e2ee_header,omitempty"`
	MediaMeta         json.RawMessage      `json:"media_meta,omitempty"`
	VoiceURL          string               `json:"voice_url,omitempty"`
	VoiceDurationMs   int                  `json:"voice_duration_ms"`
	DurationMs        int                  `json:"duration_ms"`
	IsViewOnce        bool                 `json:"is_view_once"`
	ViewOnceTimerSec  int                  `json:"view_once_timer_sec"`
	ViewOnceConsumed  bool                 `json:"view_once_consumed"`
	IsConsumed        bool                 `json:"is_consumed"`
	ReplyToMessageID  string               `json:"reply_to_message_id,omitempty"`
	ReplyToSenderName string               `json:"reply_to_sender_name,omitempty"`
	ReplyToPreview    string               `json:"reply_to_preview,omitempty"`
	IsForwarded       bool                 `json:"is_forwarded"`
	IsEdited          bool                 `json:"is_edited"`
	EditedAt          int64                `json:"edited_at,omitempty"`
	Reactions         []MessageReactionDTO `json:"reactions"`
	CreatedAt         int64                `json:"created_at"`
	CreatedAtMs       int64                `json:"created_at_ms"`
}

type MessagesPageDTO struct {
	Messages []MessageDTO `json:"messages"`
	HasMore  bool         `json:"has_more"`
}

type OfflineMutation struct {
	MutationID string          `json:"mutation_id"`
	ActionType string          `json:"action_type"`
	Payload    json.RawMessage `json:"payload"`
}

type SendMessageRequest struct {
	ClientMutationID  string          `json:"client_mutation_id"`
	Body              string          `json:"body"`
	Ciphertext        string          `json:"ciphertext"`
	MessageKind       string          `json:"message_kind"`
	Kind              string          `json:"kind"`
	IsE2EE            bool            `json:"is_e2ee"`
	E2EEVersion       int             `json:"e2ee_version"`
	E2EEHeader        json.RawMessage `json:"e2ee_header"`
	MediaMeta         json.RawMessage `json:"media_meta"`
	VoiceBase64       string          `json:"voice_base64"`
	VoiceMimeType     string          `json:"voice_mime_type"`
	VoiceDurationMs   int             `json:"voice_duration_ms"`
	IsViewOnce        bool            `json:"is_view_once"`
	ViewOnceTimerSec  int             `json:"view_once_timer_sec"`
	PreviewHint       string          `json:"preview_hint"`
	ReplyToMessageID  string          `json:"reply_to_message_id"`
	ReplyToSenderName string          `json:"reply_to_sender_name"`
	ReplyToPreview    string          `json:"reply_to_preview"`
	IsForwarded       bool            `json:"is_forwarded"`
}

type EditMessageRequest struct {
	Body        string          `json:"body"`
	Ciphertext  string          `json:"ciphertext"`
	IsE2EE      bool            `json:"is_e2ee"`
	E2EEVersion int             `json:"e2ee_version"`
	E2EEHeader  json.RawMessage `json:"e2ee_header"`
	PreviewHint string          `json:"preview_hint"`
}

type ForwardTargetPayload struct {
	TargetConversationID string          `json:"target_conversation_id"`
	ClientMutationID     string          `json:"client_mutation_id"`
	Body                 string          `json:"body"`
	Ciphertext           string          `json:"ciphertext"`
	Kind                 string          `json:"kind"`
	IsE2EE               bool            `json:"is_e2ee"`
	E2EEVersion          int             `json:"e2ee_version"`
	E2EEHeader           json.RawMessage `json:"e2ee_header"`
	PreviewHint          string          `json:"preview_hint"`
}

type ForwardMessagesRequest struct {
	Targets []ForwardTargetPayload `json:"targets"`
}

type ReactionUpdateDTO struct {
	MessageID      string               `json:"message_id"`
	ConversationID string               `json:"conversation_id"`
	Reactions      []MessageReactionDTO `json:"reactions"`
}

type DeleteMessageResultDTO struct {
	Deleted             bool   `json:"deleted"`
	Scope               string `json:"scope"`
	ConversationID      string `json:"conversation_id"`
	MessageID           string `json:"message_id"`
	LastMessageID       string `json:"last_message_id"`
	LastMessagePreview  string `json:"last_message_preview"`
	LastMessageSenderID string `json:"last_message_sender_id"`
	LastMessageStatus   string `json:"last_message_status"`
	LastMessageAt       int64  `json:"last_message_at"`
}

type PinConversationResultDTO struct {
	ConversationID       string `json:"conversation_id"`
	PinnedMessageID      string `json:"pinned_message_id"`
	PinnedMessagePreview string `json:"pinned_message_preview"`
}

type MemberActionRequest struct {
	Pin         *bool `json:"pin"`
	Mute        *bool `json:"mute"`
	Archive     *bool `json:"archive"`
	MarkUnread  *bool `json:"mark_unread"`
	DeleteForMe *bool `json:"delete_for_me"`
}

func directPairHash(pepper []byte, a, b uuid.UUID) string {
	sa, sb := a.String(), b.String()
	if sa > sb {
		sa, sb = sb, sa
	}
	return security.HMACSHA256Hex(pepper, "dm|"+sa+"|"+sb)
}

func (s *Service) hydrateConversationExtras(ctx context.Context, tx pgx.Tx, viewerID uuid.UUID, dto *ConversationDTO) {
	if dto.IsDirect {
		var peerID uuid.UUID
		var encFullName, encUser []byte
		var avatarFP string
		var onlineDB bool
		var lastSeenDB time.Time
		err := tx.QueryRow(ctx, `
			SELECT u.id,
			       COALESCE(up.full_name_encrypted, u.display_name_encrypted, ''::bytea),
			       COALESCE(up.username_encrypted, ''::bytea),
			       COALESCE(up.avatar_fingerprint_hash, ''),
			       COALESCE(pr.is_online, FALSE),
			       COALESCE(pr.last_seen_at, NOW())
			FROM conversation_members cm
			JOIN users u ON u.id = cm.user_id
			LEFT JOIN user_profiles up ON up.user_id = u.id
			LEFT JOIN user_presence pr ON pr.user_id = u.id
			WHERE cm.conversation_id = $1 AND cm.user_id <> $2
			LIMIT 1
		`, uuid.MustParse(dto.ID), viewerID).Scan(&peerID, &encFullName, &encUser, &avatarFP, &onlineDB, &lastSeenDB)
		if err == nil {
			dto.PeerUserID = peerID.String()
			if pt, dErr := security.DecryptAtRest(s.cfg.MasterKey, encFullName, "profiles.full_name"); dErr == nil && len(pt) > 0 {
				dto.PeerDisplayName = string(pt)
			} else if pt, dErr := security.DecryptAtRest(s.cfg.MasterKey, encFullName, "users.display_name"); dErr == nil && len(pt) > 0 {
				dto.PeerDisplayName = string(pt)
			}
			// Respect viewer's private nickname override if present
			var encNick []byte
			if nErr := tx.QueryRow(ctx, `
				SELECT nickname_encrypted FROM user_nicknames
				WHERE owner_id = $1 AND target_user_id = $2
			`, viewerID, peerID).Scan(&encNick); nErr == nil {
				if pt, dErr := security.DecryptAtRest(s.cfg.MasterKey, encNick, "user_nicknames.nickname"); dErr == nil && len(pt) > 0 {
					dto.PeerDisplayName = string(pt)
				}
			}
			if pt, dErr := security.DecryptAtRest(s.cfg.MasterKey, encUser, "profiles.username"); dErr == nil {
				dto.PeerUsername = string(pt)
			}
			if avatarFP != "" {
				dto.PeerAvatarURL = "/v1/users/" + peerID.String() + "/avatar?v=" + avatarFP
			}
			if dto.PeerDisplayName != "" {
				dto.Title = dto.PeerDisplayName
				dto.PeerFullName = dto.PeerDisplayName
			}

			var canSS, showOnline, showTyping, readRec, canFwd, canCopy, canSave, allowReq, canCall, canTheme bool
			var peerTheme string
			if pErr := tx.QueryRow(ctx, `
				SELECT can_screenshot, show_online, show_typing, read_receipts,
				       can_forward, can_copy, can_save_media, allow_message_request,
				       can_call, can_change_theme, selected_theme_id
				FROM telefam_get_peer_privacy_flags($1, $2)
			`, viewerID, peerID).Scan(
				&canSS, &showOnline, &showTyping, &readRec,
				&canFwd, &canCopy, &canSave, &allowReq,
				&canCall, &canTheme, &peerTheme,
			); pErr == nil {
				dto.PeerCanScreenshot = canSS
				dto.AllowScreenshot = canSS
				dto.PeerShowOnline = showOnline
				dto.AllowOnline = showOnline
				dto.PeerShowTyping = showTyping
				dto.AllowTypingIndicators = showTyping
				dto.PeerReadReceipts = readRec
				dto.AllowReadReceipts = readRec
				dto.PeerCanForward = canFwd
				dto.AllowForward = canFwd
				dto.PeerCanCopy = canCopy
				dto.AllowCopy = canCopy
				dto.PeerCanSaveMedia = canSave
				dto.PeerCanCall = canCall
				dto.PeerCanChangeTheme = canTheme
				dto.CanChangeTheme = canTheme
				if showOnline {
					wsOnline := s.hub != nil && s.hub.IsUserOnline(peerID)
					dto.PeerIsOnline = wsOnline || onlineDB
					dto.PeerOnline = dto.PeerIsOnline
					dto.PeerLastSeenMs = lastSeenDB.UnixMilli()
				} else {
					dto.PeerIsOnline = false
					dto.PeerOnline = false
					dto.PeerLastSeenMs = 0
				}
			} else {
				dto.PeerCanScreenshot = true
				dto.AllowScreenshot = true
				dto.PeerShowOnline = true
				dto.AllowOnline = true
				dto.PeerShowTyping = true
				dto.AllowTypingIndicators = true
				dto.PeerReadReceipts = true
				dto.AllowReadReceipts = true
				dto.PeerCanForward = true
				dto.AllowForward = true
				dto.PeerCanCopy = true
				dto.AllowCopy = true
				dto.PeerCanSaveMedia = true
				dto.PeerCanCall = true
				dto.PeerCanChangeTheme = true
				dto.CanChangeTheme = true
			}
		}
	} else {
		dto.PeerCanScreenshot = true
		dto.AllowScreenshot = true
		dto.PeerShowOnline = true
		dto.AllowOnline = true
		dto.PeerShowTyping = true
		dto.AllowTypingIndicators = true
		dto.PeerReadReceipts = true
		dto.AllowReadReceipts = true
		dto.PeerCanForward = true
		dto.AllowForward = true
		dto.PeerCanCopy = true
		dto.AllowCopy = true
		dto.PeerCanSaveMedia = true
		dto.PeerCanCall = true
		dto.PeerCanChangeTheme = true
		dto.CanChangeTheme = true
	}
	dto.IsPinned = dto.PinOrder > 0

	var viewerReadReceipts bool = true
	_ = tx.QueryRow(ctx, `SELECT read_receipts FROM user_privacy_settings WHERE user_id = $1`, viewerID).Scan(&viewerReadReceipts)

	var pinnedMsgID uuid.UUID
	var pinEncBody []byte
	var pinKind string
	var pinIsE2EE, pinVO bool
	if tx.QueryRow(ctx, `
		SELECT m.id, m.body_encrypted, m.message_kind, m.is_e2ee, m.is_view_once
		FROM conversations c
		JOIN messages m ON m.id = c.pinned_message_id
		WHERE c.id = $1
		  AND m.deleted_at IS NULL
		  AND NOT EXISTS (SELECT 1 FROM message_hidden_for_user mh WHERE mh.message_id = m.id AND mh.user_id = $2)
	`, uuid.MustParse(dto.ID), viewerID).Scan(&pinnedMsgID, &pinEncBody, &pinKind, &pinIsE2EE, &pinVO) == nil {
		dto.PinnedMessageID = pinnedMsgID.String()
		if pt, dErr := security.DecryptAtRestCompressed(s.cfg.MasterKey, pinEncBody, "messages.body"); dErr == nil {
			dto.PinnedMessagePreview = s.safeMessagePreview(pinKind, string(pt), pinIsE2EE, pinVO)
		} else {
			dto.PinnedMessagePreview = "Pinned message"
		}
	}

	var lastID, lastSender uuid.UUID
	var encBody []byte
	var kind, status string
	var isE2EE bool
	var hdrRaw []byte
	var createdAt time.Time
	var isVO bool
	err := tx.QueryRow(ctx, `
		SELECT id, sender_id, body_encrypted, message_kind, delivery_status, is_e2ee, e2ee_header, created_at, is_view_once
		FROM messages
		WHERE conversation_id = $1
		  AND deleted_at IS NULL
		  AND NOT EXISTS (SELECT 1 FROM message_hidden_for_user mh WHERE mh.message_id = messages.id AND mh.user_id = $2)
		ORDER BY created_at DESC
		LIMIT 1
	`, uuid.MustParse(dto.ID), viewerID).Scan(&lastID, &lastSender, &encBody, &kind, &status, &isE2EE, &hdrRaw, &createdAt, &isVO)
	if err == nil {
		dto.LastMessageID = lastID.String()
		dto.LastMessageSenderID = lastSender.String()
		dto.LastMessageKind = kind
		if status == "seen" && (!viewerReadReceipts || !dto.PeerReadReceipts) {
			status = "delivered"
		}
		dto.LastMessageStatus = status
		dto.LastMessageAt = createdAt.UnixMilli()
		dto.LastMessageIsE2EE = isE2EE
		if len(hdrRaw) > 0 {
			dto.LastMessageE2EEHdr = json.RawMessage(hdrRaw)
		}
		if pt, dErr := security.DecryptAtRestCompressed(s.cfg.MasterKey, encBody, "messages.body"); dErr == nil {
			dto.LastMessagePreview = s.safeMessagePreview(kind, string(pt), isE2EE, isVO)
		}
	}
}

func (s *Service) safeMessagePreview(kind, rawStr string, isE2EE, isVO bool) string {
	switch kind {
	case "sticker":
		return "Sticker"
	case "gif":
		return "GIF"
	case "clip":
		return "Clip"
	case "voice":
		if isVO {
			return "View-once voice note"
		}
		return "Voice message"
	default:
		if isE2EE {
			return "Encrypted message"
		}
		return rawStr
	}
}

func (s *Service) ListConversations(ctx context.Context, userID uuid.UUID, includeArchived bool) ([]ConversationDTO, int, error) {
	out := make([]ConversationDTO, 0)
	err := db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
		rows, err := tx.Query(ctx, `
			SELECT c.id, c.title_encrypted, c.updated_at, c.is_direct, c.theme_id, c.bubble_color_hex,
			       cm.pin_order, cm.is_muted, cm.is_archived, cm.is_marked_unread, cm.unread_count
			FROM conversations c
			JOIN conversation_members cm ON cm.conversation_id = c.id AND cm.user_id = $1
			WHERE (cm.deleted_for_user_at IS NULL OR c.updated_at > cm.deleted_for_user_at)
			  AND ($2 = TRUE OR cm.is_archived = FALSE)
			ORDER BY (cm.pin_order > 0) DESC, cm.pin_order DESC, c.updated_at DESC
		`, userID, includeArchived)
		if err != nil {
			return err
		}
		defer rows.Close()
		for rows.Next() {
			var id uuid.UUID
			var encTitle []byte
			var upd time.Time
			var dto ConversationDTO
			if err := rows.Scan(
				&id, &encTitle, &upd, &dto.IsDirect, &dto.ThemeID, &dto.BubbleColorHex,
				&dto.PinOrder, &dto.IsMuted, &dto.IsArchived, &dto.IsMarkedUnread, &dto.UnreadCount,
			); err != nil {
				return err
			}
			dto.ID = id.String()
			dto.UpdatedAt = upd.UnixMilli()
			if pt, dErr := security.DecryptAtRest(s.cfg.MasterKey, encTitle, "conversations.title"); dErr == nil {
				dto.Title = string(pt)
			} else if pt, dErr := security.DecryptAtRestCompressed(s.cfg.MasterKey, encTitle, "conversations.title"); dErr == nil {
				dto.Title = string(pt)
			}
			out = append(out, dto)
		}
		if err := rows.Err(); err != nil {
			return err
		}
		for i := range out {
			s.hydrateConversationExtras(ctx, tx, userID, &out[i])
		}
		return nil
	})
	if err != nil {
		return nil, http.StatusInternalServerError, err
	}
	return out, http.StatusOK, nil
}

func (s *Service) GetOrCreateDirectConversation(ctx context.Context, userID, targetID uuid.UUID) (*ConversationDTO, int, error) {
	if userID == targetID {
		return nil, http.StatusBadRequest, errors.New("cannot message self")
	}
	pairHash := directPairHash(s.cfg.HMACPepper, userID, targetID)
	var convID uuid.UUID
	var resultDTO *ConversationDTO

	err := db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
		var blocked bool
		_ = tx.QueryRow(ctx, `
			SELECT EXISTS(
				SELECT 1 FROM blocked_users
				WHERE (user_id = $1 AND blocked_user_id = $2)
				   OR (user_id = $2 AND blocked_user_id = $1)
			)
		`, userID, targetID).Scan(&blocked)
		if blocked {
			return errors.New("conversation unavailable due to block")
		}

		var existingID uuid.UUID
		err := tx.QueryRow(ctx, `
			SELECT id FROM conversations WHERE direct_pair_hash = $1
		`, pairHash).Scan(&existingID)
		if err == nil {
			convID = existingID
			_, _ = tx.Exec(ctx, `
				UPDATE conversation_members
				SET deleted_for_user_at = NULL
				WHERE conversation_id = $1 AND user_id = $2
			`, convID, userID)
		} else {
			var canSS, showOnline, showTyping, readRec, canFwd, canCopy, canSave, allowReq, canCall, canTheme bool
			var peerTheme string
			if pErr := tx.QueryRow(ctx, `
				SELECT can_screenshot, show_online, show_typing, read_receipts,
				       can_forward, can_copy, can_save_media, allow_message_request,
				       can_call, can_change_theme, selected_theme_id
				FROM telefam_get_peer_privacy_flags($1, $2)
			`, userID, targetID).Scan(
				&canSS, &showOnline, &showTyping, &readRec,
				&canFwd, &canCopy, &canSave, &allowReq,
				&canCall, &canTheme, &peerTheme,
			); pErr == nil && !allowReq {
				var followsMe bool
				_ = tx.QueryRow(ctx, `
					SELECT EXISTS(SELECT 1 FROM user_follows WHERE follower_id = $1 AND followee_id = $2)
				`, targetID, userID).Scan(&followsMe)
				if !followsMe {
					return errors.New("message requests disabled")
				}
			}

			if peerTheme == "" {
				peerTheme = "classic_home"
			}
			encTitle, err := security.EncryptAtRest(s.cfg.MasterKey, []byte("Direct Chat"), "conversations.title")
			if err != nil {
				return err
			}
			if err := tx.QueryRow(ctx, `
				INSERT INTO conversations (created_by, title_encrypted, is_direct, direct_pair_hash, theme_id)
				VALUES ($1, $2, TRUE, $3, $4)
				RETURNING id
			`, userID, encTitle, pairHash, peerTheme).Scan(&convID); err != nil {
				return err
			}
			if _, err := tx.Exec(ctx, `
				INSERT INTO conversation_members (conversation_id, user_id)
				VALUES ($1, $2), ($1, $3)
				ON CONFLICT (conversation_id, user_id) DO NOTHING
			`, convID, userID, targetID); err != nil {
				return err
			}
		}

		dto := ConversationDTO{ID: convID.String()}
		var encTitle []byte
		var upd time.Time
		if err := tx.QueryRow(ctx, `
			SELECT c.title_encrypted, c.updated_at, c.is_direct, c.theme_id, c.bubble_color_hex,
			       cm.pin_order, cm.is_muted, cm.is_archived, cm.is_marked_unread, cm.unread_count
			FROM conversations c
			JOIN conversation_members cm ON cm.conversation_id = c.id AND cm.user_id = $2
			WHERE c.id = $1
		`, convID, userID).Scan(
			&encTitle, &upd, &dto.IsDirect, &dto.ThemeID, &dto.BubbleColorHex,
			&dto.PinOrder, &dto.IsMuted, &dto.IsArchived, &dto.IsMarkedUnread, &dto.UnreadCount,
		); err != nil {
			return err
		}
		dto.UpdatedAt = upd.UnixMilli()
		dto.Title = "Direct Chat"
		s.hydrateConversationExtras(ctx, tx, userID, &dto)
		resultDTO = &dto
		return nil
	})
	if err != nil {
		if strings.Contains(err.Error(), "block") || strings.Contains(err.Error(), "disabled") {
			return nil, http.StatusForbidden, err
		}
		return nil, http.StatusInternalServerError, err
	}
	return resultDTO, http.StatusOK, nil
}

func (s *Service) CreateConversation(ctx context.Context, userID uuid.UUID, title string) (*ConversationDTO, int, error) {
	encTitle, err := security.EncryptAtRest(s.cfg.MasterKey, []byte(title), "conversations.title")
	if err != nil {
		return nil, http.StatusInternalServerError, err
	}
	var convID uuid.UUID
	var upd time.Time
	err = db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
		if err := tx.QueryRow(ctx, `
			INSERT INTO conversations (created_by, title_encrypted)
			VALUES ($1, $2)
			RETURNING id, updated_at
		`, userID, encTitle).Scan(&convID, &upd); err != nil {
			return err
		}
		_, err := tx.Exec(ctx, `
			INSERT INTO conversation_members (conversation_id, user_id) VALUES ($1, $2)
		`, convID, userID)
		return err
	})
	if err != nil {
		return nil, http.StatusInternalServerError, err
	}
	return &ConversationDTO{
		ID:                 convID.String(),
		Title:              title,
		UpdatedAt:          upd.UnixMilli(),
		ThemeID:            "classic_home",
		PeerCanScreenshot:  true,
		PeerShowOnline:     true,
		PeerShowTyping:     true,
		PeerReadReceipts:   true,
		PeerCanForward:     true,
		PeerCanCopy:        true,
		PeerCanSaveMedia:   true,
		PeerCanCall:        true,
		PeerCanChangeTheme: true,
	}, http.StatusCreated, nil
}

func (s *Service) UpdateMemberState(ctx context.Context, userID, convID uuid.UUID, req MemberActionRequest) (int, error) {
	err := db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
		if req.Pin != nil {
			pinVal := 0
			if *req.Pin {
				pinVal = int(time.Now().UTC().Unix())
			}
			if _, err := tx.Exec(ctx, `
				UPDATE conversation_members SET pin_order = $3 WHERE conversation_id = $1 AND user_id = $2
			`, convID, userID, pinVal); err != nil {
				return err
			}
		}
		if req.Mute != nil {
			if _, err := tx.Exec(ctx, `
				UPDATE conversation_members SET is_muted = $3 WHERE conversation_id = $1 AND user_id = $2
			`, convID, userID, *req.Mute); err != nil {
				return err
			}
		}
		if req.Archive != nil {
			if _, err := tx.Exec(ctx, `
				UPDATE conversation_members SET is_archived = $3 WHERE conversation_id = $1 AND user_id = $2
			`, convID, userID, *req.Archive); err != nil {
				return err
			}
		}
		if req.MarkUnread != nil {
			if *req.MarkUnread {
				if _, err := tx.Exec(ctx, `
					UPDATE conversation_members
					SET is_marked_unread = TRUE, unread_count = GREATEST(unread_count, 1)
					WHERE conversation_id = $1 AND user_id = $2
				`, convID, userID); err != nil {
					return err
				}
			} else {
				_, _ = tx.Exec(ctx, `SELECT telefam_ack_conversation_messages($1, $2, 'seen')`, userID, convID)
			}
		}
		if req.DeleteForMe != nil && *req.DeleteForMe {
			if _, err := tx.Exec(ctx, `
				UPDATE conversation_members
				SET deleted_for_user_at = NOW(), unread_count = 0, is_marked_unread = FALSE, pin_order = 0
				WHERE conversation_id = $1 AND user_id = $2
			`, convID, userID); err != nil {
				return err
			}
		}
		return nil
	})
	if err != nil {
		return http.StatusInternalServerError, err
	}
	if s.hub != nil {
		s.hub.SendToUser(userID, realtime.OutboundEvent{
			Type:           "conversation.updated",
			ConversationID: convID.String(),
		})
	}
	return http.StatusOK, nil
}

func (s *Service) BulkMemberAction(ctx context.Context, userID uuid.UUID, convIDs []string, action string) (int, error) {
	act := strings.ToLower(strings.TrimSpace(action))
	for _, raw := range convIDs {
		cid, err := uuid.Parse(strings.TrimSpace(raw))
		if err != nil {
			continue
		}
		t := true
		f := false
		switch act {
		case "archive":
			_, _ = s.UpdateMemberState(ctx, userID, cid, MemberActionRequest{Archive: &t})
		case "unarchive":
			_, _ = s.UpdateMemberState(ctx, userID, cid, MemberActionRequest{Archive: &f})
		case "delete":
			_, _ = s.UpdateMemberState(ctx, userID, cid, MemberActionRequest{DeleteForMe: &t})
		case "pin":
			_, _ = s.UpdateMemberState(ctx, userID, cid, MemberActionRequest{Pin: &t})
		case "unpin":
			_, _ = s.UpdateMemberState(ctx, userID, cid, MemberActionRequest{Pin: &f})
		case "mute":
			_, _ = s.UpdateMemberState(ctx, userID, cid, MemberActionRequest{Mute: &t})
		case "unmute":
			_, _ = s.UpdateMemberState(ctx, userID, cid, MemberActionRequest{Mute: &f})
		case "mark_unread":
			_, _ = s.UpdateMemberState(ctx, userID, cid, MemberActionRequest{MarkUnread: &t})
		case "mark_read":
			_, _ = s.UpdateMemberState(ctx, userID, cid, MemberActionRequest{MarkUnread: &f})
		default:
			return http.StatusBadRequest, errors.New("unknown bulk action")
		}
	}
	return http.StatusOK, nil
}

func isValidHexColor(c string) bool {
	if c == "" {
		return true
	}
	if len(c) != 7 && len(c) != 9 {
		return false
	}
	if c[0] != '#' {
		return false
	}
	for i := 1; i < len(c); i++ {
		ch := c[i]
		if !((ch >= '0' && ch <= '9') || (ch >= 'a' && ch <= 'f') || (ch >= 'A' && ch <= 'F')) {
			return false
		}
	}
	return true
}

func (s *Service) UpdateConversationTheme(ctx context.Context, userID, convID uuid.UUID, themeID, bubbleHex string) (int, error) {
	tid := strings.TrimSpace(strings.ToLower(themeID))
	bhex := strings.TrimSpace(bubbleHex)
	if !isValidHexColor(bhex) {
		return http.StatusBadRequest, errors.New("invalid bubble color")
	}

	var members []uuid.UUID
	err := db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
		var isDirect bool
		if err := tx.QueryRow(ctx, `SELECT is_direct FROM conversations WHERE id = $1`, convID).Scan(&isDirect); err != nil {
			return err
		}
		if isDirect {
			var peerID uuid.UUID
			if err := tx.QueryRow(ctx, `
				SELECT user_id FROM conversation_members WHERE conversation_id = $1 AND user_id <> $2 LIMIT 1
			`, convID, userID).Scan(&peerID); err == nil {
				var b1, b2, b3, b4, b5, b6, b7, b8, b9, canTheme bool
				var pt string
				if pErr := tx.QueryRow(ctx, `
					SELECT can_screenshot, show_online, show_typing, read_receipts,
					       can_forward, can_copy, can_save_media, allow_message_request,
					       can_call, can_change_theme, selected_theme_id
					FROM telefam_get_peer_privacy_flags($1, $2)
				`, userID, peerID).Scan(&b1, &b2, &b3, &b4, &b5, &b6, &b7, &b8, &b9, &canTheme, &pt); pErr == nil && !canTheme {
					return errors.New("theme changes disabled by peer privacy")
				}
			}
		}

		if tid != "" {
			if _, err := tx.Exec(ctx, `
				UPDATE conversations SET theme_id = $2, bubble_color_hex = $3, updated_at = NOW() WHERE id = $1
			`, convID, tid, bhex); err != nil {
				return err
			}
		} else {
			if _, err := tx.Exec(ctx, `
				UPDATE conversations SET bubble_color_hex = $2, updated_at = NOW() WHERE id = $1
			`, convID, bhex); err != nil {
				return err
			}
		}
		rows, err := tx.Query(ctx, `SELECT user_id FROM conversation_members WHERE conversation_id = $1`, convID)
		if err == nil {
			defer rows.Close()
			for rows.Next() {
				var m uuid.UUID
				if rows.Scan(&m) == nil {
					members = append(members, m)
				}
			}
		}
		return nil
	})
	if err != nil {
		if strings.Contains(err.Error(), "privacy") {
			return http.StatusForbidden, err
		}
		return http.StatusInternalServerError, err
	}
	if s.hub != nil {
		s.hub.SendToUsers(members, realtime.OutboundEvent{
			Type:           "conversation.theme",
			ConversationID: convID.String(),
			ThemeID:        tid,
			BubbleColorHex: bhex,
		})
	}
	return http.StatusOK, nil
}

func (s *Service) ListMessages(ctx context.Context, userID, convID uuid.UUID, sinceMs int64) ([]MessageDTO, int, error) {
	page, status, err := s.ListMessagesPaginated(ctx, userID, convID, 0, sinceMs, 60, "all")
	if err != nil {
		return nil, status, err
	}
	return page.Messages, status, nil
}

func (s *Service) ListMessagesPaginated(ctx context.Context, userID, convID uuid.UUID, beforeMs, sinceMs int64, limit int, kindFilter string) (*MessagesPageDTO, int, error) {
	if limit <= 0 || limit > 100 {
		limit = 30
	}
	out := make([]MessageDTO, 0, limit)
	hasMore := false

	err := db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
		readAllowed := true
		var ownerRR bool
		if tx.QueryRow(ctx, `SELECT read_receipts FROM user_privacy_settings WHERE user_id = $1`, userID).Scan(&ownerRR) == nil && !ownerRR {
			readAllowed = false
		}
		var peerID uuid.UUID
		if tx.QueryRow(ctx, `SELECT user_id FROM conversation_members WHERE conversation_id = $1 AND user_id <> $2 LIMIT 1`, convID, userID).Scan(&peerID) == nil {
			var peerRR bool
			var b1, b2, b3, b5, b6, b7, b8, b9, b10 bool
			var pt string
			if tx.QueryRow(ctx, `
				SELECT can_screenshot, show_online, show_typing, read_receipts,
				       can_forward, can_copy, can_save_media, allow_message_request,
				       can_call, can_change_theme, selected_theme_id
				FROM telefam_get_peer_privacy_flags($1, $2)
			`, userID, peerID).Scan(&b1, &b2, &b3, &peerRR, &b5, &b6, &b7, &b8, &b9, &b10, &pt) == nil && !peerRR {
				readAllowed = false
			}
		}

		kindClause := ""
		switch strings.ToLower(strings.TrimSpace(kindFilter)) {
		case "media":
			kindClause = " AND message_kind IN ('sticker','gif','clip','image','voice')"
		case "link":
			kindClause = " AND message_kind = 'link'"
		case "doc":
			kindClause = " AND message_kind = 'doc'"
		}

		var rows pgx.Rows
		var qErr error
		const selectCols = `
				SELECT id, conversation_id, sender_id, client_mutation_id, body_encrypted,
				       message_kind, delivery_status, is_e2ee, e2ee_header, media_meta_encrypted,
				       (voice_blob_encrypted IS NOT NULL), voice_duration_ms,
				       is_view_once, view_once_timer_sec, (view_once_consumed_at IS NOT NULL),
				       reply_to_message_id, reply_meta_encrypted, is_forwarded, edited_at, created_at
				FROM messages
		`
		const notHiddenClause = ` AND NOT EXISTS (SELECT 1 FROM message_hidden_for_user mh WHERE mh.message_id = messages.id AND mh.user_id = $2)`
		if sinceMs > 0 {
			sinceTime := time.UnixMilli(sinceMs).UTC()
			rows, qErr = tx.Query(ctx, selectCols+`
				WHERE conversation_id = $1 AND deleted_at IS NULL`+notHiddenClause+` AND created_at > $3`+kindClause+`
				ORDER BY created_at ASC
				LIMIT $4
			`, convID, userID, sinceTime, limit+1)
		} else if beforeMs > 0 {
			beforeTime := time.UnixMilli(beforeMs).UTC()
			rows, qErr = tx.Query(ctx, selectCols+`
				WHERE conversation_id = $1 AND deleted_at IS NULL`+notHiddenClause+` AND created_at < $3`+kindClause+`
				ORDER BY created_at DESC
				LIMIT $4
			`, convID, userID, beforeTime, limit+1)
		} else {
			rows, qErr = tx.Query(ctx, selectCols+`
				WHERE conversation_id = $1 AND deleted_at IS NULL`+notHiddenClause+kindClause+`
				ORDER BY created_at DESC
				LIMIT $3
			`, convID, userID, limit+1)
		}
		if qErr != nil {
			return qErr
		}
		defer rows.Close()

		var fetched []MessageDTO
		var msgIDs []uuid.UUID
		for rows.Next() {
			var id, cID, sender uuid.UUID
			var replyToID *uuid.UUID
			var mutID, kind, dStatus string
			var encBody, hdrRaw, encMeta, encReplyMeta []byte
			var hasVoice, isE2EE, isVO, voConsumed, isFwd bool
			var voiceDur, voTimer int
			var editedAt *time.Time
			var created time.Time
			if err := rows.Scan(
				&id, &cID, &sender, &mutID, &encBody,
				&kind, &dStatus, &isE2EE, &hdrRaw, &encMeta,
				&hasVoice, &voiceDur, &isVO, &voTimer, &voConsumed,
				&replyToID, &encReplyMeta, &isFwd, &editedAt, &created,
			); err != nil {
				return err
			}
			pt, dErr := security.DecryptAtRestCompressed(s.cfg.MasterKey, encBody, "messages.body")
			if dErr != nil {
				continue
			}
			if dStatus == "seen" && !readAllowed {
				dStatus = "delivered"
			}
			var metaJSON json.RawMessage
			if len(encMeta) > 0 {
				if mp, mErr := security.DecryptAtRestCompressed(s.cfg.MasterKey, encMeta, "messages.media_meta"); mErr == nil && json.Valid(mp) {
					metaJSON = json.RawMessage(mp)
				}
			}
			var replySender, replyPreview string
			if len(encReplyMeta) > 0 {
				if rp, rErr := security.DecryptAtRestCompressed(s.cfg.MasterKey, encReplyMeta, "messages.reply_meta"); rErr == nil {
					var rObj struct {
						SenderName string `json:"sender_name"`
						Preview    string `json:"preview"`
					}
					if json.Unmarshal(rp, &rObj) == nil {
						replySender = rObj.SenderName
						replyPreview = rObj.Preview
					}
				}
			}
			voiceURL := ""
			if hasVoice && !voConsumed {
				voiceURL = "/v1/messages/" + id.String() + "/voice"
			}
			var hdrJSON json.RawMessage
			if len(hdrRaw) > 0 && string(hdrRaw) != "{}" {
				hdrJSON = json.RawMessage(hdrRaw)
			}
			var replyIDStr string
			if replyToID != nil {
				replyIDStr = replyToID.String()
			}
			var editedMs int64
			if editedAt != nil {
				editedMs = editedAt.UnixMilli()
			}
			e2eeVer := 0
			ctStr := ""
			if isE2EE {
				e2eeVer = 3
				ctStr = string(pt)
			}
			fetched = append(fetched, MessageDTO{
				ID:                id.String(),
				ConversationID:    cID.String(),
				SenderID:          sender.String(),
				ClientMutationID:  mutID,
				Body:              string(pt),
				Ciphertext:        ctStr,
				MessageKind:       kind,
				Kind:              kind,
				DeliveryStatus:    dStatus,
				IsE2EE:            isE2EE,
				E2EEVersion:       e2eeVer,
				E2EEHeader:        hdrJSON,
				MediaMeta:         metaJSON,
				VoiceURL:          voiceURL,
				VoiceDurationMs:   voiceDur,
				DurationMs:        voiceDur,
				IsViewOnce:        isVO,
				ViewOnceTimerSec:  voTimer,
				ViewOnceConsumed:  voConsumed,
				IsConsumed:        voConsumed,
				ReplyToMessageID:  replyIDStr,
				ReplyToSenderName: replySender,
				ReplyToPreview:    replyPreview,
				IsForwarded:       isFwd,
				IsEdited:          editedAt != nil,
				EditedAt:          editedMs,
				Reactions:         []MessageReactionDTO{},
				CreatedAt:         created.UnixMilli(),
				CreatedAtMs:       created.UnixMilli(),
			})
			msgIDs = append(msgIDs, id)
		}
		if err := rows.Err(); err != nil {
			return err
		}
		if len(fetched) > limit {
			hasMore = true
			fetched = fetched[:limit]
			msgIDs = msgIDs[:limit]
		}
		if len(msgIDs) > 0 {
			rRows, rErr := tx.Query(ctx, `
				SELECT message_id, user_id, emoji
				FROM message_reactions
				WHERE message_id = ANY($1)
				ORDER BY created_at ASC
			`, msgIDs)
			if rErr == nil {
				defer rRows.Close()
				reactMap := make(map[string][]MessageReactionDTO)
				for rRows.Next() {
					var mID, uID uuid.UUID
					var emoji string
					if rRows.Scan(&mID, &uID, &emoji) == nil {
						reactMap[mID.String()] = append(reactMap[mID.String()], MessageReactionDTO{
							UserID: uID.String(),
							Emoji:  emoji,
						})
					}
				}
				for i := range fetched {
					if list, ok := reactMap[fetched[i].ID]; ok {
						fetched[i].Reactions = list
					}
				}
			}
		}
		// Reverse DESC queries back into chronological ASC order
		if sinceMs <= 0 {
			for i, j := 0, len(fetched)-1; i < j; i, j = i+1, j-1 {
				fetched[i], fetched[j] = fetched[j], fetched[i]
			}
		}
		out = fetched
		return nil
	})
	if err != nil {
		return nil, http.StatusInternalServerError, err
	}
	return &MessagesPageDTO{Messages: out, HasMore: hasMore}, http.StatusOK, nil
}

func (s *Service) SendMessage(ctx context.Context, userID, convID uuid.UUID, req SendMessageRequest) (*MessageDTO, int, error) {
	mutID := strings.TrimSpace(req.ClientMutationID)
	if mutID == "" {
		mutID = uuid.NewString()
	}
	rawBody := req.Body
	if strings.TrimSpace(rawBody) == "" && strings.TrimSpace(req.Ciphertext) != "" {
		rawBody = req.Ciphertext
	}
	isE2EE := req.IsE2EE || req.E2EEVersion >= 3
	kind := strings.ToLower(strings.TrimSpace(req.MessageKind))
	if kind == "" {
		kind = strings.ToLower(strings.TrimSpace(req.Kind))
	}
	if kind == "" {
		kind = "text"
	}
	switch kind {
	case "text", "sticker", "gif", "clip", "voice", "image", "link", "doc", "system":
	default:
		kind = "text"
	}

	encBody, err := security.EncryptAtRestCompressed(s.cfg.MasterKey, []byte(rawBody), "messages.body")
	if err != nil {
		return nil, http.StatusInternalServerError, err
	}

	encMeta := []byte{}
	if len(req.MediaMeta) > 0 {
		encMeta, err = security.EncryptAtRestCompressed(s.cfg.MasterKey, req.MediaMeta, "messages.media_meta")
		if err != nil {
			return nil, http.StatusInternalServerError, err
		}
	}
	var replyToUUID *uuid.UUID
	if parsedReply, rErr := uuid.Parse(strings.TrimSpace(req.ReplyToMessageID)); rErr == nil {
		replyToUUID = &parsedReply
	}
	encReplyMeta := []byte{}
	if strings.TrimSpace(req.ReplyToSenderName) != "" || strings.TrimSpace(req.ReplyToPreview) != "" {
		rBytes, _ := json.Marshal(map[string]string{
			"sender_name": strings.TrimSpace(req.ReplyToSenderName),
			"preview":     strings.TrimSpace(req.ReplyToPreview),
		})
		encReplyMeta, err = security.EncryptAtRestCompressed(s.cfg.MasterKey, rBytes, "messages.reply_meta")
		if err != nil {
			return nil, http.StatusInternalServerError, err
		}
	}
	var encVoice []byte
	if strings.TrimSpace(req.VoiceBase64) != "" {
		rawVoice, bErr := base64.StdEncoding.DecodeString(strings.TrimSpace(req.VoiceBase64))
		if bErr != nil || len(rawVoice) > 12*1024*1024 {
			return nil, http.StatusBadRequest, errors.New("invalid voice payload")
		}
		encVoice, _ = security.EncryptAtRestCompressed(s.cfg.MasterKey, rawVoice, "messages.voice")
	}
	hdrBytes := []byte("{}")
	if len(req.E2EEHeader) > 0 && json.Valid(req.E2EEHeader) {
		hdrBytes = req.E2EEHeader
	}
	voiceMime := strings.TrimSpace(req.VoiceMimeType)
	if voiceMime == "" {
		voiceMime = "audio/mp4"
	}

	var msgID uuid.UUID
	var createdAt time.Time
	var recipients []uuid.UUID
	var mutedMap = make(map[uuid.UUID]bool)
	var senderName string

	err = db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
		var isMember bool
		if err := tx.QueryRow(ctx, `
			SELECT EXISTS(SELECT 1 FROM conversation_members WHERE conversation_id = $1 AND user_id = $2)
		`, convID, userID).Scan(&isMember); err != nil || !isMember {
			return errors.New("not a member")
		}

		// Block enforcement in DM
		var blocked bool
		_ = tx.QueryRow(ctx, `
			SELECT EXISTS(
				SELECT 1 FROM conversation_members cm
				JOIN blocked_users bu ON (
					(bu.user_id = $2 AND bu.blocked_user_id = cm.user_id)
					OR (bu.user_id = cm.user_id AND bu.blocked_user_id = $2)
				)
				WHERE cm.conversation_id = $1 AND cm.user_id <> $2
			)
		`, convID, userID).Scan(&blocked)
		if blocked {
			return errors.New("blocked conversation")
		}

		if err := tx.QueryRow(ctx, `
			INSERT INTO messages (
				conversation_id, sender_id, client_mutation_id, body_encrypted,
				message_kind, delivery_status, is_e2ee, e2ee_header, media_meta_encrypted,
				voice_blob_encrypted, voice_mime_type, voice_duration_ms,
				is_view_once, view_once_timer_sec,
				reply_to_message_id, reply_meta_encrypted, is_forwarded
			) VALUES ($1,$2,$3,$4,$5,'sent',$6,$7,COALESCE($8, ''::bytea),$9,$10,$11,$12,$13,$14,COALESCE($15, ''::bytea),$16)
			ON CONFLICT (sender_id, client_mutation_id) DO UPDATE SET
				body_encrypted = EXCLUDED.body_encrypted
			RETURNING id, created_at
		`, convID, userID, mutID, encBody, kind, isE2EE, hdrBytes, encMeta,
			encVoice, voiceMime, req.VoiceDurationMs, req.IsViewOnce, req.ViewOnceTimerSec,
			replyToUUID, encReplyMeta, req.IsForwarded,
		).Scan(&msgID, &createdAt); err != nil {
			return err
		}

		_, _ = tx.Exec(ctx, `UPDATE conversations SET updated_at = NOW() WHERE id = $1`, convID)
		_, _ = tx.Exec(ctx, `
			UPDATE conversation_members
			SET unread_count = unread_count + 1, deleted_for_user_at = NULL
			WHERE conversation_id = $1 AND user_id <> $2
		`, convID, userID)

		rows, err := tx.Query(ctx, `
			SELECT user_id, is_muted FROM conversation_members WHERE conversation_id = $1 AND user_id <> $2
		`, convID, userID)
		if err == nil {
			defer rows.Close()
			for rows.Next() {
				var rID uuid.UUID
				var muted bool
				if rows.Scan(&rID, &muted) == nil {
					recipients = append(recipients, rID)
					mutedMap[rID] = muted
				}
			}
		}

		var encDisp []byte
		if tx.QueryRow(ctx, `
			SELECT COALESCE(up.full_name_encrypted, u.display_name_encrypted)
			FROM users u LEFT JOIN user_profiles up ON up.user_id = u.id WHERE u.id = $1
		`, userID).Scan(&encDisp) == nil {
			if pt, dErr := security.DecryptAtRest(s.cfg.MasterKey, encDisp, "profiles.full_name"); dErr == nil {
				senderName = string(pt)
			} else if pt, dErr := security.DecryptAtRest(s.cfg.MasterKey, encDisp, "users.display_name"); dErr == nil {
				senderName = string(pt)
			}
		}
		if senderName == "" {
			senderName = "Telefam"
		}
		return nil
	})
	if err != nil {
		if strings.Contains(err.Error(), "blocked") || strings.Contains(err.Error(), "member") {
			return nil, http.StatusForbidden, err
		}
		return nil, http.StatusInternalServerError, err
	}

	deliveryStatus := "sent"
	anyPeerOnline := false
	for _, rid := range recipients {
		if s.hub != nil && s.hub.IsUserOnline(rid) {
			anyPeerOnline = true
			break
		}
	}
	if anyPeerOnline {
		deliveryStatus = "delivered"
		_ = db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
			_, _ = tx.Exec(ctx, `
				UPDATE messages SET delivery_status = 'delivered', delivered_at = COALESCE(delivered_at, NOW())
				WHERE id = $1
			`, msgID)
			return nil
		})
	}

	voiceURL := ""
	if len(encVoice) > 0 {
		voiceURL = "/v1/messages/" + msgID.String() + "/voice"
	}
	e2eeVer := 0
	ctOut := ""
	if isE2EE {
		e2eeVer = 3
		ctOut = rawBody
	}
	dto := &MessageDTO{
		ID:                msgID.String(),
		ConversationID:    convID.String(),
		SenderID:          userID.String(),
		ClientMutationID:  mutID,
		Body:              rawBody,
		Ciphertext:        ctOut,
		MessageKind:       kind,
		Kind:              kind,
		DeliveryStatus:    deliveryStatus,
		IsE2EE:            isE2EE,
		E2EEVersion:       e2eeVer,
		E2EEHeader:        req.E2EEHeader,
		MediaMeta:         req.MediaMeta,
		VoiceURL:          voiceURL,
		VoiceDurationMs:   req.VoiceDurationMs,
		DurationMs:        req.VoiceDurationMs,
		IsViewOnce:        req.IsViewOnce,
		ViewOnceTimerSec:  req.ViewOnceTimerSec,
		ReplyToMessageID:  strings.TrimSpace(req.ReplyToMessageID),
		ReplyToSenderName: strings.TrimSpace(req.ReplyToSenderName),
		ReplyToPreview:    strings.TrimSpace(req.ReplyToPreview),
		IsForwarded:       req.IsForwarded,
		Reactions:         []MessageReactionDTO{},
		CreatedAt:         createdAt.UnixMilli(),
		CreatedAtMs:       createdAt.UnixMilli(),
	}

	if s.hub != nil {
		s.hub.SendToUsers(recipients, realtime.OutboundEvent{
			Type:           "message.new",
			ConversationID: convID.String(),
			MessageID:      msgID.String(),
			UserID:         userID.String(),
			Status:         deliveryStatus,
			Payload:        dto,
			Data:           dto,
			TimestampMs:    createdAt.UnixMilli(),
		})
		s.hub.SendToUser(userID, realtime.OutboundEvent{
			Type:           "message.status",
			ConversationID: convID.String(),
			MessageID:      msgID.String(),
			Status:         deliveryStatus,
			TimestampMs:    time.Now().UTC().UnixMilli(),
		})
	}

	if s.pushSvc != nil {
		preview := strings.TrimSpace(req.PreviewHint)
		if preview == "" {
			switch kind {
			case "voice":
				if req.IsViewOnce {
					preview = "View-once voice note"
				} else {
					preview = "Sent a voice message"
				}
			case "sticker":
				preview = "Sent a sticker"
			case "gif":
				preview = "Sent a GIF"
			case "clip":
				preview = "Sent a clip"
			default:
				if isE2EE {
					preview = "New encrypted message"
				} else {
					preview = rawBody
				}
			}
		}
		for _, rid := range recipients {
			if !mutedMap[rid] {
				s.pushSvc.NotifyNewMessage(rid, convID.String(), msgID.String(), userID.String(), senderName, preview)
			}
		}
	}

	return dto, http.StatusCreated, nil
}

func (s *Service) AckConversationMessages(ctx context.Context, userID, convID uuid.UUID, action string) (int, error) {
	act := strings.ToLower(strings.TrimSpace(action))
	if act != "delivered" && act != "seen" {
		return http.StatusBadRequest, errors.New("invalid ack action")
	}

	var peers []uuid.UUID
	allowBroadcastSeen := true
	err := db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
		var viewerRR bool
		if tx.QueryRow(ctx, `SELECT read_receipts FROM user_privacy_settings WHERE user_id = $1`, userID).Scan(&viewerRR) == nil && !viewerRR {
			allowBroadcastSeen = false
		}
		rows, err := tx.Query(ctx, `SELECT user_id FROM conversation_members WHERE conversation_id = $1 AND user_id <> $2`, convID, userID)
		if err == nil {
			defer rows.Close()
			for rows.Next() {
				var pid uuid.UUID
				if rows.Scan(&pid) == nil {
					peers = append(peers, pid)
				}
			}
		}
		if act == "seen" && allowBroadcastSeen {
			for _, pid := range peers {
				var peerRR bool
				var b1, b2, b3, b5, b6, b7, b8, b9, b10 bool
				var pt string
				if tx.QueryRow(ctx, `
					SELECT can_screenshot, show_online, show_typing, read_receipts,
					       can_forward, can_copy, can_save_media, allow_message_request,
					       can_call, can_change_theme, selected_theme_id
					FROM telefam_get_peer_privacy_flags($1, $2)
				`, userID, pid).Scan(&b1, &b2, &b3, &peerRR, &b5, &b6, &b7, &b8, &b9, &b10, &pt) == nil && !peerRR {
					allowBroadcastSeen = false
					break
				}
			}
		}

		if act == "seen" && !allowBroadcastSeen {
			// Clear unread badge privately without emitting seen receipt when privacy read receipts are Off
			_, _ = tx.Exec(ctx, `SELECT telefam_ack_conversation_messages($1, $2, 'delivered')`, userID, convID)
			_, err = tx.Exec(ctx, `
				UPDATE conversation_members
				SET unread_count = 0, is_marked_unread = FALSE, last_read_at = NOW()
				WHERE conversation_id = $1 AND user_id = $2
			`, convID, userID)
			return err
		}
		_, err = tx.Exec(ctx, `SELECT telefam_ack_conversation_messages($1, $2, $3)`, userID, convID, act)
		return err
	})
	if err != nil {
		return http.StatusInternalServerError, err
	}

	if s.hub != nil {
		evType := "message.delivered"
		if act == "seen" && allowBroadcastSeen {
			evType = "message.seen"
		} else if act == "seen" {
			evType = "message.delivered"
		}
		s.hub.SendToUsers(peers, realtime.OutboundEvent{
			Type:           evType,
			ConversationID: convID.String(),
			UserID:         userID.String(),
			Status:         strings.TrimPrefix(evType, "message."),
		})
	}
	return http.StatusOK, nil
}

func (s *Service) UploadVoiceNote(
	ctx context.Context,
	userID, convID uuid.UUID,
	rawAudio []byte,
	mimeType string,
	durationMs int,
	clientMutID string,
	isViewOnce bool,
	voTimerSec int,
	bodyText string,
	isE2EE bool,
	e2eeHdr json.RawMessage,
) (*MessageDTO, int, error) {
	if len(rawAudio) == 0 || len(rawAudio) > 12*1024*1024 {
		return nil, http.StatusBadRequest, errors.New("invalid audio payload size")
	}
	return s.SendMessage(ctx, userID, convID, SendMessageRequest{
		ClientMutationID: clientMutID,
		Body:             bodyText,
		MessageKind:      "voice",
		IsE2EE:           isE2EE,
		E2EEHeader:       e2eeHdr,
		VoiceBase64:      base64.StdEncoding.EncodeToString(rawAudio),
		VoiceMimeType:    mimeType,
		VoiceDurationMs:  durationMs,
		IsViewOnce:       isViewOnce,
		ViewOnceTimerSec: voTimerSec,
	})
}

func (s *Service) GetVoiceNoteBytes(ctx context.Context, userID, messageID uuid.UUID) ([]byte, string, int, error) {
	var encAudio []byte
	var mimeType string
	var consumed bool
	err := db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
		return tx.QueryRow(ctx, `
			SELECT voice_blob_encrypted, voice_mime_type, (view_once_consumed_at IS NOT NULL)
			FROM messages
			WHERE id = $1 AND deleted_at IS NULL
		`, messageID).Scan(&encAudio, &mimeType, &consumed)
	})
	if err != nil {
		return nil, "", http.StatusNotFound, err
	}
	if consumed || len(encAudio) == 0 {
		return nil, "", http.StatusGone, errors.New("voice note unavailable")
	}
	raw, dErr := security.DecryptAtRestCompressed(s.cfg.MasterKey, encAudio, "messages.voice")
	if dErr != nil {
		return nil, "", http.StatusInternalServerError, dErr
	}
	if mimeType == "" {
		mimeType = "audio/mp4"
	}
	return raw, mimeType, http.StatusOK, nil
}

func (s *Service) ConsumeViewOnce(ctx context.Context, userID, messageID uuid.UUID) (int, error) {
	var convID, senderID uuid.UUID
	var consumedNow bool
	err := db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
		return tx.QueryRow(ctx, `
			SELECT conversation_id, sender_id, consumed_now
			FROM telefam_consume_view_once_message($1, $2)
		`, userID, messageID).Scan(&convID, &senderID, &consumedNow)
	})
	if err != nil {
		if strings.Contains(err.Error(), "only receiver") {
			return http.StatusForbidden, err
		}
		return http.StatusNotFound, err
	}
	if consumedNow && s.hub != nil {
		s.hub.SendToUsers([]uuid.UUID{senderID, userID}, realtime.OutboundEvent{
			Type:           "message.view_once_consumed",
			ConversationID: convID.String(),
			MessageID:      messageID.String(),
			UserID:         userID.String(),
		})
	}
	return http.StatusOK, nil
}

func (s *Service) FlagScreenshot(ctx context.Context, userID, convID uuid.UUID) (int, error) {
	var members []uuid.UUID
	err := db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
		if _, err := tx.Exec(ctx, `
			INSERT INTO conversation_screenshot_events (conversation_id, actor_user_id)
			VALUES ($1, $2)
		`, convID, userID); err != nil {
			return err
		}
		rows, err := tx.Query(ctx, `SELECT user_id FROM conversation_members WHERE conversation_id = $1`, convID)
		if err == nil {
			defer rows.Close()
			for rows.Next() {
				var m uuid.UUID
				if rows.Scan(&m) == nil {
					members = append(members, m)
				}
			}
		}
		return nil
	})
	if err != nil {
		return http.StatusInternalServerError, err
	}
	if s.hub != nil {
		s.hub.SendToUsers(members, realtime.OutboundEvent{
			Type:           "screenshot.flagged",
			ConversationID: convID.String(),
			UserID:         userID.String(),
		})
	}
	return http.StatusOK, nil
}

func (s *Service) ApplyMutationsBatch(ctx context.Context, userID uuid.UUID, devFP string, batch []OfflineMutation) ([]string, int, error) {
	acked := make([]string, 0, len(batch))
	for _, m := range batch {
		encPayload, err := security.EncryptAtRestCompressed(s.cfg.MasterKey, m.Payload, "offline_mutations.payload")
		if err != nil {
			return nil, http.StatusInternalServerError, err
		}
		var inserted bool
		err = db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
			tag, err := tx.Exec(ctx, `
				INSERT INTO offline_mutations (user_id, device_fp_hash, client_mutation_id, action_type, payload_encrypted)
				VALUES ($1, $2, $3, $4, $5)
				ON CONFLICT (user_id, client_mutation_id) DO NOTHING
			`, userID, devFP, m.MutationID, m.ActionType, encPayload)
			if err != nil {
				return err
			}
			inserted = tag.RowsAffected() == 1
			return nil
		})
		if err != nil {
			return nil, http.StatusInternalServerError, err
		}
		if inserted {
			switch m.ActionType {
			case "send_message":
				var p SendMessageRequest
				var meta struct {
					ConversationID string `json:"conversation_id"`
				}
				if json.Unmarshal(m.Payload, &meta) == nil && json.Unmarshal(m.Payload, &p) == nil {
					if convID, pErr := uuid.Parse(meta.ConversationID); pErr == nil {
						p.ClientMutationID = m.MutationID
						_, _, _ = s.SendMessage(ctx, userID, convID, p)
					}
				}
			case "delete_message":
				var p struct {
					MessageID string `json:"message_id"`
				}
				if json.Unmarshal(m.Payload, &p) == nil {
					if msgID, pErr := uuid.Parse(p.MessageID); pErr == nil {
						_ = db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
							_, _ = tx.Exec(ctx, `UPDATE messages SET deleted_at = NOW() WHERE id = $1 AND sender_id = $2`, msgID, userID)
							return nil
						})
					}
				}
			case "follow_user":
				var p struct {
					TargetUserID string `json:"target_user_id"`
				}
				if json.Unmarshal(m.Payload, &p) == nil {
					if targetID, pErr := uuid.Parse(p.TargetUserID); pErr == nil && targetID != userID {
						_ = db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
							_, _ = tx.Exec(ctx, `
								INSERT INTO user_follows (follower_id, followee_id)
								VALUES ($1, $2)
								ON CONFLICT (follower_id, followee_id) DO NOTHING
							`, userID, targetID)
							return nil
						})
					}
				}
			case "unfollow_user":
				var p struct {
					TargetUserID string `json:"target_user_id"`
				}
				if json.Unmarshal(m.Payload, &p) == nil {
					if targetID, pErr := uuid.Parse(p.TargetUserID); pErr == nil && targetID != userID {
						_ = db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
							_, _ = tx.Exec(ctx, `
								DELETE FROM user_follows
								WHERE follower_id = $1 AND followee_id = $2
							`, userID, targetID)
							return nil
						})
					}
				}
			}
		}
		acked = append(acked, m.MutationID)
	}
	return acked, http.StatusOK, nil
}

func (s *Service) computeLatestVisiblePreview(ctx context.Context, tx pgx.Tx, viewerID, convID uuid.UUID) (string, string, string, string, int64) {
	var lastID, lastSender uuid.UUID
	var encBody []byte
	var kind, status string
	var isE2EE, isVO bool
	var createdAt time.Time
	err := tx.QueryRow(ctx, `
		SELECT id, sender_id, body_encrypted, message_kind, delivery_status, is_e2ee, is_view_once, created_at
		FROM messages
		WHERE conversation_id = $1
		  AND deleted_at IS NULL
		  AND NOT EXISTS (SELECT 1 FROM message_hidden_for_user mh WHERE mh.message_id = messages.id AND mh.user_id = $2)
		ORDER BY created_at DESC
		LIMIT 1
	`, convID, viewerID).Scan(&lastID, &lastSender, &encBody, &kind, &status, &isE2EE, &isVO, &createdAt)
	if err != nil {
		return "", "", "", "", 0
	}
	preview := ""
	if pt, dErr := security.DecryptAtRestCompressed(s.cfg.MasterKey, encBody, "messages.body"); dErr == nil {
		preview = s.safeMessagePreview(kind, string(pt), isE2EE, isVO)
	}
	return lastID.String(), preview, lastSender.String(), status, createdAt.UnixMilli()
}

func (s *Service) ToggleReaction(ctx context.Context, userID, msgID uuid.UUID, rawEmoji string) (*ReactionUpdateDTO, int, error) {
	emoji := strings.TrimSpace(rawEmoji)
	if emoji == "" || len(emoji) > 32 {
		return nil, http.StatusBadRequest, errors.New("invalid reaction emoji")
	}

	var convID uuid.UUID
	var members []uuid.UUID
	var reactions []MessageReactionDTO

	err := db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
		if err := tx.QueryRow(ctx, `
			SELECT m.conversation_id
			FROM messages m
			JOIN conversation_members cm ON cm.conversation_id = m.conversation_id AND cm.user_id = $2
			WHERE m.id = $1 AND m.deleted_at IS NULL
		`, msgID, userID).Scan(&convID); err != nil {
			return errors.New("message not found")
		}

		var existing string
		if tx.QueryRow(ctx, `SELECT emoji FROM message_reactions WHERE message_id = $1 AND user_id = $2`, msgID, userID).Scan(&existing) == nil && existing == emoji {
			if _, err := tx.Exec(ctx, `DELETE FROM message_reactions WHERE message_id = $1 AND user_id = $2`, msgID, userID); err != nil {
				return err
			}
		} else {
			if _, err := tx.Exec(ctx, `
				INSERT INTO message_reactions (message_id, user_id, emoji)
				VALUES ($1, $2, $3)
				ON CONFLICT (message_id, user_id) DO UPDATE SET emoji = EXCLUDED.emoji, created_at = NOW()
			`, msgID, userID, emoji); err != nil {
				return err
			}
		}

		rRows, rErr := tx.Query(ctx, `SELECT user_id, emoji FROM message_reactions WHERE message_id = $1 ORDER BY created_at ASC`, msgID)
		if rErr == nil {
			defer rRows.Close()
			for rRows.Next() {
				var uID uuid.UUID
				var em string
				if rRows.Scan(&uID, &em) == nil {
					reactions = append(reactions, MessageReactionDTO{UserID: uID.String(), Emoji: em})
				}
			}
		}

		mRows, mErr := tx.Query(ctx, `SELECT user_id FROM conversation_members WHERE conversation_id = $1`, convID)
		if mErr == nil {
			defer mRows.Close()
			for mRows.Next() {
				var mID uuid.UUID
				if mRows.Scan(&mID) == nil {
					members = append(members, mID)
				}
			}
		}
		return nil
	})
	if err != nil {
		if strings.Contains(err.Error(), "not found") {
			return nil, http.StatusNotFound, err
		}
		return nil, http.StatusInternalServerError, err
	}
	if reactions == nil {
		reactions = []MessageReactionDTO{}
	}
	res := &ReactionUpdateDTO{
		MessageID:      msgID.String(),
		ConversationID: convID.String(),
		Reactions:      reactions,
	}
	if s.hub != nil {
		s.hub.SendToUsers(members, realtime.OutboundEvent{
			Type:           "message.reaction",
			ConversationID: convID.String(),
			MessageID:      msgID.String(),
			UserID:         userID.String(),
			Payload:        res,
			Data:           res,
		})
	}
	return res, http.StatusOK, nil
}

func (s *Service) EditMessage(ctx context.Context, userID, msgID uuid.UUID, req EditMessageRequest) (*MessageDTO, int, error) {
	rawBody := req.Body
	if strings.TrimSpace(rawBody) == "" && strings.TrimSpace(req.Ciphertext) != "" {
		rawBody = req.Ciphertext
	}
	if strings.TrimSpace(rawBody) == "" {
		return nil, http.StatusBadRequest, errors.New("empty message body")
	}

	encBody, err := security.EncryptAtRestCompressed(s.cfg.MasterKey, []byte(rawBody), "messages.body")
	if err != nil {
		return nil, http.StatusInternalServerError, err
	}

	var convID uuid.UUID
	var senderID uuid.UUID
	var mutID, kind, dStatus string
	var existingE2EE bool
	var hdrRaw []byte
	var createdAt, editedAt time.Time
	var members []uuid.UUID
	var reactions []MessageReactionDTO

	err = db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
		if err := tx.QueryRow(ctx, `
			SELECT conversation_id, sender_id, client_mutation_id, message_kind, delivery_status, is_e2ee, e2ee_header, created_at
			FROM messages
			WHERE id = $1 AND deleted_at IS NULL
			FOR UPDATE
		`, msgID).Scan(&convID, &senderID, &mutID, &kind, &dStatus, &existingE2EE, &hdrRaw, &createdAt); err != nil {
			return errors.New("message not found")
		}
		if senderID != userID {
			return errors.New("only sender can edit message")
		}
		if kind == "voice" || kind == "sticker" || kind == "gif" || kind == "clip" {
			return errors.New("media messages cannot be edited")
		}
		nextE2EE := existingE2EE || req.IsE2EE || req.E2EEVersion >= 3
		nextHdr := hdrRaw
		if len(req.E2EEHeader) > 0 && json.Valid(req.E2EEHeader) {
			nextHdr = req.E2EEHeader
		}
		if len(nextHdr) == 0 {
			nextHdr = []byte("{}")
		}
		if err := tx.QueryRow(ctx, `
			UPDATE messages
			SET body_encrypted = $2, is_e2ee = $3, e2ee_header = $4, edited_at = NOW()
			WHERE id = $1
			RETURNING edited_at
		`, msgID, encBody, nextE2EE, nextHdr).Scan(&editedAt); err != nil {
			return err
		}
		existingE2EE = nextE2EE
		hdrRaw = nextHdr

		rRows, rErr := tx.Query(ctx, `SELECT user_id, emoji FROM message_reactions WHERE message_id = $1 ORDER BY created_at ASC`, msgID)
		if rErr == nil {
			defer rRows.Close()
			for rRows.Next() {
				var uID uuid.UUID
				var em string
				if rRows.Scan(&uID, &em) == nil {
					reactions = append(reactions, MessageReactionDTO{UserID: uID.String(), Emoji: em})
				}
			}
		}

		mRows, mErr := tx.Query(ctx, `SELECT user_id FROM conversation_members WHERE conversation_id = $1`, convID)
		if mErr == nil {
			defer mRows.Close()
			for mRows.Next() {
				var mID uuid.UUID
				if mRows.Scan(&mID) == nil {
					members = append(members, mID)
				}
			}
		}
		return nil
	})
	if err != nil {
		if strings.Contains(err.Error(), "only sender") {
			return nil, http.StatusForbidden, err
		}
		if strings.Contains(err.Error(), "not found") {
			return nil, http.StatusNotFound, err
		}
		if strings.Contains(err.Error(), "cannot be edited") {
			return nil, http.StatusBadRequest, err
		}
		return nil, http.StatusInternalServerError, err
	}
	if reactions == nil {
		reactions = []MessageReactionDTO{}
	}
	e2eeVer := 0
	ctOut := ""
	if existingE2EE {
		e2eeVer = 3
		ctOut = rawBody
	}
	var hdrJSON json.RawMessage
	if len(hdrRaw) > 0 && string(hdrRaw) != "{}" {
		hdrJSON = json.RawMessage(hdrRaw)
	}
	dto := &MessageDTO{
		ID:               msgID.String(),
		ConversationID:   convID.String(),
		SenderID:         senderID.String(),
		ClientMutationID: mutID,
		Body:             rawBody,
		Ciphertext:       ctOut,
		MessageKind:      kind,
		Kind:             kind,
		DeliveryStatus:   dStatus,
		IsE2EE:           existingE2EE,
		E2EEVersion:      e2eeVer,
		E2EEHeader:       hdrJSON,
		IsEdited:         true,
		EditedAt:         editedAt.UnixMilli(),
		Reactions:        reactions,
		CreatedAt:        createdAt.UnixMilli(),
		CreatedAtMs:      createdAt.UnixMilli(),
	}
	if s.hub != nil {
		s.hub.SendToUsers(members, realtime.OutboundEvent{
			Type:           "message.edited",
			ConversationID: convID.String(),
			MessageID:      msgID.String(),
			UserID:         userID.String(),
			Payload:        dto,
			Data:           dto,
		})
	}
	return dto, http.StatusOK, nil
}

func (s *Service) DeleteMessage(ctx context.Context, userID, msgID uuid.UUID, scope string) (*DeleteMessageResultDTO, int, error) {
	sc := strings.ToLower(strings.TrimSpace(scope))
	if sc == "" {
		sc = "me"
	}
	if sc != "me" && sc != "everyone" {
		return nil, http.StatusBadRequest, errors.New("invalid delete scope")
	}

	if sc == "me" {
		var convID uuid.UUID
		var lastID, lastPreview, lastSender, lastStatus string
		var lastAt int64
		err := db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
			if err := tx.QueryRow(ctx, `
				SELECT m.conversation_id
				FROM messages m
				JOIN conversation_members cm ON cm.conversation_id = m.conversation_id AND cm.user_id = $2
				WHERE m.id = $1
			`, msgID, userID).Scan(&convID); err != nil {
				return errors.New("message not found")
			}
			if _, err := tx.Exec(ctx, `
				INSERT INTO message_hidden_for_user (message_id, user_id)
				VALUES ($1, $2)
				ON CONFLICT (message_id, user_id) DO NOTHING
			`, msgID, userID); err != nil {
				return err
			}
			lastID, lastPreview, lastSender, lastStatus, lastAt = s.computeLatestVisiblePreview(ctx, tx, userID, convID)
			return nil
		})
		if err != nil {
			if strings.Contains(err.Error(), "not found") {
				return nil, http.StatusNotFound, err
			}
			return nil, http.StatusInternalServerError, err
		}
		res := &DeleteMessageResultDTO{
			Deleted:             true,
			Scope:               "me",
			ConversationID:      convID.String(),
			MessageID:           msgID.String(),
			LastMessageID:       lastID,
			LastMessagePreview:  lastPreview,
			LastMessageSenderID: lastSender,
			LastMessageStatus:   lastStatus,
			LastMessageAt:       lastAt,
		}
		if s.hub != nil {
			s.hub.SendToUser(userID, realtime.OutboundEvent{
				Type:           "message.deleted_for_me",
				ConversationID: convID.String(),
				MessageID:      msgID.String(),
				UserID:         userID.String(),
				Payload:        res,
				Data:           res,
			})
		}
		return res, http.StatusOK, nil
	}

	// Unsend for everyone: zero-watermark hard deletion + cancel notifications on BOTH users
	var convID uuid.UUID
	var memberIDs []uuid.UUID
	var callerLastID, callerLastPreview, callerLastSender, callerLastStatus string
	var callerLastAt int64
	memberPreviews := make(map[uuid.UUID]*DeleteMessageResultDTO)

	err := db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
		if err := tx.QueryRow(ctx, `
			SELECT conversation_id, member_ids
			FROM telefam_unsend_message($1, $2)
		`, userID, msgID).Scan(&convID, &memberIDs); err != nil {
			return err
		}
		for _, mid := range memberIDs {
			lID, lPrev, lSend, lStat, lAt := s.computeLatestVisiblePreview(ctx, tx, mid, convID)
			memberPreviews[mid] = &DeleteMessageResultDTO{
				Deleted:             true,
				Scope:               "everyone",
				ConversationID:      convID.String(),
				MessageID:           msgID.String(),
				LastMessageID:       lID,
				LastMessagePreview:  lPrev,
				LastMessageSenderID: lSend,
				LastMessageStatus:   lStat,
				LastMessageAt:       lAt,
			}
			if mid == userID {
				callerLastID, callerLastPreview, callerLastSender, callerLastStatus, callerLastAt = lID, lPrev, lSend, lStat, lAt
			}
		}
		return nil
	})
	if err != nil {
		if strings.Contains(err.Error(), "only sender") || strings.Contains(err.Error(), "unauthorized") {
			return nil, http.StatusForbidden, err
		}
		if strings.Contains(err.Error(), "not found") {
			return nil, http.StatusNotFound, err
		}
		return nil, http.StatusInternalServerError, err
	}

	if s.hub != nil {
		for _, mid := range memberIDs {
			evPayload := memberPreviews[mid]
			s.hub.SendToUser(mid, realtime.OutboundEvent{
				Type:           "message.unsent",
				ConversationID: convID.String(),
				MessageID:      msgID.String(),
				UserID:         userID.String(),
				Payload:        evPayload,
				Data:           evPayload,
			})
		}
	}
	if s.pushSvc != nil {
		s.pushSvc.NotifyMessageUnsent(memberIDs, convID.String(), msgID.String())
	}

	return &DeleteMessageResultDTO{
		Deleted:             true,
		Scope:               "everyone",
		ConversationID:      convID.String(),
		MessageID:           msgID.String(),
		LastMessageID:       callerLastID,
		LastMessagePreview:  callerLastPreview,
		LastMessageSenderID: callerLastSender,
		LastMessageStatus:   callerLastStatus,
		LastMessageAt:       callerLastAt,
	}, http.StatusOK, nil
}

func (s *Service) PinMessage(ctx context.Context, userID, convID uuid.UUID, rawMsgID string) (*PinConversationResultDTO, int, error) {
	trimmed := strings.TrimSpace(rawMsgID)
	var pinUUID *uuid.UUID
	if trimmed != "" {
		parsed, err := uuid.Parse(trimmed)
		if err != nil {
			return nil, http.StatusBadRequest, errors.New("invalid message_id")
		}
		pinUUID = &parsed
	}

	var preview string
	var members []uuid.UUID
	err := db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
		var isMember bool
		if err := tx.QueryRow(ctx, `
			SELECT EXISTS(SELECT 1 FROM conversation_members WHERE conversation_id = $1 AND user_id = $2)
		`, convID, userID).Scan(&isMember); err != nil || !isMember {
			return errors.New("not a member")
		}
		if pinUUID != nil {
			var encBody []byte
			var kind string
			var isE2EE, isVO bool
			if err := tx.QueryRow(ctx, `
				SELECT body_encrypted, message_kind, is_e2ee, is_view_once
				FROM messages
				WHERE id = $1 AND conversation_id = $2 AND deleted_at IS NULL
			`, *pinUUID, convID).Scan(&encBody, &kind, &isE2EE, &isVO); err != nil {
				return errors.New("message not found")
			}
			if pt, dErr := security.DecryptAtRestCompressed(s.cfg.MasterKey, encBody, "messages.body"); dErr == nil {
				preview = s.safeMessagePreview(kind, string(pt), isE2EE, isVO)
			} else {
				preview = "Pinned message"
			}
			if _, err := tx.Exec(ctx, `UPDATE conversations SET pinned_message_id = $2 WHERE id = $1`, convID, *pinUUID); err != nil {
				return err
			}
		} else {
			if _, err := tx.Exec(ctx, `UPDATE conversations SET pinned_message_id = NULL WHERE id = $1`, convID); err != nil {
				return err
			}
		}

		mRows, mErr := tx.Query(ctx, `SELECT user_id FROM conversation_members WHERE conversation_id = $1`, convID)
		if mErr == nil {
			defer mRows.Close()
			for mRows.Next() {
				var mID uuid.UUID
				if mRows.Scan(&mID) == nil {
					members = append(members, mID)
				}
			}
		}
		return nil
	})
	if err != nil {
		if strings.Contains(err.Error(), "not a member") {
			return nil, http.StatusForbidden, err
		}
		if strings.Contains(err.Error(), "not found") {
			return nil, http.StatusNotFound, err
		}
		return nil, http.StatusInternalServerError, err
	}
	res := &PinConversationResultDTO{
		ConversationID:       convID.String(),
		PinnedMessageID:      trimmed,
		PinnedMessagePreview: preview,
	}
	if s.hub != nil {
		s.hub.SendToUsers(members, realtime.OutboundEvent{
			Type:           "conversation.pinned",
			ConversationID: convID.String(),
			MessageID:      trimmed,
			UserID:         userID.String(),
			Payload:        res,
			Data:           res,
		})
	}
	return res, http.StatusOK, nil
}

func (s *Service) ForwardMessages(ctx context.Context, userID, sourceMsgID uuid.UUID, req ForwardMessagesRequest) ([]MessageDTO, int, error) {
	if len(req.Targets) == 0 || len(req.Targets) > 20 {
		return nil, http.StatusBadRequest, errors.New("invalid forward targets")
	}

	var srcConvID, srcSenderID uuid.UUID
	var srcKind string
	var srcEncBody []byte
	var srcIsE2EE bool

	err := db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
		if err := tx.QueryRow(ctx, `
			SELECT m.conversation_id, m.sender_id, m.message_kind, m.body_encrypted, m.is_e2ee
			FROM messages m
			JOIN conversation_members cm ON cm.conversation_id = m.conversation_id AND cm.user_id = $2
			WHERE m.id = $1 AND m.deleted_at IS NULL
		`, sourceMsgID, userID).Scan(&srcConvID, &srcSenderID, &srcKind, &srcEncBody, &srcIsE2EE); err != nil {
			return errors.New("message not found")
		}

		// Check owner privacy forward setting
		var ownerFwd string
		if tx.QueryRow(ctx, `SELECT forward_messages FROM user_privacy_settings WHERE user_id = $1`, userID).Scan(&ownerFwd) == nil {
			if strings.EqualFold(strings.TrimSpace(ownerFwd), "nobody") {
				return errors.New("forwarding disabled by privacy settings")
			}
		}

		// Check DM peer & original sender privacy forward setting
		if srcSenderID != userID {
			var b1, b2, b3, b4, canFwd bool
			var b6, b7, b8, b9, b10 bool
			var pt string
			if pErr := tx.QueryRow(ctx, `
				SELECT can_screenshot, show_online, show_typing, read_receipts,
				       can_forward, can_copy, can_save_media, allow_message_request,
				       can_call, can_change_theme, selected_theme_id
				FROM telefam_get_peer_privacy_flags($1, $2)
			`, userID, srcSenderID).Scan(&b1, &b2, &b3, &b4, &canFwd, &b6, &b7, &b8, &b9, &b10, &pt); pErr == nil && !canFwd {
				return errors.New("forwarding disabled by peer privacy")
			}
		} else {
			var peerID uuid.UUID
			if tx.QueryRow(ctx, `SELECT user_id FROM conversation_members WHERE conversation_id = $1 AND user_id <> $2 LIMIT 1`, srcConvID, userID).Scan(&peerID) == nil {
				var b1, b2, b3, b4, canFwd bool
				var b6, b7, b8, b9, b10 bool
				var pt string
				if pErr := tx.QueryRow(ctx, `
					SELECT can_screenshot, show_online, show_typing, read_receipts,
					       can_forward, can_copy, can_save_media, allow_message_request,
					       can_call, can_change_theme, selected_theme_id
					FROM telefam_get_peer_privacy_flags($1, $2)
				`, userID, peerID).Scan(&b1, &b2, &b3, &b4, &canFwd, &b6, &b7, &b8, &b9, &b10, &pt); pErr == nil && !canFwd {
					return errors.New("forwarding disabled by peer privacy")
				}
			}
		}
		return nil
	})
	if err != nil {
		if strings.Contains(err.Error(), "privacy") {
			return nil, http.StatusForbidden, err
		}
		if strings.Contains(err.Error(), "not found") {
			return nil, http.StatusNotFound, err
		}
		return nil, http.StatusInternalServerError, err
	}

	sent := make([]MessageDTO, 0, len(req.Targets))
	for _, t := range req.Targets {
		targetConvID, pErr := uuid.Parse(strings.TrimSpace(t.TargetConversationID))
		if pErr != nil {
			continue
		}
		bodyStr := t.Body
		if strings.TrimSpace(bodyStr) == "" {
			bodyStr = t.Ciphertext
		}
		if strings.TrimSpace(bodyStr) == "" && !srcIsE2EE {
			if pt, dErr := security.DecryptAtRestCompressed(s.cfg.MasterKey, srcEncBody, "messages.body"); dErr == nil {
				bodyStr = string(pt)
			}
		}
		kind := strings.TrimSpace(t.Kind)
		if kind == "" {
			kind = srcKind
		}
		msg, _, sErr := s.SendMessage(ctx, userID, targetConvID, SendMessageRequest{
			ClientMutationID: t.ClientMutationID,
			Body:             bodyStr,
			Ciphertext:       t.Ciphertext,
			MessageKind:      kind,
			Kind:             kind,
			IsE2EE:           t.IsE2EE || t.E2EEVersion >= 3,
			E2EEVersion:      t.E2EEVersion,
			E2EEHeader:       t.E2EEHeader,
			PreviewHint:      t.PreviewHint,
			IsForwarded:      true,
		})
		if sErr == nil && msg != nil {
			sent = append(sent, *msg)
		}
	}
	return sent, http.StatusCreated, nil
}

// ParseOffsetCursor helper for sticker pagination
func parseOffsetCursor(raw string) int {
	n, err := strconv.Atoi(strings.TrimSpace(raw))
	if err != nil || n < 0 {
		return 0
	}
	return n
}

func formatOffsetCursor(n int) string {
	return fmt.Sprintf("%d", n)
}
