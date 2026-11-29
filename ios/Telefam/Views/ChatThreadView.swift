import SwiftUI
import UIKit

private struct ScreenshotProtectionViewIOS: UIViewRepresentable {
    let protected: Bool

    func makeUIView(context: Context) -> UIView {
        let field = UITextField()
        field.isSecureTextEntry = protected
        field.isUserInteractionEnabled = false
        let holder = field.subviews.first ?? UIView()
        holder.backgroundColor = .clear
        return holder
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        if let field = uiView.superview as? UITextField {
            field.isSecureTextEntry = protected
        }
    }
}

private struct InAppBrowserURLItemIOS: Identifiable {
    let url: String
    var id: String { url }
}

private struct ContactDraftItemIOS: Identifiable {
    let phone: String?
    let email: String?
    var id: String { "\(phone ?? "")_\(email ?? "")" }
}

struct ChatThreadView: View {
    @ObservedObject var viewModel: TelefamViewModel
    let conversation: ConversationItem
    let isRegularWidth: Bool
    let onOpenPeerProfile: (String) -> Void
    let onCloseThread: () -> Void

    @State private var draftText = ""
    @State private var pageRotationDeg: Double = -26
    @State private var pageOpacity: Double = 0.0
    @State private var showStickerPicker = false
    @State private var showMediaDocsSheet = false
    @State private var mediaFilterTab = "media"
    @State private var showThemeCustomizerSheet = false
    @State private var showSafetyNumberAlert = false
    @State private var showComingSoonTitle: String? = nil
    @State private var enlargedGreetingPop = false
    @State private var enlargedStickerMessage: ChatMessageItem? = nil
    @State private var expandedMessageIds: Set<String> = []
    @State private var typingDebounceTask: Task<Void, Never>? = nil
    @State private var customHexDraft: String = ""
    @State private var menuMessage: ChatMessageItem? = nil
    @State private var deleteTargetMessage: ChatMessageItem? = nil
    @State private var emojiPickerTargetMessage: ChatMessageItem? = nil
    @State private var scrollToMessageId: String? = nil
    @State private var swipeOffsets: [String: CGFloat] = [:]
    @State private var swipeTriggeredId: String? = nil
    @State private var selectedForwardConvIds: Set<String> = []
    @State private var activeSmartDetection: SmartDetectionResultIOS? = nil
    @State private var activeBrowserItem: InAppBrowserURLItemIOS? = nil
    @State private var activeContactDraft: ContactDraftItemIOS? = nil

    private var isDark: Bool { viewModel.isDarkTheme }

    private var activeThemeSpec: ChatThemeSpecIOS {
        let tid = (conversation.theme_id?.isEmpty == false ? conversation.theme_id : nil)
            ?? viewModel.privacySettings.selected_theme_id
        return TelefamChatThemesIOS.byId(tid)
    }

    private var activePalette: ChatThemePaletteIOS {
        activeThemeSpec.palette(isDark: isDark)
    }

    private var customBubbleColor: Color? {
        telefamColorFromHex(conversation.bubble_color_hex)
    }

    private var displayTitle: String {
        if let peerId = conversation.peer_user_id,
           let nick = viewModel.viewerNicknames[peerId], !nick.isEmpty {
            return nick
        }
        return conversation.title
    }

    private var initials: String {
        let parts = displayTitle.split(separator: " ")
        if parts.count >= 2 {
            return String(parts[0].prefix(1) + parts[1].prefix(1)).uppercased()
        }
        return String(displayTitle.prefix(2)).uppercased()
    }

    private var statusSubtitle: String {
        if viewModel.isSelectedPeerTyping {
            return "typing..."
        }
        let ownerOnlineAllowed = viewModel.privacySettings.online_indicators.lowercased() != "nobody"
        let peerOnlineAllowed = conversation.allow_online != false
        if ownerOnlineAllowed && peerOnlineAllowed {
            if conversation.peer_online == true {
                return "online"
            }
            if let lastMs = conversation.peer_last_seen_ms, lastMs > 0 {
                let mins = max(1, Int((Date().timeIntervalSince1970 * 1000 - Double(lastMs)) / 60000.0))
                if mins < 60 { return "last seen \(mins)m ago" }
            }
        }
        return "last seen recently"
    }

    private func canCopyMessage(_ msg: ChatMessageItem) -> Bool {
        if viewModel.privacySettings.copy_messages.lowercased() == "nobody" { return false }
        if conversation.allow_copy == false { return false }
        let kind = msg.kind ?? "text"
        return kind == "text" && !msg.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func canForwardMessage(_ msg: ChatMessageItem) -> Bool {
        if viewModel.privacySettings.forward_message.lowercased() == "nobody" { return false }
        if conversation.allow_forward == false { return false }
        if msg.is_view_once == true && msg.is_consumed == true { return false }
        return true
    }

    private func canEditMessage(_ msg: ChatMessageItem) -> Bool {
        let isMine = msg.sender_id == viewModel.session?.user_id
        let kind = msg.kind ?? "text"
        return isMine && !msg.isPendingSync && kind == "text"
    }

    private let quickReactionEmojis = ["❤️", "👍", "👎", "🔥", "🥰", "👏", "😁"]
    private let extendedReactionEmojis = [
        "❤️", "👍", "👎", "🔥", "🥰", "👏", "😁", "😂",
        "😮", "😢", "🎉", "🙏", "🤯", "🤔", "🥳", "😍",
        "💯", "⚡", "✨", "🫶", "🤝", "😎", "🤩", "😇"
    ]

    var body: some View {
        ZStack {
            // 1. Capture prevention overlay when screenshot is restricted
            if viewModel.isScreenshotRestricted {
                ScreenshotProtectionViewIOS(protected: true)
                    .allowsHitTesting(false)
            }

            // 2. Full-bleed Telegram-style themed doodle wallpaper
            ChatThemeDoodleBackground(theme: activeThemeSpec, isDark: isDark)
                .ignoresSafeArea(edges: .bottom)

            VStack(spacing: 0) {
                topFloatingHeader
                if let notice = viewModel.screenshotFlaggedNotice {
                    HStack(spacing: 6) {
                        Image(systemName: "eye.slash.fill")
                            .font(.caption2)
                        Text(notice)
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Color.black.opacity(0.62))
                    .clipShape(Capsule())
                    .padding(.top, 4)
                    .transition(.opacity)
                }

                if let pinnedId = conversation.pinned_message_id, !pinnedId.isEmpty {
                    pinnedMessageBanner(pinnedId: pinnedId, preview: conversation.pinned_message_preview ?? "Pinned message")
                }

                // 3. Messages Area or Exact Empty Greeting Card
                if viewModel.messages.isEmpty {
                    Spacer()
                    emptyGreetingCard
                    Spacer()
                } else {
                    messagesListView
                }

                // 4. Bottom Floating Capsule Input / Voice Bar
                bottomFloatingComposer
            }

            // Enlarged Sticker Preview Modal inside Thread
            if let msg = enlargedStickerMessage {
                Color.black.opacity(0.56)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation(.easeOut(duration: 0.18)) { enlargedStickerMessage = nil }
                    }
                VStack(spacing: 12) {
                    AnimatedStickerCanvas(
                        preset: msg.anim_preset ?? "bounce",
                        emoji: msg.sticker_emoji ?? "✨",
                        primaryHex: msg.primary_color,
                        secondaryHex: msg.secondary_color,
                        accentHex: msg.accent_color,
                        size: 180
                    )
                    Text(msg.sticker_title ?? msg.body)
                        .font(.headline)
                        .foregroundColor(.white)
                }
                .padding(28)
                .background(.ultraThinMaterial)
                .cornerRadius(26)
                .transition(.scale(scale: 0.72).combined(with: .opacity))
            }

            // Telegram-Style Dark Floating Long-Press Overlay (Emoji Reaction Pill + Connector Dots + Action Card)
            if let activeMenuMsg = menuMessage {
                longPressOverlayView(for: activeMenuMsg)
                    .zIndex(20)
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
            }
        }
        // 3D book page-turn open / close animation
        .rotation3DEffect(
            .degrees(pageRotationDeg),
            axis: (x: 0, y: 1, z: 0),
            anchor: .leading,
            perspective: 0.55
        )
        .opacity(pageOpacity)
        .onAppear {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.84)) {
                pageRotationDeg = 0
                pageOpacity = 1.0
            }
        }
        .onChange(of: viewModel.editingMessage?.id) { _, nextEditId in
            if nextEditId != nil, let editMsg = viewModel.editingMessage {
                draftText = editMsg.body
            }
        }
        .telefamSwipeBack(enabled: !isRegularWidth && menuMessage == nil) {
            closeWithBookPageFlip()
        }
        .sheet(isPresented: $showStickerPicker) {
            StickerPickerSheet(viewModel: viewModel)
        }
        .sheet(isPresented: $showMediaDocsSheet) {
            mediaLinksDocsSheet
        }
        .sheet(isPresented: $showThemeCustomizerSheet) {
            chatThemeAndBubbleSheet
        }
        .sheet(item: $emojiPickerTargetMessage) { targetMsg in
            extendedEmojiSheet(for: targetMsg)
        }
        .sheet(item: $viewModel.forwardingMessage, onDismiss: {
            selectedForwardConvIds.removeAll()
        }) { sourceMsg in
            forwardPickerSheet(for: sourceMsg)
        }
        .sheet(item: $activeSmartDetection) { det in
            SmartActionBottomSheetIOS(
                detection: det,
                isDark: isDark,
                onOpenInAppBrowser: { target in
                    activeBrowserItem = InAppBrowserURLItemIOS(url: target)
                },
                onSaveContact: { phone, email in
                    activeContactDraft = ContactDraftItemIOS(phone: phone, email: email)
                },
                onToast: { msg in
                    viewModel.showChatToast(msg)
                }
            )
        }
        .sheet(item: $activeContactDraft) { draft in
            ContactCreatorSheetIOS(phone: draft.phone, email: draft.email)
        }
        .fullScreenCover(item: $activeBrowserItem) { item in
            TelefamInAppBrowserView(
                initialURLString: item.url,
                isDark: isDark,
                onToast: { msg in viewModel.showChatToast(msg) }
            )
        }
        .confirmationDialog(
            "Delete Message",
            isPresented: Binding(
                get: { deleteTargetMessage != nil },
                set: { if !$0 { deleteTargetMessage = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let target = deleteTargetMessage {
                let isMine = target.sender_id == viewModel.session?.user_id
                if isMine && !target.isPendingSync {
                    Button("Delete for everyone", role: .destructive) {
                        deleteTargetMessage = nil
                        Task { await viewModel.deleteMessageScoped(target, scope: "everyone") }
                    }
                }
                Button("Delete for me", role: .destructive) {
                    deleteTargetMessage = nil
                    Task { await viewModel.deleteMessageScoped(target, scope: "me") }
                }
            }
            Button("Cancel", role: .cancel) {
                deleteTargetMessage = nil
            }
        } message: {
            Text("Deleted messages are permanently removed without leaving any notice.")
        }
        .alert("Safety Number", isPresented: $showSafetyNumberAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.currentSafetyNumber.isEmpty ? "Session keys are initialized on your first message." : viewModel.currentSafetyNumber)
        }
        .alert(showComingSoonTitle ?? "", isPresented: Binding(
            get: { showComingSoonTitle != nil },
            set: { if !$0 { showComingSoonTitle = nil } }
        )) {
            Button("OK", role: .cancel) { showComingSoonTitle = nil }
        } message: {
            Text("\(showComingSoonTitle ?? "") is coming soon.")
        }
    }

    private func closeWithBookPageFlip() {
        typingDebounceTask?.cancel()
        viewModel.sendTypingIndicator(false)
        withAnimation(.easeIn(duration: 0.24)) {
            pageRotationDeg = -32
            pageOpacity = 0.0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
            onCloseThread()
        }
    }

    // MARK: - Floating Top Pill Header

    private var topFloatingHeader: some View {
        HStack(spacing: 8) {
            // Left circular '<' button
            Button {
                closeWithBookPageFlip()
            } label: {
                ArrowLeftVectorIcon()
                    .stroke(.white, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                    .frame(width: 20, height: 20)
                    .frame(width: 48, height: 48)
                    .background(Color.black.opacity(0.32))
                    .background(.ultraThinMaterial.opacity(0.55))
                    .clipShape(Circle())
            }
            .accessibilityLabel("Back to chats")

            // Center capsule pill (Avatar + Name + Live Status) -> tap opens peer profile with book transition
            Button {
                if let peerId = conversation.peer_user_id, !peerId.isEmpty {
                    onOpenPeerProfile(peerId)
                }
            } label: {
                HStack(spacing: 10) {
                    ZStack(alignment: .bottomTrailing) {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: 0x38BDF8), Color(hex: 0x2563EB)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 36, height: 36)
                            .overlay(
                                Text(initials)
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(.white)
                            )
                        if conversation.peer_online == true &&
                            conversation.allow_online != false &&
                            viewModel.privacySettings.online_indicators.lowercased() != "nobody" {
                            Circle()
                                .fill(Color(hex: 0x22C55E))
                                .frame(width: 10, height: 10)
                                .overlay(Circle().stroke(Color.black.opacity(0.6), lineWidth: 1.5))
                        }
                    }

                    VStack(alignment: .leading, spacing: 1) {
                        Text(displayTitle)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                        Text(statusSubtitle)
                            .font(.caption)
                            .foregroundColor(viewModel.isSelectedPeerTyping ? Color(hex: 0x60A5FA) : Color.white.opacity(0.76))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 10)
                .frame(height: 48)
                .background(Color.black.opacity(0.32))
                .background(.ultraThinMaterial.opacity(0.55))
                .clipShape(Capsule())
            }
            .accessibilityLabel("Open profile for \(displayTitle)")

            // Right Call + 3-dots pill
            HStack(spacing: 2) {
                Button {
                    showComingSoonTitle = "Voice & Video Call"
                } label: {
                    Image(systemName: "phone.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 44, height: 48)
                }
                .accessibilityLabel("Call")

                Menu {
                    Button {
                        mediaFilterTab = "media"
                        showMediaDocsSheet = true
                        Task { await viewModel.loadMediaLinksDocs(kind: "media") }
                    } label: {
                        Label("View Media, Links, Docs", systemImage: "photo.on.rectangle")
                    }
                    Button {
                        customHexDraft = conversation.bubble_color_hex ?? ""
                        showThemeCustomizerSheet = true
                    } label: {
                        Label("Change Theme & Bubble Color", systemImage: "paintpalette")
                    }
                    Button {
                        showSafetyNumberAlert = true
                    } label: {
                        Label("Safety Number", systemImage: "lock.shield")
                    }
                    Divider()
                    if let peerId = conversation.peer_user_id, !peerId.isEmpty {
                        Button(conversation.is_blocked == true ? "Unblock User" : "Block User", role: .destructive) {
                            Task {
                                if conversation.is_blocked == true {
                                    await viewModel.unblockSafetyUser(userId: peerId)
                                } else {
                                    await viewModel.blockOtherProfile(userId: peerId)
                                }
                            }
                        }
                        Button("Report User", role: .destructive) {
                            viewModel.openReportSheet(targetUserId: peerId)
                        }
                    }
                } label: {
                    MoreVertVectorIcon()
                        .fill(Color.white)
                        .frame(width: 18, height: 18)
                        .frame(width: 40, height: 48)
                }
                .accessibilityLabel("Conversation options")
            }
            .padding(.horizontal, 4)
            .frame(height: 48)
            .background(Color.black.opacity(0.32))
            .background(.ultraThinMaterial.opacity(0.55))
            .clipShape(Capsule())
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 6)
    }

    // MARK: - Empty Greeting Card (Screenshot Match)

    private var emptyGreetingCard: some View {
        VStack(spacing: 12) {
            Text("No messages here yet...")
                .font(.headline)
                .foregroundColor(.white)
            Text("Send a message or tap the greeting below.")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.88))
                .multilineTextAlignment(.center)

            Button {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.62)) {
                    enlargedGreetingPop = true
                }
                let greetingSticker = StickerItemIOS(
                    id: "stk_pigeon_wave",
                    pack_id: "telefam_greetings",
                    kind: "sticker",
                    title: "Hello!",
                    subtitle: "greeting wave pigeon hi",
                    emoji: "🕊️",
                    anim_preset: "pigeon_wave",
                    primary_color: "#3B82F6",
                    secondary_color: "#9333EA",
                    accent_color: "#22C55E"
                )
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
                    enlargedGreetingPop = false
                    Task { await viewModel.sendStickerMessage(greetingSticker) }
                }
            } label: {
                AnimatedStickerCanvas(
                    preset: "pigeon_wave",
                    emoji: "🕊️",
                    primaryHex: "#3B82F6",
                    secondaryHex: "#9333EA",
                    accentHex: "#22C55E",
                    size: 138
                )
                .scaleEffect(enlargedGreetingPop ? 1.24 : 1.0)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Send waving pigeon greeting sticker")
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 22)
        .frame(maxWidth: 278)
        .background(Color.black.opacity(0.30))
        .background(.ultraThinMaterial.opacity(0.45))
        .cornerRadius(24)
        .padding(.horizontal, 24)
    }

    // MARK: - Pinned Message Banner

    private func pinnedMessageBanner(pinnedId: String, preview: String) -> some View {
        HStack(spacing: 10) {
            Rectangle()
                .fill(Color(hex: 0x38A3F1))
                .frame(width: 3, height: 28)
                .cornerRadius(2)

            VStack(alignment: .leading, spacing: 1) {
                Text("Pinned Message")
                    .font(.caption2.weight(.bold))
                    .foregroundColor(Color(hex: 0x60A5FA))
                Text(preview)
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.92))
                    .lineLimit(1)
            }
            Spacer(minLength: 4)

            Button {
                Task { await viewModel.pinOrUnpinMessage(conversationId: conversation.id, message: nil) }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white.opacity(0.82))
                    .frame(width: 32, height: 32)
            }
            .accessibilityLabel("Unpin message")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color(hex: 0x232E3C).opacity(0.92))
        .cornerRadius(14)
        .padding(.horizontal, 12)
        .padding(.bottom, 4)
        .contentShape(Rectangle())
        .onTapGesture {
            scrollToMessageId = pinnedId
        }
    }

    // MARK: - Lazy Paginated Messages List

    private var messagesListView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 8) {
                    if viewModel.hasMoreMessages {
                        Button {
                            Task { await viewModel.loadOlderMessages() }
                        } label: {
                            HStack(spacing: 6) {
                                if viewModel.loadingOlderMessages {
                                    ProgressView().tint(.white).scaleEffect(0.8)
                                }
                                Text(viewModel.loadingOlderMessages ? "Loading history..." : "Load older messages")
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(.white)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Color.black.opacity(0.35))
                            .clipShape(Capsule())
                        }
                        .frame(minHeight: 44)
                    }

                    ForEach(viewModel.messages) { msg in
                        messageRow(msg)
                            .id(msg.id)
                            .transition(.asymmetric(
                                insertion: .move(edge: .bottom).combined(with: .opacity),
                                removal: .opacity
                            ))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            }
            .onChange(of: viewModel.messages.last?.id) { _, lastId in
                if let lastId {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.85)) {
                        proxy.scrollTo(lastId, anchor: .bottom)
                    }
                }
            }
            .onChange(of: scrollToMessageId) { _, targetId in
                if let targetId, !targetId.isEmpty {
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                        proxy.scrollTo(targetId, anchor: .center)
                    }
                    scrollToMessageId = nil
                }
            }
        }
    }

    @ViewBuilder
    private func messageRow(_ msg: ChatMessageItem) -> some View {
        let isMine = msg.sender_id == viewModel.session?.user_id
        let kind = msg.kind ?? "text"
        let currentOffset = swipeOffsets[msg.id] ?? 0
        let swipeRatio = min(1.0, abs(currentOffset) / 64.0)

        ZStack(alignment: isMine ? .trailing : .leading) {
            if abs(currentOffset) > 6 {
                Image(systemName: "arrowshape.turn.up.left.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 30, height: 30)
                    .background(Color(hex: 0x232E3C).opacity(0.88))
                    .clipShape(Circle())
                    .scaleEffect(0.7 + (0.35 * swipeRatio))
                    .opacity(Double(swipeRatio))
                    .padding(.horizontal, 6)
            }

            HStack(alignment: .bottom, spacing: 6) {
                if isMine { Spacer(minLength: 44) }

                VStack(alignment: isMine ? .trailing : .leading, spacing: 4) {
                    if kind == "sticker" || kind == "gif" || kind == "clip" {
                        VStack(alignment: isMine ? .trailing : .leading, spacing: 4) {
                            if msg.is_forwarded == true {
                                forwardedBadge(isMine: isMine)
                            }
                            if let rid = msg.reply_to_message_id, !rid.isEmpty {
                                replyQuoteBlock(
                                    sender: msg.reply_to_sender_name ?? "Reply",
                                    preview: msg.reply_to_preview ?? "",
                                    isMine: isMine,
                                    replyMsgId: rid
                                )
                            }
                            Button {
                                withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                                    enlargedStickerMessage = msg
                                }
                            } label: {
                                AnimatedStickerCanvas(
                                    preset: msg.anim_preset ?? "bounce",
                                    emoji: msg.sticker_emoji ?? "✨",
                                    primaryHex: msg.primary_color,
                                    secondaryHex: msg.secondary_color,
                                    accentHex: msg.accent_color,
                                    size: 132
                                )
                            }
                            .buttonStyle(.plain)

                            HStack(spacing: 4) {
                                Text(formatMessageTime(msg.created_at_ms ?? msg.created_at))
                                    .font(.caption2)
                                    .foregroundColor(.white.opacity(0.85))
                                if isMine {
                                    statusIndicatorView(status: msg.delivery_status ?? (msg.isPendingSync ? "sending" : "sent"))
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color.black.opacity(0.38))
                            .clipShape(Capsule())
                        }
                    } else if kind == "voice" {
                        voiceMessageBubble(msg: msg, isMine: isMine)
                    } else {
                        textMessageBubble(msg: msg, isMine: isMine)
                    }

                    if let reactions = msg.reactions, !reactions.isEmpty {
                        reactionPillsRow(msg: msg, reactions: reactions, isMine: isMine)
                    }
                }
                .offset(x: currentOffset)
                .contentShape(Rectangle())
                .onLongPressGesture(minimumDuration: 0.32) {
                    let gen = UIImpactFeedbackGenerator(style: .medium)
                    gen.impactOccurred()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        menuMessage = msg
                    }
                }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 20, coordinateSpace: .local)
                        .onChanged { value in
                            guard abs(value.translation.width) > abs(value.translation.height) * 1.25 else { return }
                            let dx = isMine
                                ? max(-76, min(0, value.translation.width))
                                : min(76, max(0, value.translation.width))
                            swipeOffsets[msg.id] = dx
                            if abs(dx) >= 56 && swipeTriggeredId != msg.id {
                                swipeTriggeredId = msg.id
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            }
                        }
                        .onEnded { value in
                            let dx = swipeOffsets[msg.id] ?? 0
                            if abs(dx) >= 54 || abs(value.translation.width) >= 62 {
                                viewModel.startReplyToMessage(msg)
                            }
                            swipeTriggeredId = nil
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                                swipeOffsets[msg.id] = 0
                            }
                        }
                )

                if !isMine { Spacer(minLength: 44) }
            }
        }
    }

    private func forwardedBadge(isMine: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "arrowshape.turn.up.right.fill")
                .font(.system(size: 10))
            Text("Forwarded")
                .font(.caption2.weight(.semibold))
        }
        .foregroundColor(isMine ? activePalette.outgoingMeta : activePalette.senderNameColor)
    }

    private func replyQuoteBlock(sender: String, preview: String, isMine: Bool, replyMsgId: String) -> some View {
        HStack(spacing: 6) {
            Rectangle()
                .fill(isMine ? Color.white.opacity(0.85) : activePalette.senderNameColor)
                .frame(width: 3)
                .cornerRadius(1.5)
            VStack(alignment: .leading, spacing: 1) {
                Text(sender.isEmpty ? "Reply" : sender)
                    .font(.caption2.weight(.bold))
                    .foregroundColor(isMine ? .white : activePalette.senderNameColor)
                    .lineLimit(1)
                Text(preview.isEmpty ? "Message" : preview)
                    .font(.caption2)
                    .foregroundColor(isMine ? activePalette.outgoingText.opacity(0.86) : activePalette.incomingMeta)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(isMine ? Color.black.opacity(0.16) : Color.white.opacity(0.08))
        .cornerRadius(8)
        .onTapGesture {
            scrollToMessageId = replyMsgId
        }
    }

    private func reactionPillsRow(msg: ChatMessageItem, reactions: [MessageReactionItemIOS], isMine: Bool) -> some View {
        let grouped = Dictionary(grouping: reactions, by: { $0.emoji })
        let orderedKeys = grouped.keys.sorted()
        let myId = viewModel.session?.user_id ?? ""

        return HStack(spacing: 5) {
            ForEach(orderedKeys, id: \.self) { emoji in
                let items = grouped[emoji] ?? []
                let iReacted = items.contains { $0.user_id == myId }
                Button {
                    Task { await viewModel.toggleMessageReaction(msg, emoji: emoji) }
                } label: {
                    HStack(spacing: 3) {
                        Text(emoji).font(.system(size: 13))
                        if items.count > 1 {
                            Text("\(items.count)")
                                .font(.caption2.weight(.bold))
                                .foregroundColor(.white)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(iReacted ? Color(hex: 0x38A3F1).opacity(0.92) : Color(hex: 0x232E3C).opacity(0.90))
                    .clipShape(Capsule())
                    .overlay(
                        Capsule().stroke(Color.white.opacity(iReacted ? 0.55 : 0.14), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func textMessageBubble(msg: ChatMessageItem, isMine: Bool) -> some View {
        let isLong = msg.body.count > 220
        let expanded = expandedMessageIds.contains(msg.id)
        let shownText = (isLong && !expanded) ? String(msg.body.prefix(200)) + "..." : msg.body

        return VStack(alignment: .trailing, spacing: 4) {
            VStack(alignment: .leading, spacing: 4) {
                if msg.is_forwarded == true {
                    forwardedBadge(isMine: isMine)
                }
                if let rid = msg.reply_to_message_id, !rid.isEmpty {
                    replyQuoteBlock(
                        sender: msg.reply_to_sender_name ?? "Reply",
                        preview: msg.reply_to_preview ?? "",
                        isMine: isMine,
                        replyMsgId: rid
                    )
                }
                let linkTint = isMine ? Color(hex: 0xE0F2FE) : activePalette.senderNameColor
                let otpBg = isMine ? Color.white.opacity(0.20) : activePalette.senderNameColor.opacity(0.16)
                MessageSpanRendererIOS(
                    text: shownText,
                    isMine: isMine,
                    textColor: isMine ? activePalette.outgoingText : activePalette.incomingText,
                    linkColor: linkTint,
                    otpHighlightBg: otpBg,
                    regionHint: Locale.current.region?.identifier ?? "KE",
                    onDetectionTapped: { det in
                        if det.type == .url && !det.isSuspicious {
                            activeBrowserItem = InAppBrowserURLItemIOS(url: det.normalizedValue)
                        } else {
                            activeSmartDetection = det
                        }
                    },
                    onOtpCopied: { _ in
                        viewModel.showChatToast("Code copied")
                    }
                )

                if isLong {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            if expanded { expandedMessageIds.remove(msg.id) }
                            else { expandedMessageIds.insert(msg.id) }
                        }
                    } label: {
                        Text(expanded ? "Read less" : "Read more")
                            .font(.caption.weight(.bold))
                            .foregroundColor(isMine ? activePalette.outgoingText.opacity(0.9) : activePalette.senderNameColor)
                    }
                    .frame(minHeight: 28)
                }
            }

            HStack(spacing: 5) {
                if msg.is_edited == true {
                    Text("edited")
                        .font(.caption2)
                        .foregroundColor(isMine ? activePalette.outgoingMeta : activePalette.incomingMeta)
                }
                Text(formatMessageTime(msg.created_at_ms ?? msg.created_at))
                    .font(.caption2)
                    .foregroundColor(isMine ? activePalette.outgoingMeta : activePalette.incomingMeta)
                if isMine {
                    statusIndicatorView(status: msg.delivery_status ?? (msg.isPendingSync ? "sending" : "sent"))
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(bubbleBackground(isMine: isMine))
        .cornerRadius(18)
    }

    private func voiceMessageBubble(msg: ChatMessageItem, isMine: Bool) -> some View {
        let isConsumed = msg.is_consumed == true
        let isViewOnce = msg.is_view_once == true
        let isPlaying = viewModel.playingVoiceMessageId == msg.id
        let durSec = max(1, (msg.duration_ms ?? 2000) / 1000)

        return VStack(alignment: .leading, spacing: 5) {
            if msg.is_forwarded == true {
                forwardedBadge(isMine: isMine)
            }
            if let rid = msg.reply_to_message_id, !rid.isEmpty {
                replyQuoteBlock(
                    sender: msg.reply_to_sender_name ?? "Reply",
                    preview: msg.reply_to_preview ?? "",
                    isMine: isMine,
                    replyMsgId: rid
                )
            }
            HStack(spacing: 10) {
                Button {
                    if !isConsumed {
                        Task {
                            await viewModel.playMessageVoice(
                                messageId: msg.id,
                                isOutgoing: isMine,
                                isViewOnce: isViewOnce,
                                timerSec: msg.view_once_timer_sec ?? 10
                            )
                        }
                    }
                } label: {
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.22))
                            .frame(width: 40, height: 40)
                        Image(systemName: isConsumed ? "waveform.slash" : (isPlaying ? "pause.fill" : "play.fill"))
                            .foregroundColor(isMine ? activePalette.outgoingText : activePalette.incomingText)
                    }
                }
                .disabled(isConsumed)
                .frame(minWidth: 44, minHeight: 44)

                VStack(alignment: .leading, spacing: 4) {
                    if isConsumed {
                        Text("Voice note listened & removed")
                            .font(.subheadline)
                            .italic()
                            .foregroundColor(isMine ? activePalette.outgoingText.opacity(0.85) : activePalette.incomingMeta)
                    } else {
                        HStack(spacing: 6) {
                            if isViewOnce {
                                Text("1")
                                    .font(.caption2.weight(.bold))
                                    .foregroundColor(.white)
                                    .frame(width: 18, height: 18)
                                    .background(Circle().strokeBorder(Color.white, lineWidth: 1.5))
                            }
                            Text(isPlaying && isViewOnce && viewModel.activeViewOnceRemainingSec > 0
                                 ? "View once (\(viewModel.activeViewOnceRemainingSec)s)"
                                 : (isViewOnce ? "View-once voice note" : "Voice \(durSec)s"))
                                .font(.subheadline.weight(.medium))
                                .foregroundColor(isMine ? activePalette.outgoingText : activePalette.incomingText)
                        }
                    }
                    HStack(spacing: 5) {
                        Text(formatMessageTime(msg.created_at_ms ?? msg.created_at))
                            .font(.caption2)
                            .foregroundColor(isMine ? activePalette.outgoingMeta : activePalette.incomingMeta)
                        if isMine {
                            statusIndicatorView(status: msg.delivery_status ?? (msg.isPendingSync ? "sending" : "sent"))
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(bubbleBackground(isMine: isMine))
        .cornerRadius(18)
    }

    @ViewBuilder
    private func bubbleBackground(isMine: Bool) -> some View {
        if isMine {
            if let custom = customBubbleColor {
                custom
            } else {
                LinearGradient(
                    colors: [activePalette.outgoingStart, activePalette.outgoingEnd],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            }
        } else {
            activePalette.incomingBubble
        }
    }

    // 4-state message status indicator respecting read receipt privacy
    @ViewBuilder
    private func statusIndicatorView(status: String) -> some View {
        let canSeeReceipts = viewModel.privacySettings.read_receipts && (conversation.allow_read_receipts != false)
        let effective = (!canSeeReceipts && status == "seen") ? "delivered" : status

        switch effective {
        case "sending":
            TimelineView(.periodic(from: .now, by: 0.45)) { ctx in
                let step = Int(ctx.date.timeIntervalSince1970 * 2.2) % 4
                Image(systemName: "clock")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(activePalette.outgoingMeta)
                    .rotationEffect(.degrees(Double(step) * 45.0))
            }
        case "delivered":
            ZStack {
                Circle()
                    .fill(TelefamColors.crimson)
                    .frame(width: 14, height: 14)
                Image(systemName: "checkmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundColor(.white)
            }
        case "seen":
            Circle()
                .fill(Color(hex: 0x38BDF8))
                .frame(width: 15, height: 15)
                .overlay(
                    Text(String(initials.prefix(1)))
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(.white)
                )
                .overlay(Circle().stroke(Color.white.opacity(0.8), lineWidth: 1))
        default:
            Image(systemName: "checkmark")
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(activePalette.outgoingMeta)
        }
    }

    // MARK: - Bottom Floating Capsule Composer (Exact Screenshot Layout)

    private var bottomFloatingComposer: some View {
        VStack(spacing: 6) {
            if let replyMsg = viewModel.replyingToMessage {
                composerContextBanner(
                    title: "Replying to \(viewModel.replyingToSenderName)",
                    subtitle: (replyMsg.preview_text ?? replyMsg.body).trimmingCharacters(in: .whitespacesAndNewlines),
                    onClose: { viewModel.cancelReplyMessage() }
                )
            } else if let editMsg = viewModel.editingMessage {
                composerContextBanner(
                    title: "Edit message",
                    subtitle: editMsg.body,
                    onClose: {
                        viewModel.cancelEditMessage()
                        draftText = ""
                    }
                )
            }

            if viewModel.isRecordingVoice {
                HStack(spacing: 10) {
                    Circle()
                        .fill(TelefamColors.crimson)
                        .frame(width: 10, height: 10)
                    Text(String(format: "%.1fs", Double(viewModel.voiceRecordingMs) / 1000.0))
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.white)
                    if viewModel.isPausedVoicePreview {
                        Button(viewModel.voiceViewOnce ? "View Once \(viewModel.voiceViewOnceTimerSec)s" : "View Once Off") {
                            if !viewModel.voiceViewOnce {
                                viewModel.voiceViewOnce = true
                                viewModel.voiceViewOnceTimerSec = 10
                            } else if viewModel.voiceViewOnceTimerSec == 10 {
                                viewModel.voiceViewOnceTimerSec = 30
                            } else if viewModel.voiceViewOnceTimerSec == 30 {
                                viewModel.voiceViewOnceTimerSec = 5
                            } else {
                                viewModel.voiceViewOnce = false
                            }
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(viewModel.voiceViewOnce ? TelefamColors.crimson : Color.white.opacity(0.18))
                        .clipShape(Capsule())
                    }
                    Spacer()
                    Button {
                        viewModel.cancelVoiceRecording()
                    } label: {
                        Image(systemName: "trash.fill")
                            .foregroundColor(.white)
                            .frame(width: 40, height: 40)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Color.black.opacity(0.55))
                .clipShape(Capsule())
                .padding(.horizontal, 12)
            }

            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Button {
                        showStickerPicker = true
                    } label: {
                        Image(systemName: "face.smiling")
                            .font(.system(size: 21))
                            .foregroundColor(.white.opacity(0.84))
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Open stickers, GIFs and clips")

                    TextField(
                        "",
                        text: $draftText,
                        prompt: Text("Message")
                            .foregroundColor(.white.opacity(0.68))
                    )
                    .font(.body)
                    .foregroundColor(.white)
                    .onChange(of: draftText) { _, val in
                        let hasChars = !val.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        viewModel.sendTypingIndicator(hasChars)
                        typingDebounceTask?.cancel()
                        if hasChars {
                            typingDebounceTask = Task {
                                try? await Task.sleep(nanoseconds: 3_000_000_000)
                                if !Task.isCancelled {
                                    await MainActor.run { viewModel.sendTypingIndicator(false) }
                                }
                            }
                        }
                    }

                    if draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !viewModel.isRecordingVoice {
                        Button {
                            showComingSoonTitle = "Gifts"
                        } label: {
                            Image(systemName: "gift")
                                .font(.system(size: 19))
                                .foregroundColor(.white.opacity(0.84))
                                .frame(width: 40, height: 44)
                        }
                        .accessibilityLabel("Gift coming soon")

                        Button {
                            showComingSoonTitle = "File Attachments"
                        } label: {
                            Image(systemName: "paperclip")
                                .font(.system(size: 19))
                                .foregroundColor(.white.opacity(0.84))
                                .frame(width: 40, height: 44)
                        }
                        .accessibilityLabel("Attach file coming soon")
                    }
                }
                .padding(.horizontal, 8)
                .frame(height: 48)
                .background(Color.black.opacity(0.36))
                .background(.ultraThinMaterial.opacity(0.5))
                .clipShape(Capsule())

                // Circular blue/red Mic or Send button
                if !draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button {
                        let body = draftText
                        draftText = ""
                        viewModel.sendTypingIndicator(false)
                        Task { await viewModel.sendE2EEMessage(body: body, kind: "text") }
                    } label: {
                        PaperPlaneSendVectorIcon()
                            .fill(Color.white)
                            .frame(width: 20, height: 20)
                            .frame(width: 48, height: 48)
                            .background(Color(hex: 0x38A3F1))
                            .clipShape(Circle())
                    }
                    .accessibilityLabel("Send message")
                } else if viewModel.isPausedVoicePreview {
                    HStack(spacing: 6) {
                        Button {
                            viewModel.toggleVoicePreviewPlay()
                        } label: {
                            Image(systemName: "play.fill")
                                .foregroundColor(.white)
                                .frame(width: 44, height: 48)
                                .background(Color.black.opacity(0.45))
                                .clipShape(Circle())
                        }
                        Button {
                            Task { await viewModel.sendRecordedVoiceNote() }
                        } label: {
                            PaperPlaneSendVectorIcon()
                                .fill(Color.white)
                                .frame(width: 20, height: 20)
                                .frame(width: 48, height: 48)
                                .background(TelefamColors.crimson)
                                .clipShape(Circle())
                        }
                    }
                } else {
                    Button {
                        viewModel.toggleVoiceRecording()
                    } label: {
                        Image(systemName: viewModel.isRecordingVoice ? "pause.fill" : "mic.fill")
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 48, height: 48)
                            .background(viewModel.isRecordingVoice ? TelefamColors.crimson : Color(hex: 0x38A3F1))
                            .clipShape(Circle())
                    }
                    .accessibilityLabel(viewModel.isRecordingVoice ? "Pause voice note" : "Record voice note")
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 10)
        }
    }

    // MARK: - Media, Links, Docs Sheet

    private var mediaLinksDocsSheet: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker("Category", selection: $mediaFilterTab) {
                    Text("Media").tag("media")
                    Text("Links").tag("links")
                    Text("Docs").tag("docs")
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .onChange(of: mediaFilterTab) { _, tab in
                    Task { await viewModel.loadMediaLinksDocs(kind: tab) }
                }

                if viewModel.isLoadingMediaFilter {
                    Spacer()
                    ProgressView().tint(TelefamColors.crimson)
                    Spacer()
                } else if viewModel.mediaFilterItems.isEmpty {
                    Spacer()
                    Text("No \(mediaFilterTab) shared in this chat yet")
                        .font(.subheadline)
                        .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                    Spacer()
                } else {
                    List(viewModel.mediaFilterItems) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.body)
                                .font(.body)
                                .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                            Text(formatMessageTime(item.created_at_ms ?? item.created_at))
                                .font(.caption)
                                .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Media, Links & Docs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { showMediaDocsSheet = false }
                }
            }
        }
    }

    // MARK: - Per-Chat Theme & Bubble Color Customizer Sheet

    private var chatThemeAndBubbleSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Select Theme")
                        .font(.headline)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 94), spacing: 10)], spacing: 10) {
                        ForEach(TelefamChatThemesIOS.all) { theme in
                            let selected = activeThemeSpec.id == theme.id
                            Button {
                                Task {
                                    await viewModel.updateActiveConversationTheme(
                                        themeId: theme.id,
                                        bubbleColorHex: conversation.bubble_color_hex ?? ""
                                    )
                                }
                            } label: {
                                VStack(spacing: 6) {
                                    Text(theme.emoji).font(.title2)
                                    Text(theme.name).font(.caption.weight(.semibold))
                                        .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                                }
                                .frame(maxWidth: .infinity, minHeight: 74)
                                .background(theme.palette(isDark: isDark).wallpaperTop)
                                .cornerRadius(14)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14)
                                        .stroke(selected ? TelefamColors.crimson : Color.clear, lineWidth: 2)
                                )
                            }
                        }
                    }

                    Text("Bubble Color")
                        .font(.headline)
                    let presets = ["", "#2563EB", "#E11D48", "#7C3AED", "#059669", "#EA580C", "#0891B2"]
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(presets, id: \.self) { hex in
                                let active = (conversation.bubble_color_hex ?? "") == hex
                                Button {
                                    Task {
                                        await viewModel.updateActiveConversationTheme(
                                            themeId: activeThemeSpec.id,
                                            bubbleColorHex: hex
                                        )
                                    }
                                } label: {
                                    Circle()
                                        .fill(telefamColorFromHex(hex) ?? activePalette.outgoingStart)
                                        .frame(width: 44, height: 44)
                                        .overlay(
                                            Circle().stroke(active ? Color.white : Color.clear, lineWidth: 3)
                                        )
                                        .overlay {
                                            if hex.isEmpty {
                                                Text("Auto").font(.caption2.bold()).foregroundColor(.white)
                                            }
                                        }
                                }
                            }
                        }
                    }
                }
                .padding(16)
            }
            .navigationTitle("Chat Theme & Bubbles")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { showThemeCustomizerSheet = false }
                }
            }
        }
    }

    private func composerContextBanner(title: String, subtitle: String, onClose: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Rectangle()
                .fill(Color(hex: 0x38A3F1))
                .frame(width: 3, height: 28)
                .cornerRadius(1.5)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.caption2.weight(.bold))
                    .foregroundColor(Color(hex: 0x60A5FA))
                    .lineLimit(1)
                Text(subtitle.isEmpty ? "Message" : subtitle)
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.9))
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white.opacity(0.84))
                    .frame(width: 32, height: 32)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color(hex: 0x232E3C).opacity(0.92))
        .cornerRadius(14)
        .padding(.horizontal, 12)
    }

    // MARK: - Telegram-Style Long Press Overlay Menu (Exact Dark Pill + Connector Dots + Action Card)

    private func longPressOverlayView(for msg: ChatMessageItem) -> some View {
        let isPinned = conversation.pinned_message_id == msg.id
        let allowCopy = canCopyMessage(msg)
        let allowForward = canForwardMessage(msg)
        let allowEdit = canEditMessage(msg)
        let myId = viewModel.session?.user_id ?? ""
        let myCurrentEmoji = msg.reactions?.first(where: { $0.user_id == myId })?.emoji

        return ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(.easeOut(duration: 0.16)) { menuMessage = nil }
                }

            VStack(alignment: .center, spacing: 4) {
                // Top dark emoji reaction bar + circular ⌄ button
                HStack(spacing: 6) {
                    ForEach(quickReactionEmojis, id: \.self) { emoji in
                        let selected = myCurrentEmoji == emoji
                        Button {
                            withAnimation(.easeOut(duration: 0.15)) { menuMessage = nil }
                            Task { await viewModel.toggleMessageReaction(msg, emoji: emoji) }
                        } label: {
                            Text(emoji)
                                .font(.system(size: 24))
                                .frame(width: 36, height: 36)
                                .background(selected ? Color.white.opacity(0.18) : Color.clear)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                    Button {
                        menuMessage = nil
                        emojiPickerTargetMessage = msg
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white.opacity(0.88))
                            .frame(width: 32, height: 32)
                            .background(Color.white.opacity(0.14))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color(hex: 0x232E3C))
                .clipShape(Capsule())
                .shadow(color: .black.opacity(0.42), radius: 12, y: 4)

                // Thought-bubble descending connector dots matching screenshot
                VStack(alignment: .trailing, spacing: 3) {
                    Circle()
                        .fill(Color(hex: 0x232E3C))
                        .frame(width: 11, height: 11)
                    Circle()
                        .fill(Color(hex: 0x232E3C))
                        .frame(width: 6, height: 6)
                        .padding(.trailing, 8)
                }
                .frame(width: 240, alignment: .trailing)

                // Dark vertical menu card
                VStack(spacing: 0) {
                    menuActionButton(title: "Reply", systemImage: "arrowshape.turn.up.left") {
                        menuMessage = nil
                        viewModel.startReplyToMessage(msg)
                    }
                    if allowCopy {
                        menuActionButton(title: "Copy", systemImage: "doc.on.doc") {
                            UIPasteboard.general.string = msg.body
                            menuMessage = nil
                            viewModel.showChatToast("Copied to clipboard")
                        }
                    }
                    if allowForward {
                        menuActionButton(title: "Forward", systemImage: "arrowshape.turn.up.right") {
                            menuMessage = nil
                            viewModel.openForwardPicker(msg)
                        }
                    }
                    menuActionButton(title: isPinned ? "Unpin" : "Pin", systemImage: isPinned ? "pin.slash" : "pin") {
                        menuMessage = nil
                        Task { await viewModel.pinOrUnpinMessage(conversationId: conversation.id, message: msg) }
                    }
                    if allowEdit {
                        menuActionButton(title: "Edit", systemImage: "pencil") {
                            menuMessage = nil
                            viewModel.startEditMessage(msg)
                        }
                    }
                    menuActionButton(title: "Delete", systemImage: "trash", isDestructive: true) {
                        menuMessage = nil
                        deleteTargetMessage = msg
                    }
                }
                .frame(width: 230)
                .background(Color(hex: 0x232E3C))
                .cornerRadius(16)
                .shadow(color: .black.opacity(0.45), radius: 16, y: 6)
            }
            .padding(.horizontal, 16)
        }
    }

    private func menuActionButton(
        title: String,
        systemImage: String,
        isDestructive: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: systemImage)
                    .font(.system(size: 16, weight: .medium))
                    .frame(width: 22)
                    .foregroundColor(isDestructive ? Color(hex: 0xF87171) : .white)
                Text(title)
                    .font(.body.weight(.medium))
                    .foregroundColor(isDestructive ? Color(hex: 0xF87171) : .white)
                Spacer()
            }
            .padding(.horizontal, 16)
            .frame(height: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func extendedEmojiSheet(for msg: ChatMessageItem) -> some View {
        NavigationStack {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 6), spacing: 12) {
                ForEach(extendedReactionEmojis, id: \.self) { emoji in
                    Button {
                        emojiPickerTargetMessage = nil
                        Task { await viewModel.toggleMessageReaction(msg, emoji: emoji) }
                    } label: {
                        Text(emoji)
                            .font(.system(size: 30))
                            .frame(width: 48, height: 48)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(18)
            .navigationTitle("React")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { emojiPickerTargetMessage = nil }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func forwardPickerSheet(for sourceMsg: ChatMessageItem) -> some View {
        let targets = viewModel.conversations.filter { ($0.is_deleted != true) && ($0.is_archived != true) }
        return NavigationStack {
            List(targets) { conv in
                let selected = selectedForwardConvIds.contains(conv.id)
                let title = conv.peer_user_id.map { viewModel.displayName(forUserId: $0, fallback: conv.title) } ?? conv.title
                Button {
                    if selected { selectedForwardConvIds.remove(conv.id) }
                    else { selectedForwardConvIds.insert(conv.id) }
                } label: {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(Color(hex: 0x2563EB))
                            .frame(width: 38, height: 38)
                            .overlay(
                                Text(String(title.prefix(2)).uppercased())
                                    .font(.caption.bold())
                                    .foregroundColor(.white)
                            )
                        VStack(alignment: .leading, spacing: 2) {
                            Text(title)
                                .font(.body.weight(.semibold))
                                .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                            Text(conv.last_message_preview ?? "")
                                .font(.caption)
                                .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                                .lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundColor(selected ? TelefamColors.crimson : TelefamColors.inkSecondary(isDark: isDark))
                    }
                }
            }
            .navigationTitle("Forward to...")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { viewModel.dismissForwardPicker() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send (\(selectedForwardConvIds.count))") {
                        let picked = targets.filter { selectedForwardConvIds.contains($0.id) }
                        selectedForwardConvIds.removeAll()
                        Task { await viewModel.confirmForwardMessage(to: picked) }
                    }
                    .disabled(selectedForwardConvIds.isEmpty)
                }
            }
        }
    }

    private func formatMessageTime(_ ms: Int64) -> String {
        guard ms > 0 else { return "" }
        let d = Date(timeIntervalSince1970: TimeInterval(ms) / 1000.0)
        let f = DateFormatter()
        f.timeStyle = .short
        return f.string(from: d)
    }
}
