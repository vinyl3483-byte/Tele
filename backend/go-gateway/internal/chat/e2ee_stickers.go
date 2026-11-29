package chat

import (
	"context"
	"errors"
	"net/http"
	"strings"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/telefam/company/backend/go-gateway/internal/db"
)

type OneTimePreKeyDTO struct {
	KeyID     int    `json:"key_id"`
	PublicKey string `json:"public_key"`
}

type UploadE2EEBundleRequest struct {
	IdentityKeyPub  string             `json:"identity_key_pub"`
	SignedPreKeyID  int                `json:"signed_prekey_id"`
	SignedPreKeyPub string             `json:"signed_prekey_pub"`
	SignedPreKeySig string             `json:"signed_prekey_sig"`
	RegistrationID  int                `json:"registration_id"`
	OneTimePreKeys  []OneTimePreKeyDTO `json:"one_time_prekeys"`
}

type ClaimedE2EEBundleDTO struct {
	UserID           string `json:"user_id"`
	IdentityKeyPub   string `json:"identity_key_pub"`
	SignedPreKeyID   int    `json:"signed_prekey_id"`
	SignedPreKeyPub  string `json:"signed_prekey_pub"`
	SignedPreKeySig  string `json:"signed_prekey_sig"`
	RegistrationID   int    `json:"registration_id"`
	OneTimePreKeyID  *int   `json:"one_time_prekey_id,omitempty"`
	OneTimePreKeyPub string `json:"one_time_prekey_pub,omitempty"`
}

type StickerDTO struct {
	ID             string `json:"id"`
	PackID         string `json:"pack_id"`
	Kind           string `json:"kind"`
	Title          string `json:"title"`
	Subtitle       string `json:"subtitle"`
	SearchTags     string `json:"search_tags"`
	Emoji          string `json:"emoji"`
	AnimPreset     string `json:"anim_preset"`
	PrimaryColor   string `json:"primary_color"`
	SecondaryColor string `json:"secondary_color"`
	AccentColor    string `json:"accent_color"`
}

type StickersPageDTO struct {
	Stickers   []StickerDTO `json:"stickers"`
	NextCursor string       `json:"next_cursor,omitempty"`
	HasMore    bool         `json:"has_more"`
}

func (s *Service) UploadE2EEBundle(ctx context.Context, userID uuid.UUID, req UploadE2EEBundleRequest) (int, error) {
	ik := strings.TrimSpace(req.IdentityKeyPub)
	spk := strings.TrimSpace(req.SignedPreKeyPub)
	sig := strings.TrimSpace(req.SignedPreKeySig)
	if len(ik) < 16 || len(spk) < 16 || len(sig) < 16 {
		return http.StatusBadRequest, errors.New("invalid e2ee key bundle")
	}
	regID := req.RegistrationID
	if regID <= 0 {
		regID = 1
	}
	spkID := req.SignedPreKeyID
	if spkID <= 0 {
		spkID = 1
	}

	err := db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
		if _, err := tx.Exec(ctx, `
			INSERT INTO user_e2ee_bundles (
				user_id, identity_key_pub, signed_prekey_id, signed_prekey_pub, signed_prekey_sig, registration_id, updated_at
			) VALUES ($1,$2,$3,$4,$5,$6,NOW())
			ON CONFLICT (user_id) DO UPDATE SET
				identity_key_pub = EXCLUDED.identity_key_pub,
				signed_prekey_id = EXCLUDED.signed_prekey_id,
				signed_prekey_pub = EXCLUDED.signed_prekey_pub,
				signed_prekey_sig = EXCLUDED.signed_prekey_sig,
				registration_id = EXCLUDED.registration_id,
				updated_at = NOW()
		`, userID, ik, spkID, spk, sig, regID); err != nil {
			return err
		}

		for _, opk := range req.OneTimePreKeys {
			pub := strings.TrimSpace(opk.PublicKey)
			if pub == "" {
				continue
			}
			_, _ = tx.Exec(ctx, `
				INSERT INTO user_e2ee_one_time_prekeys (user_id, key_id, public_key)
				VALUES ($1,$2,$3)
				ON CONFLICT (user_id, key_id) DO NOTHING
			`, userID, opk.KeyID, pub)
		}
		return nil
	})
	if err != nil {
		return http.StatusInternalServerError, err
	}
	return http.StatusOK, nil
}

func (s *Service) ClaimE2EEBundle(ctx context.Context, requesterID, targetID uuid.UUID) (*ClaimedE2EEBundleDTO, int, error) {
	var out ClaimedE2EEBundleDTO
	var found bool
	err := db.WithUserRLS(ctx, s.pool, requesterID, func(tx pgx.Tx) error {
		var u uuid.UUID
		var opkID *int
		var opkPub *string
		err := tx.QueryRow(ctx, `
			SELECT user_id, identity_key_pub, signed_prekey_id, signed_prekey_pub, signed_prekey_sig,
			       registration_id, one_time_prekey_id, one_time_prekey_pub
			FROM telefam_claim_e2ee_bundle($1, $2)
		`, requesterID, targetID).Scan(
			&u, &out.IdentityKeyPub, &out.SignedPreKeyID, &out.SignedPreKeyPub,
			&out.SignedPreKeySig, &out.RegistrationID, &opkID, &opkPub,
		)
		if err != nil {
			if err == pgx.ErrNoRows {
				return nil
			}
			return err
		}
		found = true
		out.UserID = u.String()
		out.OneTimePreKeyID = opkID
		if opkPub != nil {
			out.OneTimePreKeyPub = *opkPub
		}
		return nil
	})
	if err != nil {
		return nil, http.StatusInternalServerError, err
	}
	if !found {
		return nil, http.StatusNotFound, errors.New("peer e2ee bundle not uploaded yet")
	}
	return &out, http.StatusOK, nil
}

func (s *Service) ListStickers(ctx context.Context, userID uuid.UUID, kind, query, cursor string, limit int) (*StickersPageDTO, int, error) {
	if limit <= 0 || limit > 48 {
		limit = 24
	}
	offset := parseOffsetCursor(cursor)
	k := strings.ToLower(strings.TrimSpace(kind))
	if k != "sticker" && k != "gif" && k != "clip" {
		k = ""
	}
	q := strings.ToLower(strings.TrimSpace(query))

	items := make([]StickerDTO, 0, limit)
	hasMore := false
	err := db.WithUserRLS(ctx, s.pool, userID, func(tx pgx.Tx) error {
		rows, err := tx.Query(ctx, `
			SELECT id, pack_id, kind, title, subtitle, search_tags, emoji, anim_preset,
			       primary_color, secondary_color, accent_color
			FROM stickers
			WHERE ($1 = '' OR kind = $1)
			  AND (
			    $2 = ''
			    OR LOWER(title) LIKE '%' || $2 || '%'
			    OR LOWER(subtitle) LIKE '%' || $2 || '%'
			    OR LOWER(search_tags) LIKE '%' || $2 || '%'
			    OR emoji LIKE '%' || $2 || '%'
			  )
			ORDER BY sort_order ASC, id ASC
			OFFSET $3
			LIMIT $4
		`, k, q, offset, limit+1)
		if err != nil {
			return err
		}
		defer rows.Close()
		for rows.Next() {
			var st StickerDTO
			if err := rows.Scan(
				&st.ID, &st.PackID, &st.Kind, &st.Title, &st.Subtitle, &st.SearchTags,
				&st.Emoji, &st.AnimPreset, &st.PrimaryColor, &st.SecondaryColor, &st.AccentColor,
			); err != nil {
				return err
			}
			items = append(items, st)
		}
		return rows.Err()
	})
	if err != nil {
		return nil, http.StatusInternalServerError, err
	}
	nextCursor := ""
	if len(items) > limit {
		hasMore = true
		items = items[:limit]
		nextCursor = formatOffsetCursor(offset + limit)
	}
	return &StickersPageDTO{
		Stickers:   items,
		NextCursor: nextCursor,
		HasMore:    hasMore,
	}, http.StatusOK, nil
}
