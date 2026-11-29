import SwiftUI

struct WorkspaceView: View {
    @ObservedObject var viewModel: TelefamViewModel
    @ObservedObject var network: NetworkMonitor
    @Environment(\.horizontalSizeClass) private var sizeClass

    @State private var messageDraft = ""
    @State private var showNewChatSheet = false
    @State private var newChatTitle = ""
    @State private var showNotificationsSheet = false
    @State private var showSavedVideosSheet = false
    @State private var showSafetyPreferencesSheet = false
    @State private var isBottomBarVisible = true

    private var isDark: Bool { viewModel.isDarkTheme }
    private var isFeedsTab: Bool { viewModel.activeTab == .feeds }
    private var isProfileTab: Bool { viewModel.activeTab == .profile }
    private let brandRed = TelefamColors.crimson

    private var pillBg: Color {
        isDark ? TelefamColors.darkHomePill : TelefamColors.crimsonDark
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                if viewModel.activeTab == .contacts {
                    ContactsTopBarView(viewModel: viewModel, networkQuality: network.quality)
                } else if !isFeedsTab && !isProfileTab && !(viewModel.activeTab == .chats && viewModel.selectedConversationId != nil) {
                    topBar
                }

                ZStack {
                    (isFeedsTab ? Color.black : TelefamColors.background(isDark: isDark))
                    if sizeClass == .regular {
                        HStack(spacing: 0) {
                            sideRail
                            Rectangle()
                                .fill(isFeedsTab ? Color.white.opacity(0.12) : TelefamColors.border(isDark: isDark))
                                .frame(width: 1)
                            if viewModel.activeTab == .contacts {
                                ContactsContentView(
                                    viewModel: viewModel,
                                    networkQuality: network.quality,
                                    isRegularWidth: true,
                                    onBottomBarVisibilityChange: { _ in }
                                )
                            } else {
                                mainContent
                            }
                        }
                    } else {
                        if viewModel.activeTab == .contacts {
                            ContactsContentView(
                                viewModel: viewModel,
                                networkQuality: network.quality,
                                isRegularWidth: false,
                                onBottomBarVisibilityChange: { visible in
                                    withAnimation(.easeInOut(duration: 0.22)) {
                                        isBottomBarVisible = visible
                                    }
                                }
                            )
                            .telefamSwipeBack {
                                viewModel.activeTab = .chats
                                isBottomBarVisible = true
                            }
                        } else {
                            mainContent
                        }
                    }
                }
                .clipShape(TopRoundedShape(radius: (viewModel.activeTab == .contacts || isFeedsTab || isProfileTab || (viewModel.activeTab == .chats && viewModel.selectedConversationId != nil)) ? 0 : 24))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(
                (isFeedsTab ? Color.black : ((isProfileTab || (viewModel.activeTab == .chats && viewModel.selectedConversationId != nil)) ? TelefamColors.background(isDark: isDark) : brandRed))
                    .ignoresSafeArea(edges: .top)
            )

            if sizeClass != .regular,
               (viewModel.activeTab != .chats || viewModel.selectedConversationId == nil),
               isBottomBarVisible {
                bottomBar
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if viewModel.showFeedSearch {
                FeedSearchView(viewModel: viewModel, networkQuality: network.quality)
                    .zIndex(20)
            }
            if !viewModel.otherProfileStack.isEmpty {
                OtherProfileView(
                    viewModel: viewModel,
                    networkQuality: network.quality,
                    isRegularWidth: sizeClass == .regular
                )
                .zIndex(21)
                .transition(.move(edge: .trailing))
            }
            if let tag = viewModel.activeHashtagTag {
                HashtagDiscoveryView(tag: tag, viewModel: viewModel, networkQuality: network.quality)
                    .zIndex(22)
            }
            if let audioId = viewModel.activeAudioId {
                AudioDiscoveryView(audioId: audioId, viewModel: viewModel, networkQuality: network.quality)
                    .zIndex(23)
            }
            if viewModel.showModalFeedPlayer {
                FeedModalPlayerView(viewModel: viewModel, networkQuality: network.quality)
                    .zIndex(24)
            }
            if viewModel.showLiveComingSoon {
                LiveComingSoonView {
                    viewModel.showLiveComingSoon = false
                    viewModel.resumeMainFeedIfVisible(quality: network.quality)
                }
                .zIndex(25)
            }
            if viewModel.isPrivacySettingsOpen {
                PrivacySettingsView(viewModel: viewModel)
                    .zIndex(26)
                    .transition(.move(edge: .trailing))
            }
            if viewModel.isThemeSelectorOpen {
                ThemeSelectorView(viewModel: viewModel)
                    .zIndex(27)
                    .transition(.move(edge: .bottom))
            }

            if let activeToast = viewModel.chatToastMessage ?? viewModel.otherProfileToast ?? viewModel.contactsToastMessage ?? viewModel.ownerProfileToast {
                Text(activeToast)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Color.black.opacity(0.88))
                    .cornerRadius(20)
                    .padding(.bottom, 84)
                    .zIndex(30)
            }
        }
        .sheet(isPresented: $showNewChatSheet) {
            NavigationStack {
                Form {
                    TextField("Recipient name or email", text: $newChatTitle)
                }
                .navigationTitle("Start chat")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { showNewChatSheet = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Create") {
                            let title = newChatTitle
                            newChatTitle = ""
                            showNewChatSheet = false
                            Task { await viewModel.createConversationOfflineFirst(title: title) }
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showNotificationsSheet) {
            notificationsSheetView
        }
        .sheet(isPresented: $showSavedVideosSheet) {
            SavedVideosSheetIOS(viewModel: viewModel, networkQuality: network.quality)
        }
        .sheet(isPresented: $showSafetyPreferencesSheet) {
            SafetyPreferencesSheetIOS(viewModel: viewModel, networkQuality: network.quality)
        }
        .fullScreenCover(isPresented: $viewModel.isPostComposerOpen) {
            PostCreatorView(viewModel: viewModel, networkQuality: network.quality)
        }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                SearchVectorIcon()
                    .stroke(Color.white.opacity(0.72), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .frame(width: 18, height: 18)
                TextField(
                    "",
                    text: $viewModel.homeSearchQuery,
                    prompt: Text("Search chats, people, groups")
                        .font(.system(size: 14))
                        .foregroundColor(.white.opacity(0.72))
                )
                .font(.system(size: 14))
                .foregroundColor(.white)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                if !viewModel.homeSearchQuery.isEmpty {
                    Button {
                        viewModel.homeSearchQuery = ""
                    } label: {
                        PlusVectorIcon()
                            .stroke(Color.white.opacity(0.72), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                            .rotationEffect(.degrees(45))
                            .frame(width: 15, height: 15)
                    }
                }
            }
            .padding(.horizontal, 14)
            .frame(height: TelefamMetrics.searchBarHeight)
            .background(pillBg)
            .overlay(
                RoundedRectangle(cornerRadius: TelefamMetrics.searchBarRadius)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
            .cornerRadius(TelefamMetrics.searchBarRadius)

            Button {
                viewModel.toggleTheme()
            } label: {
                HStack(spacing: 6) {
                    if isDark {
                        MoonVectorIcon()
                            .stroke(brandRed, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                            .frame(width: 15, height: 15)
                    } else {
                        SunVectorIcon()
                            .stroke(Color(red: 251.0 / 255.0, green: 191.0 / 255.0, blue: 36.0 / 255.0), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                            .frame(width: 15, height: 15)
                    }
                    Text(isDark ? "Dark" : "Light")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 13)
                .frame(height: TelefamMetrics.themePillHeight)
                .background(pillBg)
                .overlay(
                    RoundedRectangle(cornerRadius: TelefamMetrics.themePillRadius)
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                )
                .cornerRadius(TelefamMetrics.themePillRadius)
            }
            .frame(minHeight: TelefamMetrics.minTouchSize)

            Button {
                showNotificationsSheet = true
                Task { await viewModel.refreshNotifications(quality: network.quality) }
            } label: {
                ZStack(alignment: .topTrailing) {
                    BellVectorIcon()
                        .fill(Color.white)
                        .frame(width: TelefamMetrics.topIconSize, height: TelefamMetrics.topIconSize)
                    if viewModel.unreadNotificationCount > 0 {
                        Circle()
                            .fill(Color.white)
                            .frame(width: 8, height: 8)
                            .offset(x: 2, y: -2)
                    }
                }
                .frame(width: TelefamMetrics.topIconTouch, height: TelefamMetrics.topIconTouch)
            }

            Menu {
                Button("Sync") {
                    Task { await viewModel.syncAll(quality: network.quality) }
                }
                Button("Edit profile") {
                    viewModel.openEditProfile()
                }
                Button("Privacy Settings") {
                    viewModel.openPrivacySettings()
                }
                Divider()
                Button("Sign out", role: .destructive) {
                    viewModel.signOut()
                }
            } label: {
                MoreVertVectorIcon()
                    .fill(Color.white)
                    .frame(width: TelefamMetrics.topIconSize, height: TelefamMetrics.topIconSize)
                    .frame(width: TelefamMetrics.topIconTouch, height: TelefamMetrics.topIconTouch)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private var mainContent: some View {
        switch viewModel.activeTab {
        case .chats:
            chatsMainContent
        case .feeds:
            FeedView(viewModel: viewModel, networkQuality: network.quality)
        case .profile:
            OwnerProfileView(
                viewModel: viewModel,
                networkQuality: network.quality,
                isRegularWidth: sizeClass == .regular,
                bottomNavInsetPadding: sizeClass == .regular ? 18 : 74,
                onBottomBarVisibilityChange: { visible in
                    guard sizeClass != .regular else { return }
                    withAnimation(.easeInOut(duration: 0.22)) {
                        isBottomBarVisible = visible
                    }
                }
            )
            .telefamSwipeBack(enabled: sizeClass != .regular) {
                viewModel.activeTab = .chats
                isBottomBarVisible = true
            }
        case .contacts:
            EmptyView()
        }
    }

    @ViewBuilder
    private var chatsMainContent: some View {
        if let convId = viewModel.selectedConversationId,
           let conv = viewModel.conversations.first(where: { $0.id == convId }) {
            ChatThreadView(
                viewModel: viewModel,
                conversation: conv,
                isRegularWidth: sizeClass == .regular,
                onOpenPeerProfile: { peerId in
                    viewModel.openOtherProfile(userId: peerId, source: .chats)
                },
                onCloseThread: {
                    viewModel.selectedConversationId = nil
                }
            )
        } else if viewModel.filteredConversations.isEmpty {
            emptyStateView
        } else {
            VStack(spacing: 0) {
                if !viewModel.selectedConversationIds.isEmpty {
                    HStack(spacing: 10) {
                        Text("\(viewModel.selectedConversationIds.count) selected")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                        Spacer()
                        Button("Archive") {
                            Task { await viewModel.performBulkConversationAction(action: "archive") }
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                        .padding(.horizontal, 12)
                        .frame(minHeight: 36)
                        .background(TelefamColors.surface(isDark: isDark))
                        .clipShape(Capsule())

                        Button("Delete") {
                            Task { await viewModel.performBulkConversationAction(action: "delete") }
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 36)
                        .background(brandRed)
                        .clipShape(Capsule())

                        Button("Cancel") {
                            viewModel.selectedConversationIds.removeAll()
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(TelefamColors.surface(isDark: isDark))
                }

                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(viewModel.filteredConversations) { conv in
                            homeConversationRow(conv)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    .padding(.vertical, 6)
                    .padding(.bottom, sizeClass == .regular ? 24 : 88)
                }
                .refreshable {
                    await viewModel.syncAll(quality: network.quality)
                }
                .animation(.spring(response: 0.34, dampingFraction: 0.84), value: viewModel.filteredConversations.map(\.id))
            }
            .overlay(alignment: .bottomTrailing) {
                Button {
                    showNewChatSheet = true
                } label: {
                    PlusVectorIcon()
                        .stroke(Color.white, style: StrokeStyle(lineWidth: 2.3, lineCap: .round))
                        .frame(width: 22, height: 22)
                        .frame(width: 56, height: 56)
                        .background(brandRed)
                        .clipShape(Circle())
                        .shadow(radius: 6)
                }
                .padding(.trailing, 18)
                .padding(.bottom, sizeClass == .regular ? 24 : 82)
            }
        }
    }

    private func homeConversationRow(_ conv: ConversationItem) -> some View {
        let isMarkMode = !viewModel.selectedConversationIds.isEmpty
        let isMarked = viewModel.selectedConversationIds.contains(conv.id)
        let title: String = {
            if let pid = conv.peer_user_id, let nick = viewModel.viewerNicknames[pid], !nick.isEmpty {
                return nick
            }
            return conv.title
        }()
        let isTyping = conv.allow_typing_indicators != false &&
            viewModel.privacySettings.typing_indicators.lowercased() != "nobody" &&
            viewModel.typingConversations[conv.id] != nil
        let showOnline = conv.peer_online == true &&
            conv.allow_online != false &&
            viewModel.privacySettings.online_indicators.lowercased() != "nobody"
        let unreadCount = max(conv.unread_count ?? 0, (conv.manual_unread == true ? 1 : 0))
        let isLastOutgoing = conv.last_message_sender_id == viewModel.session?.user_id
        let previewText = isTyping ? "typing..." : (conv.last_message_preview ?? "Tap to start encrypted chat")

        return Button {
            if isMarkMode {
                if isMarked { viewModel.selectedConversationIds.remove(conv.id) }
                else { viewModel.selectedConversationIds.insert(conv.id) }
            } else {
                Task { await viewModel.selectConversation(conv.id) }
            }
        } label: {
            HStack(spacing: 12) {
                if isMarkMode {
                    Image(systemName: isMarked ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 20))
                        .foregroundColor(isMarked ? brandRed : TelefamColors.inkSecondary(isDark: isDark))
                }

                ZStack(alignment: .bottomTrailing) {
                    Circle()
                        .fill(brandRed.opacity(0.15))
                        .frame(width: 50, height: 50)
                        .overlay(
                            Text(String(title.prefix(2)).uppercased())
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(brandRed)
                        )
                    if showOnline {
                        Circle()
                            .fill(Color(hex: 0x22C55E))
                            .frame(width: 12, height: 12)
                            .overlay(Circle().stroke(TelefamColors.background(isDark: isDark), lineWidth: 2))
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(title)
                            .font(.body.weight(.semibold))
                            .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                            .lineLimit(1)
                        if conv.is_pinned == true {
                            Image(systemName: "pin.fill")
                                .font(.caption2)
                                .foregroundColor(brandRed)
                        }
                        if conv.is_muted == true {
                            Image(systemName: "bell.slash.fill")
                                .font(.caption2)
                                .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                        }
                        Spacer()
                        if isLastOutgoing, let st = conv.last_message_status {
                            homeRowStatusBadge(status: st, conv: conv, initial: String(title.prefix(1)))
                        }
                    }

                    HStack(spacing: 6) {
                        Text(previewText)
                            .font(.subheadline)
                            .foregroundColor(isTyping ? Color(hex: 0x38BDF8) : TelefamColors.inkSecondary(isDark: isDark))
                            .lineLimit(1)
                        Spacer()
                        if unreadCount > 0 {
                            Text("\(unreadCount)")
                                .font(.caption2.weight(.bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(conv.is_muted == true ? TelefamColors.inkSecondary(isDark: isDark) : brandRed)
                                .clipShape(Capsule())
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(isMarked ? brandRed.opacity(0.09) : TelefamColors.surface(isDark: isDark).opacity(0.55))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(conv.is_pinned == true ? "Unpin" : "Pin") {
                Task { await viewModel.performConversationMemberAction(convId: conv.id, action: "pin", value: !(conv.is_pinned ?? false)) }
            }
            Button(conv.is_muted == true ? "Unmute" : "Mute") {
                Task { await viewModel.performConversationMemberAction(convId: conv.id, action: "mute", value: !(conv.is_muted ?? false)) }
            }
            if unreadCount > 0 {
                Button("Mark as Read") {
                    Task {
                        await viewModel.performConversationMemberAction(convId: conv.id, action: "unread", value: false)
                        await viewModel.ackConversationSeen(conv.id)
                    }
                }
            } else {
                Button("Mark Unread") {
                    Task { await viewModel.performConversationMemberAction(convId: conv.id, action: "unread", value: true) }
                }
            }
            Button("Archive") {
                Task { await viewModel.performConversationMemberAction(convId: conv.id, action: "archive", value: true) }
            }
            Button("Change Theme") {
                viewModel.selectedConversationId = conv.id
                viewModel.openThemeSelector()
            }
            Button(isMarked ? "Unmark" : "Mark (Select Multiple)") {
                if isMarked { viewModel.selectedConversationIds.remove(conv.id) }
                else { viewModel.selectedConversationIds.insert(conv.id) }
            }
            Divider()
            Button("Delete", role: .destructive) {
                Task { await viewModel.performConversationMemberAction(convId: conv.id, action: "delete", value: true) }
            }
        }
    }

    @ViewBuilder
    private func homeRowStatusBadge(status: String, conv: ConversationItem, initial: String) -> some View {
        let canSeeReceipts = viewModel.privacySettings.read_receipts && (conv.allow_read_receipts != false)
        let effective = (!canSeeReceipts && status == "seen") ? "delivered" : status
        switch effective {
        case "sending":
            Image(systemName: "clock")
                .font(.caption2)
                .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
        case "delivered":
            ZStack {
                Circle().fill(brandRed).frame(width: 13, height: 13)
                Image(systemName: "checkmark").font(.system(size: 7.5, weight: .bold)).foregroundColor(.white)
            }
        case "seen":
            Circle()
                .fill(Color(hex: 0x38BDF8))
                .frame(width: 14, height: 14)
                .overlay(Text(initial.uppercased()).font(.system(size: 7.5, weight: .bold)).foregroundColor(.white))
        default:
            Image(systemName: "checkmark")
                .font(.caption2.weight(.bold))
                .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
        }
    }

    private var emptyStateView: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(brandRed.opacity(0.14))
                    .frame(width: 72, height: 72)
                ChatOutlineVectorIcon()
                    .stroke(brandRed, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .frame(width: 32, height: 32)
            }

            Text("Start a conversation")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))

            Text("Tap the button below to chat with your friends, family or groups")
                .font(.system(size: 14))
                .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)

            Button {
                showNewChatSheet = true
            } label: {
                HStack(spacing: 8) {
                    ChatPlusVectorIcon()
                        .stroke(Color.white, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        .frame(width: 18, height: 18)
                    Text("Start chat")
                        .font(.system(size: 15, weight: .semibold))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 24)
                .frame(height: TelefamMetrics.startChatHeight)
                .background(brandRed)
                .cornerRadius(TelefamMetrics.startChatRadius)
            }
            .padding(.top, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var feedsContentView: some View {
        ZStack(alignment: .bottomTrailing) {
            if viewModel.isLoadingFeed && viewModel.feedPosts.isEmpty {
                ProgressView()
                    .tint(brandRed)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewModel.filteredFeedPosts.isEmpty {
                VStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(brandRed.opacity(0.14))
                            .frame(width: 72, height: 72)
                        FeedsVectorIcon()
                            .stroke(brandRed, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                            .frame(width: 30, height: 30)
                    }
                    Text("No posts yet")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                    Button {
                        viewModel.openPostComposer()
                    } label: {
                        Text("Create post")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 22)
                            .frame(height: 48)
                            .background(brandRed)
                            .cornerRadius(24)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(viewModel.filteredFeedPosts) { post in
                            feedPostCard(post)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, sizeClass == .regular ? 24 : 96)
                    .frame(maxWidth: 680)
                    .frame(maxWidth: .infinity)
                }
                .refreshable {
                    await viewModel.refreshFeedPosts(quality: network.quality)
                }
            }

            Button {
                viewModel.openPostComposer()
            } label: {
                PlusVectorIcon()
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 2.3, lineCap: .round))
                    .frame(width: 22, height: 22)
                    .frame(width: 56, height: 56)
                    .background(brandRed)
                    .clipShape(Circle())
                    .shadow(radius: 6)
            }
            .padding(.trailing, 18)
            .padding(.bottom, sizeClass == .regular ? 24 : 84)
        }
    }

    private func feedPostCard(_ post: FeedPostItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Circle()
                    .fill(brandRed.opacity(0.14))
                    .frame(width: 40, height: 40)
                    .overlay(
                        Text(String((post.author_name.isEmpty ? "T" : post.author_name).prefix(1)).uppercased())
                            .font(.subheadline.weight(.bold))
                            .foregroundColor(brandRed)
                    )
                VStack(alignment: .leading, spacing: 2) {
                    Text(post.author_name.isEmpty ? post.author_handle : post.author_name)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                    if !post.author_handle.isEmpty {
                        Text("@\(post.author_handle)")
                            .font(.system(size: 12))
                            .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                    }
                }
                Spacer()
                Text(post.post_type.capitalized)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(brandRed)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(brandRed.opacity(0.12))
                    .cornerRadius(12)
            }

            if !post.body.isEmpty {
                Text(post.body)
                    .font(.system(size: 15))
                    .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if post.media_count > 0 {
                Text(post.post_type == "video" ? "Video post" : "\(post.media_count) photo(s)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
            }

            if !post.song_title.isEmpty {
                Text("\(post.song_title)\(post.song_artist.isEmpty ? "" : " - \(post.song_artist)")")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(brandRed)
            }

            if let tags = post.hashtags, !tags.isEmpty {
                Text(tags.map { "#\($0)" }.joined(separator: "  "))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(brandRed)
            }
        }
        .padding(14)
        .background(TelefamColors.surface(isDark: isDark))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(TelefamColors.border(isDark: isDark), lineWidth: 1)
        )
        .cornerRadius(16)
    }

    private var profileOverviewView: some View {
        let profile = viewModel.myProfile
        let displayName = (profile?.full_name.isEmpty == false ? profile?.full_name : viewModel.session?.display_name) ?? "Telefam User"
        let handle = profile?.username ?? ""
        let email = profile?.email ?? viewModel.session?.email ?? ""

        return ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 12) {
                    Circle()
                        .fill(brandRed.opacity(0.14))
                        .frame(width: 82, height: 82)
                        .overlay(
                            Text(String(displayName.prefix(2)).uppercased())
                                .font(.system(size: 26, weight: .bold))
                                .foregroundColor(brandRed)
                        )
                        .overlay(Circle().stroke(brandRed, lineWidth: 2))

                    Text(displayName)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))

                    if !handle.isEmpty {
                        Text("@\(handle)")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                    }

                    if !email.isEmpty {
                        Text(email)
                            .font(.system(size: 13))
                            .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                    }

                    if let bio = profile?.bio, !bio.isEmpty {
                        Text(bio)
                            .font(.system(size: 14))
                            .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                            .multilineTextAlignment(.center)
                    }

                    if let loc = profile?.location, !loc.isEmpty {
                        Text(loc)
                            .font(.system(size: 13))
                            .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                    }
                }
                .padding(22)
                .frame(maxWidth: .infinity)
                .background(TelefamColors.surface(isDark: isDark))
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(TelefamColors.border(isDark: isDark), lineWidth: 1)
                )
                .cornerRadius(18)

                Button {
                    viewModel.openEditProfile()
                } label: {
                    Text("Edit profile")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(brandRed)
                        .cornerRadius(12)
                }

                Button {
                    Task { await viewModel.syncAll(quality: network.quality) }
                } label: {
                    HStack(spacing: 8) {
                        SyncVectorIcon()
                            .stroke(TelefamColors.inkPrimary(isDark: isDark), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                            .frame(width: 18, height: 18)
                        Text("Sync")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(TelefamColors.surface(isDark: isDark))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(TelefamColors.border(isDark: isDark), lineWidth: 1)
                    )
                    .cornerRadius(12)
                }

                Button {
                    showSavedVideosSheet = true
                } label: {
                    HStack(spacing: 8) {
                        BookmarkVectorIcon()
                            .stroke(TelefamColors.inkPrimary(isDark: isDark), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                            .frame(width: 18, height: 18)
                        Text("Saved videos")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(TelefamColors.surface(isDark: isDark))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(TelefamColors.border(isDark: isDark), lineWidth: 1)
                    )
                    .cornerRadius(12)
                }

                Button {
                    showSafetyPreferencesSheet = true
                } label: {
                    HStack(spacing: 8) {
                        BlockCircleVectorIcon()
                            .stroke(TelefamColors.inkPrimary(isDark: isDark), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                            .frame(width: 18, height: 18)
                        Text("Muted & Blocked")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(TelefamColors.surface(isDark: isDark))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(TelefamColors.border(isDark: isDark), lineWidth: 1)
                    )
                    .cornerRadius(12)
                }

                Button {
                    viewModel.signOut()
                } label: {
                    HStack(spacing: 8) {
                        SignOutVectorIcon()
                            .stroke(brandRed, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                            .frame(width: 18, height: 18)
                        Text("Sign out")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(brandRed)
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(TelefamColors.surface(isDark: isDark))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(brandRed.opacity(0.45), lineWidth: 1)
                    )
                    .cornerRadius(12)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, sizeClass == .regular ? 28 : 96)
            .frame(maxWidth: 540)
            .frame(maxWidth: .infinity)
        }
    }

    private var notificationsSheetView: some View {
        NavigationStack {
            Group {
                if viewModel.isLoadingNotifications && viewModel.notifications.isEmpty {
                    ProgressView().tint(brandRed)
                } else if viewModel.notifications.isEmpty {
                    Text("No notifications")
                        .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                } else {
                    List(viewModel.notifications) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                if !item.actor_name.isEmpty {
                                    Text(item.actor_name)
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                                }
                                Spacer()
                                if !item.is_read {
                                    Circle()
                                        .fill(brandRed)
                                        .frame(width: 8, height: 8)
                                }
                            }
                            Text(item.message)
                                .font(.system(size: 13))
                                .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                        }
                        .padding(.vertical, 4)
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Notifications")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { showNotificationsSheet = false }
                }
                if viewModel.unreadNotificationCount > 0 {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Mark all read") {
                            Task { await viewModel.markNotificationsRead(quality: network.quality) }
                        }
                    }
                }
            }
        }
    }



    private var bottomBar: some View {
        let chatsActive = viewModel.activeTab == .chats
        let contactsActive = viewModel.activeTab == .contacts
        let feedsActive = viewModel.activeTab == .feeds
        let profileActive = viewModel.activeTab == .profile
        let inactiveColor = feedsActive ? Color.white.opacity(0.68) : TelefamColors.inkSecondary(isDark: isDark)

        return VStack(spacing: 0) {
            Rectangle()
                .fill(feedsActive ? Color.white.opacity(0.12) : TelefamColors.border(isDark: isDark))
                .frame(height: 1)

            HStack(spacing: 0) {
                Button {
                    viewModel.activeTab = .chats
                    isBottomBarVisible = true
                } label: {
                    navItemLabel(title: "Chats", active: chatsActive, inactiveColor: inactiveColor) {
                        if chatsActive {
                            ChatFilledVectorIcon()
                                .fill(brandRed)
                        } else {
                            ChatOutlineVectorIcon()
                                .stroke(inactiveColor, style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round))
                        }
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 54)

                Button {
                    viewModel.activeTab = .contacts
                    isBottomBarVisible = true
                    Task { await viewModel.refreshContacts(reset: true, quality: network.quality) }
                } label: {
                    navItemLabel(title: "Contacts", active: contactsActive, inactiveColor: inactiveColor) {
                        if contactsActive {
                            ContactsFilledVectorIcon()
                                .fill(brandRed)
                        } else {
                            ContactsOutlineVectorIcon()
                                .stroke(inactiveColor, style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round))
                        }
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 54)

                Button {
                    viewModel.openPostComposer()
                } label: {
                    VStack(spacing: 3) {
                        Circle()
                            .fill(brandRed)
                            .frame(width: TelefamMetrics.bottomPostSize, height: TelefamMetrics.bottomPostSize)
                            .overlay(
                                PlusVectorIcon()
                                    .stroke(Color.white, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                                    .frame(width: 20, height: 20)
                            )
                            .offset(y: -4)
                        Text("Post")
                            .font(.system(size: 11))
                            .foregroundColor(inactiveColor)
                    }
                    .frame(maxWidth: .infinity, minHeight: 54)
                }

                Button {
                    viewModel.activeTab = .feeds
                    isBottomBarVisible = true
                    Task {
                        if viewModel.activeFeedVideos.isEmpty {
                            await viewModel.refreshVideoFeed(tab: viewModel.videoFeedTab, reset: true, quality: network.quality)
                        }
                    }
                } label: {
                    navItemLabel(title: "Feeds", active: feedsActive, inactiveColor: inactiveColor) {
                        FeedsVectorIcon()
                            .stroke(feedsActive ? brandRed : inactiveColor, style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round))
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 54)

                Button {
                    viewModel.activeTab = .profile
                    isBottomBarVisible = true
                    Task { await viewModel.refreshMyProfile(quality: network.quality) }
                } label: {
                    navItemLabel(title: "Profile", active: profileActive, inactiveColor: inactiveColor) {
                        ProfileVectorIcon()
                            .stroke(profileActive ? brandRed : inactiveColor, style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round))
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 54)
            }
            .padding(.horizontal, 6)
            .frame(height: TelefamMetrics.bottomBarHeight)
        }
        .background(feedsActive ? Color.black.opacity(0.92) : TelefamColors.bar(isDark: isDark))
    }

    private var sideRail: some View {
        let chatsActive = viewModel.activeTab == .chats
        let contactsActive = viewModel.activeTab == .contacts
        let feedsActive = viewModel.activeTab == .feeds
        let profileActive = viewModel.activeTab == .profile
        let inactiveColor = feedsActive ? Color.white.opacity(0.68) : TelefamColors.inkSecondary(isDark: isDark)

        return VStack(spacing: 18) {
            Button {
                viewModel.activeTab = .chats
                viewModel.selectedConversationId = nil
            } label: {
                navItemLabel(title: "Chats", active: chatsActive, inactiveColor: inactiveColor) {
                    if chatsActive {
                        ChatFilledVectorIcon()
                            .fill(brandRed)
                    } else {
                        ChatOutlineVectorIcon()
                            .stroke(inactiveColor, style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round))
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 54)

            Button {
                viewModel.activeTab = .contacts
                Task { await viewModel.refreshContacts(reset: true, quality: network.quality) }
            } label: {
                navItemLabel(title: "Contacts", active: contactsActive, inactiveColor: inactiveColor) {
                    if contactsActive {
                        ContactsFilledVectorIcon()
                            .fill(brandRed)
                    } else {
                        ContactsOutlineVectorIcon()
                            .stroke(inactiveColor, style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round))
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 54)

            Button {
                viewModel.openPostComposer()
            } label: {
                Circle()
                    .fill(brandRed)
                    .frame(width: TelefamMetrics.railPostSize, height: TelefamMetrics.railPostSize)
                    .overlay(
                        PlusVectorIcon()
                            .stroke(Color.white, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                            .frame(width: 20, height: 20)
                    )
            }

            Button {
                viewModel.activeTab = .feeds
                Task {
                    if viewModel.activeFeedVideos.isEmpty {
                        await viewModel.refreshVideoFeed(tab: viewModel.videoFeedTab, reset: true, quality: network.quality)
                    }
                }
            } label: {
                navItemLabel(title: "Feeds", active: feedsActive, inactiveColor: inactiveColor) {
                    FeedsVectorIcon()
                        .stroke(feedsActive ? brandRed : inactiveColor, style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round))
                }
            }
            .frame(maxWidth: .infinity, minHeight: 54)

            Button {
                viewModel.activeTab = .profile
                Task { await viewModel.refreshMyProfile(quality: network.quality) }
            } label: {
                navItemLabel(title: "Profile", active: profileActive, inactiveColor: inactiveColor) {
                    ProfileVectorIcon()
                        .stroke(profileActive ? brandRed : inactiveColor, style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round))
                }
            }
            .frame(maxWidth: .infinity, minHeight: 54)

            Spacer()
        }
        .padding(.vertical, 18)
        .frame(width: TelefamMetrics.railWidth)
        .background(feedsActive ? Color.black.opacity(0.95) : TelefamColors.rail(isDark: isDark))
    }

    private func navItemLabel<Icon: View>(
        title: String,
        active: Bool,
        inactiveColor: Color,
        @ViewBuilder icon: () -> Icon
    ) -> some View {
        VStack(spacing: 3) {
            icon()
                .frame(width: 22, height: 22)
            Text(title)
                .font(.system(size: 11, weight: active ? .semibold : .regular))
                .foregroundColor(active ? brandRed : inactiveColor)
        }
    }
}

private struct TopRoundedShape: Shape {
    let radius: CGFloat
    func path(in rect: CGRect) -> Path {
        let p = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: [.topLeft, .topRight],
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(p.cgPath)
    }
}
