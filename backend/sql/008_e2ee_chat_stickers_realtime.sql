-- Telefam E2EE Signal Protocol Keys, Real-Time Chat, Compressed Messages/Voice,
-- Stickers/GIFs/Clips Catalog, Push Tokens & Presence under Strict RLS

CREATE TABLE IF NOT EXISTS user_e2ee_bundles (
    user_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    identity_key_pub TEXT NOT NULL,
    signed_prekey_id INTEGER NOT NULL DEFAULT 1,
    signed_prekey_pub TEXT NOT NULL,
    signed_prekey_sig TEXT NOT NULL,
    registration_id INTEGER NOT NULL DEFAULT 1,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE user_e2ee_bundles ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_e2ee_bundles FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS user_e2ee_bundles_auth_read ON user_e2ee_bundles;
CREATE POLICY user_e2ee_bundles_auth_read ON user_e2ee_bundles
    FOR SELECT USING (telefam_current_user_id() IS NOT NULL OR telefam_is_admin_service());

DROP POLICY IF EXISTS user_e2ee_bundles_owner_write ON user_e2ee_bundles;
CREATE POLICY user_e2ee_bundles_owner_write ON user_e2ee_bundles
    FOR ALL USING (user_id = telefam_current_user_id() OR telefam_is_admin_service())
    WITH CHECK (user_id = telefam_current_user_id() OR telefam_is_admin_service());

CREATE TABLE IF NOT EXISTS user_e2ee_one_time_prekeys (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    key_id INTEGER NOT NULL,
    public_key TEXT NOT NULL,
    consumed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, key_id)
);

CREATE INDEX IF NOT EXISTS idx_e2ee_opk_avail
    ON user_e2ee_one_time_prekeys (user_id, created_at ASC)
    WHERE consumed_at IS NULL;

ALTER TABLE user_e2ee_one_time_prekeys ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_e2ee_one_time_prekeys FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS user_e2ee_opk_owner_rw ON user_e2ee_one_time_prekeys;
CREATE POLICY user_e2ee_opk_owner_rw ON user_e2ee_one_time_prekeys
    FOR ALL USING (user_id = telefam_current_user_id() OR telefam_is_admin_service())
    WITH CHECK (user_id = telefam_current_user_id() OR telefam_is_admin_service());

CREATE OR REPLACE FUNCTION telefam_claim_e2ee_bundle(p_requester_id UUID, p_target_id UUID)
RETURNS TABLE (
    user_id UUID,
    identity_key_pub TEXT,
    signed_prekey_id INTEGER,
    signed_prekey_pub TEXT,
    signed_prekey_sig TEXT,
    registration_id INTEGER,
    one_time_prekey_id INTEGER,
    one_time_prekey_pub TEXT
) AS $$
DECLARE
    v_opk_id UUID;
    v_opk_key_id INTEGER;
    v_opk_pub TEXT;
BEGIN
    IF p_requester_id IS NULL OR p_requester_id <> telefam_current_user_id() THEN
        RAISE EXCEPTION 'unauthorized bundle claim';
    END IF;

    SELECT opk.id, opk.key_id, opk.public_key
    INTO v_opk_id, v_opk_key_id, v_opk_pub
    FROM user_e2ee_one_time_prekeys opk
    WHERE opk.user_id = p_target_id AND opk.consumed_at IS NULL
    ORDER BY opk.created_at ASC
    LIMIT 1
    FOR UPDATE SKIP LOCKED;

    IF v_opk_id IS NOT NULL THEN
        UPDATE user_e2ee_one_time_prekeys
        SET consumed_at = NOW()
        WHERE id = v_opk_id;
    END IF;

    RETURN QUERY
    SELECT
        b.user_id,
        b.identity_key_pub,
        b.signed_prekey_id,
        b.signed_prekey_pub,
        b.signed_prekey_sig,
        b.registration_id,
        v_opk_key_id,
        v_opk_pub
    FROM user_e2ee_bundles b
    WHERE b.user_id = p_target_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- Conversation & Member enhancements for 1-on-1 DM, pinning, mute, archive, unread, theme & bubble colors
ALTER TABLE conversations ADD COLUMN IF NOT EXISTS is_direct BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE conversations ADD COLUMN IF NOT EXISTS direct_pair_hash CHAR(64);
ALTER TABLE conversations ADD COLUMN IF NOT EXISTS theme_id TEXT NOT NULL DEFAULT 'classic_home';
ALTER TABLE conversations ADD COLUMN IF NOT EXISTS bubble_color_hex TEXT NOT NULL DEFAULT '';

CREATE UNIQUE INDEX IF NOT EXISTS idx_conversations_direct_pair
    ON conversations (direct_pair_hash)
    WHERE direct_pair_hash IS NOT NULL;

DROP POLICY IF EXISTS conversations_member_update ON conversations;
CREATE POLICY conversations_member_update ON conversations
    FOR UPDATE USING (
        created_by = telefam_current_user_id()
        OR EXISTS (
            SELECT 1 FROM conversation_members cm
            WHERE cm.conversation_id = conversations.id
              AND cm.user_id = telefam_current_user_id()
        )
    )
    WITH CHECK (
        created_by = telefam_current_user_id()
        OR EXISTS (
            SELECT 1 FROM conversation_members cm
            WHERE cm.conversation_id = conversations.id
              AND cm.user_id = telefam_current_user_id()
        )
    );

ALTER TABLE conversation_members ADD COLUMN IF NOT EXISTS pin_order INTEGER NOT NULL DEFAULT 0;
ALTER TABLE conversation_members ADD COLUMN IF NOT EXISTS is_muted BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE conversation_members ADD COLUMN IF NOT EXISTS is_archived BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE conversation_members ADD COLUMN IF NOT EXISTS is_marked_unread BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE conversation_members ADD COLUMN IF NOT EXISTS unread_count INTEGER NOT NULL DEFAULT 0;
ALTER TABLE conversation_members ADD COLUMN IF NOT EXISTS last_read_at TIMESTAMPTZ;
ALTER TABLE conversation_members ADD COLUMN IF NOT EXISTS deleted_for_user_at TIMESTAMPTZ;

DROP POLICY IF EXISTS members_self_update ON conversation_members;
CREATE POLICY members_self_update ON conversation_members
    FOR UPDATE USING (
        user_id = telefam_current_user_id()
        OR EXISTS (
            SELECT 1 FROM conversation_members cm2
            WHERE cm2.conversation_id = conversation_members.conversation_id
              AND cm2.user_id = telefam_current_user_id()
        )
    )
    WITH CHECK (
        user_id = telefam_current_user_id()
        OR EXISTS (
            SELECT 1 FROM conversation_members cm2
            WHERE cm2.conversation_id = conversation_members.conversation_id
              AND cm2.user_id = telefam_current_user_id()
        )
    );

-- Message E2EE, media/link/doc kind, status tracking, compressed voice & view-once metadata
ALTER TABLE messages ADD COLUMN IF NOT EXISTS message_kind TEXT NOT NULL DEFAULT 'text';
ALTER TABLE messages ADD COLUMN IF NOT EXISTS delivery_status TEXT NOT NULL DEFAULT 'sent';
ALTER TABLE messages ADD COLUMN IF NOT EXISTS delivered_at TIMESTAMPTZ;
ALTER TABLE messages ADD COLUMN IF NOT EXISTS seen_at TIMESTAMPTZ;
ALTER TABLE messages ADD COLUMN IF NOT EXISTS is_e2ee BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE messages ADD COLUMN IF NOT EXISTS e2ee_header JSONB NOT NULL DEFAULT '{}'::jsonb;
ALTER TABLE messages ADD COLUMN IF NOT EXISTS media_meta_encrypted BYTEA NOT NULL DEFAULT ''::bytea;
ALTER TABLE messages ADD COLUMN IF NOT EXISTS voice_blob_encrypted BYTEA;
ALTER TABLE messages ADD COLUMN IF NOT EXISTS voice_mime_type TEXT NOT NULL DEFAULT 'audio/mp4';
ALTER TABLE messages ADD COLUMN IF NOT EXISTS voice_duration_ms INTEGER NOT NULL DEFAULT 0;
ALTER TABLE messages ADD COLUMN IF NOT EXISTS is_view_once BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE messages ADD COLUMN IF NOT EXISTS view_once_timer_sec INTEGER NOT NULL DEFAULT 0;
ALTER TABLE messages ADD COLUMN IF NOT EXISTS view_once_consumed_at TIMESTAMPTZ;
ALTER TABLE messages ADD COLUMN IF NOT EXISTS view_once_consumed_by UUID;

CREATE INDEX IF NOT EXISTS idx_messages_conv_kind_time
    ON messages (conversation_id, message_kind, created_at DESC)
    WHERE deleted_at IS NULL;

CREATE OR REPLACE FUNCTION telefam_ack_conversation_messages(
    p_viewer_id UUID,
    p_conv_id UUID,
    p_action TEXT
) RETURNS INTEGER AS $$
DECLARE
    v_updated INTEGER := 0;
BEGIN
    IF p_viewer_id IS NULL OR p_viewer_id <> telefam_current_user_id() THEN
        RAISE EXCEPTION 'unauthorized ack';
    END IF;
    IF NOT EXISTS (
        SELECT 1 FROM conversation_members cm
        WHERE cm.conversation_id = p_conv_id AND cm.user_id = p_viewer_id
    ) THEN
        RAISE EXCEPTION 'not a conversation member';
    END IF;

    IF p_action = 'delivered' THEN
        UPDATE messages
        SET delivery_status = 'delivered',
            delivered_at = COALESCE(delivered_at, NOW())
        WHERE conversation_id = p_conv_id
          AND sender_id <> p_viewer_id
          AND deleted_at IS NULL
          AND delivery_status = 'sent';
        GET DIAGNOSTICS v_updated = ROW_COUNT;
    ELSIF p_action = 'seen' THEN
        UPDATE messages
        SET delivery_status = 'seen',
            delivered_at = COALESCE(delivered_at, NOW()),
            seen_at = COALESCE(seen_at, NOW())
        WHERE conversation_id = p_conv_id
          AND sender_id <> p_viewer_id
          AND deleted_at IS NULL
          AND delivery_status IN ('sent', 'delivered');
        GET DIAGNOSTICS v_updated = ROW_COUNT;

        UPDATE conversation_members
        SET unread_count = 0,
            is_marked_unread = FALSE,
            last_read_at = NOW()
        WHERE conversation_id = p_conv_id AND user_id = p_viewer_id;
    END IF;
    RETURN v_updated;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

CREATE OR REPLACE FUNCTION telefam_consume_view_once_message(
    p_viewer_id UUID,
    p_message_id UUID
) RETURNS TABLE (
    conversation_id UUID,
    sender_id UUID,
    consumed_now BOOLEAN
) AS $$
DECLARE
    v_conv_id UUID;
    v_sender_id UUID;
    v_is_vo BOOLEAN;
    v_consumed TIMESTAMPTZ;
BEGIN
    IF p_viewer_id IS NULL OR p_viewer_id <> telefam_current_user_id() THEN
        RAISE EXCEPTION 'unauthorized consume';
    END IF;

    SELECT m.conversation_id, m.sender_id, m.is_view_once, m.view_once_consumed_at
    INTO v_conv_id, v_sender_id, v_is_vo, v_consumed
    FROM messages m
    JOIN conversation_members cm ON cm.conversation_id = m.conversation_id AND cm.user_id = p_viewer_id
    WHERE m.id = p_message_id AND m.deleted_at IS NULL
    FOR UPDATE;

    IF v_conv_id IS NULL THEN
        RAISE EXCEPTION 'message not found';
    END IF;
    IF v_sender_id = p_viewer_id THEN
        RAISE EXCEPTION 'only receiver can consume view-once audio';
    END IF;
    IF NOT v_is_vo THEN
        RETURN QUERY SELECT v_conv_id, v_sender_id, FALSE;
        RETURN;
    END IF;
    IF v_consumed IS NOT NULL THEN
        RETURN QUERY SELECT v_conv_id, v_sender_id, FALSE;
        RETURN;
    END IF;

    UPDATE messages
    SET view_once_consumed_at = NOW(),
        view_once_consumed_by = p_viewer_id,
        voice_blob_encrypted = NULL,
        deleted_at = NOW()
    WHERE id = p_message_id;

    RETURN QUERY SELECT v_conv_id, v_sender_id, TRUE;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- Screenshot attempt quiet audit table (no noisy spam)
CREATE TABLE IF NOT EXISTS conversation_screenshot_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    conversation_id UUID NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
    actor_user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    flagged_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_screenshot_events_conv
    ON conversation_screenshot_events (conversation_id, flagged_at DESC);

ALTER TABLE conversation_screenshot_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE conversation_screenshot_events FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS screenshot_events_member_rw ON conversation_screenshot_events;
CREATE POLICY screenshot_events_member_rw ON conversation_screenshot_events
    FOR ALL USING (
        EXISTS (
            SELECT 1 FROM conversation_members cm
            WHERE cm.conversation_id = conversation_screenshot_events.conversation_id
              AND cm.user_id = telefam_current_user_id()
        )
    )
    WITH CHECK (
        actor_user_id = telefam_current_user_id()
        AND EXISTS (
            SELECT 1 FROM conversation_members cm
            WHERE cm.conversation_id = conversation_screenshot_events.conversation_id
              AND cm.user_id = telefam_current_user_id()
        )
    );

-- Stickers, GIFs & Clips Catalog (Transparent vector animation presets, paginated + searchable by subtitle/tags)
CREATE TABLE IF NOT EXISTS sticker_packs (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    pack_type TEXT NOT NULL CHECK (pack_type IN ('sticker', 'gif', 'clip')),
    sort_order INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE sticker_packs ENABLE ROW LEVEL SECURITY;
ALTER TABLE sticker_packs FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS sticker_packs_read ON sticker_packs;
CREATE POLICY sticker_packs_read ON sticker_packs
    FOR SELECT USING (telefam_current_user_id() IS NOT NULL OR telefam_is_admin_service());

CREATE TABLE IF NOT EXISTS stickers (
    id TEXT PRIMARY KEY,
    pack_id TEXT NOT NULL REFERENCES sticker_packs(id) ON DELETE CASCADE,
    kind TEXT NOT NULL CHECK (kind IN ('sticker', 'gif', 'clip')),
    title TEXT NOT NULL,
    subtitle TEXT NOT NULL,
    search_tags TEXT NOT NULL DEFAULT '',
    emoji TEXT NOT NULL DEFAULT '🕊️',
    anim_preset TEXT NOT NULL,
    primary_color TEXT NOT NULL DEFAULT '#3B82F6',
    secondary_color TEXT NOT NULL DEFAULT '#22C55E',
    accent_color TEXT NOT NULL DEFAULT '#A855F7',
    sort_order INTEGER NOT NULL DEFAULT 0
);

CREATE INDEX IF NOT EXISTS idx_stickers_kind_sort ON stickers (kind, sort_order ASC, id ASC);

ALTER TABLE stickers ENABLE ROW LEVEL SECURITY;
ALTER TABLE stickers FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS stickers_read ON stickers;
CREATE POLICY stickers_read ON stickers
    FOR SELECT USING (telefam_current_user_id() IS NOT NULL OR telefam_is_admin_service());

INSERT INTO sticker_packs (id, title, pack_type, sort_order) VALUES
    ('pigeon_greetings', 'Blue Pigeon Greetings', 'sticker', 1),
    ('expressive_reactions', 'Expressive Reactions', 'sticker', 2),
    ('motion_gifs', 'Telefam Motion GIFs', 'gif', 3),
    ('reaction_clips', 'Mini Reaction Clips', 'clip', 4)
ON CONFLICT (id) DO UPDATE SET title = EXCLUDED.title, pack_type = EXCLUDED.pack_type, sort_order = EXCLUDED.sort_order;

INSERT INTO stickers (id, pack_id, kind, title, subtitle, search_tags, emoji, anim_preset, primary_color, secondary_color, accent_color, sort_order) VALUES
    ('pigeon_wave', 'pigeon_greetings', 'sticker', 'Pigeon Wave', 'Hello! Tap to greet warmly', 'hi hello wave greet pigeon morning hey', '🕊️', 'pigeon_wave', '#4A90D9', '#22C55E', '#A855F7', 1),
    ('pigeon_heart', 'pigeon_greetings', 'sticker', 'Pigeon Love', 'Sending big warm hearts', 'love heart care sweet pigeon adore', '💜', 'heart_pulse', '#EC4899', '#F43F5E', '#A855F7', 2),
    ('pigeon_laugh', 'pigeon_greetings', 'sticker', 'Happy Laugh', 'Laughing out loud together', 'haha lol funny laugh happy joy', '😂', 'bounce_joy', '#F59E0B', '#FBBF24', '#EA580C', 3),
    ('pigeon_cool', 'pigeon_greetings', 'sticker', 'Cool Shades', 'Feeling confident and chill', 'cool chill vibes sunglasses awesome', '😎', 'cool_nod', '#3B82F6', '#06B6D4', '#1D4ED8', 4),
    ('pigeon_clap', 'pigeon_greetings', 'sticker', 'Bravo Clap', 'Applause and celebration', 'clap bravo congrats celebration nice', '👏', 'clap_burst', '#10B981', '#34D399', '#059669', 5),
    ('pigeon_party', 'pigeon_greetings', 'sticker', 'Party Confetti', 'Celebrate the win right now', 'party celebrate confetti hooray win', '🎉', 'confetti_pop', '#8B5CF6', '#EC4899', '#F59E0B', 6),
    ('pigeon_coffee', 'expressive_reactions', 'sticker', 'Morning Coffee', 'Fresh brew good morning energy', 'coffee morning sip tea wake up', '☕', 'steam_swirl', '#D97706', '#F59E0B', '#78350F', 7),
    ('pigeon_fire', 'expressive_reactions', 'sticker', 'Pure Fire', 'That was absolutely legendary', 'fire lit hot amazing awesome wow', '🔥', 'flame_dance', '#F97316', '#EF4444', '#FACC15', 8),
    ('pigeon_Rocket', 'expressive_reactions', 'sticker', 'Launch Rocket', 'Full speed ahead to the moon', 'rocket fast launch boost go', '🚀', 'rocket_lift', '#38BDF8', '#6366F1', '#F43F5E', 9),
    ('pigeon_star', 'expressive_reactions', 'sticker', 'Starry Eyes', 'Mind blown and amazed', 'star wow magic sparkle amazed', '🤩', 'star_orbit', '#EAB308', '#F472B6', '#38BDF8', 10),
    ('pigeon_sleep', 'expressive_reactions', 'sticker', 'Cozy Sleep', 'Good night sweet dreams', 'sleep night tired zzz cozy', '😴', 'dream_float', '#6366F1', '#818CF8', '#A78BFA', 11),
    ('pigeon_hug', 'expressive_reactions', 'sticker', 'Warm Hug', 'Here for you always', 'hug comfort friend support', '🫂', 'hug_sway', '#FB7185', '#F43F5E', '#FDA4AF', 12),
    ('pigeon_thumbs', 'expressive_reactions', 'sticker', 'Big Thumbs Up', 'Approved and ready to go', 'ok yes thumbs up agree good', '👍', 'thumb_snap', '#22C55E', '#4ADE80', '#16A34A', 13),
    ('pigeon_think', 'expressive_reactions', 'sticker', 'Deep Thought', 'Hmm let me think on that', 'think hmm curious wonder question', '🤔', 'think_tilt', '#A855F7', '#C084FC', '#7E22CE', 14),
    ('pigeon_music', 'expressive_reactions', 'sticker', 'Vibing Beats', 'Dancing to the soundtrack', 'music dance vibe song beat', '🎵', 'music_bob', '#EC4899', '#8B5CF6', '#06B6D4', 15),
    ('pigeon_gift', 'expressive_reactions', 'sticker', 'Surprise Gift', 'Special treat just for you', 'gift present surprise birthday', '🎁', 'gift_hop', '#F43F5E', '#FB923C', '#FACC15', 16),
    ('gif_onmyway', 'motion_gifs', 'gif', 'On My Way', 'Running over right now!', 'omw coming fast run soon', '🏃', 'dash_zoom', '#0EA5E9', '#38BDF8', '#0284C7', 17),
    ('gif_thankyou', 'motion_gifs', 'gif', 'Thank You!', 'Grateful beyond words', 'thanks thank you appreciate', '🙏', 'sparkle_bow', '#10B981', '#6EE7B7', '#047857', 18),
    ('gif_mindblown', 'motion_gifs', 'gif', 'Mind Blown', 'Wait seriously?! No way!', 'mind blown shocked omg what', '🤯', 'burst_nova', '#F43F5E', '#F97316', '#FACC15', 19),
    ('gif_typing_fast', 'motion_gifs', 'gif', 'Turbo Typing', 'Writing an essay incoming', 'typing busy message write', '⌨️', 'pulse_keys', '#6366F1', '#38BDF8', '#A855F7', 20),
    ('gif_highfive', 'motion_gifs', 'gif', 'High Five', 'Teamwork makes it happen', 'high five team win yes', '🙌', 'clap_burst', '#F59E0B', '#EC4899', '#8B5CF6', 21),
    ('gif_cheers', 'motion_gifs', 'gif', 'Cheers Toast', 'To great memories ahead', 'cheers toast drink celebrate', '🥂', 'clink_shimmer', '#FBBF24', '#F59E0B', '#FEF08A', 22),
    ('gif_rain_cozy', 'motion_gifs', 'gif', 'Cozy Rain', 'Chill rainy window mood', 'rain cozy chill relax calm', '🌧️', 'rain_drop', '#38BDF8', '#60A5FA', '#94A3B8', 23),
    ('gif_crown_king', 'motion_gifs', 'gif', 'Royal Crown', 'You dropped this legend', 'king queen crown boss win', '👑', 'crown_float', '#FACC15', '#F59E0B', '#B45309', 24),
    ('gif_check_done', 'motion_gifs', 'gif', 'Mission Done', 'All completed and verified', 'done finish complete check', '✅', 'check_pop', '#22C55E', '#10B981', '#86EFAC', 25),
    ('gif_peace_out', 'motion_gifs', 'gif', 'Peace Sign', 'Catch you very soon', 'bye peace later see ya', '✌️', 'pigeon_wave', '#8B5CF6', '#3B82F6', '#EC4899', 26),
    ('gif_sparkles', 'motion_gifs', 'gif', 'Pure Magic', 'Making moments shine', 'magic sparkle glow shine', '✨', 'star_orbit', '#F472B6', '#C084FC', '#38BDF8', 27),
    ('gif_lol_tears', 'motion_gifs', 'gif', 'Cracking Up', 'Cannot stop laughing now', 'laugh funny joke lmao', '🤣', 'bounce_joy', '#FB923C', '#FACC15', '#EF4444', 28),
    ('clip_drumroll', 'reaction_clips', 'clip', 'Drumroll Please', 'Big reveal coming next', 'drumroll suspense announcement wait', '🥁', 'pulse_keys', '#EF4444', '#F59E0B', '#FBBF24', 29),
    ('clip_spotlight', 'reaction_clips', 'clip', 'Spotlight Moment', 'Center stage energy right here', 'spotlight star fame show', '🌟', 'star_orbit', '#38BDF8', '#FACC15', '#EC4899', 30),
    ('clip_salute', 'reaction_clips', 'clip', 'Respect Salute', 'Nothing but respect for you', 'respect salute honor boss', '🫡', 'cool_nod', '#22C55E', '#0EA5E9', '#16A34A', 31),
    ('clip_flex', 'reaction_clips', 'clip', 'Power Flex', 'Built different today', 'strong gym power win', '💪', 'flame_dance', '#F97316', '#EF4444', '#F59E0B', 32),
    ('clip_wink', 'reaction_clips', 'clip', 'Smooth Wink', 'Our little secret vibe', 'wink secret smooth flirt', '😉', 'cool_nod', '#EC4899', '#A855F7', '#F43F5E', 33),
    ('clip_bullseye', 'reaction_clips', 'clip', 'Bullseye Hit', 'Right on target perfection', 'target goal perfect hit', '🎯', 'burst_nova', '#EF4444', '#3B82F6', '#FACC15', 34),
    ('clip_lightning', 'reaction_clips', 'clip', 'Lightning Fast', 'Instant reply energy', 'fast speed bolt flash', '⚡', 'rocket_lift', '#FACC15', '#38BDF8', '#6366F1', 35),
    ('clip_balloon', 'reaction_clips', 'clip', 'Birthday Wish', 'Wishing you the brightest year', 'birthday wish balloon party', '🎈', 'confetti_pop', '#F43F5E', '#38BDF8', '#22C55E', 36),
    ('sticker_sunshine', 'pigeon_greetings', 'sticker', 'Bright Sunshine', 'Sending golden daylight', 'sun happy bright morning', '☀️', 'star_orbit', '#FBBF24', '#F97316', '#FDE047', 37),
    ('sticker_moonbeam', 'expressive_reactions', 'sticker', 'Quiet Moon', 'Late night calm thoughts', 'moon night calm chill', '🌙', 'dream_float', '#818CF8', '#38BDF8', '#C084FC', 38),
    ('sticker_gem', 'expressive_reactions', 'sticker', 'Rare Diamond', 'Priceless moment captured', 'diamond gem rare valuable', '💎', 'clink_shimmer', '#06B6D4', '#38BDF8', '#818CF8', 39),
    ('sticker_bell', 'expressive_reactions', 'sticker', 'Ring Alert', 'Heads up important news', 'bell alert ping listen', '🔔', 'gift_hop', '#F59E0B', '#EF4444', '#FACC15', 40),
    ('gif_rainbow', 'motion_gifs', 'gif', 'Rainbow Arc', 'After the storm comes color', 'rainbow hope color happy', '🌈', 'music_bob', '#EC4899', '#38BDF8', '#22C55E', 41),
    ('gif_camera', 'motion_gifs', 'gif', 'Snapshot Click', 'Say cheese for the memory', 'photo snap camera moment', '📸', 'check_pop', '#3B82F6', '#06B6D4', '#F43F5E', 42),
    ('clip_microphone', 'reaction_clips', 'clip', 'Mic Drop', 'Nothing more left to say', 'mic drop epic over win', '🎤', 'flame_dance', '#A855F7', '#EC4899', '#3B82F6', 43),
    ('clip_compass', 'reaction_clips', 'clip', 'Adventure Time', 'Exploring new horizons together', 'travel map adventure explore', '🧭', 'rocket_lift', '#10B981', '#06B6D4', '#3B82F6', 44),
    ('sticker_clover', 'pigeon_greetings', 'sticker', 'Lucky Charm', 'Good luck on everything today', 'luck clover wish success', '🍀', 'hug_sway', '#22C55E', '#10B981', '#86EFAC', 45),
    ('sticker_handshake', 'pigeon_greetings', 'sticker', 'Deal Sealed', 'Locked in together', 'deal agree handshake partner', '🤝', 'thumb_snap', '#3B82F6', '#22C55E', '#F59E0B', 46),
    ('gif_pizza', 'motion_gifs', 'gif', 'Pizza Slice', 'Dinner plans sorted right here', 'food pizza hungry eat', '🍕', 'bounce_joy', '#F97316', '#EF4444', '#FACC15', 47),
    ('clip_trophy', 'reaction_clips', 'clip', 'Champion Cup', 'First place all the way', 'trophy champion winner gold', '🏆', 'confetti_pop', '#FACC15', '#F59E0B', '#D97706', 48)
ON CONFLICT (id) DO UPDATE SET
    title = EXCLUDED.title,
    subtitle = EXCLUDED.subtitle,
    search_tags = EXCLUDED.search_tags,
    emoji = EXCLUDED.emoji,
    anim_preset = EXCLUDED.anim_preset,
    primary_color = EXCLUDED.primary_color,
    secondary_color = EXCLUDED.secondary_color,
    accent_color = EXCLUDED.accent_color,
    sort_order = EXCLUDED.sort_order;

-- FCM Push Tokens (encrypted at rest, multi-device per user)
CREATE TABLE IF NOT EXISTS user_push_tokens (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    device_fp_hash CHAR(64) NOT NULL,
    platform TEXT NOT NULL CHECK (platform IN ('android', 'ios', 'desktop')),
    fcm_token_encrypted BYTEA NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, device_fp_hash)
);

CREATE INDEX IF NOT EXISTS idx_push_tokens_user ON user_push_tokens (user_id);

ALTER TABLE user_push_tokens ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_push_tokens FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS user_push_tokens_owner_rw ON user_push_tokens;
CREATE POLICY user_push_tokens_owner_rw ON user_push_tokens
    FOR ALL USING (user_id = telefam_current_user_id() OR telefam_is_auth_service())
    WITH CHECK (user_id = telefam_current_user_id() OR telefam_is_auth_service());

-- Live Presence State (strictly respects online_indicators privacy in gateway/RPC output)
CREATE TABLE IF NOT EXISTS user_presence (
    user_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    is_online BOOLEAN NOT NULL DEFAULT FALSE,
    last_seen_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    active_connections INTEGER NOT NULL DEFAULT 0
);

ALTER TABLE user_presence ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_presence FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS user_presence_read ON user_presence;
CREATE POLICY user_presence_read ON user_presence
    FOR SELECT USING (telefam_current_user_id() IS NOT NULL OR telefam_is_auth_service());

DROP POLICY IF EXISTS user_presence_owner_write ON user_presence;
CREATE POLICY user_presence_owner_write ON user_presence
    FOR ALL USING (user_id = telefam_current_user_id() OR telefam_is_auth_service())
    WITH CHECK (user_id = telefam_current_user_id() OR telefam_is_auth_service());
