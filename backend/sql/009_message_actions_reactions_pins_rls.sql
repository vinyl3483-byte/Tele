-- Telefam Message Long-Press Actions: Reactions, Pinning, Replies, Forwarding, Editing,
-- Delete-for-Me & Zero-Watermark Unsend under Strict PostgreSQL RLS

ALTER TABLE conversations
    ADD COLUMN IF NOT EXISTS pinned_message_id UUID REFERENCES messages(id) ON DELETE SET NULL;

ALTER TABLE messages
    ADD COLUMN IF NOT EXISTS reply_to_message_id UUID REFERENCES messages(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS reply_meta_encrypted BYTEA NOT NULL DEFAULT ''::bytea,
    ADD COLUMN IF NOT EXISTS is_forwarded BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS edited_at TIMESTAMPTZ;

CREATE INDEX IF NOT EXISTS idx_messages_reply_to
    ON messages (reply_to_message_id)
    WHERE reply_to_message_id IS NOT NULL;

-- Per-user message reactions (one active reaction emoji per user per message)
CREATE TABLE IF NOT EXISTS message_reactions (
    message_id UUID NOT NULL REFERENCES messages(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    emoji TEXT NOT NULL CHECK (char_length(emoji) BETWEEN 1 AND 32),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (message_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_message_reactions_msg
    ON message_reactions (message_id, created_at ASC);

ALTER TABLE message_reactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE message_reactions FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS message_reactions_member_select ON message_reactions;
CREATE POLICY message_reactions_member_select ON message_reactions
    FOR SELECT USING (
        EXISTS (
            SELECT 1
            FROM messages m
            JOIN conversation_members cm ON cm.conversation_id = m.conversation_id
            WHERE m.id = message_reactions.message_id
              AND cm.user_id = telefam_current_user_id()
        )
    );

DROP POLICY IF EXISTS message_reactions_member_insert ON message_reactions;
CREATE POLICY message_reactions_member_insert ON message_reactions
    FOR INSERT WITH CHECK (
        user_id = telefam_current_user_id()
        AND EXISTS (
            SELECT 1
            FROM messages m
            JOIN conversation_members cm ON cm.conversation_id = m.conversation_id
            WHERE m.id = message_reactions.message_id
              AND cm.user_id = telefam_current_user_id()
              AND m.deleted_at IS NULL
        )
    );

DROP POLICY IF EXISTS message_reactions_owner_update ON message_reactions;
CREATE POLICY message_reactions_owner_update ON message_reactions
    FOR UPDATE USING (
        user_id = telefam_current_user_id()
        AND EXISTS (
            SELECT 1
            FROM messages m
            JOIN conversation_members cm ON cm.conversation_id = m.conversation_id
            WHERE m.id = message_reactions.message_id
              AND cm.user_id = telefam_current_user_id()
        )
    )
    WITH CHECK (user_id = telefam_current_user_id());

DROP POLICY IF EXISTS message_reactions_owner_delete ON message_reactions;
CREATE POLICY message_reactions_owner_delete ON message_reactions
    FOR DELETE USING (user_id = telefam_current_user_id());

-- Delete-for-me per-user hiding table (never affects peer or server tombstone)
CREATE TABLE IF NOT EXISTS message_hidden_for_user (
    message_id UUID NOT NULL REFERENCES messages(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    hidden_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (message_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_message_hidden_user
    ON message_hidden_for_user (user_id, message_id);

ALTER TABLE message_hidden_for_user ENABLE ROW LEVEL SECURITY;
ALTER TABLE message_hidden_for_user FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS message_hidden_self_all ON message_hidden_for_user;
CREATE POLICY message_hidden_self_all ON message_hidden_for_user
    FOR ALL USING (user_id = telefam_current_user_id())
    WITH CHECK (user_id = telefam_current_user_id());

-- Allow senders to hard-delete their own messages (unsend with zero watermark)
DROP POLICY IF EXISTS messages_sender_delete ON messages;
CREATE POLICY messages_sender_delete ON messages
    FOR DELETE USING (
        sender_id = telefam_current_user_id()
        AND EXISTS (
            SELECT 1 FROM conversation_members cm
            WHERE cm.conversation_id = messages.conversation_id
              AND cm.user_id = telefam_current_user_id()
        )
    );

-- Hard-delete unsend RPC: removes all server history for the message with zero tombstone
CREATE OR REPLACE FUNCTION telefam_unsend_message(
    p_user_id UUID,
    p_message_id UUID
) RETURNS TABLE (
    conversation_id UUID,
    member_ids UUID[]
) AS $$
DECLARE
    v_conv_id UUID;
    v_sender_id UUID;
    v_members UUID[];
BEGIN
    IF p_user_id IS NULL OR p_user_id <> telefam_current_user_id() THEN
        RAISE EXCEPTION 'unauthorized unsend';
    END IF;

    SELECT m.conversation_id, m.sender_id
    INTO v_conv_id, v_sender_id
    FROM messages m
    JOIN conversation_members cm ON cm.conversation_id = m.conversation_id AND cm.user_id = p_user_id
    WHERE m.id = p_message_id
    FOR UPDATE;

    IF v_conv_id IS NULL THEN
        RAISE EXCEPTION 'message not found';
    END IF;

    IF v_sender_id <> p_user_id THEN
        RAISE EXCEPTION 'only sender can unsend for everyone';
    END IF;

    SELECT ARRAY_AGG(cm.user_id)
    INTO v_members
    FROM conversation_members cm
    WHERE cm.conversation_id = v_conv_id;

    UPDATE conversations
    SET pinned_message_id = NULL
    WHERE id = v_conv_id AND pinned_message_id = p_message_id;

    UPDATE messages
    SET reply_to_message_id = NULL
    WHERE conversation_id = v_conv_id AND reply_to_message_id = p_message_id;

    DELETE FROM messages WHERE id = p_message_id;

    UPDATE conversations c
    SET updated_at = COALESCE(
        (SELECT MAX(m2.created_at) FROM messages m2 WHERE m2.conversation_id = v_conv_id AND m2.deleted_at IS NULL),
        c.created_at
    )
    WHERE c.id = v_conv_id;

    RETURN QUERY SELECT v_conv_id, COALESCE(v_members, ARRAY[]::UUID[]);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;
