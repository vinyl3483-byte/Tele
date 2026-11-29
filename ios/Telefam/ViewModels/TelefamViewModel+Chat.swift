import Foundation
import SwiftUI
import AVFoundation
import UIKit
import UserNotifications

extension TelefamViewModel {
    var selectedConversation: ConversationItem? {
        guard let cid = selectedConversationId else { return nil }
        return conversations.first(where: { $0.id == cid })
    }

    var isSelectedPeerTyping: Bool {
        guard let conv = selectedConversation,
              conv.allow_typing_indicators != false,
              privacySettings.typing_indicators.lowercased() != "nobody" else {
            return false
        }
        return typingConversations[conv.id] != nil
    }

    var isScreenshotRestricted: Bool {
        if privacySettings.who_can_screenshot.lowercased() == "nobody" { return true }
        return selectedConversation?.allow_screenshot == false
    }

    var currentSafetyNumber: String {
        guard let conv = selectedConversation,
              let peerId = conv.peer_user_id,
              let peerIk = conv.peer_identity_pub else { return "" }
        return signalEngine.safetyNumber(peerUserId: peerId, peerIdentityPubB64: peerIk)
    }

    func setupChatSubsystem() {
        restoreStickersCache(kind: "sticker")
        realtime.onConnectionChange = { [weak self] ok in
            self?.wsConnected = ok
        }
        realtime.onEvent = { [weak self] evType, data in
            self?.handleRealtimeEvent(evType: evType, data: data)
        }
        screenshotObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.userDidTakeScreenshotNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.flagScreenshotAttempt()
            }
        }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        registerNotificationCategories()
    }

    private func registerNotificationCategories() {
        let replyAction = UNTextInputNotificationAction(
            identifier: "TELEFAM_REPLY_ACTION",
            title: "Reply",
            options: [],
            textInputButtonTitle: "Send",
            textInputPlaceholder: "Reply..."
        )
        let readAction = UNNotificationAction(
            identifier: "TELEFAM_MARK_READ_ACTION",
            title: "Mark as Read",
            options: []
        )
        let cat = UNNotificationCategory(
            identifier: "TELEFAM_CHAT_MESSAGE",
            actions: [replyAction, readAction],
            intentIdentifiers: [],
            options: []
        )
        UNUserNotificationCenter.current().setNotificationCategories([cat])
    }

    func persistSignalStateFromEngine() {
        if let raw = signalEngine.serializeState() {
            let _ = core.vaultPut(key: "signal_state_json", data: raw)
        }
    }

    func restoreSignalStateFromVault() {
        let raw = core.vaultGet(key: "signal_state_json")
        signalEngine.loadOrInitialize(from: raw)
        if raw == nil {
            persistSignalStateFromEngine()
        }
    }

    func uploadLocalE2EEBundle() async {
        guard let payload = signalEngine.buildUploadBundlePayload() else { return }
        persistSignalStateFromEngine()
        if let _ = try? await withAuthedRetry({ tok in
            try await self.api.uploadE2EEBundle(token: tok, payload: payload)
        }) {
            e2eeBundleUploaded = true
        }
    }

    func connectRealtimeWebSocket() {
        guard let tok = session?.access_token, let url = api.webSocketURL(token: tok) else { return }
        realtime.connect(url: url)
    }

    func disconnectRealtimeWebSocket() {
        realtime.disconnect()
        typingExpiryTimer?.invalidate()
        typingExpiryTimer = nil
    }

    private func handleRealtimeEvent(evType: String, data: [String: Any]) {
        switch evType {
        case "message.new":
            if let jsonData = try? JSONSerialization.data(withJSONObject: data),
               var item = try? JSONDecoder().decode(ChatMessageItem.self, from: jsonData) {
                let cid = item.conversation_id
                let peerId = (item.sender_id == session?.user_id)
                    ? (conversations.first(where: { $0.id == cid })?.peer_user_id ?? item.sender_id)
                    : item.sender_id
                item = decodeChatMessage(item, peerId: peerId)
                if cid == selectedConversationId {
                    if let idx = messages.firstIndex(where: { $0.id == item.id || (!item.client_mutation_id.isEmpty && $0.client_mutation_id == item.client_mutation_id) }) {
                        messages[idx] = item
                    } else {
                        messages.append(item)
                        if item.sender_id != session?.user_id {
                            playUiChime("receive")
                            Task { await ackConversationSeen(cid) }
                        }
                    }
                } else if item.sender_id != session?.user_id {
                    triggerLocalChatNotification(
                        convId: cid,
                        messageId: item.id,
                        title: conversations.first(where: { $0.id == cid })?.title ?? "Telefam",
                        body: item.preview_text ?? item.body
                    )
                }
                if let cIdx = conversations.firstIndex(where: { $0.id == cid }) {
                    conversations[cIdx].last_message_preview = item.preview_text ?? item.body
                    conversations[cIdx].last_message_status = item.delivery_status ?? "sent"
                    conversations[cIdx].last_message_sender_id = item.sender_id
                    conversations[cIdx].last_message_at = item.created_at_ms ?? item.created_at
                    if cid != selectedConversationId && item.sender_id != session?.user_id {
                        conversations[cIdx].unread_count = (conversations[cIdx].unread_count ?? 0) + 1
                    }
                }
            }
        case "message.delivered", "message.seen", "message.status":
            let cid = data["conversation_id"] as? String ?? ""
            let nextStatus = evType == "message.seen" ? "seen" : (evType == "message.delivered" ? "delivered" : (data["status"] as? String ?? "sent"))
            if cid == selectedConversationId {
                for i in messages.indices where messages[i].sender_id == session?.user_id && messages[i].delivery_status != "seen" {
                    messages[i].delivery_status = nextStatus
                }
            }
            if let idx = conversations.firstIndex(where: { $0.id == cid && $0.last_message_sender_id == session?.user_id }) {
                conversations[idx].last_message_status = nextStatus
            }
        case "typing":
            let cid = data["conversation_id"] as? String ?? ""
            let uid = data["user_id"] as? String ?? ""
            if uid != session?.user_id {
                let isTyping = data["is_typing"] as? Bool ?? false
                if isTyping {
                    typingConversations[cid] = Int64(Date().timeIntervalSince1970 * 1000)
                    startTypingExpiryTimer()
                } else {
                    typingConversations.removeValue(forKey: cid)
                }
            }
        case "presence":
            let uid = data["user_id"] as? String ?? ""
            let online = data["online"] as? Bool ?? false
            let lastMs = data["last_seen_ms"] as? Int64 ?? 0
            for idx in conversations.indices where conversations[idx].peer_user_id == uid {
                conversations[idx].peer_online = online
                if lastMs > 0 { conversations[idx].peer_last_seen_ms = lastMs }
            }
        case "privacy.updated":
            Task {
                await refreshPrivacySettings()
                if let cid = selectedConversationId {
                    await selectConversation(cid)
                }
            }
        case "conversation.theme":
            let cid = data["conversation_id"] as? String ?? ""
            let th = data["theme_id"] as? String ?? ""
            let hex = data["bubble_color_hex"] as? String ?? ""
            if let idx = conversations.firstIndex(where: { $0.id == cid }) {
                conversations[idx].theme_id = th
                conversations[idx].bubble_color_hex = hex
            }
        case "message.view_once_consumed":
            let mid = data["message_id"] as? String ?? ""
            if let idx = messages.firstIndex(where: { $0.id == mid }) {
                messages[idx].is_consumed = true
                messages[idx].body = "Voice note listened & removed"
            }
        case "screenshot.flagged":
            let cid = data["conversation_id"] as? String ?? ""
            if cid == selectedConversationId {
                screenshotFlaggedNotice = "Screenshot flagged"
            }
        case "message.reaction":
            let cid = data["conversation_id"] as? String ?? ""
            let mid = data["message_id"] as? String ?? ""
            if let rawReactions = data["reactions"],
               let rData = try? JSONSerialization.data(withJSONObject: rawReactions),
               let parsed = try? JSONDecoder().decode([MessageReactionItemIOS].self, from: rData),
               cid == selectedConversationId,
               let idx = messages.firstIndex(where: { $0.id == mid }) {
                messages[idx].reactions = parsed
                persistCachedMessages(conversationId: cid, items: messages)
            }
        case "message.edited":
            let msgObj = (data["message"] as? [String: Any]) ?? data
            if let jsonData = try? JSONSerialization.data(withJSONObject: msgObj),
               var item = try? JSONDecoder().decode(ChatMessageItem.self, from: jsonData) {
                let cid = item.conversation_id
                let peerId = (item.sender_id == session?.user_id)
                    ? (conversations.first(where: { $0.id == cid })?.peer_user_id ?? item.sender_id)
                    : item.sender_id
                item = decodeChatMessage(item, peerId: peerId)
                if cid == selectedConversationId,
                   let idx = messages.firstIndex(where: { $0.id == item.id }) {
                    messages[idx] = item
                    persistCachedMessages(conversationId: cid, items: messages)
                }
                if let cIdx = conversations.firstIndex(where: { $0.id == cid }),
                   conversations[cIdx].pinned_message_id == item.id {
                    conversations[cIdx].pinned_message_preview = item.preview_text ?? item.body
                    persistCachedConversations(conversations)
                }
            }
        case "message.unsent", "message.deleted_for_me":
            let cid = data["conversation_id"] as? String ?? ""
            let mid = data["message_id"] as? String ?? ""
            let lastPreview = data["last_message_preview"] as? String
            let lastSender = data["last_message_sender_id"] as? String
            let lastStatus = data["last_message_status"] as? String
            let lastAt = (data["last_message_at"] as? Int64) ?? (data["last_message_at"] as? NSNumber)?.int64Value
            purgeUnsentMessageLocally(
                conversationId: cid,
                messageId: mid,
                lastPreview: lastPreview,
                lastSenderId: lastSender,
                lastStatus: lastStatus,
                lastAt: lastAt
            )
            cancelDeliveredNotificationsForMessage(conversationId: cid, messageId: mid)
        case "conversation.pinned":
            let cid = data["conversation_id"] as? String ?? ""
            let pId = data["pinned_message_id"] as? String ?? ""
            let pPreview = data["pinned_message_preview"] as? String ?? ""
            if let cIdx = conversations.firstIndex(where: { $0.id == cid }) {
                conversations[cIdx].pinned_message_id = pId.isEmpty ? nil : pId
                conversations[cIdx].pinned_message_preview = pPreview.isEmpty ? nil : pPreview
                persistCachedConversations(conversations)
            }
        default:
            break
        }
    }

    private func startTypingExpiryTimer() {
        if typingExpiryTimer != nil { return }
        typingExpiryTimer = Timer.scheduledTimer(withTimeInterval: 1.2, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let now = Int64(Date().timeIntervalSince1970 * 1000)
                self.typingConversations = self.typingConversations.filter { now - $0.value <= 5000 }
                if self.typingConversations.isEmpty {
                    self.typingExpiryTimer?.invalidate()
                    self.typingExpiryTimer = nil
                }
            }
        }
    }

    private func triggerLocalChatNotification(convId: String, messageId: String = "", title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.categoryIdentifier = "TELEFAM_CHAT_MESSAGE"
        content.userInfo = ["conversation_id": convId, "message_id": messageId]
        let req = UNNotificationRequest(identifier: "chat_\(convId)_\(messageId.isEmpty ? UUID().uuidString : messageId)", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req)
    }

    func cancelDeliveredNotificationsForMessage(conversationId: String, messageId: String) {
        UNUserNotificationCenter.current().getDeliveredNotifications { notifs in
            let matchIds = notifs.compactMap { n -> String? in
                let ui = n.request.content.userInfo
                let nCid = ui["conversation_id"] as? String ?? ""
                let nMid = ui["message_id"] as? String ?? ""
                return ((!messageId.isEmpty && nMid == messageId) || (!conversationId.isEmpty && nCid == conversationId))
                    ? n.request.identifier : nil
            }
            if !matchIds.isEmpty {
                UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: matchIds)
            }
        }
    }

    func decodeChatMessage(_ raw: ChatMessageItem, peerId: String) -> ChatMessageItem {
        var m = raw
        m.isPendingSync = false
        if m.is_consumed == true {
            m.kind = "voice"
            m.body = "Voice note listened & removed"
            m.preview_text = "Voice note removed"
            return m
        }
        if (m.e2ee_version ?? 0) >= 3, let ct = m.ciphertext, !ct.isEmpty {
            if let pt = signalEngine.decrypt(
                myUserId: session?.user_id ?? "",
                senderId: m.sender_id,
                peerUserId: peerId,
                convId: m.conversation_id,
                clientMutationId: m.client_mutation_id,
                ciphertextBase64: ct,
                header: m.e2ee_header
            ) {
                persistSignalStateFromEngine()
                if let obj = try? JSONSerialization.jsonObject(with: pt) as? [String: Any] {
                    let kind = (obj["kind"] as? String) ?? m.kind ?? "text"
                    m.kind = kind
                    let txt = (obj["text"] as? String) ?? ""
                    if !txt.isEmpty { m.body = txt }
                    if let sid = obj["sticker_id"] as? String, !sid.isEmpty {
                        m.sticker_id = sid
                        m.sticker_title = obj["title"] as? String
                        m.sticker_emoji = obj["emoji"] as? String
                        m.anim_preset = obj["anim_preset"] as? String
                        m.primary_color = obj["primary_color"] as? String
                        m.secondary_color = obj["secondary_color"] as? String
                        m.accent_color = obj["accent_color"] as? String
                    }
                    if let vt = obj["vo_timer"] as? Int { m.view_once_timer_sec = vt }
                    if (m.reply_to_message_id ?? "").isEmpty, let rid = obj["reply_to_id"] as? String, !rid.isEmpty {
                        m.reply_to_message_id = rid
                        m.reply_to_sender_name = obj["reply_to_sender"] as? String
                        m.reply_to_preview = obj["reply_to_preview"] as? String
                    }
                    if m.is_forwarded != true, let fwd = obj["is_forwarded"] as? Bool, fwd {
                        m.is_forwarded = true
                    }
                    if kind == "sticker" || kind == "gif" || kind == "clip" {
                        m.preview_text = (obj["title"] as? String) ?? "Sticker"
                    } else if kind == "voice" {
                        m.preview_text = (m.is_view_once == true) ? "View-once voice note" : "Voice message"
                    } else {
                        m.preview_text = txt
                    }
                } else if let str = String(data: pt, encoding: .utf8) {
                    m.body = str
                    m.preview_text = str
                }
            } else if m.body.isEmpty {
                m.body = "Encrypted message"
                m.preview_text = "Encrypted message"
            }
        }
        if m.delivery_status == nil || m.delivery_status?.isEmpty == true {
            m.delivery_status = "sent"
        }
        return m
    }

    func openDirectChat(targetUserId: String) async {
        guard !targetUserId.isEmpty else { return }
        closeAllOtherProfiles()
        activeTab = .chats
        do {
            let conv = try await withAuthedRetry { tok in
                try await self.api.openDirectConversation(token: tok, targetUserId: targetUserId)
            }
            if let idx = conversations.firstIndex(where: { $0.id == conv.id }) {
                conversations[idx] = conv
            } else {
                conversations.insert(conv, at: 0)
            }
            await selectConversation(conv.id)
        } catch {
            showChatToast("Connect to internet to start chat")
        }
    }

    func selectConversation(_ cid: String?) async {
        let changed = selectedConversationId != cid
        selectedConversationId = cid
        screenshotFlaggedNotice = nil
        mediaFilterItems = []
        replyingToMessage = nil
        replyingToSenderName = ""
        editingMessage = nil
        forwardingMessage = nil
        if changed {
            messages = []
            hasMoreMessages = false
        }
        guard let cid, !cid.isEmpty else { return }
        let peerId = conversations.first(where: { $0.id == cid })?.peer_user_id ?? ""
        if let page = try? await withAuthedRetry({ tok in
            try await self.api.listMessagesPaginated(token: tok, conversationId: cid, beforeMs: nil, kind: nil, limit: 30)
        }) {
            if selectedConversationId == cid {
                messages = page.messages.map { decodeChatMessage($0, peerId: peerId) }
                hasMoreMessages = page.has_more ?? false
                await ackConversationSeen(cid)
            }
        }
    }

    func loadOlderMessages() async {
        guard let cid = selectedConversationId, !loadingOlderMessages, hasMoreMessages,
              let oldest = messages.first else { return }
        let beforeMs = oldest.created_at_ms ?? oldest.created_at
        guard beforeMs > 0 else { return }
        loadingOlderMessages = true
        defer { loadingOlderMessages = false }
        let peerId = conversations.first(where: { $0.id == cid })?.peer_user_id ?? ""
        if let page = try? await withAuthedRetry({ tok in
            try await self.api.listMessagesPaginated(token: tok, conversationId: cid, beforeMs: beforeMs, kind: nil, limit: 30)
        }), selectedConversationId == cid {
            let decoded = page.messages.map { decodeChatMessage($0, peerId: peerId) }
            messages.insert(contentsOf: decoded, at: 0)
            hasMoreMessages = page.has_more ?? false
        }
    }

    func sendE2EEMessage(body: String, kind: String = "text") async {
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let cid = selectedConversationId, let myId = session?.user_id else { return }

        if kind == "text", let editTarget = editingMessage {
            editingMessage = nil
            await submitEditMessage(editTarget, newText: trimmed)
            return
        }

        let peerId = selectedConversation?.peer_user_id ?? ""
        let mutId = UUID().uuidString
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let replyTarget = replyingToMessage
        let replySender = replyingToSenderName
        let replyPrev = replyTarget.map { ($0.preview_text ?? $0.body).trimmingCharacters(in: .whitespacesAndNewlines) }.map { String($0.prefix(90)) }
        replyingToMessage = nil
        replyingToSenderName = ""

        var optimistic = ChatMessageItem(
            id: mutId,
            conversation_id: cid,
            sender_id: myId,
            client_mutation_id: mutId,
            body: trimmed,
            created_at: nowMs,
            created_at_ms: nowMs,
            kind: kind,
            delivery_status: "sending",
            preview_text: trimmed,
            reply_to_message_id: replyTarget?.id,
            reply_to_sender_name: replyTarget == nil ? nil : replySender,
            reply_to_preview: replyPrev,
            isPendingSync: true
        )
        messages.append(optimistic)
        playUiChime("send")

        if let cIdx = conversations.firstIndex(where: { $0.id == cid }) {
            conversations[cIdx].last_message_preview = trimmed
            conversations[cIdx].last_message_status = "sending"
            conversations[cIdx].last_message_sender_id = myId
            conversations[cIdx].last_message_at = nowMs
        }

        var payloadObj: [String: Any] = ["v": 3, "kind": kind, "text": trimmed]
        if let rt = replyTarget {
            payloadObj["reply_to_id"] = rt.id
            payloadObj["reply_to_sender"] = replySender
            payloadObj["reply_to_preview"] = replyPrev ?? ""
        }
        let ptData = (try? JSONSerialization.data(withJSONObject: payloadObj)) ?? Data(trimmed.utf8)

        if !peerId.isEmpty && !signalEngine.hasSession(peerUserId: peerId) {
            if let bundle = try? await withAuthedRetry({ tok in
                try await self.api.claimE2EEBundle(token: tok, peerUserId: peerId)
            }) {
                signalEngine.initSessionFromClaimedBundle(peerUserId: peerId, bundle: bundle)
                persistSignalStateFromEngine()
            }
        }

        let env = signalEngine.encrypt(peerUserId: peerId, convId: cid, senderId: myId, clientMutationId: mutId, plaintext: ptData)
        persistSignalStateFromEngine()
        guard env.ok else { return }

        if let sentMsg = try? await withAuthedRetry({ tok in
            try await self.api.sendE2EEMessage(
                token: tok,
                conversationId: cid,
                clientMutationId: mutId,
                kind: kind,
                ciphertext: env.ciphertextBase64,
                header: env.header,
                replyToMessageId: replyTarget?.id,
                replyToSenderName: replyTarget == nil ? nil : replySender,
                replyToPreview: replyPrev,
                previewHint: String(trimmed.prefix(90))
            )
        }) {
            if let idx = messages.firstIndex(where: { $0.client_mutation_id == mutId || $0.id == mutId }) {
                optimistic.id = sentMsg.id
                optimistic.isPendingSync = false
                optimistic.delivery_status = sentMsg.delivery_status ?? "sent"
                messages[idx] = optimistic
                persistCachedMessages(conversationId: cid, items: messages)
            }
            if let cIdx = conversations.firstIndex(where: { $0.id == cid }) {
                conversations[cIdx].last_message_status = sentMsg.delivery_status ?? "sent"
            }
        }
    }

    // MARK: - Message Actions (Reactions, Reply, Edit, Pin, Forward, Zero-Watermark Delete)

    func startReplyToMessage(_ msg: ChatMessageItem) {
        let myId = session?.user_id ?? ""
        let conv = selectedConversation
        let senderLabel: String
        if msg.sender_id == myId {
            senderLabel = (myProfile?.full_name.isEmpty == false ? myProfile?.full_name : nil) ?? "You"
        } else {
            senderLabel = displayName(forUserId: msg.sender_id, fallback: conv?.peer_full_name ?? conv?.title ?? "Peer")
        }
        replyingToMessage = msg
        replyingToSenderName = senderLabel
        editingMessage = nil
    }

    func cancelReplyMessage() {
        replyingToMessage = nil
        replyingToSenderName = ""
    }

    func startEditMessage(_ msg: ChatMessageItem) {
        editingMessage = msg
        replyingToMessage = nil
        replyingToSenderName = ""
    }

    func cancelEditMessage() {
        editingMessage = nil
    }

    func submitEditMessage(_ msg: ChatMessageItem, newText: String) async {
        let trimmed = newText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let myId = session?.user_id else { return }
        let cid = msg.conversation_id
        let peerId = conversations.first(where: { $0.id == cid })?.peer_user_id ?? ""
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)

        if let idx = messages.firstIndex(where: { $0.id == msg.id }) {
            messages[idx].body = trimmed
            messages[idx].preview_text = trimmed
            messages[idx].is_edited = true
            messages[idx].edited_at = nowMs
            persistCachedMessages(conversationId: cid, items: messages)
        }

        var payloadObj: [String: Any] = ["v": 3, "kind": msg.kind ?? "text", "text": trimmed]
        if let rid = msg.reply_to_message_id, !rid.isEmpty {
            payloadObj["reply_to_id"] = rid
            payloadObj["reply_to_sender"] = msg.reply_to_sender_name ?? ""
            payloadObj["reply_to_preview"] = msg.reply_to_preview ?? ""
        }
        let ptData = (try? JSONSerialization.data(withJSONObject: payloadObj)) ?? Data(trimmed.utf8)
        let env = signalEngine.encrypt(peerUserId: peerId, convId: cid, senderId: myId, clientMutationId: msg.client_mutation_id, plaintext: ptData)
        persistSignalStateFromEngine()
        guard env.ok else { return }

        do {
            let updated = try await withAuthedRetry { tok in
                try await self.api.editMessage(
                    token: tok,
                    messageId: msg.id,
                    ciphertext: env.ciphertextBase64,
                    header: env.header,
                    previewHint: String(trimmed.prefix(90))
                )
            }
            if let idx = messages.firstIndex(where: { $0.id == msg.id }) {
                var merged = updated
                merged.body = trimmed
                merged.preview_text = trimmed
                messages[idx] = merged
                persistCachedMessages(conversationId: cid, items: messages)
            }
            showChatToast("Message updated")
        } catch let TelefamAPIError.sanitized(errMsg) {
            showChatToast(errMsg)
        } catch {
            showChatToast("Could not edit message")
        }
    }

    func toggleMessageReaction(_ msg: ChatMessageItem, emoji: String) async {
        guard let myId = session?.user_id else { return }
        let cleanEmoji = emoji.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanEmoji.isEmpty else { return }

        if let idx = messages.firstIndex(where: { $0.id == msg.id }) {
            var next = messages[idx].reactions ?? []
            if let existingIdx = next.firstIndex(where: { $0.user_id == myId && $0.emoji == cleanEmoji }) {
                next.remove(at: existingIdx)
            } else {
                next.removeAll { $0.user_id == myId }
                next.append(MessageReactionItemIOS(user_id: myId, emoji: cleanEmoji))
            }
            messages[idx].reactions = next
        }

        do {
            let res = try await withAuthedRetry { tok in
                try await self.api.toggleMessageReaction(token: tok, messageId: msg.id, emoji: cleanEmoji)
            }
            if let idx = messages.firstIndex(where: { $0.id == res.message_id }) {
                messages[idx].reactions = res.reactions
                persistCachedMessages(conversationId: msg.conversation_id, items: messages)
            }
        } catch let TelefamAPIError.sanitized(errMsg) {
            showChatToast(errMsg)
        } catch {
            showChatToast("Could not update reaction")
        }
    }

    func pinOrUnpinMessage(conversationId: String, message: ChatMessageItem?) async {
        let conv = conversations.first(where: { $0.id == conversationId })
        let unpinning = (message == nil) || (conv?.pinned_message_id == message?.id)
        let targetId = unpinning ? "" : (message?.id ?? "")
        let targetPreview = unpinning ? "" : String((message?.preview_text ?? message?.body ?? "").prefix(90))
        do {
            let res = try await withAuthedRetry { tok in
                try await self.api.pinConversationMessage(token: tok, conversationId: conversationId, messageId: targetId)
            }
            if let cIdx = conversations.firstIndex(where: { $0.id == conversationId }) {
                conversations[cIdx].pinned_message_id = (res.pinned_message_id?.isEmpty == false) ? res.pinned_message_id : nil
                conversations[cIdx].pinned_message_preview = (res.pinned_message_preview?.isEmpty == false) ? res.pinned_message_preview : (unpinning ? nil : targetPreview)
                persistCachedConversations(conversations)
            }
            showChatToast(unpinning ? "Message unpinned" : "Message pinned")
        } catch let TelefamAPIError.sanitized(errMsg) {
            showChatToast(errMsg)
        } catch {
            showChatToast("Could not update pin")
        }
    }

    func openForwardPicker(_ msg: ChatMessageItem) {
        forwardingMessage = msg
    }

    func dismissForwardPicker() {
        forwardingMessage = nil
    }

    func confirmForwardMessage(to targets: [ConversationItem]) async {
        guard let source = forwardingMessage, !targets.isEmpty, let myId = session?.user_id else {
            forwardingMessage = nil
            return
        }
        forwardingMessage = nil
        var reqTargets: [ForwardTargetRequestIOS] = []
        let kind = source.kind ?? "text"

        for target in targets {
            let peerId = target.peer_user_id ?? ""
            if !peerId.isEmpty && !signalEngine.hasSession(peerUserId: peerId) {
                if let bundle = try? await withAuthedRetry({ tok in
                    try await self.api.claimE2EEBundle(token: tok, peerUserId: peerId)
                }) {
                    signalEngine.initSessionFromClaimedBundle(peerUserId: peerId, bundle: bundle)
                    persistSignalStateFromEngine()
                }
            }
            let mutId = UUID().uuidString
            var payloadObj: [String: Any] = ["v": 3, "kind": kind, "text": source.body, "is_forwarded": true]
            if let sid = source.sticker_id, !sid.isEmpty {
                payloadObj["sticker_id"] = sid
                payloadObj["title"] = source.sticker_title ?? source.body
                payloadObj["emoji"] = source.sticker_emoji ?? "✨"
                payloadObj["anim_preset"] = source.anim_preset ?? "bounce"
                payloadObj["primary_color"] = source.primary_color ?? "#3B82F6"
                payloadObj["secondary_color"] = source.secondary_color ?? "#8B5CF6"
                payloadObj["accent_color"] = source.accent_color ?? "#22C55E"
            }
            let ptData = (try? JSONSerialization.data(withJSONObject: payloadObj)) ?? Data(source.body.utf8)
            let env = signalEngine.encrypt(peerUserId: peerId, convId: target.id, senderId: myId, clientMutationId: mutId, plaintext: ptData)
            if env.ok {
                reqTargets.append(ForwardTargetRequestIOS(
                    conversation_id: target.id,
                    client_mutation_id: mutId,
                    kind: kind,
                    e2ee_version: 3,
                    ciphertext: env.ciphertextBase64,
                    e2ee_header: env.header,
                    preview_hint: String((source.preview_text ?? source.body).prefix(90))
                ))
            }
        }
        persistSignalStateFromEngine()
        guard !reqTargets.isEmpty else {
            showChatToast("Could not forward message")
            return
        }
        do {
            let created = try await withAuthedRetry { tok in
                try await self.api.forwardMessage(token: tok, sourceMessageId: source.id, targets: reqTargets)
            }
            for raw in created {
                if raw.conversation_id == selectedConversationId {
                    let peerId = conversations.first(where: { $0.id == raw.conversation_id })?.peer_user_id ?? ""
                    let decoded = decodeChatMessage(raw, peerId: peerId)
                    if !messages.contains(where: { $0.id == decoded.id }) {
                        messages.append(decoded)
                    }
                }
                if let cIdx = conversations.firstIndex(where: { $0.id == raw.conversation_id }) {
                    conversations[cIdx].last_message_preview = String((source.preview_text ?? source.body).prefix(90))
                    conversations[cIdx].last_message_sender_id = myId
                    conversations[cIdx].last_message_status = "sent"
                    conversations[cIdx].last_message_at = raw.created_at_ms ?? raw.created_at
                }
            }
            persistCachedConversations(conversations)
            showChatToast("Forwarded to \(created.count) chat\(created.count == 1 ? "" : "s")")
        } catch let TelefamAPIError.sanitized(errMsg) {
            showChatToast(errMsg)
        } catch {
            showChatToast("Forwarding restricted or failed")
        }
    }

    func deleteMessageScoped(_ msg: ChatMessageItem, scope: String) async {
        if replyingToMessage?.id == msg.id { cancelReplyMessage() }
        if editingMessage?.id == msg.id { cancelEditMessage() }
        do {
            let res = try await withAuthedRetry { tok in
                try await self.api.deleteMessageScoped(token: tok, messageId: msg.id, scope: scope)
            }
            purgeUnsentMessageLocally(
                conversationId: msg.conversation_id,
                messageId: msg.id,
                lastPreview: res.last_message_preview,
                lastSenderId: res.last_message_sender_id,
                lastStatus: res.last_message_status,
                lastAt: res.last_message_at
            )
            cancelDeliveredNotificationsForMessage(conversationId: msg.conversation_id, messageId: msg.id)
            if scope.lowercased() == "everyone" {
                showChatToast("Message unsent for everyone")
            }
        } catch let TelefamAPIError.sanitized(errMsg) {
            showChatToast(errMsg)
        } catch {
            showChatToast("Could not delete message")
        }
    }

    func purgeUnsentMessageLocally(
        conversationId: String,
        messageId: String,
        lastPreview: String?,
        lastSenderId: String?,
        lastStatus: String?,
        lastAt: Int64?
    ) {
        if replyingToMessage?.id == messageId { cancelReplyMessage() }
        if editingMessage?.id == messageId { cancelEditMessage() }
        if conversationId.isEmpty || conversationId == selectedConversationId {
            messages.removeAll { $0.id == messageId }
            for i in messages.indices where messages[i].reply_to_message_id == messageId {
                messages[i].reply_to_message_id = nil
                messages[i].reply_to_sender_name = nil
                messages[i].reply_to_preview = nil
            }
            if !conversationId.isEmpty {
                persistCachedMessages(conversationId: conversationId, items: messages)
            }
        }
        if let cIdx = conversations.firstIndex(where: { $0.id == conversationId }) {
            if conversations[cIdx].pinned_message_id == messageId {
                conversations[cIdx].pinned_message_id = nil
                conversations[cIdx].pinned_message_preview = nil
            }
            if let prev = lastPreview {
                conversations[cIdx].last_message_preview = prev
                conversations[cIdx].last_message_sender_id = lastSenderId ?? ""
                conversations[cIdx].last_message_status = lastStatus ?? ""
                if let at = lastAt {
                    conversations[cIdx].last_message_at = at
                }
            }
            persistCachedConversations(conversations)
        }
    }

    func sendTypingIndicator(_ isTyping: Bool) {
        guard let cid = selectedConversationId, wsConnected else { return }
        if privacySettings.typing_indicators.lowercased() == "nobody" { return }
        realtime.sendJSON(["type": "typing", "conversation_id": cid, "is_typing": isTyping])
    }

    func ackConversationSeen(_ cid: String) async {
        let _ = try? await withAuthedRetry { tok in
            try await self.api.ackConversationSeen(token: tok, conversationId: cid)
        }
        if let idx = conversations.firstIndex(where: { $0.id == cid }) {
            conversations[idx].unread_count = 0
            conversations[idx].manual_unread = false
        }
    }

    func selectStickerTab(_ tab: String) {
        stickerTab = tab
        restoreStickersCache(kind: tab)
        Task { await loadStickers(reset: true) }
    }

    func updateStickerSearch(_ query: String) {
        stickerSearchQuery = query
        stickerSearchTask?.cancel()
        stickerSearchTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            await self?.loadStickers(reset: true)
        }
    }

    private func restoreStickersCache(kind: String) {
        if let data = core.vaultGet(key: "stickers_cache_\(kind)"),
           let decoded = try? JSONDecoder().decode([StickerItemIOS].self, from: data) {
            stickerItems = decoded
        }
    }

    func loadStickers(reset: Bool) async {
        if reset { stickerCursor = "" }
        isLoadingStickers = true
        let tabSnap = stickerTab
        defer { isLoadingStickers = false }
        if let page = try? await withAuthedRetry({ tok in
            try await self.api.listStickers(token: tok, kind: tabSnap, query: self.stickerSearchQuery, cursor: reset ? "" : self.stickerCursor, limit: 24)
        }), stickerTab == tabSnap {
            if reset { stickerItems = page.stickers }
            else { stickerItems.append(contentsOf: page.stickers) }
            stickerCursor = page.next_cursor
            stickerHasMore = page.has_more
            if stickerSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               let raw = try? JSONEncoder().encode(stickerItems) {
                let _ = core.vaultPut(key: "stickers_cache_\(tabSnap)", data: raw)
            }
        }
    }

    func sendStickerMessage(_ sticker: StickerItemIOS) async {
        guard let cid = selectedConversationId, let myId = session?.user_id else { return }
        let peerId = selectedConversation?.peer_user_id ?? ""
        let mutId = UUID().uuidString
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)

        var optimistic = ChatMessageItem(
            id: mutId,
            conversation_id: cid,
            sender_id: myId,
            client_mutation_id: mutId,
            body: sticker.title,
            created_at: nowMs,
            created_at_ms: nowMs,
            kind: sticker.kind,
            delivery_status: "sending",
            sticker_id: sticker.id,
            sticker_title: sticker.title,
            sticker_emoji: sticker.emoji,
            anim_preset: sticker.anim_preset,
            primary_color: sticker.primary_color,
            secondary_color: sticker.secondary_color,
            accent_color: sticker.accent_color,
            preview_text: sticker.title,
            isPendingSync: true
        )
        messages.append(optimistic)
        playUiChime("send")

        let payloadObj: [String: Any] = [
            "v": 3,
            "kind": sticker.kind,
            "text": sticker.title,
            "sticker_id": sticker.id,
            "title": sticker.title,
            "subtitle": sticker.subtitle,
            "emoji": sticker.emoji,
            "anim_preset": sticker.anim_preset,
            "primary_color": sticker.primary_color,
            "secondary_color": sticker.secondary_color,
            "accent_color": sticker.accent_color
        ]
        let ptData = (try? JSONSerialization.data(withJSONObject: payloadObj)) ?? Data()
        if !peerId.isEmpty && !signalEngine.hasSession(peerUserId: peerId) {
            if let bundle = try? await withAuthedRetry({ tok in
                try await self.api.claimE2EEBundle(token: tok, peerUserId: peerId)
            }) {
                signalEngine.initSessionFromClaimedBundle(peerUserId: peerId, bundle: bundle)
                persistSignalStateFromEngine()
            }
        }
        let env = signalEngine.encrypt(peerUserId: peerId, convId: cid, senderId: myId, clientMutationId: mutId, plaintext: ptData)
        persistSignalStateFromEngine()
        guard env.ok else { return }

        if let sentMsg = try? await withAuthedRetry({ tok in
            try await self.api.sendE2EEMessage(
                token: tok,
                conversationId: cid,
                clientMutationId: mutId,
                kind: sticker.kind,
                ciphertext: env.ciphertextBase64,
                header: env.header
            )
        }), let idx = messages.firstIndex(where: { $0.client_mutation_id == mutId || $0.id == mutId }) {
            optimistic.id = sentMsg.id
            optimistic.isPendingSync = false
            optimistic.delivery_status = sentMsg.delivery_status ?? "sent"
            messages[idx] = optimistic
        }
    }

    // MARK: - Voice Recording, Preview, View-Once Countdown

    func toggleVoiceRecording() {
        if !isRecordingVoice {
            let avSess = AVAudioSession.sharedInstance()
            try? avSess.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try? avSess.setActive(true)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("tf_rec_\(UUID().uuidString).m4a")
            recordedVoiceURL = url
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 24000,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue
            ]
            if let rec = try? AVAudioRecorder(url: url, settings: settings) {
                rec.record()
                voiceRecorder = rec
            }
            voiceRecordingMs = 0
            isRecordingVoice = true
            isPausedVoicePreview = false
            playUiChime("record_start")
            voiceRecTimer?.invalidate()
            voiceRecTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, self.isRecordingVoice, !self.isPausedVoicePreview else { return }
                    self.voiceRecordingMs += 100
                }
            }
        } else if !isPausedVoicePreview {
            isPausedVoicePreview = true
            voiceRecTimer?.invalidate()
            voiceRecorder?.stop()
        } else {
            toggleVoicePreviewPlay()
        }
    }

    func toggleVoicePreviewPlay() {
        guard let url = recordedVoiceURL, FileManager.default.fileExists(atPath: url.path) else { return }
        if voicePlayer?.isPlaying == true {
            voicePlayer?.pause()
        } else {
            voicePlayer = try? AVAudioPlayer(contentsOf: url)
            voicePlayer?.play()
        }
    }

    func cancelVoiceRecording() {
        voiceRecTimer?.invalidate()
        voiceRecTimer = nil
        voiceRecorder?.stop()
        voiceRecorder = nil
        voicePlayer?.stop()
        voicePlayer = nil
        if let url = recordedVoiceURL {
            try? FileManager.default.removeItem(at: url)
            recordedVoiceURL = nil
        }
        isRecordingVoice = false
        isPausedVoicePreview = false
        voiceRecordingMs = 0
        voiceViewOnce = false
    }

    func sendRecordedVoiceNote() async {
        guard let cid = selectedConversationId, let myId = session?.user_id else { return }
        let peerId = selectedConversation?.peer_user_id ?? ""
        let mutId = UUID().uuidString
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let durMs = max(1000, voiceRecordingMs)
        let vo = voiceViewOnce
        let voTimer = vo ? voiceViewOnceTimerSec : 0

        let rawAudio: Data
        if let url = recordedVoiceURL, let d = try? Data(contentsOf: url), !d.isEmpty {
            rawAudio = d
        } else {
            rawAudio = Data("RIFF$\0\0\0WAVEfmt ".utf8)
        }
        let compressed = TelefamSignalEngineIOS.compressAggressive(rawAudio)
        cancelVoiceRecording()

        var optimistic = ChatMessageItem(
            id: mutId,
            conversation_id: cid,
            sender_id: myId,
            client_mutation_id: mutId,
            body: vo ? "View-once voice note" : "Voice message",
            created_at: nowMs,
            created_at_ms: nowMs,
            kind: "voice",
            delivery_status: "sending",
            is_view_once: vo,
            view_once_timer_sec: voTimer,
            duration_ms: durMs,
            preview_text: vo ? "View-once voice note" : "Voice message",
            isPendingSync: true
        )
        messages.append(optimistic)
        playUiChime("send")

        let metaObj: [String: Any] = ["v": 3, "kind": "voice", "text": optimistic.body, "vo_timer": voTimer]
        let ptData = (try? JSONSerialization.data(withJSONObject: metaObj)) ?? Data()
        let env = signalEngine.encrypt(peerUserId: peerId, convId: cid, senderId: myId, clientMutationId: mutId, plaintext: ptData)
        persistSignalStateFromEngine()

        if let sentMsg = try? await withAuthedRetry({ tok in
            try await self.api.sendVoiceNote(
                token: tok,
                conversationId: cid,
                clientMutationId: mutId,
                audioBase64: compressed.base64EncodedString(),
                durationMs: durMs,
                isViewOnce: vo,
                viewOnceTimerSec: voTimer,
                ciphertext: env.ciphertextBase64,
                header: env.header
            )
        }), let idx = messages.firstIndex(where: { $0.client_mutation_id == mutId || $0.id == mutId }) {
            optimistic.id = sentMsg.id
            optimistic.isPendingSync = false
            optimistic.delivery_status = sentMsg.delivery_status ?? "sent"
            messages[idx] = optimistic
        }
    }

    func playMessageVoice(messageId: String, isOutgoing: Bool, isViewOnce: Bool, timerSec: Int) async {
        if isViewOnce && isOutgoing {
            showChatToast("Only the receiver can open view-once voice notes")
            return
        }
        if playingVoiceMessageId == messageId {
            playingVoiceMessageId = nil
            activeViewOnceRemainingSec = 0
            viewOnceTimer?.invalidate()
            voicePlayer?.stop()
            return
        }
        guard let dl = try? await withAuthedRetry({ tok in
            try await self.api.downloadVoiceNote(token: tok, messageId: messageId)
        }), let packed = Data(base64Encoded: dl.audio_base64) else {
            showChatToast("Voice note unavailable")
            return
        }
        let rawAudio = TelefamSignalEngineIOS.decompressAggressive(packed)
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("tf_play_\(messageId).m4a")
        try? rawAudio.write(to: tmp, options: .atomic)
        voicePlayer = try? AVAudioPlayer(contentsOf: tmp)
        voicePlayer?.play()
        playingVoiceMessageId = messageId

        if isViewOnce {
            activeViewOnceRemainingSec = timerSec > 0 ? timerSec : 10
            viewOnceTimer?.invalidate()
            viewOnceTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] t in
                Task { @MainActor [weak self] in
                    guard let self else { t.invalidate(); return }
                    if self.activeViewOnceRemainingSec > 1 {
                        self.activeViewOnceRemainingSec -= 1
                    } else {
                        t.invalidate()
                        self.activeViewOnceRemainingSec = 0
                        self.voicePlayer?.stop()
                        self.playingVoiceMessageId = nil
                        try? FileManager.default.removeItem(at: tmp)
                        let _ = try? await self.withAuthedRetry { tok in
                            try await self.api.consumeViewOnceVoice(token: tok, messageId: messageId)
                        }
                        if let idx = self.messages.firstIndex(where: { $0.id == messageId }) {
                            self.messages[idx].is_consumed = true
                            self.messages[idx].body = "Voice note listened & removed"
                        }
                    }
                }
            }
        }
    }

    // MARK: - Member Actions, Themes, Media Filter, Screenshot Flagging, Chimes

    func performConversationMemberAction(convId: String, action: String, value: Bool) async {
        let key: String
        switch action {
        case "pin": key = "pinned"
        case "mute": key = "muted"
        case "archive": key = "archived"
        case "delete": key = "deleted"
        case "unread": key = "manual_unread"
        default: return
        }
        if let _ = try? await withAuthedRetry({ tok in
            try await self.api.updateConversationMember(token: tok, conversationId: convId, patch: [key: value])
        }) {
            if let idx = conversations.firstIndex(where: { $0.id == convId }) {
                switch action {
                case "pin": conversations[idx].is_pinned = value
                case "mute": conversations[idx].is_muted = value
                case "archive": conversations[idx].is_archived = value
                case "delete": conversations[idx].is_deleted = value
                case "unread":
                    conversations[idx].manual_unread = value
                    conversations[idx].unread_count = value ? max(1, conversations[idx].unread_count ?? 0) : 0
                default: break
                }
            }
            if (action == "archive" || action == "delete") && value && selectedConversationId == convId {
                selectedConversationId = nil
            }
        }
    }

    func performBulkConversationAction(action: String) async {
        let ids = Array(selectedConversationIds)
        guard !ids.isEmpty else { return }
        if let _ = try? await withAuthedRetry({ tok in
            try await self.api.bulkConversationAction(token: tok, conversationIds: ids, action: action)
        }) {
            for idx in conversations.indices where ids.contains(conversations[idx].id) {
                if action == "archive" { conversations[idx].is_archived = true }
                if action == "delete" { conversations[idx].is_deleted = true }
            }
            if let cid = selectedConversationId, ids.contains(cid) {
                selectedConversationId = nil
            }
            selectedConversationIds.removeAll()
        }
    }

    func updateActiveConversationTheme(themeId: String, bubbleColorHex: String) async {
        guard let cid = selectedConversationId else { return }
        do {
            try await withAuthedRetry { tok in
                try await self.api.updateConversationTheme(token: tok, conversationId: cid, themeId: themeId, bubbleColorHex: bubbleColorHex)
            }
            if let idx = conversations.firstIndex(where: { $0.id == cid }) {
                conversations[idx].theme_id = themeId
                conversations[idx].bubble_color_hex = bubbleColorHex
            }
            showChatToast("Theme updated")
        } catch {
            showChatToast("Theme change restricted by privacy settings")
        }
    }

    func loadMediaLinksDocs(kind: String) async {
        guard let cid = selectedConversationId else { return }
        let peerId = selectedConversation?.peer_user_id ?? ""
        isLoadingMediaFilter = true
        defer { isLoadingMediaFilter = false }
        if let page = try? await withAuthedRetry({ tok in
            try await self.api.listMessagesPaginated(token: tok, conversationId: cid, beforeMs: nil, kind: kind, limit: 40)
        }) {
            mediaFilterItems = page.messages.map { decodeChatMessage($0, peerId: peerId) }
        }
    }

    func flagScreenshotAttempt() async {
        guard let cid = selectedConversationId else { return }
        screenshotFlaggedNotice = "Screenshot flagged"
        let _ = try? await withAuthedRetry { tok in
            try await self.api.reportScreenshotAttempt(token: tok, conversationId: cid)
        }
    }

    func showChatToast(_ msg: String) {
        chatToastMessage = msg
        Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            if chatToastMessage == msg { chatToastMessage = nil }
        }
    }

    func playUiChime(_ kind: String) {
        let freq: Double = kind == "send" ? 740 : (kind == "receive" ? 587 : 480)
        let sampleRate = 22050.0
        let count = Int(sampleRate / 18.0)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)) else { return }
        buffer.frameLength = AVAudioFrameCount(count)
        if let ptr = buffer.floatChannelData?[0] {
            for i in 0..<count {
                let env = Float(1.0 - Double(i) / Double(count))
                ptr[i] = sin(Float(2.0 * Double.pi * freq * Double(i) / sampleRate)) * env * 0.08
            }
        }
        let engine = chimeEngine ?? AVAudioEngine()
        chimeEngine = engine
        let player = AVAudioPlayerNode()
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        try? engine.start()
        player.scheduleBuffer(buffer) {
            DispatchQueue.main.async {
                engine.detach(player)
            }
        }
        player.play()
    }
}
