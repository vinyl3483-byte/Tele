package com.telefam.company.app.data

import android.util.Base64
import com.squareup.moshi.JsonClass
import com.squareup.moshi.Types
import com.telefam.company.app.data.local.ConversationEntity
import com.telefam.company.app.data.local.EncryptedKvEntity
import com.telefam.company.app.data.local.MessageEntity
import com.telefam.company.app.data.local.OutboxMutationEntity
import com.telefam.company.app.network.BulkConversationActionRequest
import com.telefam.company.app.network.ConversationDto
import com.telefam.company.app.network.ConversationAckRequest
import com.telefam.company.app.network.E2EEBundleUploadDto
import com.telefam.company.app.network.E2EEHeaderDto
import com.telefam.company.app.network.EditMessageRequest
import com.telefam.company.app.network.ForwardMessagesRequest
import com.telefam.company.app.network.ForwardTargetRequest
import com.telefam.company.app.network.MessageDto
import com.telefam.company.app.network.OneTimePreKeyUploadDto
import com.telefam.company.app.network.OpenDirectConversationRequest
import com.telefam.company.app.network.PinMessageRequest
import com.telefam.company.app.network.PushTokenRequest
import com.telefam.company.app.network.SendE2EEMessageRequest
import com.telefam.company.app.network.SendVoiceNoteRequest
import com.telefam.company.app.network.StickerItemDto
import com.telefam.company.app.network.StickersPageDto
import com.telefam.company.app.network.ToggleReactionRequest
import com.telefam.company.app.network.UpdateConversationThemeRequest
import com.telefam.company.app.network.VoiceDownloadDto
import com.telefam.company.app.network.TelefamNetworkClient
import com.telefam.company.app.notifications.TelefamNotificationHelper
import com.telefam.company.app.security.E2EEBundleClaimed
import com.telefam.company.app.security.E2EEHeaderWire
import com.telefam.company.app.security.TelefamSignalEngine
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.firstOrNull
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.util.UUID
import java.io.IOException

@JsonClass(generateAdapter = true)
data class ConversationMetaCache(
    val kind: String = "direct",
    val peerUserId: String = "",
    val peerFullName: String = "",
    val peerUsername: String = "",
    val peerAvatarUrl: String = "",
    val peerIdentityPub: String = "",
    val peerOnline: Boolean = false,
    val peerLastSeenMs: Long = 0L,
    val isPinned: Boolean = false,
    val isMuted: Boolean = false,
    val isArchived: Boolean = false,
    val isDeleted: Boolean = false,
    val manualUnread: Boolean = false,
    val unreadCount: Int = 0,
    val themeId: String = "classic_home",
    val bubbleColorHex: String = "",
    val lastMessagePreview: String = "",
    val lastMessageStatus: String = "sent",
    val lastMessageSenderId: String = "",
    val lastMessageAt: Long = 0L,
    val isBlocked: Boolean = false,
    val allowScreenshot: Boolean = true,
    val allowOnline: Boolean = true,
    val allowTypingIndicators: Boolean = true,
    val allowReadReceipts: Boolean = true,
    val allowForward: Boolean = true,
    val allowCopy: Boolean = true,
    val canChangeTheme: Boolean = true,
    val pinnedMessageId: String = "",
    val pinnedMessagePreview: String = ""
)

@JsonClass(generateAdapter = true)
data class MessageReactionCache(
    val userId: String = "",
    val emoji: String = ""
)

@JsonClass(generateAdapter = true)
data class MessageMetaCache(
    val kind: String = "text",
    val e2eeVersion: Int = 3,
    val ciphertext: String = "",
    val e2eeHeaderJson: String = "",
    val deliveryStatus: String = "sent",
    val isViewOnce: Boolean = false,
    val viewOnceTimerSec: Int = 0,
    val isConsumed: Boolean = false,
    val durationMs: Int = 0,
    val stickerId: String = "",
    val stickerTitle: String = "",
    val stickerEmoji: String = "",
    val animPreset: String = "",
    val primaryColor: String = "",
    val secondaryColor: String = "",
    val accentColor: String = "",
    val previewText: String = "",
    val replyToMessageId: String = "",
    val replyToSenderName: String = "",
    val replyToPreview: String = "",
    val isForwarded: Boolean = false,
    val isEdited: Boolean = false,
    val editedAtMs: Long = 0L,
    val reactions: List<MessageReactionCache> = emptyList()
)

private val convMetaAdapter by lazy { TelefamNetworkClient.moshi.adapter(ConversationMetaCache::class.java) }
private val msgMetaAdapter by lazy { TelefamNetworkClient.moshi.adapter(MessageMetaCache::class.java) }
private val e2eeHeaderAdapter by lazy { TelefamNetworkClient.moshi.adapter(E2EEHeaderDto::class.java) }
private val sendE2EEMessageAdapter by lazy { TelefamNetworkClient.moshi.adapter(SendE2EEMessageRequest::class.java) }
private val stickerListType by lazy { Types.newParameterizedType(List::class.java, StickerItemDto::class.java) }
private val stickerListAdapter by lazy { TelefamNetworkClient.moshi.adapter<List<StickerItemDto>>(stickerListType) }

internal fun TelefamRepository.decodeConversationRow(row: ConversationEntity): ConversationModel? = runCatching {
    val title = vault.decryptString(row.titleEncrypted)
    val meta = if (row.metaEncrypted.isNotBlank()) {
        runCatching { convMetaAdapter.fromJson(vault.decryptString(row.metaEncrypted)) }.getOrNull()
    } else null
    ConversationModel(
        id = row.id,
        title = title,
        updatedAtMs = row.updatedAtMs,
        kind = meta?.kind ?: "direct",
        peerUserId = meta?.peerUserId.orEmpty(),
        peerFullName = meta?.peerFullName.orEmpty(),
        peerUsername = meta?.peerUsername.orEmpty(),
        peerAvatarUrl = meta?.peerAvatarUrl.orEmpty(),
        peerIdentityPub = meta?.peerIdentityPub.orEmpty(),
        peerOnline = meta?.peerOnline ?: false,
        peerLastSeenMs = meta?.peerLastSeenMs ?: 0L,
        isPinned = meta?.isPinned ?: false,
        isMuted = meta?.isMuted ?: false,
        isArchived = meta?.isArchived ?: false,
        isDeleted = meta?.isDeleted ?: false,
        manualUnread = meta?.manualUnread ?: false,
        unreadCount = meta?.unreadCount ?: 0,
        themeId = meta?.themeId?.ifBlank { "classic_home" } ?: "classic_home",
        bubbleColorHex = meta?.bubbleColorHex.orEmpty(),
        lastMessagePreview = meta?.lastMessagePreview.orEmpty(),
        lastMessageStatus = meta?.lastMessageStatus?.ifBlank { "sent" } ?: "sent",
        lastMessageSenderId = meta?.lastMessageSenderId.orEmpty(),
        lastMessageAt = meta?.lastMessageAt ?: row.updatedAtMs,
        isBlocked = meta?.isBlocked ?: false,
        allowScreenshot = meta?.allowScreenshot ?: true,
        allowOnline = meta?.allowOnline ?: true,
        allowTypingIndicators = meta?.allowTypingIndicators ?: true,
        allowReadReceipts = meta?.allowReadReceipts ?: true,
        allowForward = meta?.allowForward ?: true,
        allowCopy = meta?.allowCopy ?: true,
        canChangeTheme = meta?.canChangeTheme ?: true,
        pinnedMessageId = meta?.pinnedMessageId.orEmpty(),
        pinnedMessagePreview = meta?.pinnedMessagePreview.orEmpty()
    )
}.getOrNull()

internal fun TelefamRepository.encodeConversationEntity(model: ConversationModel): ConversationEntity {
    val meta = ConversationMetaCache(
        kind = model.kind,
        peerUserId = model.peerUserId,
        peerFullName = model.peerFullName,
        peerUsername = model.peerUsername,
        peerAvatarUrl = model.peerAvatarUrl,
        peerIdentityPub = model.peerIdentityPub,
        peerOnline = model.peerOnline,
        peerLastSeenMs = model.peerLastSeenMs,
        isPinned = model.isPinned,
        isMuted = model.isMuted,
        isArchived = model.isArchived,
        isDeleted = model.isDeleted,
        manualUnread = model.manualUnread,
        unreadCount = model.unreadCount,
        themeId = model.themeId,
        bubbleColorHex = model.bubbleColorHex,
        lastMessagePreview = model.lastMessagePreview,
        lastMessageStatus = model.lastMessageStatus,
        lastMessageSenderId = model.lastMessageSenderId,
        lastMessageAt = model.lastMessageAt,
        isBlocked = model.isBlocked,
        allowScreenshot = model.allowScreenshot,
        allowOnline = model.allowOnline,
        allowTypingIndicators = model.allowTypingIndicators,
        allowReadReceipts = model.allowReadReceipts,
        allowForward = model.allowForward,
        allowCopy = model.allowCopy,
        canChangeTheme = model.canChangeTheme,
        pinnedMessageId = model.pinnedMessageId,
        pinnedMessagePreview = model.pinnedMessagePreview
    )
    return ConversationEntity(
        id = model.id,
        titleEncrypted = vault.encryptString(model.title),
        updatedAtMs = model.updatedAtMs,
        metaEncrypted = vault.encryptString(convMetaAdapter.toJson(meta))
    )
}

internal fun TelefamRepository.conversationDtoToModel(dto: ConversationDto): ConversationModel = ConversationModel(
    id = dto.id,
    title = dto.title,
    updatedAtMs = dto.updatedAt,
    kind = dto.kind ?: "direct",
    peerUserId = dto.peerUserId.orEmpty(),
    peerFullName = dto.peerFullName.orEmpty(),
    peerUsername = dto.peerUsername.orEmpty(),
    peerAvatarUrl = dto.peerAvatarUrl.orEmpty(),
    peerIdentityPub = dto.peerIdentityPub.orEmpty(),
    peerOnline = dto.peerOnline ?: false,
    peerLastSeenMs = dto.peerLastSeenMs ?: 0L,
    isPinned = dto.isPinned ?: false,
    isMuted = dto.isMuted ?: false,
    isArchived = dto.isArchived ?: false,
    isDeleted = dto.isDeleted ?: false,
    manualUnread = dto.manualUnread ?: false,
    unreadCount = dto.unreadCount ?: 0,
    themeId = dto.themeId?.ifBlank { "classic_home" } ?: "classic_home",
    bubbleColorHex = dto.bubbleColorHex.orEmpty(),
    lastMessagePreview = dto.lastMessagePreview.orEmpty(),
    lastMessageStatus = dto.lastMessageStatus?.ifBlank { "sent" } ?: "sent",
    lastMessageSenderId = dto.lastMessageSenderId.orEmpty(),
    lastMessageAt = dto.lastMessageAt ?: dto.updatedAt,
    isBlocked = dto.isBlocked ?: false,
    allowScreenshot = dto.allowScreenshot ?: true,
    allowOnline = dto.allowOnline ?: true,
    allowTypingIndicators = dto.allowTypingIndicators ?: true,
    allowReadReceipts = dto.allowReadReceipts ?: true,
    allowForward = dto.allowForward ?: true,
    allowCopy = dto.allowCopy ?: true,
    canChangeTheme = dto.canChangeTheme ?: true,
    pinnedMessageId = dto.pinnedMessageId.orEmpty(),
    pinnedMessagePreview = dto.pinnedMessagePreview.orEmpty()
)

internal fun TelefamRepository.decodeMessageRow(row: MessageEntity): MessageModel? = runCatching {
    val body = vault.decryptString(row.bodyEncrypted)
    val meta = if (row.metaEncrypted.isNotBlank()) {
        runCatching { msgMetaAdapter.fromJson(vault.decryptString(row.metaEncrypted)) }.getOrNull()
    } else null
    MessageModel(
        id = row.id,
        conversationId = row.conversationId,
        senderId = row.senderId,
        clientMutationId = row.clientMutationId,
        body = body,
        createdAtMs = row.createdAtMs,
        isPendingSync = row.isPendingSync,
        kind = meta?.kind ?: "text",
        e2eeVersion = meta?.e2eeVersion ?: 3,
        ciphertext = meta?.ciphertext.orEmpty(),
        e2eeHeaderJson = meta?.e2eeHeaderJson.orEmpty(),
        deliveryStatus = meta?.deliveryStatus?.ifBlank { if (row.isPendingSync) "sending" else "sent" }
            ?: if (row.isPendingSync) "sending" else "sent",
        isViewOnce = meta?.isViewOnce ?: false,
        viewOnceTimerSec = meta?.viewOnceTimerSec ?: 0,
        isConsumed = meta?.isConsumed ?: false,
        durationMs = meta?.durationMs ?: 0,
        stickerId = meta?.stickerId.orEmpty(),
        stickerTitle = meta?.stickerTitle.orEmpty(),
        stickerEmoji = meta?.stickerEmoji.orEmpty(),
        animPreset = meta?.animPreset.orEmpty(),
        primaryColor = meta?.primaryColor.orEmpty(),
        secondaryColor = meta?.secondaryColor.orEmpty(),
        accentColor = meta?.accentColor.orEmpty(),
        previewText = meta?.previewText.orEmpty().ifBlank { body },
        replyToMessageId = meta?.replyToMessageId.orEmpty(),
        replyToSenderName = meta?.replyToSenderName.orEmpty(),
        replyToPreview = meta?.replyToPreview.orEmpty(),
        isForwarded = meta?.isForwarded ?: false,
        isEdited = meta?.isEdited ?: false,
        editedAtMs = meta?.editedAtMs ?: 0L,
        reactions = meta?.reactions.orEmpty().map { MessageReactionModel(it.userId, it.emoji) }
    )
}.getOrNull()

internal fun TelefamRepository.encodeMessageEntity(model: MessageModel): MessageEntity {
    val meta = MessageMetaCache(
        kind = model.kind,
        e2eeVersion = model.e2eeVersion,
        ciphertext = model.ciphertext,
        e2eeHeaderJson = model.e2eeHeaderJson,
        deliveryStatus = model.deliveryStatus,
        isViewOnce = model.isViewOnce,
        viewOnceTimerSec = model.viewOnceTimerSec,
        isConsumed = model.isConsumed,
        durationMs = model.durationMs,
        stickerId = model.stickerId,
        stickerTitle = model.stickerTitle,
        stickerEmoji = model.stickerEmoji,
        animPreset = model.animPreset,
        primaryColor = model.primaryColor,
        secondaryColor = model.secondaryColor,
        accentColor = model.accentColor,
        previewText = model.previewText,
        replyToMessageId = model.replyToMessageId,
        replyToSenderName = model.replyToSenderName,
        replyToPreview = model.replyToPreview,
        isForwarded = model.isForwarded,
        isEdited = model.isEdited,
        editedAtMs = model.editedAtMs,
        reactions = model.reactions.map { MessageReactionCache(it.userId, it.emoji) }
    )
    return MessageEntity(
        id = model.id,
        conversationId = model.conversationId,
        senderId = model.senderId,
        clientMutationId = model.clientMutationId,
        bodyEncrypted = vault.encryptString(model.body),
        createdAtMs = model.createdAtMs,
        isPendingSync = model.isPendingSync,
        metaEncrypted = vault.encryptString(msgMetaAdapter.toJson(meta))
    )
}

internal suspend fun TelefamRepository.restoreSignalStateInternal() {
    val raw = dao.getKv("signal_state_json")?.let {
        runCatching { vault.decryptString(it) }.getOrNull()
    }
    signalEngine.loadOrInitialize(raw)
    if (raw.isNullOrBlank()) {
        persistSignalStateInternal()
    }
}

internal suspend fun TelefamRepository.persistSignalStateInternal() {
    val raw = signalEngine.serializeState()
    dao.putKv(EncryptedKvEntity("signal_state_json", vault.encryptString(raw)))
}

internal suspend fun TelefamRepository.uploadLocalE2EEBundleInternal(): Boolean {
    val upload = signalEngine.buildUploadBundlePayload()
    persistSignalStateInternal()
    val dto = E2EEBundleUploadDto(
        identityKey = upload.identityKey,
        signedPrekeyId = upload.signedPrekeyId,
        signedPrekey = upload.signedPrekey,
        signedPrekeySig = upload.signedPrekeySig,
        registrationId = upload.registrationId,
        oneTimePrekeys = upload.oneTimePrekeys.map { OneTimePreKeyUploadDto(it.keyId, it.publicKey) }
    )
    val res = runCatching {
        withAuthedApi { auth -> api.uploadE2EEBundle(auth, dto) }
    }.getOrNull()
    return res?.isSuccessful == true
}

internal suspend fun TelefamRepository.ensurePeerSessionInternal(peerUserId: String) {
    if (peerUserId.isBlank() || signalEngine.hasSession(peerUserId)) return
    val claimed = runCatching {
        withAuthedApi { auth -> api.claimE2EEBundle(auth, peerUserId) }
    }.getOrNull()?.takeIf { it.isSuccessful }?.body() ?: return

    val wire = E2EEBundleClaimed(
        userId = claimed.userId,
        identityKey = claimed.identityKey,
        signedPrekeyId = claimed.signedPrekeyId,
        signedPrekey = claimed.signedPrekey,
        signedPrekeySig = claimed.signedPrekeySig,
        registrationId = claimed.registrationId,
        oneTimePrekeyId = claimed.oneTimePrekeyId,
        oneTimePrekey = claimed.oneTimePrekey
    )
    if (signalEngine.initSessionFromClaimedBundle(peerUserId, wire)) {
        persistSignalStateInternal()
    }
}

private fun E2EEHeaderDto.toWire(): E2EEHeaderWire = E2EEHeaderWire(
    e2eeVersion = e2eeVersion,
    senderIdentityPub = senderIdentityPub,
    ratchetPub = ratchetPub,
    counter = counter,
    prevCounter = prevCounter,
    nonce = nonce,
    ephemeralPub = ephemeralPub,
    prekeyId = prekeyId,
    selfNonce = selfNonce,
    selfCiphertext = selfCiphertext
)

private fun E2EEHeaderWire.toDto(): E2EEHeaderDto = E2EEHeaderDto(
    e2eeVersion = e2eeVersion,
    senderIdentityPub = senderIdentityPub,
    ratchetPub = ratchetPub,
    counter = counter,
    prevCounter = prevCounter,
    nonce = nonce,
    ephemeralPub = ephemeralPub,
    prekeyId = prekeyId,
    selfNonce = selfNonce,
    selfCiphertext = selfCiphertext
)

internal suspend fun TelefamRepository.decodeWireMessageInternal(
    dto: MessageDto,
    myUserId: String,
    peerUserId: String
): MessageModel {
    val ts = dto.createdAtMs ?: dto.createdAt
    var kind = dto.kind?.ifBlank { "text" } ?: "text"
    var body = dto.body
    var preview = dto.previewText.orEmpty()
    var voTimer = dto.viewOnceTimerSec ?: 0
    var stickerId = dto.stickerId.orEmpty()
    var stickerTitle = dto.stickerTitle.orEmpty()
    var stickerEmoji = dto.stickerEmoji.orEmpty()
    var animPreset = dto.animPreset.orEmpty()
    var primaryColor = dto.primaryColor.orEmpty()
    var secondaryColor = dto.secondaryColor.orEmpty()
    var accentColor = dto.accentColor.orEmpty()
    var replyToId = dto.replyToMessageId.orEmpty()
    var replyToSender = dto.replyToSenderName.orEmpty()
    var replyToPrev = dto.replyToPreview.orEmpty()
    var isFwd = dto.isForwarded == true

    if (dto.isConsumed == true) {
        return MessageModel(
            id = dto.id,
            conversationId = dto.conversationId,
            senderId = dto.senderId,
            clientMutationId = dto.clientMutationId,
            body = "Voice note listened & removed",
            createdAtMs = ts,
            isPendingSync = false,
            kind = "voice",
            e2eeVersion = dto.e2eeVersion ?: 3,
            deliveryStatus = dto.deliveryStatus?.ifBlank { "sent" } ?: "sent",
            isViewOnce = true,
            viewOnceTimerSec = voTimer,
            isConsumed = true,
            durationMs = dto.durationMs ?: 0,
            previewText = "Voice note removed",
            replyToMessageId = replyToId,
            replyToSenderName = replyToSender,
            replyToPreview = replyToPrev,
            isForwarded = isFwd,
            reactions = dto.reactions.map { MessageReactionModel(it.userId, it.emoji) }
        )
    }

    val ct = dto.ciphertext.orEmpty()
    val hdr = dto.e2eeHeader
    if ((dto.e2eeVersion ?: 0) >= 3 && ct.isNotEmpty() && hdr != null) {
        val pt = signalEngine.decrypt(
            myUserId = myUserId,
            senderId = dto.senderId,
            peerUserId = peerUserId.ifBlank { dto.senderId },
            convId = dto.conversationId,
            clientMutationId = dto.clientMutationId,
            ciphertextBase64 = ct,
            header = hdr.toWire()
        )
        if (pt != null) {
            persistSignalStateInternal()
            val rawStr = String(pt, Charsets.UTF_8)
            val parsed = runCatching { JSONObject(rawStr) }.getOrNull()
            if (parsed != null) {
                kind = parsed.optString("kind", kind).ifBlank { kind }
                val txt = parsed.optString("text", "")
                if (txt.isNotBlank()) body = txt
                val sid = parsed.optString("sticker_id", "")
                if (sid.isNotBlank()) {
                    stickerId = sid
                    stickerTitle = parsed.optString("title", stickerTitle)
                    stickerEmoji = parsed.optString("emoji", stickerEmoji)
                    animPreset = parsed.optString("anim_preset", animPreset)
                    primaryColor = parsed.optString("primary_color", primaryColor)
                    secondaryColor = parsed.optString("secondary_color", secondaryColor)
                    accentColor = parsed.optString("accent_color", accentColor)
                }
                if (parsed.has("vo_timer")) {
                    voTimer = parsed.optInt("vo_timer", voTimer)
                }
                if (replyToId.isBlank()) replyToId = parsed.optString("reply_to_id", "")
                if (replyToSender.isBlank()) replyToSender = parsed.optString("reply_to_sender", "")
                if (replyToPrev.isBlank()) replyToPrev = parsed.optString("reply_to_preview", "")
                if (!isFwd) isFwd = parsed.optBoolean("is_forwarded", false)
                preview = when (kind) {
                    "sticker", "gif", "clip" -> stickerTitle.ifBlank { "Sticker" }
                    "voice" -> if (dto.isViewOnce == true) "View-once voice note" else "Voice message"
                    else -> txt.ifBlank { body }
                }
            } else {
                body = "Unable to decrypt this message. Check the secure connection."
                preview = body
            }
        } else {
            // Never render the server's body fallback here: for E2EE it is the opaque
            // ciphertext, not a user-readable message. Keep ciphertext only in the
            // dedicated field so it can be retried after the secure session recovers.
            body = "Unable to decrypt this message. Check the secure connection."
            preview = body
        }
    }

    if (preview.isBlank()) {
        preview = when (kind) {
            "sticker", "gif", "clip" -> stickerTitle.ifBlank { body.ifBlank { "Sticker" } }
            "voice" -> if (dto.isViewOnce == true) "View-once voice note" else "Voice message"
            else -> body
        }
    }

    return MessageModel(
        id = dto.id,
        conversationId = dto.conversationId,
        senderId = dto.senderId,
        clientMutationId = dto.clientMutationId,
        body = body,
        createdAtMs = ts,
        isPendingSync = false,
        kind = kind,
        e2eeVersion = dto.e2eeVersion ?: 3,
        ciphertext = ct,
        e2eeHeaderJson = hdr?.let { e2eeHeaderAdapter.toJson(it) }.orEmpty(),
        deliveryStatus = dto.deliveryStatus?.ifBlank { "sent" } ?: "sent",
        isViewOnce = dto.isViewOnce ?: false,
        viewOnceTimerSec = voTimer,
        isConsumed = dto.isConsumed ?: false,
        durationMs = dto.durationMs ?: 0,
        stickerId = stickerId,
        stickerTitle = stickerTitle,
        stickerEmoji = stickerEmoji,
        animPreset = animPreset,
        primaryColor = primaryColor,
        secondaryColor = secondaryColor,
        accentColor = accentColor,
        previewText = preview,
        replyToMessageId = replyToId,
        replyToSenderName = replyToSender,
        replyToPreview = replyToPrev,
        isForwarded = isFwd,
        isEdited = (dto.isEdited == true) || ((dto.editedAt ?: 0L) > 0L),
        editedAtMs = dto.editedAt ?: 0L,
        reactions = dto.reactions.map { MessageReactionModel(it.userId, it.emoji) }
    )
}

internal suspend fun TelefamRepository.openDirectConversationInternal(targetUserId: String): RepoResult<ConversationModel> {
    return try {
        val res = withAuthedApi { auth ->
            api.openDirectConversation(auth, OpenDirectConversationRequest(targetUserId))
        } ?: return RepoResult.Failure(bridge.sanitizeError(401))
        val body = res.body()
        if (res.isSuccessful && body != null) {
            val model = conversationDtoToModel(body)
            dao.upsertConversations(listOf(encodeConversationEntity(model)))
            RepoResult.Success(model)
        } else {
            RepoResult.Failure(bridge.sanitizeError(res.code()))
        }
    } catch (_: Exception) {
        RepoResult.Failure(bridge.sanitizeError(0))
    }
}

internal suspend fun TelefamRepository.fetchMessagesPaginatedInternal(
    conversationId: String,
    peerUserId: String,
    beforeMs: Long? = null,
    kind: String? = null,
    limit: Int = 30
): RepoResult<Pair<List<MessageModel>, Boolean>> {
    val sess = loadEncryptedSession() ?: return RepoResult.Failure(bridge.sanitizeError(401))
    return try {
        val res = withAuthedApi { auth ->
            api.listMessages(
                authHeader = auth,
                conversationId = conversationId,
                sinceMs = 0L,
                beforeMs = beforeMs,
                kind = kind,
                limit = limit
            )
        } ?: return RepoResult.Failure(bridge.sanitizeError(401))
        val body = res.body()
        if (res.isSuccessful && body != null) {
            val decoded = body.messages.map { dto ->
                decodeWireMessageInternal(dto, sess.userId, peerUserId)
            }
            if (kind == null && decoded.isNotEmpty()) {
                dao.upsertMessages(decoded.map { encodeMessageEntity(it) })
            }
            RepoResult.Success(decoded to (body.hasMore == true))
        } else {
            RepoResult.Failure(bridge.sanitizeError(res.code()))
        }
    } catch (_: Exception) {
        RepoResult.Failure(bridge.sanitizeError(0))
    }
}

internal suspend fun TelefamRepository.sendE2EEMessageInternal(
    conversationId: String,
    peerUserId: String,
    body: String,
    kind: String = "text",
    sticker: StickerItemDto? = null,
    replyTo: MessageModel? = null,
    replyToSenderName: String = "",
    queueWhenOffline: Boolean = false
): RepoResult<MessageModel> {
    val sess = loadEncryptedSession() ?: return RepoResult.Failure(bridge.sanitizeError(401))
    val trimmed = body.trim()
    if (peerUserId.isBlank()) return RepoResult.Failure("Secure conversation is unavailable. Reopen the chat and try again.")
    val mutId = UUID.randomUUID().toString()
    val nowMs = System.currentTimeMillis()
    val displayTitle = sticker?.title?.ifBlank { trimmed } ?: trimmed
    val replyId = replyTo?.id.orEmpty()
    val replySender = if (replyId.isNotBlank()) replyToSenderName.ifBlank { "Message" } else ""
    val replyPreview = if (replyId.isNotBlank()) replyTo?.previewText?.ifBlank { replyTo.body }.orEmpty().take(90) else ""

    val optimistic = MessageModel(
        id = mutId,
        conversationId = conversationId,
        senderId = sess.userId,
        clientMutationId = mutId,
        body = displayTitle,
        createdAtMs = nowMs,
        isPendingSync = true,
        kind = sticker?.kind ?: kind,
        deliveryStatus = "sending",
        stickerId = sticker?.id.orEmpty(),
        stickerTitle = sticker?.title.orEmpty(),
        stickerEmoji = sticker?.emoji.orEmpty(),
        animPreset = sticker?.animPreset.orEmpty(),
        primaryColor = sticker?.primaryColor.orEmpty(),
        secondaryColor = sticker?.secondaryColor.orEmpty(),
        accentColor = sticker?.accentColor.orEmpty(),
        previewText = displayTitle,
        replyToMessageId = replyId,
        replyToSenderName = replySender,
        replyToPreview = replyPreview
    )
    suspend fun failSend(message: String): RepoResult<MessageModel> {
        try {
            val failed = optimistic.copy(isPendingSync = false, deliveryStatus = "failed")
            dao.upsertMessages(listOf(encodeMessageEntity(failed)))
            updateLocalConversationMetaInternal(conversationId) { conv ->
                if (conv.lastMessageAt == nowMs && conv.lastMessageSenderId == sess.userId) conv.copy(lastMessageStatus = "failed") else conv
            }
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (_: Exception) {
            // Preserve the send failure even if best-effort local status persistence also fails.
        }
        return RepoResult.Failure(message)
    }

    dao.upsertMessages(listOf(encodeMessageEntity(optimistic)))
    updateLocalConversationMetaInternal(conversationId) { conv ->
        conv.copy(
            lastMessagePreview = displayTitle,
            lastMessageStatus = "sending",
            lastMessageSenderId = sess.userId,
            lastMessageAt = nowMs,
            updatedAtMs = nowMs
        )
    }

    val payloadJson = JSONObject().apply {
        put("v", 3)
        put("kind", sticker?.kind ?: kind)
        put("text", displayTitle)
        if (replyId.isNotBlank()) {
            put("reply_to_id", replyId)
            put("reply_to_sender", replySender)
            put("reply_to_preview", replyPreview)
        }
        if (sticker != null) {
            put("sticker_id", sticker.id)
            put("title", sticker.title)
            put("subtitle", sticker.subtitle)
            put("emoji", sticker.emoji)
            put("anim_preset", sticker.animPreset)
            put("primary_color", sticker.primaryColor)
            put("secondary_color", sticker.secondaryColor)
            put("accent_color", sticker.accentColor)
        }
    }.toString()

    suspend fun queueForRetry(wireRequest: SendE2EEMessageRequest? = null): RepoResult<MessageModel> {
        val queuePayload = JSONObject().apply {
            put("conversation_id", conversationId)
            put("peer_user_id", peerUserId)
            put("client_mutation_id", mutId)
            put("payload_json", payloadJson)
            put("kind", sticker?.kind ?: kind)
            put("preview_hint", displayTitle.take(80))
            put("reply_to_message_id", replyId)
            put("reply_to_sender_name", replySender)
            put("reply_to_preview", replyPreview)
            if (wireRequest != null) put("wire_request", sendE2EEMessageAdapter.toJson(wireRequest))
        }.toString()
        dao.enqueueOutbox(
            OutboxMutationEntity(
                mutationId = mutId,
                actionType = "send_e2ee_message",
                payloadEncrypted = vault.encryptString(queuePayload),
                createdAtMs = nowMs,
                attemptCount = 0
            )
        )
        val queued = optimistic.copy(deliveryStatus = "queued")
        dao.upsertMessages(listOf(encodeMessageEntity(queued)))
        updateLocalConversationMetaInternal(conversationId) { conv ->
            conv.copy(
                lastMessagePreview = displayTitle,
                lastMessageStatus = "queued",
                lastMessageSenderId = sess.userId,
                lastMessageAt = nowMs,
                updatedAtMs = nowMs
            )
        }
        return RepoResult.Success(queued)
    }


    if (queueWhenOffline) return queueForRetry()

    val env = try {
        ensurePeerSessionInternal(peerUserId)
        if (!signalEngine.hasSession(peerUserId)) {
            return failSend("Secure connection to this contact could not be established. Try again.")
        }
        signalEngine.encrypt(
            peerUserId = peerUserId,
            convId = conversationId,
            senderId = sess.userId,
            clientMutationId = mutId,
            plaintext = payloadJson.toByteArray(Charsets.UTF_8)
        ).also { persistSignalStateInternal() }
    } catch (cancelled: CancellationException) {
        throw cancelled
    } catch (error: Exception) {
        if (error is IOException) return queueForRetry()
        return failSend("Secure connection to this contact could not be established. Try again.")
    }
    if (!env.ok) return failSend("This message could not be encrypted. Try again.")

    val request = SendE2EEMessageRequest(
        clientMutationId = mutId,
        kind = sticker?.kind ?: kind,
        e2eeVersion = 3,
        ciphertext = env.ciphertextBase64,
        e2eeHeader = env.header.toDto(),
        compressedEncoding = "tfq9",
        previewHint = displayTitle.take(80),
        replyToMessageId = replyId.takeIf { it.isNotBlank() },
        replyToSenderName = replySender.takeIf { it.isNotBlank() },
        replyToPreview = replyPreview.takeIf { it.isNotBlank() }
    )

    return try {
        val res = withAuthedApi { auth ->
            api.sendE2EEMessage(authHeader = auth, conversationId = conversationId, request = request)
        }
        val sentDto = res?.body()
        if (res != null && res.isSuccessful && sentDto != null) {
            val nextStatus = sentDto.deliveryStatus?.ifBlank { "sent" } ?: "sent"
            val confirmed = optimistic.copy(
                id = sentDto.id,
                isPendingSync = false,
                deliveryStatus = nextStatus
            )
            dao.deleteMessageById(mutId)
            dao.upsertMessages(listOf(encodeMessageEntity(confirmed)))
            updateLocalConversationMetaInternal(conversationId) { conv ->
                conv.copy(
                    lastMessagePreview = displayTitle,
                    lastMessageStatus = nextStatus,
                    lastMessageSenderId = sess.userId,
                    lastMessageAt = nowMs,
                    updatedAtMs = nowMs
                )
            }
            RepoResult.Success(confirmed)
        } else if (res == null || res.code() == 408 || res.code() == 429 || res.code() >= 500) {
            queueForRetry(request)
        } else {
            failSend("Message was rejected by the server (HTTP ${res.code()}).")
        }
    } catch (cancelled: CancellationException) {
        throw cancelled
    } catch (_: Exception) {
        queueForRetry(request)
    }
}

internal suspend fun TelefamRepository.sendVoiceNoteInternal(
    conversationId: String,
    peerUserId: String,
    audioBytes: ByteArray,
    durationMs: Int,
    isViewOnce: Boolean,
    viewOnceTimerSec: Int
): RepoResult<MessageModel> = withContext(Dispatchers.IO) {
    val sess = loadEncryptedSession() ?: return@withContext RepoResult.Failure(bridge.sanitizeError(401))
    val mutId = UUID.randomUUID().toString()
    val nowMs = System.currentTimeMillis()
    val voTimer = if (isViewOnce) viewOnceTimerSec.coerceIn(5, 60) else 0
    val label = if (isViewOnce) "View-once voice note" else "Voice message"

    val optimistic = MessageModel(
        id = mutId,
        conversationId = conversationId,
        senderId = sess.userId,
        clientMutationId = mutId,
        body = label,
        createdAtMs = nowMs,
        isPendingSync = true,
        kind = "voice",
        deliveryStatus = "sending",
        isViewOnce = isViewOnce,
        viewOnceTimerSec = voTimer,
        durationMs = durationMs.coerceAtLeast(1000),
        previewText = label
    )
    dao.upsertMessages(listOf(encodeMessageEntity(optimistic)))
    updateLocalConversationMetaInternal(conversationId) { conv ->
        conv.copy(
            lastMessagePreview = label,
            lastMessageStatus = "sending",
            lastMessageSenderId = sess.userId,
            lastMessageAt = nowMs,
            updatedAtMs = nowMs
        )
    }

    val packedAudio = TelefamSignalEngine.compressAggressive(audioBytes)
    val audioB64 = Base64.encodeToString(packedAudio, Base64.NO_WRAP)
    val metaPayload = JSONObject().apply {
        put("v", 3)
        put("kind", "voice")
        put("text", label)
        put("vo_timer", voTimer)
    }.toString()

    ensurePeerSessionInternal(peerUserId)
    val env = signalEngine.encrypt(
        peerUserId = peerUserId,
        convId = conversationId,
        senderId = sess.userId,
        clientMutationId = mutId,
        plaintext = metaPayload.toByteArray(Charsets.UTF_8)
    )
    persistSignalStateInternal()

    return@withContext try {
        val res = withAuthedApi { auth ->
            api.sendVoiceNote(
                authHeader = auth,
                conversationId = conversationId,
                request = SendVoiceNoteRequest(
                    clientMutationId = mutId,
                    audioBase64 = audioB64,
                    durationMs = durationMs.coerceAtLeast(1000),
                    isViewOnce = isViewOnce,
                    viewOnceTimerSec = voTimer,
                    e2eeVersion = 3,
                    ciphertext = env.ciphertextBase64,
                    e2eeHeader = env.header.toDto()
                )
            )
        }
        val sentDto = res?.body()
        if (res != null && res.isSuccessful && sentDto != null) {
            val nextStatus = sentDto.deliveryStatus?.ifBlank { "sent" } ?: "sent"
            val confirmed = optimistic.copy(
                id = sentDto.id,
                isPendingSync = false,
                deliveryStatus = nextStatus
            )
            dao.deleteMessageById(mutId)
            dao.upsertMessages(listOf(encodeMessageEntity(confirmed)))
            updateLocalConversationMetaInternal(conversationId) { conv ->
                conv.copy(
                    lastMessagePreview = label,
                    lastMessageStatus = nextStatus,
                    lastMessageSenderId = sess.userId,
                    lastMessageAt = nowMs,
                    updatedAtMs = nowMs
                )
            }
            RepoResult.Success(confirmed)
        } else {
            RepoResult.Failure(bridge.sanitizeError(res?.code() ?: 0))
        }
    } catch (_: Exception) {
        RepoResult.Failure(bridge.sanitizeError(0))
    }
}

internal suspend fun TelefamRepository.downloadVoiceNoteInternal(messageId: String): Pair<ByteArray, VoiceDownloadDto>? =
    withContext(Dispatchers.IO) {
        val res = runCatching { withAuthedApi { auth -> api.downloadVoiceNote(auth, messageId) } }.getOrNull()
        val dto = res?.takeIf { it.isSuccessful }?.body() ?: return@withContext null
        val packed = runCatching { Base64.decode(dto.audioBase64, Base64.NO_WRAP) }.getOrNull() ?: return@withContext null
        val raw = TelefamSignalEngine.decompressAggressive(packed)
        raw to dto
    }

internal suspend fun TelefamRepository.consumeViewOnceVoiceInternal(messageId: String): Boolean {
    return runCatching {
        val res = withAuthedApi { auth -> api.consumeViewOnceVoice(auth, messageId) }
        res?.isSuccessful == true
    }.getOrDefault(false)
}

internal suspend fun TelefamRepository.loadCachedStickersInternal(kind: String): List<StickerItemDto> {
    val raw = dao.getKv("stickers_cache_${kind.lowercase()}") ?: return emptyList()
    return runCatching {
        stickerListAdapter.fromJson(vault.decryptString(raw)).orEmpty()
    }.getOrDefault(emptyList())
}

internal suspend fun TelefamRepository.fetchStickersInternal(
    kind: String,
    query: String,
    cursor: String,
    limit: Int = 24
): RepoResult<StickersPageDto> {
    return try {
        val res = withAuthedApi { auth ->
            api.listStickers(auth, kind = kind, query = query.trim(), cursor = cursor, limit = limit)
        } ?: return RepoResult.Failure(bridge.sanitizeError(401))
        val body = res.body()
        if (res.isSuccessful && body != null) {
            if (query.trim().isEmpty() && cursor.isEmpty()) {
                dao.putKv(
                    EncryptedKvEntity(
                        "stickers_cache_${kind.lowercase()}",
                        vault.encryptString(stickerListAdapter.toJson(body.stickers))
                    )
                )
            }
            RepoResult.Success(body)
        } else {
            RepoResult.Failure(bridge.sanitizeError(res.code()))
        }
    } catch (_: Exception) {
        RepoResult.Failure(bridge.sanitizeError(0))
    }
}

internal suspend fun TelefamRepository.flushPendingE2EEMessagesInternal(limit: Int = 25) {
    val session = loadEncryptedSession() ?: return
    restoreSignalStateInternal()
    val entries = dao.peekOutboxByAction("send_e2ee_message", limit)
    for (entry in entries) {
        try {
            val payload = JSONObject(vault.decryptString(entry.payloadEncrypted))
            val conversationId = payload.optString("conversation_id")
            val peerId = payload.optString("peer_user_id")
            val mutId = payload.optString("client_mutation_id", entry.mutationId)
            val kind = payload.optString("kind", "text")
            var wireRequest = payload.optString("wire_request")
            if (conversationId.isBlank() || peerId.isBlank() || mutId.isBlank()) {
                dao.ackOutbox(listOf(entry.mutationId))
                dao.deleteMessageById(entry.mutationId)
                continue
            }
            if (wireRequest.isBlank()) {
                ensurePeerSessionInternal(peerId)
                if (!signalEngine.hasSession(peerId)) {
                    dao.incrementOutboxAttempts(listOf(entry.mutationId))
                    continue
                }
                val plaintext = payload.optString("payload_json").toByteArray(Charsets.UTF_8)
                val env = signalEngine.encrypt(
                    peerUserId = peerId,
                    convId = conversationId,
                    senderId = session.userId,
                    clientMutationId = mutId,
                    plaintext = plaintext
                )
                if (!env.ok) {
                    dao.incrementOutboxAttempts(listOf(entry.mutationId))
                    continue
                }
                persistSignalStateInternal()
                val request = SendE2EEMessageRequest(
                    clientMutationId = mutId,
                    kind = kind,
                    e2eeVersion = 3,
                    ciphertext = env.ciphertextBase64,
                    e2eeHeader = env.header.toDto(),
                    compressedEncoding = "tfq9",
                    previewHint = payload.optString("preview_hint"),
                    replyToMessageId = payload.optString("reply_to_message_id").takeIf { it.isNotBlank() },
                    replyToSenderName = payload.optString("reply_to_sender_name").takeIf { it.isNotBlank() },
                    replyToPreview = payload.optString("reply_to_preview").takeIf { it.isNotBlank() }
                )
                wireRequest = sendE2EEMessageAdapter.toJson(request)
                payload.put("wire_request", wireRequest)
                dao.updateOutboxPayload(entry.mutationId, vault.encryptString(payload.toString()))
            }
            val request = sendE2EEMessageAdapter.fromJson(wireRequest)
            if (request == null) {
                dao.incrementOutboxAttempts(listOf(entry.mutationId))
                continue
            }
            val response = withAuthedApi { auth ->
                api.sendE2EEMessage(auth, conversationId, request)
            }
            val sent = response?.body()
            if (response != null && response.isSuccessful && sent != null) {
                val rows = dao.observeMessages(conversationId).firstOrNull().orEmpty()
                val optimistic = rows.mapNotNull { decodeMessageRow(it) }.firstOrNull { it.clientMutationId == mutId }
                val confirmed = optimistic?.copy(
                    id = sent.id,
                    isPendingSync = false,
                    deliveryStatus = sent.deliveryStatus?.ifBlank { "sent" } ?: "sent"
                )
                dao.deleteMessageById(mutId)
                if (confirmed != null) dao.upsertMessages(listOf(encodeMessageEntity(confirmed)))
                dao.ackOutbox(listOf(entry.mutationId))
                updateLocalConversationMetaInternal(conversationId) { conv ->
                    conv.copy(
                        lastMessageStatus = sent.deliveryStatus?.ifBlank { "sent" } ?: "sent",
                        lastMessageSenderId = session.userId
                    )
                }
            } else {
                dao.incrementOutboxAttempts(listOf(entry.mutationId))
            }
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (_: Exception) {
            dao.incrementOutboxAttempts(listOf(entry.mutationId))
        }
    }
}

internal suspend fun TelefamRepository.ackConversationSeenInternal(conversationId: String, action: String) {
    if (conversationId.isBlank()) return
    if (action == "seen") {
        val privacyAllows = loadCachedPrivacySettings()?.readReceipts != false
        val conversationRows = dao.observeConversations().firstOrNull().orEmpty()
        val conversationAllows = conversationRows.firstOrNull { it.id == conversationId }
            ?.let { decodeConversationRow(it)?.allowReadReceipts } != false
        if (!privacyAllows || !conversationAllows) return
    }
    runCatching {
        withAuthedApi { auth ->
            api.ackConversationSeen(auth, conversationId, ConversationAckRequest(action))
        }
    }
}

internal suspend fun TelefamRepository.registerPushTokenInternal(fcmToken: String) {
    if (fcmToken.isBlank()) return
    runCatching {
        withAuthedApi { auth ->
            api.registerPushToken(auth, PushTokenRequest(platform = "android", fcmToken = fcmToken))
        }
    }
}

internal suspend fun TelefamRepository.updateConversationMemberInternal(
    conversationId: String,
    patch: Map<String, Boolean>
): Boolean {
    return runCatching {
        val res = withAuthedApi { auth -> api.updateConversationMember(auth, conversationId, patch) }
        res?.isSuccessful == true
    }.getOrDefault(false)
}

internal suspend fun TelefamRepository.bulkConversationActionInternal(
    conversationIds: List<String>,
    action: String
): Boolean {
    if (conversationIds.isEmpty()) return false
    return runCatching {
        val res = withAuthedApi { auth ->
            api.bulkConversationAction(auth, BulkConversationActionRequest(conversationIds, action))
        }
        res?.isSuccessful == true
    }.getOrDefault(false)
}

internal suspend fun TelefamRepository.updateConversationThemeInternal(
    conversationId: String,
    themeId: String,
    bubbleColorHex: String
): RepoResult<Unit> {
    return try {
        val res = withAuthedApi { auth ->
            api.updateConversationTheme(
                auth,
                conversationId,
                UpdateConversationThemeRequest(themeId = themeId, bubbleColorHex = bubbleColorHex)
            )
        } ?: return RepoResult.Failure(bridge.sanitizeError(401))
        if (res.isSuccessful) RepoResult.Success(Unit)
        else RepoResult.Failure(bridge.sanitizeError(res.code()))
    } catch (_: Exception) {
        RepoResult.Failure(bridge.sanitizeError(0))
    }
}

internal suspend fun TelefamRepository.reportScreenshotAttemptInternal(conversationId: String) {
    runCatching {
        withAuthedApi { auth -> api.reportScreenshotAttempt(auth, conversationId) }
    }
}

internal suspend fun TelefamRepository.updateLocalConversationMetaInternal(
    conversationId: String,
    transform: (ConversationModel) -> ConversationModel
) {
    val rows = dao.observeConversations().firstOrNull().orEmpty()
    val target = rows.firstOrNull { it.id == conversationId }?.let { decodeConversationRow(it) } ?: return
    dao.upsertConversations(listOf(encodeConversationEntity(transform(target))))
}

internal suspend fun TelefamRepository.updateLocalPeerPresenceInternal(
    peerUserId: String,
    online: Boolean,
    lastSeenMs: Long
) {
    val rows = dao.observeConversations().firstOrNull().orEmpty()
    val updated = rows.mapNotNull { decodeConversationRow(it) }
        .filter { it.peerUserId == peerUserId }
        .map { conv ->
            conv.copy(
                peerOnline = online,
                peerLastSeenMs = if (lastSeenMs > 0L) lastSeenMs else conv.peerLastSeenMs
            )
        }
        .map { encodeConversationEntity(it) }
    if (updated.isNotEmpty()) dao.upsertConversations(updated)
}

internal suspend fun TelefamRepository.markLocalMessagesDeliveryStatusInternal(
    conversationId: String,
    myUserId: String,
    status: String
) {
    val rows = dao.observeMessages(conversationId).firstOrNull().orEmpty()
    fun rank(value: String): Int = when (value.lowercase()) {
        "sent" -> 1
        "delivered" -> 2
        "seen" -> 3
        else -> 0
    }
    val updated = rows.mapNotNull { decodeMessageRow(it) }
        .filter { it.senderId == myUserId && !it.isPendingSync && rank(status) >= rank(it.deliveryStatus) && rank(it.deliveryStatus) > 0 }
        .map { encodeMessageEntity(it.copy(deliveryStatus = status)) }
    if (updated.isNotEmpty()) dao.upsertMessages(updated)
    updateLocalConversationMetaInternal(conversationId) { conv ->
        if (conv.lastMessageSenderId == myUserId && rank(status) >= rank(conv.lastMessageStatus)) {
            conv.copy(lastMessageStatus = status)
        } else conv
    }
}

internal suspend fun TelefamRepository.markLocalMessageViewOnceConsumedInternal(
    conversationId: String,
    messageId: String
) {
    val rows = dao.observeMessages(conversationId).firstOrNull().orEmpty()
    val msg = rows.mapNotNull { decodeMessageRow(it) }.firstOrNull { it.id == messageId } ?: return
    val updated = msg.copy(
        isConsumed = true,
        body = "Voice note listened & removed",
        previewText = "Voice note removed"
    )
    dao.upsertMessages(listOf(encodeMessageEntity(updated)))
}

internal suspend fun TelefamRepository.applyLocalMessageReactionsInternal(
    conversationId: String,
    messageId: String,
    reactions: List<MessageReactionModel>
) {
    val rows = dao.observeMessages(conversationId).firstOrNull().orEmpty()
    val msg = rows.mapNotNull { decodeMessageRow(it) }.firstOrNull { it.id == messageId } ?: return
    dao.upsertMessages(listOf(encodeMessageEntity(msg.copy(reactions = reactions))))
}

internal suspend fun TelefamRepository.applyLocalMessageEditedInternal(
    conversationId: String,
    messageId: String,
    body: String,
    editedAtMs: Long
) {
    val rows = dao.observeMessages(conversationId).firstOrNull().orEmpty()
    val target = rows.mapNotNull { decodeMessageRow(it) }.firstOrNull { it.id == messageId } ?: return
    val updated = target.copy(
        body = body,
        previewText = body,
        isEdited = true,
        editedAtMs = if (editedAtMs > 0L) editedAtMs else System.currentTimeMillis()
    )
    dao.upsertMessages(listOf(encodeMessageEntity(updated)))
    val newest = rows.mapNotNull { decodeMessageRow(it) }.maxByOrNull { it.createdAtMs }
    if (newest?.id == messageId) {
        updateLocalConversationMetaInternal(conversationId) { it.copy(lastMessagePreview = body) }
    }
}

internal suspend fun TelefamRepository.purgeUnsentMessageLocallyInternal(
    conversationId: String,
    messageId: String,
    lastPreview: String? = null,
    lastSenderId: String? = null,
    lastStatus: String? = null,
    lastAtMs: Long? = null
) {
    dao.deleteMessageById(messageId)
    TelefamNotificationHelper.cancelConversationNotification(context, conversationId)
    val remaining = dao.observeMessages(conversationId).firstOrNull().orEmpty()
        .mapNotNull { decodeMessageRow(it) }
        .sortedBy { it.createdAtMs }
    val newest = remaining.lastOrNull()
    updateLocalConversationMetaInternal(conversationId) { conv ->
        val clearedPinId = if (conv.pinnedMessageId == messageId) "" else conv.pinnedMessageId
        val clearedPinPrev = if (conv.pinnedMessageId == messageId) "" else conv.pinnedMessagePreview
        conv.copy(
            pinnedMessageId = clearedPinId,
            pinnedMessagePreview = clearedPinPrev,
            lastMessagePreview = lastPreview ?: newest?.previewText.orEmpty().ifBlank { newest?.body.orEmpty() },
            lastMessageSenderId = lastSenderId ?: newest?.senderId.orEmpty(),
            lastMessageStatus = lastStatus ?: newest?.deliveryStatus.orEmpty(),
            lastMessageAt = lastAtMs ?: newest?.createdAtMs ?: conv.updatedAtMs
        )
    }
}

internal suspend fun TelefamRepository.toggleMessageReactionInternal(
    conversationId: String,
    messageId: String,
    emoji: String
): RepoResult<List<MessageReactionModel>> {
    val sess = loadEncryptedSession() ?: return RepoResult.Failure(bridge.sanitizeError(401))
    val rows = dao.observeMessages(conversationId).firstOrNull().orEmpty()
    val target = rows.mapNotNull { decodeMessageRow(it) }.firstOrNull { it.id == messageId }
    if (target != null) {
        val current = target.reactions.toMutableList()
        val existingIdx = current.indexOfFirst { it.userId == sess.userId }
        if (existingIdx >= 0 && current[existingIdx].emoji == emoji) {
            current.removeAt(existingIdx)
        } else if (existingIdx >= 0) {
            current[existingIdx] = MessageReactionModel(sess.userId, emoji)
        } else {
            current.add(MessageReactionModel(sess.userId, emoji))
        }
        dao.upsertMessages(listOf(encodeMessageEntity(target.copy(reactions = current))))
    }
    suspend fun rollbackReaction() {
        if (target != null) dao.upsertMessages(listOf(encodeMessageEntity(target)))
    }
    return try {
        val res = withAuthedApi { auth ->
            api.toggleMessageReaction(auth, messageId, ToggleReactionRequest(emoji))
        } ?: run {
            rollbackReaction()
            return RepoResult.Failure(bridge.sanitizeError(401))
        }
        val body = res.body()
        if (res.isSuccessful && body != null) {
            val mapped = body.reactions.map { MessageReactionModel(it.userId, it.emoji) }
            applyLocalMessageReactionsInternal(conversationId, messageId, mapped)
            RepoResult.Success(mapped)
        } else {
            rollbackReaction()
            RepoResult.Failure(bridge.sanitizeError(res.code()))
        }
    } catch (_: Exception) {
        rollbackReaction()
        RepoResult.Failure(bridge.sanitizeError(0))
    }
}

internal suspend fun TelefamRepository.editE2EEMessageInternal(
    msg: MessageModel,
    peerUserId: String,
    newBody: String
): RepoResult<MessageModel> {
    val sess = loadEncryptedSession() ?: return RepoResult.Failure(bridge.sanitizeError(401))
    val trimmed = newBody.trim()
    if (trimmed.isEmpty()) return RepoResult.Failure("Message cannot be empty")
    val nowMs = System.currentTimeMillis()
    applyLocalMessageEditedInternal(msg.conversationId, msg.id, trimmed, nowMs)

    val payloadJson = JSONObject().apply {
        put("v", 3)
        put("kind", msg.kind)
        put("text", trimmed)
        if (msg.replyToMessageId.isNotBlank()) {
            put("reply_to_id", msg.replyToMessageId)
            put("reply_to_sender", msg.replyToSenderName)
            put("reply_to_preview", msg.replyToPreview)
        }
    }.toString()

    ensurePeerSessionInternal(peerUserId)
    val env = signalEngine.encrypt(
        peerUserId = peerUserId,
        convId = msg.conversationId,
        senderId = sess.userId,
        clientMutationId = msg.clientMutationId.ifBlank { msg.id },
        plaintext = payloadJson.toByteArray(Charsets.UTF_8)
    )
    persistSignalStateInternal()
    if (!env.ok) return RepoResult.Failure(bridge.sanitizeError(0))

    return try {
        val res = withAuthedApi { auth ->
            api.editMessage(
                auth,
                msg.id,
                EditMessageRequest(
                    body = trimmed,
                    ciphertext = env.ciphertextBase64,
                    isE2EE = true,
                    e2eeVersion = 3,
                    e2eeHeader = env.header.toDto(),
                    previewHint = trimmed.take(80)
                )
            )
        } ?: return RepoResult.Failure(bridge.sanitizeError(401))
        val body = res.body()
        if (res.isSuccessful && body != null) {
            val updated = msg.copy(
                body = trimmed,
                previewText = trimmed,
                ciphertext = env.ciphertextBase64,
                isEdited = true,
                editedAtMs = body.message.editedAt ?: nowMs
            )
            dao.upsertMessages(listOf(encodeMessageEntity(updated)))
            RepoResult.Success(updated)
        } else {
            RepoResult.Failure(bridge.sanitizeError(res.code()))
        }
    } catch (_: Exception) {
        RepoResult.Failure(bridge.sanitizeError(0))
    }
}

internal suspend fun TelefamRepository.deleteMessageScopedInternal(
    msg: MessageModel,
    scope: String
): RepoResult<Unit> {
    val normalized = if (scope.equals("everyone", ignoreCase = true)) "everyone" else "me"
    purgeUnsentMessageLocallyInternal(msg.conversationId, msg.id)
    return try {
        val res = withAuthedApi { auth ->
            api.deleteMessageScoped(auth, msg.id, normalized)
        } ?: run {
            dao.upsertMessages(listOf(encodeMessageEntity(msg)))
            return RepoResult.Failure(bridge.sanitizeError(401))
        }
        val body = res.body()
        if (res.isSuccessful) {
            if (body != null) {
                purgeUnsentMessageLocallyInternal(
                    conversationId = msg.conversationId,
                    messageId = msg.id,
                    lastPreview = body.lastMessagePreview,
                    lastSenderId = body.lastMessageSenderId,
                    lastStatus = body.lastMessageStatus,
                    lastAtMs = body.lastMessageAt
                )
            }
            RepoResult.Success(Unit)
        } else {
            dao.upsertMessages(listOf(encodeMessageEntity(msg)))
            RepoResult.Failure(bridge.sanitizeError(res.code()))
        }
    } catch (_: Exception) {
        dao.upsertMessages(listOf(encodeMessageEntity(msg)))
        RepoResult.Failure(bridge.sanitizeError(0))
    }
}

internal suspend fun TelefamRepository.pinConversationMessageInternal(
    conversationId: String,
    messageId: String,
    preview: String
): RepoResult<Unit> {
    val previous = dao.observeConversations().firstOrNull().orEmpty()
        .mapNotNull { decodeConversationRow(it) }
        .firstOrNull { it.id == conversationId }
    updateLocalConversationMetaInternal(conversationId) {
        it.copy(pinnedMessageId = messageId, pinnedMessagePreview = preview)
    }
    suspend fun rollbackPin() {
        if (previous != null) updateLocalConversationMetaInternal(conversationId) {
            it.copy(pinnedMessageId = previous.pinnedMessageId, pinnedMessagePreview = previous.pinnedMessagePreview)
        }
    }
    return try {
        val res = withAuthedApi { auth ->
            api.pinConversationMessage(auth, conversationId, PinMessageRequest(messageId))
        } ?: run {
            rollbackPin()
            return RepoResult.Failure(bridge.sanitizeError(401))
        }
        val body = res.body()
        if (res.isSuccessful && body != null) {
            updateLocalConversationMetaInternal(conversationId) {
                it.copy(
                    pinnedMessageId = body.pinnedMessageId,
                    pinnedMessagePreview = body.pinnedMessagePreview
                )
            }
            RepoResult.Success(Unit)
        } else {
            rollbackPin()
            RepoResult.Failure(bridge.sanitizeError(res.code()))
        }
    } catch (_: Exception) {
        rollbackPin()
        RepoResult.Failure(bridge.sanitizeError(0))
    }
}

internal suspend fun TelefamRepository.forwardMessageToConversationsInternal(
    sourceMsg: MessageModel,
    targets: List<ConversationModel>
): RepoResult<Int> {
    val sess = loadEncryptedSession() ?: return RepoResult.Failure(bridge.sanitizeError(401))
    if (targets.isEmpty()) return RepoResult.Failure("No conversations selected")
    val payloadRequests = mutableListOf<ForwardTargetRequest>()
    for (target in targets) {
        val mutId = UUID.randomUUID().toString()
        val innerJson = JSONObject().apply {
            put("v", 3)
            put("kind", sourceMsg.kind)
            put("text", sourceMsg.body)
            put("is_forwarded", true)
            if (sourceMsg.stickerId.isNotBlank()) {
                put("sticker_id", sourceMsg.stickerId)
                put("title", sourceMsg.stickerTitle)
                put("emoji", sourceMsg.stickerEmoji)
                put("anim_preset", sourceMsg.animPreset)
                put("primary_color", sourceMsg.primaryColor)
                put("secondary_color", sourceMsg.secondaryColor)
                put("accent_color", sourceMsg.accentColor)
            }
        }.toString()
        ensurePeerSessionInternal(target.peerUserId)
        val env = signalEngine.encrypt(
            peerUserId = target.peerUserId,
            convId = target.id,
            senderId = sess.userId,
            clientMutationId = mutId,
            plaintext = innerJson.toByteArray(Charsets.UTF_8)
        )
        persistSignalStateInternal()
        if (env.ok) {
            payloadRequests += ForwardTargetRequest(
                targetConversationId = target.id,
                clientMutationId = mutId,
                body = sourceMsg.body,
                ciphertext = env.ciphertextBase64,
                kind = sourceMsg.kind,
                isE2EE = true,
                e2eeVersion = 3,
                e2eeHeader = env.header.toDto(),
                previewHint = sourceMsg.previewText.ifBlank { sourceMsg.body }.take(80)
            )
        }
    }
    if (payloadRequests.isEmpty()) return RepoResult.Failure(bridge.sanitizeError(0))
    return try {
        val res = withAuthedApi { auth ->
            api.forwardMessage(auth, sourceMsg.id, ForwardMessagesRequest(payloadRequests))
        } ?: return RepoResult.Failure(bridge.sanitizeError(401))
        val body = res.body()
        if (res.isSuccessful && body != null) {
            for (dto in body.messages) {
                val targetConv = targets.firstOrNull { it.id == dto.conversationId }
                val decoded = decodeWireMessageInternal(dto, sess.userId, targetConv?.peerUserId.orEmpty())
                dao.upsertMessages(listOf(encodeMessageEntity(decoded)))
                updateLocalConversationMetaInternal(dto.conversationId) {
                    it.copy(
                        lastMessagePreview = decoded.previewText.ifBlank { decoded.body },
                        lastMessageStatus = decoded.deliveryStatus,
                        lastMessageSenderId = sess.userId,
                        lastMessageAt = decoded.createdAtMs,
                        updatedAtMs = decoded.createdAtMs
                    )
                }
            }
            RepoResult.Success(body.messages.size)
        } else {
            val msg = if (res.code() == 403) "Forwarding restricted by privacy settings" else bridge.sanitizeError(res.code())
            RepoResult.Failure(msg)
        }
    } catch (_: Exception) {
        RepoResult.Failure(bridge.sanitizeError(0))
    }
}
