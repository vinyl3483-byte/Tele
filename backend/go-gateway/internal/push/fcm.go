package push

import (
	"bytes"
	"context"
	"crypto/rsa"
	"crypto/x509"
	"encoding/json"
	"encoding/pem"
	"errors"
	"fmt"
	"log"
	"net/http"
	"net/url"
	"os"
	"strings"
	"sync"
	"time"

	"github.com/golang-jwt/jwt/v5"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/telefam/company/backend/go-gateway/internal/config"
	"github.com/telefam/company/backend/go-gateway/internal/db"
	"github.com/telefam/company/backend/go-gateway/internal/security"
)

type serviceAccountCreds struct {
	ProjectID   string `json:"project_id"`
	PrivateKey  string `json:"private_key"`
	ClientEmail string `json:"client_email"`
	TokenURI    string `json:"token_uri"`
}

type Dispatcher struct {
	cfg        *config.Config
	pool       *pgxpool.Pool
	httpClient *http.Client

	mu          sync.Mutex
	projectID   string
	clientEmail string
	tokenURI    string
	privateKey  *rsa.PrivateKey
	cachedToken string
	tokenExpiry time.Time
}

func NewDispatcher(cfg *config.Config, pool *pgxpool.Pool) *Dispatcher {
	d := &Dispatcher{
		cfg:        cfg,
		pool:       pool,
		httpClient: &http.Client{Timeout: 8 * time.Second},
	}
	d.loadServiceAccount()
	return d
}

func (d *Dispatcher) loadServiceAccount() {
	raw := strings.TrimSpace(os.Getenv("FCM_SERVICE_ACCOUNT_JSON"))
	if raw == "" {
		return
	}
	// Allow either inline JSON or file path
	if !strings.HasPrefix(raw, "{") {
		b, err := os.ReadFile(raw)
		if err != nil {
			log.Printf("[fcm] cannot read service account path: %v", err)
			return
		}
		raw = string(b)
	}
	var sa serviceAccountCreds
	if err := json.Unmarshal([]byte(raw), &sa); err != nil {
		log.Printf("[fcm] invalid service account json: %v", err)
		return
	}
	block, _ := pem.Decode([]byte(sa.PrivateKey))
	if block == nil {
		return
	}
	keyAny, err := x509.ParsePKCS8PrivateKey(block.Bytes)
	if err != nil {
		return
	}
	rsaKey, ok := keyAny.(*rsa.PrivateKey)
	if !ok {
		return
	}
	proj := strings.TrimSpace(os.Getenv("FCM_PROJECT_ID"))
	if proj == "" {
		proj = sa.ProjectID
	}
	tokURI := sa.TokenURI
	if tokURI == "" {
		tokURI = "https://oauth2.googleapis.com/token"
	}
	d.projectID = proj
	d.clientEmail = sa.ClientEmail
	d.tokenURI = tokURI
	d.privateKey = rsaKey
}

func (d *Dispatcher) RegisterToken(ctx context.Context, userID uuid.UUID, devFP, platform, fcmToken string) (int, error) {
	cleaned := strings.TrimSpace(fcmToken)
	if len(cleaned) < 12 || len(cleaned) > 4096 {
		return http.StatusBadRequest, errors.New("invalid push token")
	}
	plat := strings.ToLower(strings.TrimSpace(platform))
	if plat != "android" && plat != "ios" && plat != "desktop" {
		plat = "android"
	}
	enc, err := security.EncryptAtRestCompressed(d.cfg.MasterKey, []byte(cleaned), "user_push_tokens.fcm_token")
	if err != nil {
		return http.StatusInternalServerError, err
	}
	err = db.WithUserRLS(ctx, d.pool, userID, func(tx pgx.Tx) error {
		_, err := tx.Exec(ctx, `
			INSERT INTO user_push_tokens (user_id, device_fp_hash, platform, fcm_token_encrypted, updated_at)
			VALUES ($1, $2, $3, $4, NOW())
			ON CONFLICT (user_id, device_fp_hash) DO UPDATE SET
				platform = EXCLUDED.platform,
				fcm_token_encrypted = EXCLUDED.fcm_token_encrypted,
				updated_at = NOW()
		`, userID, devFP, plat, enc)
		return err
	})
	if err != nil {
		return http.StatusInternalServerError, err
	}
	return http.StatusOK, nil
}

func (d *Dispatcher) getAccessToken(ctx context.Context) (string, error) {
	d.mu.Lock()
	defer d.mu.Unlock()
	if d.privateKey == nil || d.projectID == "" || d.clientEmail == "" {
		return "", errors.New("fcm not configured")
	}
	if d.cachedToken != "" && time.Now().UTC().Before(d.tokenExpiry.Add(-2*time.Minute)) {
		return d.cachedToken, nil
	}
	now := time.Now().UTC()
	claims := jwt.MapClaims{
		"iss":   d.clientEmail,
		"scope": "https://www.googleapis.com/auth/firebase.messaging",
		"aud":   d.tokenURI,
		"iat":   now.Unix(),
		"exp":   now.Add(time.Hour).Unix(),
	}
	tok := jwt.NewWithClaims(jwt.SigningMethodRS256, claims)
	assertion, err := tok.SignedString(d.privateKey)
	if err != nil {
		return "", err
	}
	form := url.Values{}
	form.Set("grant_type", "urn:ietf:params:oauth:grant-type:jwt-bearer")
	form.Set("assertion", assertion)
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, d.tokenURI, strings.NewReader(form.Encode()))
	if err != nil {
		return "", err
	}
	req.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	resp, err := d.httpClient.Do(req)
	if err != nil {
		return "", err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return "", fmt.Errorf("oauth token status %d", resp.StatusCode)
	}
	var res struct {
		AccessToken string `json:"access_token"`
		ExpiresIn   int64  `json:"expires_in"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&res); err != nil {
		return "", err
	}
	d.cachedToken = res.AccessToken
	d.tokenExpiry = now.Add(time.Duration(res.ExpiresIn) * time.Second)
	return d.cachedToken, nil
}

func (d *Dispatcher) NotifyNewMessage(recipientID uuid.UUID, conversationID, messageID, senderID, senderName, preview string) {
	go func() {
		ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
		defer cancel()

		var tokens []string
		_ = db.WithAuthWorkerRLS(ctx, d.pool, func(tx pgx.Tx) error {
			rows, err := tx.Query(ctx, `
				SELECT fcm_token_encrypted FROM user_push_tokens WHERE user_id = $1
			`, recipientID)
			if err != nil {
				return err
			}
			defer rows.Close()
			for rows.Next() {
				var enc []byte
				if rows.Scan(&enc) == nil {
					if pt, dErr := security.DecryptAtRestCompressed(d.cfg.MasterKey, enc, "user_push_tokens.fcm_token"); dErr == nil {
						tokens = append(tokens, string(pt))
					}
				}
			}
			return rows.Err()
		})
		if len(tokens) == 0 {
			return
		}
		bearer, err := d.getAccessToken(ctx)
		if err != nil {
			return
		}

		endpoint := fmt.Sprintf("https://fcm.googleapis.com/v1/projects/%s/messages:send", url.PathEscape(d.projectID))
		for _, tok := range tokens {
			payload := map[string]any{
				"message": map[string]any{
					"token": tok,
					"notification": map[string]any{
						"title": senderName,
						"body":  preview,
					},
					"data": map[string]string{
						"type":            "chat_message",
						"conversation_id": conversationID,
						"message_id":      messageID,
						"sender_id":       senderID,
						"sender_name":     senderName,
						"preview":         preview,
					},
					"android": map[string]any{
						"priority": "high",
						"notification": map[string]any{
							"channel_id": "telefam_messages_v1",
						},
					},
				},
			}
			body, _ := json.Marshal(payload)
			req, rErr := http.NewRequestWithContext(ctx, http.MethodPost, endpoint, bytes.NewReader(body))
			if rErr != nil {
				continue
			}
			req.Header.Set("Authorization", "Bearer "+bearer)
			req.Header.Set("Content-Type", "application/json")
			resp, dErr := d.httpClient.Do(req)
			if dErr == nil {
				_ = resp.Body.Close()
			}
		}
	}()
}

// NotifyMessageUnsent dispatches a data-only silent push to ALL conversation members
// (both sender and receiver devices) so backgrounded clients immediately cancel active
// notifications and purge the unsent message locally with zero watermark.
func (d *Dispatcher) NotifyMessageUnsent(recipientIDs []uuid.UUID, conversationID, messageID string) {
	if len(recipientIDs) == 0 {
		return
	}
	uniqueIDs := make([]uuid.UUID, 0, len(recipientIDs))
	seen := make(map[uuid.UUID]struct{}, len(recipientIDs))
	for _, uid := range recipientIDs {
		if uid == uuid.Nil {
			continue
		}
		if _, ok := seen[uid]; !ok {
			seen[uid] = struct{}{}
			uniqueIDs = append(uniqueIDs, uid)
		}
	}
	if len(uniqueIDs) == 0 {
		return
	}
	go func() {
		ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
		defer cancel()

		var tokens []string
		_ = db.WithAuthWorkerRLS(ctx, d.pool, func(tx pgx.Tx) error {
			rows, err := tx.Query(ctx, `
				SELECT fcm_token_encrypted FROM user_push_tokens WHERE user_id = ANY($1)
			`, uniqueIDs)
			if err != nil {
				return err
			}
			defer rows.Close()
			for rows.Next() {
				var enc []byte
				if rows.Scan(&enc) == nil {
					if pt, dErr := security.DecryptAtRestCompressed(d.cfg.MasterKey, enc, "user_push_tokens.fcm_token"); dErr == nil {
						tokens = append(tokens, string(pt))
					}
				}
			}
			return rows.Err()
		})
		if len(tokens) == 0 {
			return
		}
		bearer, err := d.getAccessToken(ctx)
		if err != nil {
			return
		}

		endpoint := fmt.Sprintf("https://fcm.googleapis.com/v1/projects/%s/messages:send", url.PathEscape(d.projectID))
		for _, tok := range tokens {
			payload := map[string]any{
				"message": map[string]any{
					"token": tok,
					"data": map[string]string{
						"type":            "message_unsent",
						"conversation_id": conversationID,
						"message_id":      messageID,
					},
					"android": map[string]any{
						"priority": "high",
					},
					"apns": map[string]any{
						"headers": map[string]string{
							"apns-push-type": "background",
							"apns-priority":  "5",
						},
						"payload": map[string]any{
							"aps": map[string]any{
								"content-available": 1,
							},
						},
					},
				},
			}
			body, _ := json.Marshal(payload)
			req, rErr := http.NewRequestWithContext(ctx, http.MethodPost, endpoint, bytes.NewReader(body))
			if rErr != nil {
				continue
			}
			req.Header.Set("Authorization", "Bearer "+bearer)
			req.Header.Set("Content-Type", "application/json")
			resp, dErr := d.httpClient.Do(req)
			if dErr == nil {
				_ = resp.Body.Close()
			}
		}
	}()
}
