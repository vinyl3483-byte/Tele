-- Telefam Privacy Settings & 10 Dual-Mode (Light & Dark) Chat/Profile Themes
-- Enforces strict Row-Level Security (RLS + FORCE RLS) on all privacy tables and theme catalogs.

CREATE TABLE IF NOT EXISTS privacy_themes (
    id TEXT PRIMARY KEY,
    sort_order INT NOT NULL,
    emoji TEXT NOT NULL,
    name TEXT NOT NULL,
    doodle_style TEXT NOT NULL,
    light_palette JSONB NOT NULL,
    dark_palette JSONB NOT NULL,
    is_default BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE privacy_themes ENABLE ROW LEVEL SECURITY;
ALTER TABLE privacy_themes FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS privacy_themes_auth_read ON privacy_themes;
CREATE POLICY privacy_themes_auth_read ON privacy_themes
    FOR SELECT USING (telefam_current_user_id() IS NOT NULL OR telefam_is_admin_service());

DROP POLICY IF EXISTS privacy_themes_admin_write ON privacy_themes;
CREATE POLICY privacy_themes_admin_write ON privacy_themes
    FOR ALL USING (telefam_is_admin_service())
    WITH CHECK (telefam_is_admin_service());

INSERT INTO privacy_themes (id, sort_order, emoji, name, doodle_style, light_palette, dark_palette, is_default)
VALUES
(
    'classic_home', 1, '🏠', 'Classic', 'classic_icons',
    '{"bg":"#EEF3F8","bg_secondary":"#E1EAF4","pattern":"#9BB4CC","incoming_bg":"#FFFFFF","incoming_text":"#111827","incoming_meta":"#6B7280","sender_accent":"#1D7ED8","outgoing_start":"#2895EE","outgoing_end":"#1A73E8","outgoing_text":"#FFFFFF","outgoing_meta":"#E6F2FF","tile_border":"#2A96F3"}'::jsonb,
    '{"bg":"#121C27","bg_secondary":"#0D151F","pattern":"#2A4159","incoming_bg":"#202D3A","incoming_text":"#F8FAFC","incoming_meta":"#8FA1B3","sender_accent":"#49B6FF","outgoing_start":"#2995EE","outgoing_end":"#1E78C8","outgoing_text":"#FFFFFF","outgoing_meta":"#D7ECFF","tile_border":"#3DA2F5"}'::jsonb,
    TRUE
),
(
    'spring_chick', 2, '🐣', 'Meadow', 'nature_meadow',
    '{"bg":"#EFF6F0","bg_secondary":"#E0EDE2","pattern":"#7FA88B","incoming_bg":"#FFFFFF","incoming_text":"#132419","incoming_meta":"#5E7565","sender_accent":"#3D7A58","outgoing_start":"#5F9C79","outgoing_end":"#42765A","outgoing_text":"#FFFFFF","outgoing_meta":"#E2F4EA","tile_border":"#558E6F"}'::jsonb,
    '{"bg":"#101914","bg_secondary":"#0B120E","pattern":"#2D4A38","incoming_bg":"#232E27","incoming_text":"#F1F8F3","incoming_meta":"#8CA695","sender_accent":"#79C398","outgoing_start":"#558D6E","outgoing_end":"#407259","outgoing_text":"#FFFFFF","outgoing_meta":"#DCF2E6","tile_border":"#62A17E"}'::jsonb,
    FALSE
),
(
    'winter_frost', 3, '☃️', 'Frost', 'winter_snow',
    '{"bg":"#EDF5FB","bg_secondary":"#DCEBF6","pattern":"#7FB2D4","incoming_bg":"#FFFFFF","incoming_text":"#0F2233","incoming_meta":"#5D7991","sender_accent":"#2B7DB3","outgoing_start":"#64A8CE","outgoing_end":"#3B82B8","outgoing_text":"#FFFFFF","outgoing_meta":"#E3F2FC","tile_border":"#599CC4"}'::jsonb,
    '{"bg":"#0B131D","bg_secondary":"#080F17","pattern":"#2B4A66","incoming_bg":"#1F2B38","incoming_text":"#F0F7FC","incoming_meta":"#8EA6BC","sender_accent":"#7AC0E8","outgoing_start":"#66A6C9","outgoing_end":"#467DA8","outgoing_text":"#FFFFFF","outgoing_meta":"#DFF0FA","tile_border":"#69A9CC"}'::jsonb,
    FALSE
),
(
    'ocean_gem', 4, '💎', 'Aqua', 'ocean_crystal',
    '{"bg":"#EBF8F7","bg_secondary":"#D7F0EE","pattern":"#6AB9B5","incoming_bg":"#FFFFFF","incoming_text":"#0F2729","incoming_meta":"#54797B","sender_accent":"#188C8C","outgoing_start":"#4BB9B2","outgoing_end":"#248899","outgoing_text":"#FFFFFF","outgoing_meta":"#DCF7F5","tile_border":"#3AA7A7"}'::jsonb,
    '{"bg":"#0B171B","bg_secondary":"#081115","pattern":"#245059","incoming_bg":"#222D32","incoming_text":"#F0FAFA","incoming_meta":"#8CAAB0","sender_accent":"#5DD6CE","outgoing_start":"#4CB8B0","outgoing_end":"#2B8B9C","outgoing_text":"#FFFFFF","outgoing_meta":"#DDF8F6","tile_border":"#45B2AC"}'::jsonb,
    FALSE
),
(
    'scholar_slate', 5, '👨‍🏫', 'Academy', 'math_chalkboard',
    '{"bg":"#EEF3F4","bg_secondary":"#DFE8EA","pattern":"#7B9CA4","incoming_bg":"#FFFFFF","incoming_text":"#17262A","incoming_meta":"#5E747A","sender_accent":"#3B7380","outgoing_start":"#6699A3","outgoing_end":"#477685","outgoing_text":"#FFFFFF","outgoing_meta":"#E4F1F4","tile_border":"#588C97"}'::jsonb,
    '{"bg":"#10181A","bg_secondary":"#0B1113","pattern":"#304D52","incoming_bg":"#252E30","incoming_text":"#F3F7F8","incoming_meta":"#8EA3A8","sender_accent":"#7EB9C4","outgoing_start":"#5F949E","outgoing_end":"#467282","outgoing_text":"#FFFFFF","outgoing_meta":"#DFEFF2","tile_border":"#5E919C"}'::jsonb,
    FALSE
),
(
    'rose_bloom', 6, '🌷', 'Blossom', 'floral_crystal',
    '{"bg":"#FBF0F4","bg_secondary":"#F5E0E8","pattern":"#C8879D","incoming_bg":"#FFFFFF","incoming_text":"#2C131D","incoming_meta":"#7D5767","sender_accent":"#AE4D6B","outgoing_start":"#C46B80","outgoing_end":"#9E4765","outgoing_text":"#FFFFFF","outgoing_meta":"#FCE8EF","tile_border":"#BE657B"}'::jsonb,
    '{"bg":"#171015","bg_secondary":"#100B0F","pattern":"#512E40","incoming_bg":"#30242A","incoming_text":"#FDF4F7","incoming_meta":"#B2939F","sender_accent":"#E58CA4","outgoing_start":"#BD687C","outgoing_end":"#9E4B68","outgoing_text":"#FFFFFF","outgoing_meta":"#FAE6ED","tile_border":"#BC667C"}'::jsonb,
    FALSE
),
(
    'violet_love', 7, '💜', 'Violet', 'hearts_kawaii',
    '{"bg":"#F4F0FC","bg_secondary":"#E7DFF7","pattern":"#9E85D4","incoming_bg":"#FFFFFF","incoming_text":"#1E1533","incoming_meta":"#6B5D8A","sender_accent":"#6B48B8","outgoing_start":"#8B69CF","outgoing_end":"#6848AB","outgoing_text":"#FFFFFF","outgoing_meta":"#EFE8FC","tile_border":"#8160C4"}'::jsonb,
    '{"bg":"#13101B","bg_secondary":"#0D0B13","pattern":"#3F3061","incoming_bg":"#2B2635","incoming_text":"#F7F4FD","incoming_meta":"#A297BA","sender_accent":"#AE8EF0","outgoing_start":"#8563C9","outgoing_end":"#6747A8","outgoing_text":"#FFFFFF","outgoing_meta":"#ECE4FC","tile_border":"#8361C7"}'::jsonb,
    FALSE
),
(
    'holiday_warmth', 8, '🎄', 'Cozy', 'festive_hearth',
    '{"bg":"#FAF3EC","bg_secondary":"#F2E4D6","pattern":"#C49368","incoming_bg":"#FFFFFF","incoming_text":"#2B1B10","incoming_meta":"#7A604E","sender_accent":"#BA6236","outgoing_start":"#D68D54","outgoing_end":"#B85546","outgoing_text":"#FFFFFF","outgoing_meta":"#FDF0E6","tile_border":"#CC7B4D"}'::jsonb,
    '{"bg":"#15120E","bg_secondary":"#0E0C09","pattern":"#4D3D27","incoming_bg":"#2C2E24","incoming_text":"#FAF6F0","incoming_meta":"#ABA38E","sender_accent":"#E8A068","outgoing_start":"#D18952","outgoing_end":"#B85748","outgoing_text":"#FFFFFF","outgoing_meta":"#FBECE2","tile_border":"#CC7D4F"}'::jsonb,
    FALSE
),
(
    'arcade_sunset', 9, '🎮', 'Arcade', 'retro_arcade',
    '{"bg":"#FFF2EC","bg_secondary":"#FCE2D6","pattern":"#CE849D","incoming_bg":"#FFFFFF","incoming_text":"#241526","incoming_meta":"#745B76","sender_accent":"#D44C7E","outgoing_start":"#F59E4B","outgoing_end":"#D1418A","outgoing_text":"#FFFFFF","outgoing_meta":"#FFEBF3","tile_border":"#E8766A"}'::jsonb,
    '{"bg":"#0E111B","bg_secondary":"#090B12","pattern":"#2E4059","incoming_bg":"#232833","incoming_text":"#F8FAFC","incoming_meta":"#97A0B5","sender_accent":"#FF8E6E","outgoing_start":"#F29B49","outgoing_end":"#CF428A","outgoing_text":"#FFFFFF","outgoing_meta":"#FFEAF2","tile_border":"#E7746A"}'::jsonb,
    FALSE
),
(
    'crimson_telefam', 10, '❤️', 'Telefam Red', 'telefam_sparkles',
    '{"bg":"#FDF1F2","bg_secondary":"#F9DFE2","pattern":"#D4838B","incoming_bg":"#FFFFFF","incoming_text":"#290F12","incoming_meta":"#7C5357","sender_accent":"#C81010","outgoing_start":"#E62436","outgoing_end":"#B50C1C","outgoing_text":"#FFFFFF","outgoing_meta":"#FFE6E9","tile_border":"#D81B2C"}'::jsonb,
    '{"bg":"#190D10","bg_secondary":"#11080A","pattern":"#57232A","incoming_bg":"#2A1E21","incoming_text":"#FDF2F4","incoming_meta":"#B39297","sender_accent":"#F87171","outgoing_start":"#E11D38","outgoing_end":"#A80C1B","outgoing_text":"#FFFFFF","outgoing_meta":"#FFE3E7","tile_border":"#DC2626"}'::jsonb,
    FALSE
)
ON CONFLICT (id) DO UPDATE SET
    sort_order = EXCLUDED.sort_order,
    emoji = EXCLUDED.emoji,
    name = EXCLUDED.name,
    doodle_style = EXCLUDED.doodle_style,
    light_palette = EXCLUDED.light_palette,
    dark_palette = EXCLUDED.dark_palette,
    is_default = EXCLUDED.is_default;

-- Extensible catalog for privacy dropdown options (supports future options seamlessly)
CREATE TABLE IF NOT EXISTS privacy_option_choices (
    setting_key TEXT NOT NULL,
    option_value TEXT NOT NULL,
    display_label TEXT NOT NULL,
    sort_order INT NOT NULL DEFAULT 0,
    enabled BOOLEAN NOT NULL DEFAULT TRUE,
    PRIMARY KEY (setting_key, option_value)
);

ALTER TABLE privacy_option_choices ENABLE ROW LEVEL SECURITY;
ALTER TABLE privacy_option_choices FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS privacy_option_choices_auth_read ON privacy_option_choices;
CREATE POLICY privacy_option_choices_auth_read ON privacy_option_choices
    FOR SELECT USING (telefam_current_user_id() IS NOT NULL OR telefam_is_admin_service());

DROP POLICY IF EXISTS privacy_option_choices_admin_write ON privacy_option_choices;
CREATE POLICY privacy_option_choices_admin_write ON privacy_option_choices
    FOR ALL USING (telefam_is_admin_service())
    WITH CHECK (telefam_is_admin_service());

INSERT INTO privacy_option_choices (setting_key, option_value, display_label, sort_order, enabled)
VALUES
    ('who_can_screenshot', 'anyone', 'Anyone', 1, TRUE),
    ('who_can_screenshot', 'contacts', 'Contacts', 2, FALSE),
    ('who_can_screenshot', 'friends', 'Friends', 3, FALSE),
    ('who_can_screenshot', 'nobody', 'Nobody', 4, TRUE),

    ('online_indicators', 'anyone', 'Anyone', 1, TRUE),
    ('online_indicators', 'contacts', 'Contacts', 2, FALSE),
    ('online_indicators', 'friends', 'Friends', 3, FALSE),
    ('online_indicators', 'nobody', 'Nobody', 4, TRUE),

    ('typing_indicators', 'anyone', 'Anyone', 1, TRUE),
    ('typing_indicators', 'contacts', 'Contacts', 2, FALSE),
    ('typing_indicators', 'friends', 'Friends', 3, FALSE),
    ('typing_indicators', 'nobody', 'Nobody', 4, TRUE),

    ('forward_message', 'anyone', 'Anyone', 1, TRUE),
    ('forward_message', 'contacts', 'Contacts', 2, FALSE),
    ('forward_message', 'friends', 'Friends', 3, FALSE),
    ('forward_message', 'nobody', 'Nobody', 4, TRUE),

    ('copy_messages', 'everyone', 'Everyone', 1, TRUE),
    ('copy_messages', 'contacts', 'Contacts', 2, FALSE),
    ('copy_messages', 'friends', 'Friends', 3, FALSE),
    ('copy_messages', 'nobody', 'Nobody', 4, TRUE),

    ('save_media', 'anyone', 'Anyone', 1, TRUE),
    ('save_media', 'contacts', 'Contacts', 2, FALSE),
    ('save_media', 'friends', 'Friends', 3, FALSE),
    ('save_media', 'nobody', 'Nobody', 4, TRUE),

    ('call_permission', 'everyone', 'Everyone', 1, TRUE),
    ('call_permission', 'contacts', 'Contacts', 2, FALSE),
    ('call_permission', 'friends', 'Friends', 3, FALSE),
    ('call_permission', 'nobody', 'Nobody', 4, TRUE),

    ('change_theme_permission', 'default', 'Default', 1, TRUE),
    ('change_theme_permission', 'anyone', 'Anyone', 2, TRUE),
    ('change_theme_permission', 'contacts', 'Contacts', 3, FALSE),
    ('change_theme_permission', 'nobody', 'Nobody', 4, TRUE)
ON CONFLICT (setting_key, option_value) DO UPDATE SET
    display_label = EXCLUDED.display_label,
    sort_order = EXCLUDED.sort_order,
    enabled = EXCLUDED.enabled;

CREATE TABLE IF NOT EXISTS user_privacy_settings (
    user_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    who_can_screenshot TEXT NOT NULL DEFAULT 'anyone'
        CHECK (who_can_screenshot IN ('anyone', 'contacts', 'friends', 'nobody')),
    online_indicators TEXT NOT NULL DEFAULT 'anyone'
        CHECK (online_indicators IN ('anyone', 'contacts', 'friends', 'nobody')),
    typing_indicators TEXT NOT NULL DEFAULT 'anyone'
        CHECK (typing_indicators IN ('anyone', 'contacts', 'friends', 'nobody')),
    read_receipts BOOLEAN NOT NULL DEFAULT TRUE,
    forward_message TEXT NOT NULL DEFAULT 'anyone'
        CHECK (forward_message IN ('anyone', 'contacts', 'friends', 'nobody')),
    copy_messages TEXT NOT NULL DEFAULT 'everyone'
        CHECK (copy_messages IN ('everyone', 'anyone', 'contacts', 'friends', 'nobody')),
    save_media TEXT NOT NULL DEFAULT 'anyone'
        CHECK (save_media IN ('anyone', 'contacts', 'friends', 'nobody')),
    message_request BOOLEAN NOT NULL DEFAULT TRUE,
    call_permission TEXT NOT NULL DEFAULT 'everyone'
        CHECK (call_permission IN ('everyone', 'anyone', 'contacts', 'friends', 'nobody')),
    change_theme_permission TEXT NOT NULL DEFAULT 'default'
        CHECK (change_theme_permission IN ('default', 'anyone', 'everyone', 'contacts', 'friends', 'nobody')),
    selected_theme_id TEXT NOT NULL DEFAULT 'classic_home' REFERENCES privacy_themes(id),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_user_privacy_theme ON user_privacy_settings (selected_theme_id);

ALTER TABLE user_privacy_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_privacy_settings FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS user_privacy_settings_owner_rw ON user_privacy_settings;
CREATE POLICY user_privacy_settings_owner_rw ON user_privacy_settings
    FOR ALL USING (user_id = telefam_current_user_id() OR telefam_is_admin_service())
    WITH CHECK (user_id = telefam_current_user_id() OR telefam_is_admin_service());

-- Server-evaluated peer privacy lookup under strict auth & block boundaries
CREATE OR REPLACE FUNCTION telefam_eval_privacy_rule(
    p_rule TEXT,
    p_is_self BOOLEAN,
    p_is_mutual BOOLEAN,
    p_is_contact BOOLEAN
) RETURNS BOOLEAN AS $$
BEGIN
    IF p_is_self THEN
        RETURN TRUE;
    END IF;
    IF p_rule IN ('anyone', 'everyone', 'default') THEN
        RETURN TRUE;
    ELSIF p_rule = 'friends' THEN
        RETURN p_is_mutual;
    ELSIF p_rule = 'contacts' THEN
        RETURN p_is_contact;
    END IF;
    RETURN FALSE;
END;
$$ LANGUAGE plpgsql IMMUTABLE;

CREATE OR REPLACE FUNCTION telefam_get_peer_privacy_flags(p_viewer_id UUID, p_target_id UUID)
RETURNS TABLE (
    can_screenshot BOOLEAN,
    show_online BOOLEAN,
    show_typing BOOLEAN,
    read_receipts BOOLEAN,
    can_forward BOOLEAN,
    can_copy BOOLEAN,
    can_save_media BOOLEAN,
    allow_message_request BOOLEAN,
    can_call BOOLEAN,
    can_change_theme BOOLEAN,
    selected_theme_id TEXT
) AS $$
DECLARE
    v_is_self BOOLEAN := (p_viewer_id = p_target_id);
    v_blocked BOOLEAN := FALSE;
    v_is_mutual BOOLEAN := FALSE;
    v_is_contact BOOLEAN := FALSE;
    v_row user_privacy_settings%ROWTYPE;
BEGIN
    IF p_viewer_id IS NULL OR p_viewer_id <> telefam_current_user_id() THEN
        RAISE EXCEPTION 'unauthorized privacy lookup';
    END IF;

    SELECT EXISTS (
        SELECT 1 FROM blocked_users bu
        WHERE (bu.user_id = p_viewer_id AND bu.blocked_user_id = p_target_id)
           OR (bu.user_id = p_target_id AND bu.blocked_user_id = p_viewer_id)
    ) INTO v_blocked;

    IF v_blocked AND NOT v_is_self THEN
        RETURN QUERY SELECT FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, 'classic_home'::text;
        RETURN;
    END IF;

    SELECT EXISTS (
        SELECT 1 FROM user_follows f1
        JOIN user_follows f2 ON f1.follower_id = f2.followee_id AND f1.followee_id = f2.follower_id
        WHERE f1.follower_id = p_viewer_id AND f1.followee_id = p_target_id
    ) INTO v_is_mutual;

    SELECT (
        v_is_mutual
        OR EXISTS (SELECT 1 FROM user_follows WHERE follower_id = p_target_id AND followee_id = p_viewer_id)
    ) INTO v_is_contact;

    SELECT * INTO v_row FROM user_privacy_settings WHERE user_id = p_target_id;
    IF NOT FOUND THEN
        RETURN QUERY SELECT TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, 'classic_home'::text;
        RETURN;
    END IF;

    RETURN QUERY SELECT
        telefam_eval_privacy_rule(v_row.who_can_screenshot, v_is_self, v_is_mutual, v_is_contact),
        telefam_eval_privacy_rule(v_row.online_indicators, v_is_self, v_is_mutual, v_is_contact),
        telefam_eval_privacy_rule(v_row.typing_indicators, v_is_self, v_is_mutual, v_is_contact),
        v_row.read_receipts,
        telefam_eval_privacy_rule(v_row.forward_message, v_is_self, v_is_mutual, v_is_contact),
        telefam_eval_privacy_rule(v_row.copy_messages, v_is_self, v_is_mutual, v_is_contact),
        telefam_eval_privacy_rule(v_row.save_media, v_is_self, v_is_mutual, v_is_contact),
        v_row.message_request,
        telefam_eval_privacy_rule(v_row.call_permission, v_is_self, v_is_mutual, v_is_contact),
        telefam_eval_privacy_rule(v_row.change_theme_permission, v_is_self, v_is_mutual, v_is_contact),
        v_row.selected_theme_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;
