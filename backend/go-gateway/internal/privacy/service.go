package privacy

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/telefam/company/backend/go-gateway/internal/config"
	"github.com/telefam/company/backend/go-gateway/internal/db"
	"github.com/telefam/company/backend/go-gateway/internal/realtime"
)

type Service struct {
	cfg  *config.Config
	pool *pgxpool.Pool
	hub  *realtime.Hub
}

func NewService(cfg *config.Config, pool *pgxpool.Pool) *Service {
	return &Service{cfg: cfg, pool: pool}
}

func (s *Service) SetRealtime(hub *realtime.Hub) {
	s.hub = hub
}

type ThemeSummaryDTO struct {
	ID           string          `json:"id"`
	SortOrder    int             `json:"sort_order"`
	Emoji        string          `json:"emoji"`
	Name         string          `json:"name"`
	DoodleStyle  string          `json:"doodle_style"`
	LightPalette json.RawMessage `json:"light_palette"`
	DarkPalette  json.RawMessage `json:"dark_palette"`
	IsDefault    bool            `json:"is_default"`
}

type OptionChoiceDTO struct {
	Value   string `json:"value"`
	Label   string `json:"label"`
	Enabled bool   `json:"enabled"`
}

type PrivacySettingsDTO struct {
	UserID                string                       `json:"user_id"`
	WhoCanScreenshot      string                       `json:"who_can_screenshot"`
	OnlineIndicators      string                       `json:"online_indicators"`
	TypingIndicators      string                       `json:"typing_indicators"`
	ReadReceipts          bool                         `json:"read_receipts"`
	ForwardMessage        string                       `json:"forward_message"`
	CopyMessages          string                       `json:"copy_messages"`
	SaveMedia             string                       `json:"save_media"`
	MessageRequest        bool                         `json:"message_request"`
	CallPermission        string                       `json:"call_permission"`
	ChangeThemePermission string                       `json:"change_theme_permission"`
	SelectedThemeID       string                       `json:"selected_theme_id"`
	UpdatedAt             string                       `json:"updated_at"`
	Themes                []ThemeSummaryDTO            `json:"themes,omitempty"`
	AvailableOptions      map[string][]OptionChoiceDTO `json:"available_options,omitempty"`
}

type UpdatePrivacySettingsRequest struct {
	WhoCanScreenshot      *string `json:"who_can_screenshot"`
	OnlineIndicators      *string `json:"online_indicators"`
	TypingIndicators      *string `json:"typing_indicators"`
	ReadReceipts          *bool   `json:"read_receipts"`
	ForwardMessage        *string `json:"forward_message"`
	CopyMessages          *string `json:"copy_messages"`
	SaveMedia             *string `json:"save_media"`
	MessageRequest        *bool   `json:"message_request"`
	CallPermission        *string `json:"call_permission"`
	ChangeThemePermission *string `json:"change_theme_permission"`
	SelectedThemeID       *string `json:"selected_theme_id"`
}

type PeerPrivacyFlagsDTO struct {
	UserID              string `json:"user_id"`
	CanScreenshot       bool   `json:"can_screenshot"`
	ShowOnline          bool   `json:"show_online"`
	ShowTyping          bool   `json:"show_typing"`
	ReadReceipts        bool   `json:"read_receipts"`
	CanForward          bool   `json:"can_forward"`
	CanCopy             bool   `json:"can_copy"`
	CanSaveMedia        bool   `json:"can_save_media"`
	AllowMessageRequest bool   `json:"allow_message_request"`
	CanCall             bool   `json:"can_call"`
	CanChangeTheme      bool   `json:"can_change_theme"`
	SelectedThemeID     string `json:"selected_theme_id"`
}

var validAnyoneNobody = map[string]bool{
	"anyone":   true,
	"contacts": true,
	"friends":  true,
	"nobody":   true,
}

var validEveryoneNobody = map[string]bool{
	"everyone": true,
	"anyone":   true,
	"contacts": true,
	"friends":  true,
	"nobody":   true,
}

var validThemePermission = map[string]bool{
	"default":  true,
	"anyone":   true,
	"everyone": true,
	"contacts": true,
	"friends":  true,
	"nobody":   true,
}

var validThemeIDs = map[string]bool{
	"classic_home":    true,
	"spring_chick":    true,
	"winter_frost":    true,
	"ocean_gem":       true,
	"scholar_slate":   true,
	"rose_bloom":      true,
	"violet_love":     true,
	"holiday_warmth":  true,
	"arcade_sunset":   true,
	"crimson_telefam": true,
}

func defaultPrivacyDTO(userID uuid.UUID) PrivacySettingsDTO {
	return PrivacySettingsDTO{
		UserID:                userID.String(),
		WhoCanScreenshot:      "anyone",
		OnlineIndicators:      "anyone",
		TypingIndicators:      "anyone",
		ReadReceipts:          true,
		ForwardMessage:        "anyone",
		CopyMessages:          "everyone",
		SaveMedia:             "anyone",
		MessageRequest:        true,
		CallPermission:        "everyone",
		ChangeThemePermission: "default",
		SelectedThemeID:       "classic_home",
		UpdatedAt:             time.Now().UTC().Format(time.RFC3339),
	}
}

func (s *Service) listThemesTx(ctx context.Context, tx pgx.Tx) ([]ThemeSummaryDTO, error) {
	rows, err := tx.Query(ctx, `
		SELECT id, sort_order, emoji, name, doodle_style, light_palette, dark_palette, is_default
		FROM privacy_themes
		ORDER BY sort_order ASC
	`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var out []ThemeSummaryDTO
	for rows.Next() {
		var t ThemeSummaryDTO
		if err := rows.Scan(&t.ID, &t.SortOrder, &t.Emoji, &t.Name, &t.DoodleStyle, &t.LightPalette, &t.DarkPalette, &t.IsDefault); err != nil {
			return nil, err
		}
		out = append(out, t)
	}
	return out, rows.Err()
}

func (s *Service) listOptionChoicesTx(ctx context.Context, tx pgx.Tx) (map[string][]OptionChoiceDTO, error) {
	rows, err := tx.Query(ctx, `
		SELECT setting_key, option_value, display_label, enabled
		FROM privacy_option_choices
		ORDER BY setting_key ASC, sort_order ASC
	`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	res := make(map[string][]OptionChoiceDTO)
	for rows.Next() {
		var key string
		var c OptionChoiceDTO
		if err := rows.Scan(&key, &c.Value, &c.Label, &c.Enabled); err != nil {
			return nil, err
		}
		res[key] = append(res[key], c)
	}
	return res, rows.Err()
}

func (s *Service) GetPrivacySettings(ctx context.Context, userID uuid.UUID) (*PrivacySettingsDTO, int, error) {
	res := defaultPrivacyDTO(userID)
	err := db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
		if _, err := tx.Exec(ctx, `
			INSERT INTO user_privacy_settings (user_id)
			VALUES ($1)
			ON CONFLICT (user_id) DO NOTHING
		`, userID); err != nil {
			return err
		}

		var updatedAt time.Time
		if err := tx.QueryRow(ctx, `
			SELECT who_can_screenshot, online_indicators, typing_indicators, read_receipts,
			       forward_message, copy_messages, save_media, message_request,
			       call_permission, change_theme_permission, selected_theme_id, updated_at
			FROM user_privacy_settings
			WHERE user_id = $1
		`, userID).Scan(
			&res.WhoCanScreenshot,
			&res.OnlineIndicators,
			&res.TypingIndicators,
			&res.ReadReceipts,
			&res.ForwardMessage,
			&res.CopyMessages,
			&res.SaveMedia,
			&res.MessageRequest,
			&res.CallPermission,
			&res.ChangeThemePermission,
			&res.SelectedThemeID,
			&updatedAt,
		); err != nil {
			return err
		}
		res.UpdatedAt = updatedAt.UTC().Format(time.RFC3339)

		if themes, err := s.listThemesTx(ctx, tx); err == nil {
			res.Themes = themes
		}
		if opts, err := s.listOptionChoicesTx(ctx, tx); err == nil {
			res.AvailableOptions = opts
		}
		return nil
	})
	if err != nil {
		return nil, http.StatusInternalServerError, err
	}
	return &res, http.StatusOK, nil
}

func normalizeLowerPtr(p *string) (string, bool) {
	if p == nil {
		return "", false
	}
	return strings.ToLower(strings.TrimSpace(*p)), true
}

func (s *Service) UpdatePrivacySettings(ctx context.Context, userID uuid.UUID, req UpdatePrivacySettingsRequest) (*PrivacySettingsDTO, int, error) {
	if v, ok := normalizeLowerPtr(req.WhoCanScreenshot); ok && !validAnyoneNobody[v] {
		return nil, http.StatusBadRequest, errors.New("invalid who_can_screenshot option")
	}
	if v, ok := normalizeLowerPtr(req.OnlineIndicators); ok && !validAnyoneNobody[v] {
		return nil, http.StatusBadRequest, errors.New("invalid online_indicators option")
	}
	if v, ok := normalizeLowerPtr(req.TypingIndicators); ok && !validAnyoneNobody[v] {
		return nil, http.StatusBadRequest, errors.New("invalid typing_indicators option")
	}
	if v, ok := normalizeLowerPtr(req.ForwardMessage); ok && !validAnyoneNobody[v] {
		return nil, http.StatusBadRequest, errors.New("invalid forward_message option")
	}
	if v, ok := normalizeLowerPtr(req.CopyMessages); ok && !validEveryoneNobody[v] {
		return nil, http.StatusBadRequest, errors.New("invalid copy_messages option")
	}
	if v, ok := normalizeLowerPtr(req.SaveMedia); ok && !validAnyoneNobody[v] {
		return nil, http.StatusBadRequest, errors.New("invalid save_media option")
	}
	if v, ok := normalizeLowerPtr(req.CallPermission); ok && !validEveryoneNobody[v] {
		return nil, http.StatusBadRequest, errors.New("invalid call_permission option")
	}
	if v, ok := normalizeLowerPtr(req.ChangeThemePermission); ok && !validThemePermission[v] {
		return nil, http.StatusBadRequest, errors.New("invalid change_theme_permission option")
	}
	if v, ok := normalizeLowerPtr(req.SelectedThemeID); ok && !validThemeIDs[v] {
		return nil, http.StatusBadRequest, errors.New("invalid selected_theme_id")
	}

	res := defaultPrivacyDTO(userID)
	err := db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
		if _, err := tx.Exec(ctx, `
			INSERT INTO user_privacy_settings (user_id)
			VALUES ($1)
			ON CONFLICT (user_id) DO NOTHING
		`, userID); err != nil {
			return err
		}

		var updatedAt time.Time
		if err := tx.QueryRow(ctx, `
			SELECT who_can_screenshot, online_indicators, typing_indicators, read_receipts,
			       forward_message, copy_messages, save_media, message_request,
			       call_permission, change_theme_permission, selected_theme_id, updated_at
			FROM user_privacy_settings
			WHERE user_id = $1
			FOR UPDATE
		`, userID).Scan(
			&res.WhoCanScreenshot,
			&res.OnlineIndicators,
			&res.TypingIndicators,
			&res.ReadReceipts,
			&res.ForwardMessage,
			&res.CopyMessages,
			&res.SaveMedia,
			&res.MessageRequest,
			&res.CallPermission,
			&res.ChangeThemePermission,
			&res.SelectedThemeID,
			&updatedAt,
		); err != nil {
			return err
		}

		if v, ok := normalizeLowerPtr(req.WhoCanScreenshot); ok {
			res.WhoCanScreenshot = v
		}
		if v, ok := normalizeLowerPtr(req.OnlineIndicators); ok {
			res.OnlineIndicators = v
		}
		if v, ok := normalizeLowerPtr(req.TypingIndicators); ok {
			res.TypingIndicators = v
		}
		if req.ReadReceipts != nil {
			res.ReadReceipts = *req.ReadReceipts
		}
		if v, ok := normalizeLowerPtr(req.ForwardMessage); ok {
			res.ForwardMessage = v
		}
		if v, ok := normalizeLowerPtr(req.CopyMessages); ok {
			res.CopyMessages = v
		}
		if v, ok := normalizeLowerPtr(req.SaveMedia); ok {
			res.SaveMedia = v
		}
		if req.MessageRequest != nil {
			res.MessageRequest = *req.MessageRequest
		}
		if v, ok := normalizeLowerPtr(req.CallPermission); ok {
			res.CallPermission = v
		}
		if v, ok := normalizeLowerPtr(req.ChangeThemePermission); ok {
			res.ChangeThemePermission = v
		}
		if v, ok := normalizeLowerPtr(req.SelectedThemeID); ok {
			res.SelectedThemeID = v
		}

		if err := tx.QueryRow(ctx, `
			UPDATE user_privacy_settings SET
				who_can_screenshot = $2,
				online_indicators = $3,
				typing_indicators = $4,
				read_receipts = $5,
				forward_message = $6,
				copy_messages = $7,
				save_media = $8,
				message_request = $9,
				call_permission = $10,
				change_theme_permission = $11,
				selected_theme_id = $12,
				updated_at = NOW()
			WHERE user_id = $1
			RETURNING updated_at
		`,
			userID,
			res.WhoCanScreenshot,
			res.OnlineIndicators,
			res.TypingIndicators,
			res.ReadReceipts,
			res.ForwardMessage,
			res.CopyMessages,
			res.SaveMedia,
			res.MessageRequest,
			res.CallPermission,
			res.ChangeThemePermission,
			res.SelectedThemeID,
		).Scan(&updatedAt); err != nil {
			return err
		}
		res.UpdatedAt = updatedAt.UTC().Format(time.RFC3339)

		if themes, err := s.listThemesTx(ctx, tx); err == nil {
			res.Themes = themes
		}
		if opts, err := s.listOptionChoicesTx(ctx, tx); err == nil {
			res.AvailableOptions = opts
		}
		return nil
	})
	if err != nil {
		return nil, http.StatusInternalServerError, err
	}
	if s.hub != nil {
		s.hub.SendToUser(userID, realtime.OutboundEvent{
			Type:    "privacy.updated",
			UserID:  userID.String(),
			ThemeID: res.SelectedThemeID,
			Payload: res,
		})
		go s.broadcastPrivacyChangedToPeers(userID, res.SelectedThemeID)
	}
	return &res, http.StatusOK, nil
}

func (s *Service) broadcastPrivacyChangedToPeers(userID uuid.UUID, themeID string) {
	ctx, cancel := context.WithTimeout(context.Background(), 4*time.Second)
	defer cancel()
	var peers []uuid.UUID
	_ = db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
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
	if len(peers) > 0 {
		s.hub.SendToUsers(peers, realtime.OutboundEvent{
			Type:    "privacy.updated",
			UserID:  userID.String(),
			ThemeID: themeID,
		})
	}
}

func (s *Service) ListThemes(ctx context.Context, userID uuid.UUID) ([]ThemeSummaryDTO, int, error) {
	var themes []ThemeSummaryDTO
	err := db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
		var err error
		themes, err = s.listThemesTx(ctx, tx)
		return err
	})
	if err != nil {
		return nil, http.StatusInternalServerError, err
	}
	return themes, http.StatusOK, nil
}

func (s *Service) GetPeerPrivacyFlags(ctx context.Context, viewerID, targetID uuid.UUID) (*PeerPrivacyFlagsDTO, int, error) {
	out := &PeerPrivacyFlagsDTO{UserID: targetID.String()}
	err := db.WithUserRLS(ctx, s.pool, viewerID, func(tx pgx.Tx) error {
		return tx.QueryRow(ctx, `
			SELECT can_screenshot, show_online, show_typing, read_receipts,
			       can_forward, can_copy, can_save_media, allow_message_request,
			       can_call, can_change_theme, selected_theme_id
			FROM telefam_get_peer_privacy_flags($1, $2)
		`, viewerID, targetID).Scan(
			&out.CanScreenshot,
			&out.ShowOnline,
			&out.ShowTyping,
			&out.ReadReceipts,
			&out.CanForward,
			&out.CanCopy,
			&out.CanSaveMedia,
			&out.AllowMessageRequest,
			&out.CanCall,
			&out.CanChangeTheme,
			&out.SelectedThemeID,
		)
	})
	if err != nil {
		return nil, http.StatusInternalServerError, err
	}
	return out, http.StatusOK, nil
}
