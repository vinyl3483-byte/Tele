import SwiftUI
import UIKit

private struct OtherScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

private struct OtherPersonPlusIcon: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        var p = Path()
        p.addEllipse(in: CGRect(x: 6 * sx, y: 4 * sy, width: 7 * sx, height: 7 * sy))
        p.move(to: CGPoint(x: 3 * sx, y: 20 * sy))
        p.addCurve(
            to: CGPoint(x: 16 * sx, y: 20 * sy),
            control1: CGPoint(x: 3 * sx, y: 14.5 * sy),
            control2: CGPoint(x: 16 * sx, y: 14.5 * sy)
        )
        p.closeSubpath()
        p.move(to: CGPoint(x: 19 * sx, y: 8 * sy))
        p.addLine(to: CGPoint(x: 19 * sx, y: 14 * sy))
        p.move(to: CGPoint(x: 16 * sx, y: 11 * sy))
        p.addLine(to: CGPoint(x: 22 * sx, y: 11 * sy))
        return p
    }
}

struct OtherProfileView: View {
    @ObservedObject var viewModel: TelefamViewModel
    let networkQuality: TelefamNetworkQuality
    let isRegularWidth: Bool

    @State private var activeBgIndex: Int = 0
    @State private var scrollOffsetY: CGFloat = 0
    @State private var showStickyHeader: Bool = false
    @State private var comingSoonTitle: String? = nil
    @State private var showAvatarLightbox: Bool = false
    @State private var showNicknameSheet: Bool = false
    @State private var nicknameDraft: String = ""
    @State private var showBlockConfirm: Bool = false

    private let slideTimer = Timer.publish(every: 5.0, on: .main, in: .common).autoconnect()
    private var isDark: Bool { viewModel.isDarkTheme }
    private var brandRed: Color { TelefamColors.crimson }

    private var instance: OtherProfileInstanceStateIOS? { viewModel.currentOtherProfile }
    private var profile: OtherUserProfileDTO? { instance?.profile }

    private var displayName: String {
        guard let p = profile else { return "Telefam User" }
        let fallback = p.full_name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? (p.username.isEmpty ? "Telefam User" : p.username)
            : p.full_name
        return viewModel.displayName(forUserId: p.user_id, fallback: fallback)
    }

    private var username: String { profile?.username ?? "" }

    private var slideSources: [OwnerSlideSource] {
        guard let inst = instance, let prof = inst.profile, !prof.is_blocked, !prof.is_blocked_by else {
            return []
        }
        if !inst.localBackgroundPaths.isEmpty {
            return inst.localBackgroundPaths.prefix(5).map { .localPath($0) }
        }
        return prof.background_photos.prefix(5).map {
            .remote($0.url.isEmpty ? "/v1/users/\(prof.user_id)/backgrounds/\($0.id)" : $0.url)
        }
    }

    private var collapseProgress: CGFloat {
        let scrolled = max(0, -scrollOffsetY)
        return min(1.0, scrolled / 180.0)
    }

    var body: some View {
        if let inst = instance {
            GeometryReader { outerGeo in
                let safeTop = outerGeo.safeAreaInsets.top
                let coverHeight: CGFloat = max(145, (isRegularWidth ? 270 : 228) - (collapseProgress * 56))
                let cols = Array(
                    repeating: GridItem(.flexible(), spacing: 4),
                    count: isRegularWidth ? 4 : 3
                )

                ZStack(alignment: .top) {
                    TelefamColors.background(isDark: isDark)
                        .ignoresSafeArea()

                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 0) {
                            GeometryReader { geo in
                                Color.clear
                                    .preference(
                                        key: OtherScrollOffsetKey.self,
                                        value: geo.frame(in: .named("otherProfileScroll")).minY
                                    )
                            }
                            .frame(height: 0)

                            // Cover Banner + Arched Cutout + Back / More Buttons + Overlapping Clickable Avatar
                            ZStack(alignment: .topLeading) {
                                VStack(spacing: 0) {
                                    ZStack(alignment: .top) {
                                        coverSlideshowView(height: coverHeight + safeTop)
                                            .offset(y: -collapseProgress * 20)

                                        OwnerCoverBottomArch()
                                            .fill(TelefamColors.background(isDark: isDark))
                                            .frame(height: 54)
                                            .frame(maxWidth: .infinity)
                                            .frame(maxHeight: .infinity, alignment: .bottom)
                                            .allowsHitTesting(false)

                                        // Top Back (<) & More (⋮) Buttons (NO crimson wave)
                                        HStack {
                                            Button {
                                                viewModel.closeTopOtherProfile(quality: networkQuality)
                                            } label: {
                                                Circle()
                                                    .fill(Color.black.opacity(0.45))
                                                    .frame(width: 40, height: 40)
                                                    .overlay(
                                                        ArrowLeftVectorIcon()
                                                            .stroke(Color.white, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                                                            .frame(width: 18, height: 18)
                                                    )
                                            }
                                            .frame(minWidth: 48, minHeight: 48)
                                            .accessibilityLabel("Back")

                                            Spacer()

                                            optionsMenuButton(darkCircle: true)
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.top, safeTop + 4)
                                    }
                                    .frame(height: coverHeight + safeTop)
                                    .clipped()
                                }

                                // Overlapping Avatar + Right-side Name/@username block matching reference screenshot
                                let avatarScale = max(0.76, 1.0 - collapseProgress * 0.24)
                                HStack(alignment: .bottom, spacing: 14) {
                                    Button {
                                        if profile?.is_blocked != true && profile?.is_blocked_by != true {
                                            showAvatarLightbox = true
                                        }
                                    } label: {
                                        ZStack {
                                            Circle()
                                                .fill(TelefamColors.surface(isDark: isDark))
                                                .frame(width: 112, height: 112)
                                                .overlay(
                                                    Circle().stroke(TelefamColors.background(isDark: isDark), lineWidth: 4)
                                                )
                                                .shadow(color: Color.black.opacity(0.18), radius: 8, y: 3)

                                            OwnerAvatarImageView(
                                                localPath: inst.localAvatarPath,
                                                avatarData: nil,
                                                remotePath: (profile?.is_blocked == true || profile?.is_blocked_by == true) ? nil : profile?.avatar_url,
                                                fallbackInitials: String(displayName.prefix(2)).uppercased(),
                                                api: viewModel.api,
                                                token: viewModel.session?.access_token
                                            )
                                            .frame(width: 104, height: 104)
                                            .clipShape(Circle())
                                        }
                                    }
                                    .buttonStyle(.plain)
                                    .scaleEffect(avatarScale)
                                    .accessibilityLabel("View profile photo")

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(displayName)
                                            .font(.system(size: 22, weight: .bold))
                                            .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                                            .lineLimit(2)

                                        if !username.isEmpty {
                                            Button {
                                                UIPasteboard.general.string = "@\(username)"
                                                viewModel.showOtherProfileToast("Username copied")
                                            } label: {
                                                Text("@\(username)")
                                                    .font(.system(size: 14.5, weight: .medium))
                                                    .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                                                    .padding(.vertical, 2)
                                            }
                                        }
                                    }
                                    .padding(.bottom, 6)

                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 18)
                                .padding(.top, coverHeight + safeTop - 74)
                                .frame(maxWidth: 720, alignment: .leading)
                                .frame(maxWidth: .infinity)
                            }

                            // Bio + Stats Row + 3 Action Pills + Tabs + Grid
                            VStack(spacing: 0) {
                                if let prof = profile, !prof.bio.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                                   !prof.is_blocked, !prof.is_blocked_by {
                                    Text(prof.bio)
                                        .font(.system(size: 14.5))
                                        .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                                        .multilineTextAlignment(.center)
                                        .padding(.top, 12)
                                        .padding(.horizontal, 18)
                                }

                                // Centered Stats Row: Followers | Following | Subscribers
                                HStack(spacing: 0) {
                                    statColumnButton(
                                        count: profile?.followers_count ?? 0,
                                        label: "Followers"
                                    ) {
                                        viewModel.openOtherConnections(mode: "followers", quality: networkQuality)
                                    }

                                    Rectangle()
                                        .fill(TelefamColors.border(isDark: isDark))
                                        .frame(width: 1, height: 30)

                                    statColumnButton(
                                        count: profile?.following_count ?? 0,
                                        label: "Following"
                                    ) {
                                        viewModel.openOtherConnections(mode: "following", quality: networkQuality)
                                    }

                                    Rectangle()
                                        .fill(TelefamColors.border(isDark: isDark))
                                        .frame(width: 1, height: 30)

                                    VStack(spacing: 1) {
                                        Text(formatCompactCount(profile?.subscribers_count ?? 0))
                                            .font(.system(size: 18, weight: .bold))
                                            .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                                        Text("Subscribers")
                                            .font(.system(size: 12.5))
                                            .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                                    }
                                    .frame(maxWidth: .infinity, minHeight: 48)
                                }
                                .padding(.top, 14)

                                // 3 Action Pills: Follow | Message | Subscribe
                                HStack(spacing: 9) {
                                    followPillButton(inst: inst)
                                    messagePillButton()
                                    subscribePillButton()
                                }
                                .padding(.top, 14)

                                // Blocked state notice
                                if let prof = profile, prof.is_blocked || prof.is_blocked_by {
                                    Text(prof.is_blocked ? "You blocked this user. Unblock to see their posts." : "This profile is unavailable.")
                                        .font(.system(size: 13.5, weight: .medium))
                                        .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                                        .multilineTextAlignment(.center)
                                        .padding(.vertical, 14)
                                        .padding(.horizontal, 16)
                                        .frame(maxWidth: .infinity)
                                        .background(TelefamColors.surface(isDark: isDark))
                                        .cornerRadius(12)
                                        .padding(.top, 12)
                                }

                                // 2 Category Pills: Posts & Reposts + active crimson underline
                                HStack(spacing: 10) {
                                    ForEach(OtherProfileTabIOS.allCases) { tab in
                                        let selected = inst.activeTab == tab
                                        VStack(spacing: 5) {
                                            Button {
                                                viewModel.selectOtherProfileCategory(tab, quality: networkQuality)
                                            } label: {
                                                HStack(spacing: 6) {
                                                    if tab == .posts {
                                                        GridFourSquaresVectorIcon()
                                                            .fill(selected ? Color.white : TelefamColors.inkPrimary(isDark: isDark))
                                                            .frame(width: 15, height: 15)
                                                    } else {
                                                        RepostVectorIcon()
                                                            .stroke(selected ? Color.white : TelefamColors.inkPrimary(isDark: isDark), style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round))
                                                            .frame(width: 15, height: 15)
                                                    }
                                                    Text(tab.title)
                                                        .font(.system(size: 13.5, weight: .semibold))
                                                        .foregroundColor(selected ? Color.white : TelefamColors.inkPrimary(isDark: isDark))
                                                }
                                                .frame(maxWidth: .infinity)
                                                .frame(height: 38)
                                                .background(selected ? brandRed : TelefamColors.surface(isDark: isDark))
                                                .overlay(
                                                    Capsule().stroke(selected ? Color.clear : TelefamColors.border(isDark: isDark), lineWidth: 1)
                                                )
                                                .clipShape(Capsule())
                                            }
                                            .frame(minHeight: 44)

                                            Capsule()
                                                .fill(selected ? brandRed : Color.clear)
                                                .frame(width: 48, height: 3.5)
                                        }
                                        .frame(maxWidth: .infinity)
                                    }
                                }
                                .padding(.top, 16)
                            }
                            .padding(.horizontal, 16)
                            .frame(maxWidth: 720)
                            .frame(maxWidth: .infinity)

                            // Posts / Reposts Grid with scroll animations
                            let items = inst.itemsByTab[inst.activeTab] ?? []
                            if inst.isLoadingProfile && profile == nil {
                                ProgressView()
                                    .tint(brandRed)
                                    .padding(.top, 36)
                            } else if let err = inst.errorMessage, profile == nil {
                                Text(err)
                                    .font(.system(size: 14))
                                    .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                                    .padding(.top, 32)
                            } else if profBlocked(profile) {
                                Spacer().frame(height: 24)
                            } else if inst.isLoadingItems && items.isEmpty {
                                ProgressView()
                                    .tint(brandRed)
                                    .padding(.top, 36)
                            } else if items.isEmpty {
                                VStack(spacing: 8) {
                                    Text(inst.activeTab == .posts ? "No posts yet" : "No reposts yet")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                                }
                                .padding(.vertical, 44)
                            } else {
                                LazyVGrid(columns: cols, spacing: 4) {
                                    ForEach(items) { item in
                                        Button {
                                            viewModel.openOtherProfileItem(item, quality: networkQuality)
                                        } label: {
                                            OwnerProfileGridTileView(
                                                item: item,
                                                api: viewModel.api,
                                                token: viewModel.session?.access_token
                                            )
                                        }
                                        .buttonStyle(.plain)
                                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                                    }
                                }
                                .animation(.easeOut(duration: 0.24), value: inst.activeTab)
                                .padding(.horizontal, 8)
                                .padding(.top, 8)
                                .frame(maxWidth: 720)
                                .frame(maxWidth: .infinity)
                            }

                            Spacer().frame(height: outerGeo.safeAreaInsets.bottom + 28)
                        }
                    }
                    .coordinateSpace(name: "otherProfileScroll")
                    .refreshable {
                        await viewModel.refreshOtherProfile(quality: networkQuality, isPullGesture: true)
                    }
                    .onPreferenceChange(OtherScrollOffsetKey.self) { offset in
                        scrollOffsetY = offset
                        let sticky = offset < -130
                        if sticky != showStickyHeader {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                showStickyHeader = sticky
                            }
                        }
                    }

                    // Sticky Compact Header on downward scroll
                    if showStickyHeader {
                        HStack(spacing: 10) {
                            Button {
                                viewModel.closeTopOtherProfile(quality: networkQuality)
                            } label: {
                                ArrowLeftVectorIcon()
                                    .stroke(TelefamColors.inkPrimary(isDark: isDark), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                                    .frame(width: 18, height: 18)
                                    .frame(width: 44, height: 44)
                            }

                            VStack(alignment: .leading, spacing: 0) {
                                Text(displayName)
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                                    .lineLimit(1)
                                if !username.isEmpty {
                                    Text("@\(username)")
                                        .font(.system(size: 12))
                                        .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                                        .lineLimit(1)
                                }
                            }
                            Spacer()
                            optionsMenuButton(darkCircle: false)
                        }
                        .padding(.horizontal, 12)
                        .padding(.top, safeTop + 2)
                        .padding(.bottom, 8)
                        .background(TelefamColors.background(isDark: isDark).opacity(0.96))
                        .overlay(
                            Rectangle()
                                .fill(TelefamColors.border(isDark: isDark))
                                .frame(height: 0.5),
                            alignment: .bottom
                        )
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
                .onReceive(slideTimer) { _ in
                    let total = slideSources.count
                    if total > 1 {
                        withAnimation(.easeInOut(duration: 0.75)) {
                            activeBgIndex = (activeBgIndex + 1) % total
                        }
                    }
                }
                .onChange(of: inst.userId) { _ in
                    activeBgIndex = 0
                    showStickyHeader = false
                }
                .sheet(isPresented: $showAvatarLightbox) {
                    OtherAvatarZoomSheet(
                        localPath: inst.localAvatarPath,
                        remotePath: profile?.avatar_url,
                        fallbackInitials: String(displayName.prefix(2)).uppercased(),
                        api: viewModel.api,
                        token: viewModel.session?.access_token
                    )
                }
                .sheet(isPresented: $showNicknameSheet) {
                    nicknameSheetView
                }
                .sheet(isPresented: Binding(
                    get: { inst.connectionsMode != nil },
                    set: { if !$0 { viewModel.closeOtherConnections() } }
                )) {
                    otherConnectionsSheet(inst: inst)
                }
                .sheet(isPresented: Binding(
                    get: { inst.activeViewerItem != nil },
                    set: { _ in
                        guard !viewModel.otherProfileStack.isEmpty else { return }
                        viewModel.otherProfileStack[viewModel.otherProfileStack.count - 1].activeViewerItem = nil
                    }
                )) {
                    if let item = inst.activeViewerItem {
                        otherItemViewerSheet(item)
                    }
                }
                .sheet(isPresented: Binding(
                    get: { viewModel.otherReportSheet.isPresented },
                    set: { if !$0 { viewModel.closeOtherReportSheet() } }
                )) {
                    OtherUserReportSheet(viewModel: viewModel, networkQuality: networkQuality)
                }
                .alert(item: Binding(
                    get: { comingSoonTitle.map { ComingSoonAlertID(title: $0) } },
                    set: { _ in comingSoonTitle = nil }
                )) { item in
                    Alert(
                        title: Text(item.title),
                        message: Text("Coming Soon"),
                        dismissButton: .default(Text("OK"))
                    )
                }
                .confirmationDialog(
                    profile?.is_blocked == true ? "Unblock @\(username)?" : "Block @\(username)?",
                    isPresented: $showBlockConfirm,
                    titleVisibility: .visible
                ) {
                    Button(profile?.is_blocked == true ? "Unblock" : "Block", role: .destructive) {
                        Task { await viewModel.toggleOtherUserBlock(quality: networkQuality) }
                    }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text(
                        profile?.is_blocked == true
                            ? "You will be able to see their posts and profile again."
                            : "They won't be able to view your profile or posts, and their videos will be removed from your feed."
                    )
                }
            }
            .telefamSwipeBack {
                viewModel.closeTopOtherProfile(quality: networkQuality)
            }
        }
    }

    private func profBlocked(_ p: OtherUserProfileDTO?) -> Bool {
        guard let p else { return false }
        return p.is_blocked || p.is_blocked_by
    }

    private func optionsMenuButton(darkCircle: Bool) -> some View {
        Menu {
            Button {
                let currentNick = profile.flatMap { viewModel.viewerNicknames[$0.user_id] } ?? ""
                nicknameDraft = currentNick
                showNicknameSheet = true
            } label: {
                Label("Give nickname", systemImage: "pencil")
            }

            Button {
                let handle = username.isEmpty ? (profile?.user_id ?? "") : "@\(username)"
                UIPasteboard.general.string = "https://telefam.app/\(handle)"
                viewModel.showOtherProfileToast("Profile link copied")
            } label: {
                Label("Copy profile link", systemImage: "link")
            }

            Button {
                Task { await viewModel.toggleOtherUserMute(quality: networkQuality) }
            } label: {
                Label(
                    profile?.is_muted == true ? "Unmute user" : "Mute user",
                    systemImage: profile?.is_muted == true ? "speaker.wave.2" : "speaker.slash"
                )
            }

            Button(role: .destructive) {
                showBlockConfirm = true
            } label: {
                Label(
                    profile?.is_blocked == true ? "Unblock user" : "Block user",
                    systemImage: "hand.raised"
                )
            }

            Button(role: .destructive) {
                viewModel.openOtherUserReport()
            } label: {
                Label("Report user", systemImage: "flag")
            }
        } label: {
            Group {
                if darkCircle {
                    Circle()
                        .fill(Color.black.opacity(0.45))
                        .frame(width: 40, height: 40)
                        .overlay(
                            MoreVertVectorIcon()
                                .fill(Color.white)
                                .frame(width: 18, height: 18)
                        )
                } else {
                    MoreVertVectorIcon()
                        .fill(TelefamColors.inkPrimary(isDark: isDark))
                        .frame(width: 18, height: 18)
                        .frame(width: 44, height: 44)
                }
            }
            .frame(minWidth: 48, minHeight: 48)
        }
        .accessibilityLabel("Profile options")
    }

    @ViewBuilder
    private func coverSlideshowView(height: CGFloat) -> some View {
        let sources = slideSources
        ZStack {
            if sources.isEmpty {
                LinearGradient(
                    colors: [
                        Color(red: 245.0 / 255.0, green: 130.0 / 255.0, blue: 49.0 / 255.0),
                        Color(red: 175.0 / 255.0, green: 42.0 / 255.0, blue: 86.0 / 255.0),
                        Color(red: 52.0 / 255.0, green: 56.0 / 255.0, blue: 118.0 / 255.0)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            } else {
                let idx = min(activeBgIndex, sources.count - 1)
                ForEach(Array(sources.enumerated()), id: \.offset) { offset, src in
                    OwnerSlideImageView(
                        source: src,
                        api: viewModel.api,
                        token: viewModel.session?.access_token
                    )
                    .frame(height: height)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .opacity(offset == idx ? 1.0 : 0.0)
                }
                .animation(.easeInOut(duration: 0.75), value: idx)
            }
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
    }

    private func statColumnButton(count: Int64, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 1) {
                Text(formatCompactCount(count))
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                Text(label)
                    .font(.system(size: 12.5))
                    .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
            }
            .frame(maxWidth: .infinity, minHeight: 48)
        }
    }

    private func followPillButton(inst: OtherProfileInstanceStateIOS) -> some View {
        let blocked = profile?.is_blocked == true
        let following = profile?.is_following == true
        let label: String = {
            if blocked { return "Unblock" }
            switch profile?.relationship {
            case "friends": return "Friends"
            case "following": return "Following"
            case "follow_back": return "Follow back"
            default: return "Follow"
            }
        }()
        let solid = !blocked && !following

        return Button {
            Task { await viewModel.toggleOtherProfileFollow(quality: networkQuality) }
        } label: {
            HStack(spacing: 5) {
                if inst.isUpdatingFollow {
                    ProgressView()
                        .scaleEffect(0.75)
                        .tint(solid ? .white : brandRed)
                } else if solid {
                    OtherPersonPlusIcon()
                        .stroke(Color.white, style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round))
                        .frame(width: 15, height: 15)
                }
                Text(label)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(solid ? .white : (blocked ? brandRed : TelefamColors.inkPrimary(isDark: isDark)))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(solid ? brandRed : TelefamColors.surface(isDark: isDark))
            .overlay(
                Capsule().stroke(solid ? Color.clear : (blocked ? brandRed : TelefamColors.border(isDark: isDark)), lineWidth: 1)
            )
            .clipShape(Capsule())
        }
        .frame(maxWidth: .infinity, minHeight: 48)
    }

    private func messagePillButton() -> some View {
        let blocked = inst.isBlockedByViewer
        return Button {
            if blocked {
                comingSoonTitle = "Unblock user first to message"
            } else {
                Task { await viewModel.openDirectChat(targetUserId: inst.userId) }
            }
        } label: {
            HStack(spacing: 6) {
                MessageDotsVectorIcon()
                    .fill(TelefamColors.inkPrimary(isDark: isDark))
                    .frame(width: 16, height: 16)
                Text("Message")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(TelefamColors.surface(isDark: isDark))
            .overlay(
                Capsule().stroke(TelefamColors.border(isDark: isDark), lineWidth: 1)
            )
            .clipShape(Capsule())
        }
        .frame(maxWidth: .infinity, minHeight: 48)
    }

    private func subscribePillButton() -> some View {
        Button {
            comingSoonTitle = "Subscribe"
        } label: {
            HStack(spacing: 6) {
                CrownVectorIcon()
                    .fill(Color.white)
                    .frame(width: 16, height: 16)
                Text("Subscribe")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(brandRed)
            .clipShape(Capsule())
        }
        .frame(maxWidth: .infinity, minHeight: 48)
    }

    private var nicknameSheetView: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text("Only visible to you. Changing this nickname will not alter @\(username)'s account name.")
                    .font(.system(size: 13))
                    .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))

                TextField("Nickname (up to 50 chars)", text: $nicknameDraft)
                    .padding(14)
                    .background(TelefamColors.surface(isDark: isDark))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(TelefamColors.border(isDark: isDark), lineWidth: 1))
                    .cornerRadius(12)

                Button {
                    let val = nicknameDraft
                    showNicknameSheet = false
                    Task { await viewModel.setOtherUserNickname(val, quality: networkQuality) }
                } label: {
                    Text("Save Nickname")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(brandRed)
                        .clipShape(Capsule())
                }

                if let uid = profile?.user_id, !(viewModel.viewerNicknames[uid] ?? "").isEmpty {
                    Button(role: .destructive) {
                        showNicknameSheet = false
                        Task { await viewModel.setOtherUserNickname("", quality: networkQuality) }
                    } label: {
                        Text("Remove Nickname")
                            .font(.system(size: 14.5, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                    }
                }
                Spacer()
            }
            .padding(20)
            .navigationTitle("Give Nickname")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showNicknameSheet = false }
                }
            }
        }
    }

    private func otherConnectionsSheet(inst: OtherProfileInstanceStateIOS) -> some View {
        NavigationStack {
            Group {
                if inst.isLoadingConnections && inst.connectionsUsers.isEmpty {
                    ProgressView().tint(brandRed)
                } else if inst.connectionsUsers.isEmpty {
                    Text(inst.connectionsMode == "followers" ? "No followers yet" : "Not following anyone yet")
                        .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                } else {
                    List(inst.connectionsUsers) { user in
                        let shownName = viewModel.displayName(
                            forUserId: user.user_id,
                            fallback: user.full_name.isEmpty ? user.username : user.full_name
                        )
                        HStack(spacing: 12) {
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(brandRed.opacity(0.14))
                                    .frame(width: 44, height: 44)
                                    .overlay(
                                        Text(String(shownName.prefix(2)).uppercased())
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundColor(brandRed)
                                    )
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(shownName)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                                    Text("@\(user.username)")
                                        .font(.system(size: 13))
                                        .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                                }
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                viewModel.closeOtherConnections()
                                viewModel.openUserProfile(userId: user.user_id, quality: networkQuality)
                            }

                            if user.user_id != viewModel.session?.user_id {
                                Button {
                                    Task { await viewModel.toggleOtherConnectionFollow(user, quality: networkQuality) }
                                } label: {
                                    let filled = !user.is_following
                                    let btnLabel: String = {
                                        switch user.relationship {
                                        case "friends": return "Friends"
                                        case "following": return "Following"
                                        case "follow_back": return "Follow back"
                                        default: return "Follow"
                                        }
                                    }()
                                    Text(btnLabel)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(filled ? .white : brandRed)
                                        .padding(.horizontal, 14)
                                        .frame(height: 36)
                                        .background(filled ? brandRed : Color.clear)
                                        .overlay(
                                            Capsule().stroke(filled ? Color.clear : brandRed.opacity(0.6), lineWidth: 1)
                                        )
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle(inst.connectionsMode == "followers" ? "Followers" : "Following")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { viewModel.closeOtherConnections() }
                }
            }
        }
    }

    private func otherItemViewerSheet(_ item: OwnerProfileItem) -> some View {
        NavigationStack {
            VStack(spacing: 14) {
                if item.post_type == "text" {
                    ZStack {
                        RoundedRectangle(cornerRadius: 18)
                            .fill(ownerColorFromHex(item.bg_color_hex, fallback: brandRed))
                        Text(item.body)
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                            .padding(24)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 320)
                } else if item.media_urls.count > 1 {
                    TabView {
                        ForEach(item.media_urls, id: \.self) { urlPath in
                            OwnerSlideImageView(
                                source: .remote(urlPath),
                                api: viewModel.api,
                                token: viewModel.session?.access_token
                            )
                            .frame(maxWidth: .infinity)
                            .frame(height: 340)
                            .clipped()
                            .cornerRadius(16)
                        }
                    }
                    .tabViewStyle(.page)
                    .frame(height: 340)
                } else {
                    let target = item.media_urls.first ?? item.thumbnail_url
                    OwnerSlideImageView(
                        source: .remote(target),
                        api: viewModel.api,
                        token: viewModel.session?.access_token
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: 340)
                    .clipped()
                    .cornerRadius(16)
                }

                if !item.body.isEmpty && item.post_type != "text" {
                    Text(item.body)
                        .font(.system(size: 14))
                        .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                HStack(spacing: 10) {
                    Button {
                        viewModel.toggleOtherPostLike(item, quality: networkQuality)
                    } label: {
                        HStack(spacing: 6) {
                            HeartVectorIcon()
                                .fill(item.is_liked ? brandRed : TelefamColors.inkSecondary(isDark: isDark))
                                .frame(width: 17, height: 17)
                            Text("\(formatCompactCount(item.likes_count)) Likes")
                                .font(.system(size: 14, weight: .semibold))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(TelefamColors.surface(isDark: isDark))
                        .cornerRadius(12)
                    }

                    Button {
                        viewModel.toggleOtherPostSave(item, quality: networkQuality)
                    } label: {
                        HStack(spacing: 6) {
                            BookmarkVectorIcon()
                                .fill(item.is_saved ? brandRed : TelefamColors.inkSecondary(isDark: isDark))
                                .frame(width: 17, height: 17)
                            Text(item.is_saved ? "Saved" : "Save")
                                .font(.system(size: 14, weight: .semibold))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(TelefamColors.surface(isDark: isDark))
                        .cornerRadius(12)
                    }
                }
                Spacer()
            }
            .padding(18)
            .navigationTitle(item.post_type.capitalized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        if !viewModel.otherProfileStack.isEmpty {
                            viewModel.otherProfileStack[viewModel.otherProfileStack.count - 1].activeViewerItem = nil
                        }
                    }
                }
            }
        }
    }
}

private struct ComingSoonAlertID: Identifiable {
    let id = UUID()
    let title: String
}

private struct OtherAvatarZoomSheet: View {
    let localPath: String?
    let remotePath: String?
    let fallbackInitials: String
    let api: TelefamAPIClient
    let token: String?

    @Environment(\.dismiss) private var dismiss
    @State private var scale: CGFloat = 1.0
    @State private var loadedImage: UIImage? = nil

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()

            VStack {
                Spacer()
                Group {
                    if let lp = localPath, let ui = UIImage(contentsOfFile: lp) {
                        Image(uiImage: ui).resizable().scaledToFit()
                    } else if let ri = loadedImage {
                        Image(uiImage: ri).resizable().scaledToFit()
                    } else {
                        Circle()
                            .fill(TelefamColors.crimsonSoft)
                            .frame(width: 180, height: 180)
                            .overlay(
                                Text(fallbackInitials.isEmpty ? "T" : fallbackInitials)
                                    .font(.system(size: 48, weight: .bold))
                                    .foregroundColor(TelefamColors.crimson)
                            )
                    }
                }
                .scaleEffect(scale)
                .gesture(
                    MagnificationGesture()
                        .onChanged { val in scale = max(1.0, min(4.0, val)) }
                        .onEnded { _ in withAnimation { scale = max(1.0, scale) } }
                )
                .onTapGesture(count: 2) {
                    withAnimation { scale = scale > 1.2 ? 1.0 : 2.4 }
                }
                Spacer()
            }
            .padding(16)

            Button {
                dismiss()
            } label: {
                Circle()
                    .fill(Color.white.opacity(0.18))
                    .frame(width: 44, height: 44)
                    .overlay(
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                    )
            }
            .padding(18)
        }
        .task(id: remotePath ?? "") {
            guard localPath == nil, let rp = remotePath, !rp.isEmpty, let tok = token else { return }
            if let data = try? await api.downloadBinary(token: tok, pathOrURL: rp),
               let img = UIImage(data: data) {
                loadedImage = img
            }
        }
    }
}

private struct OtherUserReportSheet: View {
    @ObservedObject var viewModel: TelefamViewModel
    let networkQuality: TelefamNetworkQuality

    private var isDark: Bool { viewModel.isDarkTheme }
    private var state: UserReportSheetStateIOS { viewModel.otherReportSheet }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                // Step progress bar
                HStack(spacing: 6) {
                    ForEach(1...3, id: \.self) { stepIdx in
                        Capsule()
                            .fill(stepIdx <= state.step ? TelefamColors.crimson : TelefamColors.border(isDark: isDark))
                            .frame(height: 4)
                    }
                }

                if state.step == 1 {
                    Text("Why are you reporting \(state.targetLabel)?")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))

                    ScrollView {
                        VStack(spacing: 8) {
                            ForEach(UserReportCategoryIOS.allCases) { cat in
                                Button {
                                    viewModel.selectOtherReportCategory(cat)
                                } label: {
                                    HStack {
                                        Text(cat.title)
                                            .font(.system(size: 14.5, weight: .medium))
                                            .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                                    }
                                    .padding(14)
                                    .background(TelefamColors.surface(isDark: isDark))
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(TelefamColors.border(isDark: isDark), lineWidth: 1))
                                    .cornerRadius(12)
                                }
                            }
                        }
                    }
                } else if state.step == 2, let cat = state.selectedCategory {
                    Text(cat.title)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))

                    ScrollView {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(cat.subReasons, id: \.self) { sub in
                                let picked = state.selectedSubReason == sub
                                Button {
                                    viewModel.selectOtherReportSubReason(sub)
                                } label: {
                                    HStack {
                                        Image(systemName: picked ? "largecircle.fill.circle" : "circle")
                                            .foregroundColor(picked ? TelefamColors.crimson : TelefamColors.inkSecondary(isDark: isDark))
                                        Text(sub)
                                            .font(.system(size: 14.5))
                                            .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                                        Spacer()
                                    }
                                    .padding(12)
                                    .background(picked ? TelefamColors.crimson.opacity(0.08) : TelefamColors.surface(isDark: isDark))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(picked ? TelefamColors.crimson : TelefamColors.border(isDark: isDark), lineWidth: 1)
                                    )
                                    .cornerRadius(12)
                                }
                            }

                            Text("Additional details (optional)")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                                .padding(.top, 6)

                            TextField("Provide helpful context...", text: $viewModel.otherReportSheet.details, axis: .vertical)
                                .lineLimit(3...5)
                                .padding(12)
                                .background(TelefamColors.surface(isDark: isDark))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(TelefamColors.border(isDark: isDark), lineWidth: 1))
                                .cornerRadius(12)

                            if let err = state.errorMessage {
                                Text(err)
                                    .font(.system(size: 13))
                                    .foregroundColor(TelefamColors.crimson)
                            }
                        }
                    }

                    Button {
                        Task { await viewModel.submitOtherUserReport(quality: networkQuality) }
                    } label: {
                        HStack {
                            if state.isSubmitting {
                                ProgressView().tint(.white)
                            } else {
                                Text("Submit Report")
                                    .font(.system(size: 15, weight: .semibold))
                            }
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(TelefamColors.crimson)
                        .clipShape(Capsule())
                    }
                    .disabled(state.isSubmitting)
                } else {
                    VStack(spacing: 14) {
                        Spacer()
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 54))
                            .foregroundColor(TelefamColors.crimson)
                        Text("Report submitted")
                            .font(.system(size: 19, weight: .bold))
                            .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                        Text("Thank you for helping keep Telefam safe. Our moderation team will review this report.")
                            .font(.system(size: 14))
                            .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                            .multilineTextAlignment(.center)
                        Spacer()
                        Button {
                            viewModel.closeOtherReportSheet()
                        } label: {
                            Text("Done")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                                .background(TelefamColors.crimson)
                                .clipShape(Capsule())
                        }
                    }
                }
            }
            .padding(18)
            .navigationTitle("Report User")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(state.step == 2 ? "Back" : "Close") {
                        if state.step == 2 {
                            viewModel.backOtherReportStep()
                        } else {
                            viewModel.closeOtherReportSheet()
                        }
                    }
                }
            }
        }
    }
}
