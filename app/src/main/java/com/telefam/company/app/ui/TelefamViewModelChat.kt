package com.telefam.company.app.ui

import android.content.Context
import androidx.lifecycle.viewModelScope
import com.telefam.company.app.audio.TelefamChatAudio
import com.telefam.company.app.core.NetworkQuality
import com.telefam.company.app.data.ConversationModel
import com.telefam.company.app.data.MessageModel
import com.telefam.company.app.data.RepoResult
import com.telefam.company.app.network.E2EEHeaderDto
import com.telefam.company.app.network.MessageDto
import com.telefam.company.app.network.StickerItemDto
import com.telefam.company.app.network.TelefamNetworkClient
import com.telefam.company.app.network.TelefamRealtimeClient
import com.telefam.company.app.notifications.TelefamNotificationHelper
import com.telefam.company.app.data.MessageReactionModel
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

data class ChatFeatureUiState(
    val wsConnected: Boolean = false,
    val hasMoreMessages: Boolean = false,
    val isLoadingOlderMessages: Boolean = false,
    val typingConversations: Map<String, Long> = emptyMap(),
    val selectedConversationIds: Set<String> = emptySet(),
    val stickerTab: String = "sticker",
    val stickerSearchQuery: String = "",
    val stickerItems: List<StickerItemDto> = emptyList(),
    val stickerCursor: String = "",
    val stickerHasMore: Boolean = false,
    val isLoadingStickers: Boolean = false,
    val isRecordingVoice: Boolean = false,
    val isPausedVoicePreview: Boolean = false,
    val voiceRecordingMs: Int = 0,
    val voiceViewOnce: Boolean = false,
    val voiceViewOnceTimerSec: Int = 10,
    val playingVoiceMessageId: String? = null,
    val activeViewOnceRemainingSec: Int = 0,
    val mediaFilterItems: List<MessageModel> = emptyList(),
    val isLoadingMediaFilter: Boolean = false,
    val screenshotFlaggedNotice: String? = null,
    val chatToastMessage: String? = null,
    val isAppForeground: Boolean = true,
    val replyingToMessage: MessageModel? = null,
    val replyingToSenderName: String = "",
    val editingMessage: MessageModel? = null,
    val forwardingMessage: MessageModel? = null
)

class ChatViewModelRuntime(appContext: Context) {
    val audio = TelefamChatAudio(appContext)
    var realtime: TelefamRealtimeClient? = null
    var typingExpiryJob: Job? = null
    var voiceRecTickerJob: Job? = null
    var viewOnceTickerJob: Job? = null
    var stickerSearchJob: Job? = null
    var recordedVoiceFile: File? = null
    var playingVoiceFile: File? = null
}

private val messageDtoAdapter by lazy { TelefamNetworkClient.moshi.adapter(MessageDto::class.java) }

fun TelefamViewModel.initChatSubsystem() {
    chatRuntime.realtime = TelefamRealtimeClient(
        onConnectionChange = { connected ->
            _uiState.update { it.copy(chatState = it.chatState.copy(wsConnected = connected)) }
        },
        onEvent = { evType, data ->
            handleRealtimeEvent(evType, data)
        }
    )
    viewModelScope.launch {
        repository.restoreSignalState()
        val cachedStickers = repository.loadCachedStickers("sticker")
        if (cachedStickers.isNotEmpty()) {
            _uiState.update {
                it.copy(chatState = it.chatState.copy(stickerItems = cachedStickers))
            }
        }
    }
}

fun TelefamViewModel.onChatSessionActive() {
    val sess = _uiState.value.session ?: return
    if (!sess.profileCompleted) return
    val wsUrl = TelefamNetworkClient.webSocketUrl(sess.accessToken)
    chatRuntime.realtime?.connect(wsUrl)
    viewModelScope.launch {
        repository.uploadLocalE2EEBundle()
    }
    TelefamNotificationHelper.registerCurrentFcmToken(repository.appContext)
}

fun TelefamViewModel.disconnectChatSubsystem() {
    chatRuntime.realtime?.disconnect()
    chatRuntime.typingExpiryJob?.cancel()
    chatRuntime.voiceRecTickerJob?.cancel()
    chatRuntime.viewOnceTickerJob?.cancel()
    chatRuntime.audio.stopRecording()
    chatRuntime.audio.stopPlayback()
}

fun TelefamViewModel.selectedConversationModel(): ConversationModel? {
    val cid = _uiState.value.selectedConversationId ?: return null
    return conversations.value.firstOrNull { it.id == cid }
}

fun TelefamViewModel.safetyNumberForActiveChat(): String {
    val conv = selectedConversationModel() ?: return ""
    return repository.safetyNumber(conv.peerUserId, conv.peerIdentityPub)
}

fun TelefamViewModel.openDirectChat(targetUserId: String) {
    if (targetUserId.isBlank()) return
    clearOtherProfileStack()
    selectHomeTab(HomeTab.CHATS)
    viewModelScope.launch {
        when (val res = repository.openDirectConversation(targetUserId)) {
            is RepoResult.Success -> selectConversationChat(res.data.id)
            is RepoResult.Failure -> showChatToast(res.userMessage)
        }
    }
}

fun TelefamViewModel.openConversationFromNotification(conversationId: String) {
    if (conversationId.isBlank()) return
    clearOtherProfileStack()
    selectHomeTab(HomeTab.CHATS)
    selectConversationChat(conversationId)
}

fun TelefamViewModel.selectConversationChat(conversationId: String?) {
    val changed = _uiState.value.selectedConversationId != conversationId
    _uiState.update { st ->
        st.copy(
            selectedConversationId = conversationId,
            chatState = st.chatState.copy(
                screenshotFlaggedNotice = null,
                mediaFilterItems = emptyList(),
                hasMoreMessages = if (changed) false else st.chatState.hasMoreMessages,
                replyingToMessage = if (changed) null else st.chatState.replyingToMessage,
                replyingToSenderName = if (changed) "" else st.chatState.replyingToSenderName,
                editingMessage = if (changed) null else st.chatState.editingMessage,
                forwardingMessage = if (changed) null else st.chatState.forwardingMessage
            )
        )
    }
    if (conversationId.isNullOrBlank()) return
    val peerId = conversations.value.firstOrNull { it.id == conversationId }?.peerUserId.orEmpty()
    viewModelScope.launch {
        if (networkQuality.value != NetworkQuality.OFFLINE) {
            when (val res = repository.fetchMessagesPaginated(conversationId, peerId, beforeMs = null, kind = null, limit = 30)) {
                is RepoResult.Success -> {
                    if (_uiState.value.selectedConversationId == conversationId) {
                        _uiState.update {
                            it.copy(chatState = it.chatState.copy(hasMoreMessages = res.data.second))
                        }
                    }
                    repository.ackConversationSeen(conversationId)
                    repository.updateLocalConversationMeta(conversationId) { conv ->
                        conv.copy(unreadCount = 0, manualUnread = false)
                    }
                }
                is RepoResult.Failure -> Unit
            }
        }
    }
}

fun TelefamViewModel.loadOlderChatMessages() {
    val cid = _uiState.value.selectedConversationId ?: return
    val cs = _uiState.value.chatState
    if (cs.isLoadingOlderMessages || !cs.hasMoreMessages) return
    val oldest = messages.value.firstOrNull() ?: return
    val beforeMs = oldest.createdAtMs
    if (beforeMs <= 0L) return

    val peerId = selectedConversationModel()?.peerUserId.orEmpty()
    viewModelScope.launch {
        _uiState.update { it.copy(chatState = it.chatState.copy(isLoadingOlderMessages = true)) }
        when (val res = repository.fetchMessagesPaginated(cid, peerId, beforeMs = beforeMs, kind = null, limit = 30)) {
            is RepoResult.Success -> {
                _uiState.update {
                    it.copy(
                        chatState = it.chatState.copy(
                            isLoadingOlderMessages = false,
                            hasMoreMessages = res.data.second
                        )
                    )
                }
            }
            is RepoResult.Failure -> {
                _uiState.update { it.copy(chatState = it.chatState.copy(isLoadingOlderMessages = false)) }
            }
        }
    }
}

fun TelefamViewModel.sendE2EEMessageChat(body: String, kind: String = "text") {
    val trimmed = body.trim()
    if (trimmed.isEmpty()) return
    val cid = _uiState.value.selectedConversationId ?: return
    val peerId = selectedConversationModel()?.peerUserId.orEmpty()
    val editing = _uiState.value.chatState.editingMessage
    if (editing != null) {
        _uiState.update {
            it.copy(chatState = it.chatState.copy(editingMessage = null))
        }
        chatRuntime.audio.playUiChime("send")
        viewModelScope.launch {
            when (val res = repository.editE2EEMessage(editing, peerId, trimmed)) {
                is RepoResult.Success -> Unit
                is RepoResult.Failure -> showChatToast(res.userMessage)
            }
        }
        return
    }
    val replyTo = _uiState.value.chatState.replyingToMessage
    val replySender = _uiState.value.chatState.replyingToSenderName
    _uiState.update {
        it.copy(chatState = it.chatState.copy(replyingToMessage = null, replyingToSenderName = ""))
    }
    chatRuntime.audio.playUiChime("send")
    viewModelScope.launch {
        when (val res = repository.sendE2EEMessage(
            cid, peerId, trimmed, kind, null, replyTo, replySender,
            queueWhenOffline = networkQuality.value == NetworkQuality.OFFLINE
        )) {
            is RepoResult.Success -> Unit
            is RepoResult.Failure -> showChatToast(res.userMessage)
        }
    }
}

fun TelefamViewModel.sendStickerChat(sticker: StickerItemDto) {
    val cid = _uiState.value.selectedConversationId ?: return
    val peerId = selectedConversationModel()?.peerUserId.orEmpty()
    val replyTo = _uiState.value.chatState.replyingToMessage
    val replySender = _uiState.value.chatState.replyingToSenderName
    _uiState.update {
        it.copy(chatState = it.chatState.copy(replyingToMessage = null, replyingToSenderName = ""))
    }
    chatRuntime.audio.playUiChime("send")
    viewModelScope.launch {
        when (val res = repository.sendE2EEMessage(
            cid, peerId, sticker.title, sticker.kind, sticker, replyTo, replySender,
            queueWhenOffline = networkQuality.value == NetworkQuality.OFFLINE
        )) {
            is RepoResult.Success -> Unit
            is RepoResult.Failure -> showChatToast(res.userMessage)
        }
    }
}

fun TelefamViewModel.startReplyToMessageChat(msg: MessageModel) {
    val myId = _uiState.value.session?.userId.orEmpty()
    val conv = selectedConversationModel()
    val senderLabel = if (msg.senderId == myId) {
        _uiState.value.myProfile?.fullName?.ifBlank { "You" } ?: "You"
    } else {
        conv?.peerFullName?.ifBlank { conv.title } ?: "Peer"
    }
    _uiState.update {
        it.copy(
            chatState = it.chatState.copy(
                replyingToMessage = msg,
                replyingToSenderName = senderLabel,
                editingMessage = null
            )
        )
    }
}

fun TelefamViewModel.cancelReplyMessageChat() {
    _uiState.update {
        it.copy(chatState = it.chatState.copy(replyingToMessage = null, replyingToSenderName = ""))
    }
}

fun TelefamViewModel.startEditMessageChat(msg: MessageModel) {
    _uiState.update {
        it.copy(
            chatState = it.chatState.copy(
                editingMessage = msg,
                replyingToMessage = null,
                replyingToSenderName = ""
            )
        )
    }
}

fun TelefamViewModel.cancelEditMessageChat() {
    _uiState.update {
        it.copy(chatState = it.chatState.copy(editingMessage = null))
    }
}

fun TelefamViewModel.toggleMessageReactionChat(msg: MessageModel, emoji: String) {
    viewModelScope.launch {
        when (val res = repository.toggleMessageReaction(msg.conversationId, msg.id, emoji)) {
            is RepoResult.Success -> Unit
            is RepoResult.Failure -> showChatToast(res.userMessage)
        }
    }
}

fun TelefamViewModel.pinOrUnpinMessageChat(conversationId: String, msg: MessageModel?) {
    val conv = conversations.value.firstOrNull { it.id == conversationId }
    val unpinning = msg == null || conv?.pinnedMessageId == msg.id
    val nextId = if (unpinning) "" else msg!!.id
    val nextPreview = if (unpinning) "" else msg!!.previewText.ifBlank { msg.body }.take(90)
    viewModelScope.launch {
        when (val res = repository.pinConversationMessage(conversationId, nextId, nextPreview)) {
            is RepoResult.Success -> showChatToast(if (unpinning) "Message unpinned" else "Message pinned")
            is RepoResult.Failure -> showChatToast(res.userMessage)
        }
    }
}

fun TelefamViewModel.openForwardPickerChat(msg: MessageModel) {
    _uiState.update { it.copy(chatState = it.chatState.copy(forwardingMessage = msg)) }
}

fun TelefamViewModel.dismissForwardPickerChat() {
    _uiState.update { it.copy(chatState = it.chatState.copy(forwardingMessage = null)) }
}

fun TelefamViewModel.confirmForwardMessageChat(targets: List<ConversationModel>) {
    val source = _uiState.value.chatState.forwardingMessage ?: return
    _uiState.update { it.copy(chatState = it.chatState.copy(forwardingMessage = null)) }
    viewModelScope.launch {
        when (val res = repository.forwardMessageToConversations(source, targets)) {
            is RepoResult.Success -> showChatToast("Forwarded to ${res.data} chat${if (res.data == 1) "" else "s"}")
            is RepoResult.Failure -> showChatToast(res.userMessage)
        }
    }
}

fun TelefamViewModel.deleteMessageScopedChat(msg: MessageModel, scope: String) {
    if (_uiState.value.chatState.replyingToMessage?.id == msg.id) cancelReplyMessageChat()
    if (_uiState.value.chatState.editingMessage?.id == msg.id) cancelEditMessageChat()
    viewModelScope.launch {
        when (val res = repository.deleteMessageScoped(msg, scope)) {
            is RepoResult.Success -> {
                if (scope.equals("everyone", ignoreCase = true)) {
                    showChatToast("Message unsent for everyone")
                }
            }
            is RepoResult.Failure -> showChatToast(res.userMessage)
        }
    }
}

fun TelefamViewModel.sendTypingIndicatorChat(isTyping: Boolean) {
    val cid = _uiState.value.selectedConversationId ?: return
    val cs = _uiState.value.chatState
    if (!cs.wsConnected) return
    if (_uiState.value.privacySettings.typingIndicators.equals("nobody", ignoreCase = true)) return
    chatRuntime.realtime?.sendJson(
        JSONObject().apply {
            put("type", "typing")
            put("conversation_id", cid)
            put("is_typing", isTyping)
        }
    )
}

fun TelefamViewModel.selectStickerTabChat(tab: String) {
    _uiState.update {
        it.copy(
            chatState = it.chatState.copy(
                stickerTab = tab,
                stickerCursor = "",
                stickerHasMore = false
            )
        )
    }
    viewModelScope.launch {
        val cached = repository.loadCachedStickers(tab)
        if (cached.isNotEmpty() && _uiState.value.chatState.stickerTab == tab) {
            _uiState.update { it.copy(chatState = it.chatState.copy(stickerItems = cached)) }
        }
        loadStickersChat(reset = true)
    }
}

fun TelefamViewModel.updateStickerSearchChat(query: String) {
    _uiState.update { it.copy(chatState = it.chatState.copy(stickerSearchQuery = query)) }
    chatRuntime.stickerSearchJob?.cancel()
    chatRuntime.stickerSearchJob = viewModelScope.launch {
        delay(240L)
        loadStickersChat(reset = true)
    }
}

fun TelefamViewModel.loadStickersChat(reset: Boolean) {
    val cs = _uiState.value.chatState
    if (!reset && (cs.isLoadingStickers || !cs.stickerHasMore)) return
    val tabSnap = cs.stickerTab
    val querySnap = cs.stickerSearchQuery
    val cursorSnap = if (reset) "" else cs.stickerCursor
    viewModelScope.launch {
        _uiState.update { it.copy(chatState = it.chatState.copy(isLoadingStickers = true)) }
        when (val res = repository.fetchStickers(tabSnap, querySnap, cursorSnap, 24)) {
            is RepoResult.Success -> {
                if (_uiState.value.chatState.stickerTab == tabSnap &&
                    _uiState.value.chatState.stickerSearchQuery == querySnap
                ) {
                    _uiState.update { st ->
                        val nextList = if (reset) res.data.stickers else {
                            (st.chatState.stickerItems + res.data.stickers).distinctBy { it.id }
                        }
                        st.copy(
                            chatState = st.chatState.copy(
                                stickerItems = nextList,
                                stickerCursor = res.data.nextCursor,
                                stickerHasMore = res.data.hasMore,
                                isLoadingStickers = false
                            )
                        )
                    }
                }
            }
            is RepoResult.Failure -> {
                _uiState.update { it.copy(chatState = it.chatState.copy(isLoadingStickers = false)) }
            }
        }
    }
}

fun TelefamViewModel.toggleVoiceRecordingChat() {
    val cs = _uiState.value.chatState
    if (!cs.isRecordingVoice) {
        val file = chatRuntime.audio.startRecording()
        if (file == null) {
            showChatToast("Microphone unavailable")
            return
        }
        chatRuntime.recordedVoiceFile = file
        chatRuntime.audio.playUiChime("record_start")
        _uiState.update {
            it.copy(
                chatState = it.chatState.copy(
                    isRecordingVoice = true,
                    isPausedVoicePreview = false,
                    voiceRecordingMs = 0
                )
            )
        }
        chatRuntime.voiceRecTickerJob?.cancel()
        chatRuntime.voiceRecTickerJob = viewModelScope.launch {
            while (_uiState.value.chatState.isRecordingVoice && !_uiState.value.chatState.isPausedVoicePreview) {
                delay(100L)
                _uiState.update { st ->
                    if (st.chatState.isRecordingVoice && !st.chatState.isPausedVoicePreview) {
                        st.copy(chatState = st.chatState.copy(voiceRecordingMs = st.chatState.voiceRecordingMs + 100))
                    } else st
                }
            }
        }
    } else if (!cs.isPausedVoicePreview) {
        chatRuntime.voiceRecTickerJob?.cancel()
        chatRuntime.recordedVoiceFile = chatRuntime.audio.pauseAndFinalizeRecording()
        _uiState.update { it.copy(chatState = it.chatState.copy(isPausedVoicePreview = true)) }
    } else {
        toggleVoicePreviewPlayChat()
    }
}

fun TelefamViewModel.toggleVoicePreviewPlayChat() {
    val file = chatRuntime.recordedVoiceFile ?: return
    if (!file.exists()) return
    if (chatRuntime.audio.isPlaying()) {
        chatRuntime.audio.pausePlayback()
    } else {
        chatRuntime.audio.playFile(file)
    }
}

fun TelefamViewModel.cancelVoiceRecordingChat() {
    chatRuntime.voiceRecTickerJob?.cancel()
    chatRuntime.audio.stopPlayback()
    chatRuntime.audio.stopRecording()
    chatRuntime.recordedVoiceFile = null
    _uiState.update {
        it.copy(
            chatState = it.chatState.copy(
                isRecordingVoice = false,
                isPausedVoicePreview = false,
                voiceRecordingMs = 0,
                voiceViewOnce = false
            )
        )
    }
}

fun TelefamViewModel.toggleVoiceViewOnceChat() {
    _uiState.update { st ->
        st.copy(chatState = st.chatState.copy(voiceViewOnce = !st.chatState.voiceViewOnce))
    }
}

fun TelefamViewModel.cycleVoiceViewOnceTimerChat() {
    _uiState.update { st ->
        val next = when (st.chatState.voiceViewOnceTimerSec) {
            5 -> 10
            10 -> 30
            else -> 5
        }
        st.copy(chatState = st.chatState.copy(voiceViewOnceTimerSec = next))
    }
}

fun TelefamViewModel.sendRecordedVoiceNoteChat() {
    val cid = _uiState.value.selectedConversationId ?: return
    val peerId = selectedConversationModel()?.peerUserId.orEmpty()
    val cs = _uiState.value.chatState
    if (cs.isRecordingVoice && !cs.isPausedVoicePreview) {
        chatRuntime.recordedVoiceFile = chatRuntime.audio.pauseAndFinalizeRecording()
    }
    val file = chatRuntime.recordedVoiceFile
    val audioBytes = runCatching { file?.takeIf { it.exists() }?.readBytes() }.getOrNull()
        ?.takeIf { it.isNotEmpty() }
        ?: "RIFF\u0024\u0000\u0000\u0000WAVEfmt ".toByteArray()
    val durMs = cs.voiceRecordingMs.coerceAtLeast(1000)
    val vo = cs.voiceViewOnce
    val voTimer = if (vo) cs.voiceViewOnceTimerSec else 0

    cancelVoiceRecordingChat()
    chatRuntime.audio.playUiChime("send")

    viewModelScope.launch {
        val res = repository.sendVoiceNote(cid, peerId, audioBytes, durMs, vo, voTimer)
        if (res is RepoResult.Failure) {
            showChatToast(res.userMessage)
        }
    }
}

fun TelefamViewModel.playMessageVoiceChat(msg: MessageModel) {
    val myId = _uiState.value.session?.userId.orEmpty()
    val isOutgoing = msg.senderId == myId
    if (msg.isViewOnce && isOutgoing) {
        showChatToast("Only the receiver can open view-once voice notes")
        return
    }
    if (msg.isConsumed) {
        showChatToast("Voice note listened & removed")
        return
    }
    if (_uiState.value.chatState.playingVoiceMessageId == msg.id) {
        stopActiveVoicePlayback()
        return
    }

    viewModelScope.launch {
        val dl = repository.downloadVoiceNote(msg.id)
        if (dl == null) {
            showChatToast("Voice note unavailable")
            return@launch
        }
        val tmp = File(repository.appContext.cacheDir, "tf_play_${msg.id}.m4a")
        runCatching { tmp.writeBytes(dl.first) }
        chatRuntime.playingVoiceFile = tmp
        chatRuntime.audio.playFile(tmp) {
            if (!msg.isViewOnce) {
                _uiState.update { it.copy(chatState = it.chatState.copy(playingVoiceMessageId = null)) }
            }
        }
        _uiState.update {
            it.copy(
                chatState = it.chatState.copy(
                    playingVoiceMessageId = msg.id,
                    activeViewOnceRemainingSec = if (msg.isViewOnce) (msg.viewOnceTimerSec.takeIf { s -> s > 0 } ?: 10) else 0
                )
            )
        }

        if (msg.isViewOnce) {
            chatRuntime.viewOnceTickerJob?.cancel()
            chatRuntime.viewOnceTickerJob = viewModelScope.launch {
                while ((_uiState.value.chatState.activeViewOnceRemainingSec) > 1 &&
                    _uiState.value.chatState.playingVoiceMessageId == msg.id
                ) {
                    delay(1000L)
                    _uiState.update { st ->
                        st.copy(
                            chatState = st.chatState.copy(
                                activeViewOnceRemainingSec = (st.chatState.activeViewOnceRemainingSec - 1).coerceAtLeast(0)
                            )
                        )
                    }
                }
                if (_uiState.value.chatState.playingVoiceMessageId == msg.id) {
                    stopActiveVoicePlayback()
                    repository.consumeViewOnceVoice(msg.id)
                    repository.markLocalMessageViewOnceConsumed(msg.conversationId, msg.id)
                }
            }
        }
    }
}

private fun TelefamViewModel.stopActiveVoicePlayback() {
    chatRuntime.viewOnceTickerJob?.cancel()
    chatRuntime.audio.stopPlayback()
    runCatching { chatRuntime.playingVoiceFile?.delete() }
    chatRuntime.playingVoiceFile = null
    _uiState.update {
        it.copy(
            chatState = it.chatState.copy(
                playingVoiceMessageId = null,
                activeViewOnceRemainingSec = 0
            )
        )
    }
}

fun TelefamViewModel.performConversationMemberActionChat(convId: String, action: String, value: Boolean) {
    val patchKey = when (action) {
        "pin" -> "pinned"
        "mute" -> "muted"
        "archive" -> "archived"
        "delete" -> "deleted"
        "unread" -> "manual_unread"
        else -> return
    }
    viewModelScope.launch {
        repository.updateLocalConversationMeta(convId) { conv ->
            when (action) {
                "pin" -> conv.copy(isPinned = value)
                "mute" -> conv.copy(isMuted = value)
                "archive" -> conv.copy(isArchived = value)
                "delete" -> conv.copy(isDeleted = value)
                "unread" -> conv.copy(
                    manualUnread = value,
                    unreadCount = if (value) maxOf(1, conv.unreadCount) else 0
                )
                else -> conv
            }
        }
        if ((action == "archive" || action == "delete") && value && _uiState.value.selectedConversationId == convId) {
            _uiState.update { it.copy(selectedConversationId = null) }
        }
        repository.updateConversationMember(convId, mapOf(patchKey to value))
    }
}

fun TelefamViewModel.toggleMarkConversationChat(convId: String) {
    _uiState.update { st ->
        val set = st.chatState.selectedConversationIds.toMutableSet()
        if (set.contains(convId)) set.remove(convId) else set.add(convId)
        st.copy(chatState = st.chatState.copy(selectedConversationIds = set))
    }
}

fun TelefamViewModel.clearMarkedConversationsChat() {
    _uiState.update { it.copy(chatState = it.chatState.copy(selectedConversationIds = emptySet())) }
}

fun TelefamViewModel.performBulkConversationActionChat(action: String) {
    val ids = _uiState.value.chatState.selectedConversationIds.toList()
    if (ids.isEmpty()) return
    viewModelScope.launch {
        for (cid in ids) {
            repository.updateLocalConversationMeta(cid) { conv ->
                when (action) {
                    "archive" -> conv.copy(isArchived = true)
                    "delete" -> conv.copy(isDeleted = true)
                    else -> conv
                }
            }
        }
        if (_uiState.value.selectedConversationId in ids) {
            _uiState.update { it.copy(selectedConversationId = null) }
        }
        clearMarkedConversationsChat()
        repository.bulkConversationAction(ids, action)
    }
}

fun TelefamViewModel.updateConversationThemeChat(
    conversationId: String,
    themeId: String,
    bubbleColorHex: String
) {
    viewModelScope.launch {
        when (val res = repository.updateConversationTheme(conversationId, themeId, bubbleColorHex)) {
            is RepoResult.Success -> {
                repository.updateLocalConversationMeta(conversationId) { conv ->
                    conv.copy(themeId = themeId, bubbleColorHex = bubbleColorHex)
                }
                showChatToast("Theme updated")
            }
            is RepoResult.Failure -> {
                showChatToast("Theme change restricted by privacy settings")
            }
        }
    }
}

fun TelefamViewModel.loadMediaLinksDocsChat(kind: String) {
    val cid = _uiState.value.selectedConversationId ?: return
    val peerId = selectedConversationModel()?.peerUserId.orEmpty()
    viewModelScope.launch {
        _uiState.update { it.copy(chatState = it.chatState.copy(isLoadingMediaFilter = true)) }
        when (val res = repository.fetchMessagesPaginated(cid, peerId, beforeMs = null, kind = kind, limit = 40)) {
            is RepoResult.Success -> {
                _uiState.update {
                    it.copy(
                        chatState = it.chatState.copy(
                            mediaFilterItems = res.data.first,
                            isLoadingMediaFilter = false
                        )
                    )
                }
            }
            is RepoResult.Failure -> {
                _uiState.update { it.copy(chatState = it.chatState.copy(isLoadingMediaFilter = false)) }
            }
        }
    }
}

fun TelefamViewModel.flagScreenshotAttemptChat() {
    val cid = _uiState.value.selectedConversationId ?: return
    _uiState.update { it.copy(chatState = it.chatState.copy(screenshotFlaggedNotice = "Screenshot flagged")) }
    viewModelScope.launch {
        repository.reportScreenshotAttempt(cid)
    }
}

fun TelefamViewModel.showChatToast(msg: String) {
    _uiState.update { it.copy(chatState = it.chatState.copy(chatToastMessage = msg)) }
}

fun TelefamViewModel.clearChatToast() {
    _uiState.update { it.copy(chatState = it.chatState.copy(chatToastMessage = null)) }
}

private fun TelefamViewModel.handleRealtimeEvent(evType: String, data: JSONObject) {
    val myUserId = _uiState.value.session?.userId.orEmpty()
    when (evType) {
        "message.new" -> {
            val dto = runCatching { messageDtoAdapter.fromJson(data.toString()) }.getOrNull() ?: return
            val cid = dto.conversationId
            val conv = conversations.value.firstOrNull { it.id == cid }
            val peerId = if (dto.senderId == myUserId) (conv?.peerUserId ?: dto.senderId) else dto.senderId
            viewModelScope.launch {
                val decoded = repository.decodeRealtimeMessage(dto, myUserId, peerId)
                if (decoded.clientMutationId.isNotBlank()) {
                    repository.dao.deleteMessageById(decoded.clientMutationId)
                }
                repository.upsertMessageModel(decoded)
                val isSelected = _uiState.value.selectedConversationId == cid &&
                    _uiState.value.activeTab == HomeTab.CHATS &&
                    _uiState.value.chatState.isAppForeground
                if (decoded.senderId != myUserId) {
                    if (isSelected) {
                        chatRuntime.audio.playUiChime("receive")
                        repository.ackConversationSeen(cid)
                    } else {
                        repository.ackConversationDelivered(cid)
                        TelefamNotificationHelper.showChatNotification(
                            context = repository.appContext,
                            conversationId = cid,
                            peerUserId = peerId,
                            title = conv?.title ?: "Telefam",
                            preview = decoded.previewText.ifBlank { decoded.body }
                        )
                    }
                }
                repository.updateLocalConversationMeta(cid) { existing ->
                    existing.copy(
                        lastMessagePreview = decoded.previewText.ifBlank { decoded.body },
                        lastMessageStatus = decoded.deliveryStatus,
                        lastMessageSenderId = decoded.senderId,
                        lastMessageAt = decoded.createdAtMs,
                        updatedAtMs = maxOf(existing.updatedAtMs, decoded.createdAtMs),
                        unreadCount = if (!isSelected && decoded.senderId != myUserId) existing.unreadCount + 1 else 0
                    )
                }
            }
        }
        "message.delivered", "message.seen", "message.status" -> {
            val cid = data.optString("conversation_id", "")
            val status = when (evType) {
                "message.seen" -> "seen"
                "message.delivered" -> "delivered"
                else -> data.optString("status", "sent")
            }
            if (cid.isNotBlank() && myUserId.isNotBlank()) {
                viewModelScope.launch {
                    repository.markLocalMessagesDeliveryStatus(cid, myUserId, status)
                }
            }
        }
        "typing" -> {
            val cid = data.optString("conversation_id", "")
            val uid = data.optString("user_id", "")
            if (uid != myUserId && cid.isNotBlank()) {
                val isTyping = data.optBoolean("is_typing", false)
                _uiState.update { st ->
                    val map = st.chatState.typingConversations.toMutableMap()
                    if (isTyping) map[cid] = System.currentTimeMillis() else map.remove(cid)
                    st.copy(chatState = st.chatState.copy(typingConversations = map))
                }
                if (isTyping) startTypingExpiryTicker()
            }
        }
        "presence" -> {
            val uid = data.optString("user_id", "")
            val online = data.optBoolean("online", false)
            val lastMs = data.optLong("last_seen_ms", 0L)
            if (uid.isNotBlank()) {
                viewModelScope.launch {
                    repository.updateLocalPeerPresence(uid, online, lastMs)
                }
            }
        }
        "privacy.updated" -> {
            refreshPrivacySettings()
            val cid = _uiState.value.selectedConversationId
            if (cid != null) {
                viewModelScope.launch {
                    repository.syncPendingAndRefresh(networkQuality.value, cid)
                }
            }
        }
        "conversation.theme" -> {
            val cid = data.optString("conversation_id", "")
            val th = data.optString("theme_id", "")
            val hex = data.optString("bubble_color_hex", "")
            if (cid.isNotBlank()) {
                viewModelScope.launch {
                    repository.updateLocalConversationMeta(cid) {
                        it.copy(
                            themeId = th.ifBlank { it.themeId },
                            bubbleColorHex = hex
                        )
                    }
                }
            }
        }
        "message.view_once_consumed" -> {
            val cid = data.optString("conversation_id", _uiState.value.selectedConversationId.orEmpty())
            val mid = data.optString("message_id", "")
            if (mid.isNotBlank() && cid.isNotBlank()) {
                viewModelScope.launch {
                    repository.markLocalMessageViewOnceConsumed(cid, mid)
                }
            }
        }
        "screenshot.flagged" -> {
            val cid = data.optString("conversation_id", "")
            if (cid == _uiState.value.selectedConversationId) {
                _uiState.update { it.copy(chatState = it.chatState.copy(screenshotFlaggedNotice = "Screenshot flagged")) }
            }
        }
        "message.reaction" -> {
            val cid = data.optString("conversation_id", "")
            val mid = data.optString("message_id", "")
            val arr = data.optJSONArray("reactions") ?: JSONArray()
            val list = mutableListOf<MessageReactionModel>()
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                val uId = obj.optString("user_id", "")
                val em = obj.optString("emoji", "")
                if (uId.isNotBlank() && em.isNotBlank()) {
                    list += MessageReactionModel(uId, em)
                }
            }
            if (cid.isNotBlank() && mid.isNotBlank()) {
                viewModelScope.launch {
                    repository.applyLocalMessageReactions(cid, mid, list)
                }
            }
        }
        "message.edited" -> {
            val dto = runCatching { messageDtoAdapter.fromJson(data.toString()) }.getOrNull() ?: return
            val cid = dto.conversationId
            val conv = conversations.value.firstOrNull { it.id == cid }
            val peerId = if (dto.senderId == myUserId) (conv?.peerUserId ?: dto.senderId) else dto.senderId
            viewModelScope.launch {
                val decoded = repository.decodeRealtimeMessage(dto, myUserId, peerId)
                repository.applyLocalMessageEdited(cid, decoded.id, decoded.body, decoded.editedAtMs)
            }
        }
        "message.unsent", "message.deleted_for_me" -> {
            val cid = data.optString("conversation_id", "")
            val mid = data.optString("message_id", "")
            if (cid.isNotBlank() && mid.isNotBlank()) {
                if (_uiState.value.chatState.replyingToMessage?.id == mid) cancelReplyMessageChat()
                if (_uiState.value.chatState.editingMessage?.id == mid) cancelEditMessageChat()
                val lastPrev = if (data.has("last_message_preview")) data.optString("last_message_preview", "") else null
                val lastSender = if (data.has("last_message_sender_id")) data.optString("last_message_sender_id", "") else null
                val lastStatus = if (data.has("last_message_status")) data.optString("last_message_status", "") else null
                val lastAt = if (data.has("last_message_at")) data.optLong("last_message_at", 0L) else null
                viewModelScope.launch {
                    repository.purgeUnsentMessageLocally(cid, mid, lastPrev, lastSender, lastStatus, lastAt)
                }
            }
        }
        "conversation.pinned" -> {
            val cid = data.optString("conversation_id", "")
            val pinId = data.optString("pinned_message_id", "")
            val pinPrev = data.optString("pinned_message_preview", "")
            if (cid.isNotBlank()) {
                viewModelScope.launch {
                    repository.updateLocalConversationMeta(cid) {
                        it.copy(pinnedMessageId = pinId, pinnedMessagePreview = pinPrev)
                    }
                }
            }
        }
    }
}

private fun TelefamViewModel.startTypingExpiryTicker() {
    if (chatRuntime.typingExpiryJob?.isActive == true) return
    chatRuntime.typingExpiryJob = viewModelScope.launch {
        while (true) {
            delay(1200L)
            val now = System.currentTimeMillis()
            var emptyAfter = false
            _uiState.update { st ->
                val filtered = st.chatState.typingConversations.filterValues { now - it <= 5000L }
                emptyAfter = filtered.isEmpty()
                st.copy(chatState = st.chatState.copy(typingConversations = filtered))
            }
            if (emptyAfter) break
        }
    }
}

fun TelefamViewModel.toggleBlockPeerInChat(conv: ConversationModel) {
    val peerId = conv.peerUserId
    if (peerId.isBlank()) return
    val nextBlocked = !conv.isBlocked
    viewModelScope.launch {
        when (val res = repository.setUserBlocked(peerId, nextBlocked)) {
            is RepoResult.Success -> {
                repository.updateLocalConversationMeta(conv.id) { it.copy(isBlocked = res.data) }
                feedController.refreshSafetyPreferences()
                showChatToast(if (res.data) "User blocked" else "User unblocked")
            }
            is RepoResult.Failure -> showChatToast(res.userMessage)
        }
    }
}

fun TelefamViewModel.openReportPeerInChat(peerUserId: String) {
    val targetId = peerUserId.trim()
    if (targetId.isBlank()) return
    openUserProfile(targetId)
    _uiState.update { st ->
        st.copy(
            otherProfile = st.otherProfile.copy(
                reportSheet = UserReportSheetState(
                    isOpen = true,
                    targetUserId = targetId,
                    step = 1
                )
            )
        )
    }
}

