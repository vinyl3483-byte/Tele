import Foundation
import UIKit

enum OtherProfileTabIOS: String, CaseIterable, Identifiable {
    case posts = "posts"
    case reposts = "reposts"

    var id: String { rawValue }
    var title: String {
        switch self {
        case .posts: return "Posts"
        case .reposts: return "Reposts"
        }
    }
}

enum UserReportCategoryIOS: String, CaseIterable, Identifiable {
    case spam = "spam"
    case harassment = "harassment"
    case impersonation = "impersonation"
    case hateSpeech = "hate_speech"
    case violence = "violence"
    case nudityOrSexualContent = "nudity_or_sexual_content"
    case scamOrFraud = "scam_or_fraud"
    case other = "other"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .spam: return "Spam or misleading activity"
        case .harassment: return "Harassment or bullying"
        case .impersonation: return "Impersonation"
        case .hateSpeech: return "Hate speech or symbols"
        case .violence: return "Violence or dangerous behavior"
        case .nudityOrSexualContent: return "Nudity or sexual content"
        case .scamOrFraud: return "Scam or fraud"
        case .other: return "Other"
        }
    }

    var subReasons: [String] {
        switch self {
        case .spam:
            return ["Repetitive unwanted messages", "Bot or automated account", "Deceptive links or engagement farming"]
        case .harassment:
            return ["Targeted insults or intimidation", "Unwanted repeated contact", "Encouraging others to harass"]
        case .impersonation:
            return ["Pretending to be me", "Pretending to be someone I know", "Fake public figure or brand account"]
        case .hateSpeech:
            return ["Slurs or dehumanizing language", "Promoting discrimination or hatred", "Hateful imagery or symbols"]
        case .violence:
            return ["Threats of physical harm", "Promoting self-harm or dangerous acts", "Graphic violence"]
        case .nudityOrSexualContent:
            return ["Explicit adult content", "Non-consensual intimate imagery", "Sexual solicitation"]
        case .scamOrFraud:
            return ["Financial or investment scam", "Phishing or credential theft", "Fake giveaway or impersonated support"]
        case .other:
            return ["Privacy violation", "Minor safety concern", "Something else"]
        }
    }
}

struct UserReportSheetStateIOS: Equatable {
    var isPresented: Bool = false
    var targetUserId: String = ""
    var targetLabel: String = ""
    var step: Int = 1 // 1=Category, 2=Sub-reason + details, 3=Submitted
    var selectedCategory: UserReportCategoryIOS? = nil
    var selectedSubReason: String = ""
    var details: String = ""
    var isSubmitting: Bool = false
    var errorMessage: String? = nil
}

struct OtherProfileInstanceStateIOS: Identifiable, Equatable {
    let userId: String
    var profile: OtherUserProfileDTO? = nil
    var activeTab: OtherProfileTabIOS = .posts
    var itemsByTab: [OtherProfileTabIOS: [OwnerProfileItem]] = [:]
    var isLoadingProfile: Bool = true
    var isLoadingItems: Bool = false
    var isRefreshing: Bool = false
    var isUpdatingFollow: Bool = false
    var isUpdatingSafety: Bool = false
    var localAvatarPath: String? = nil
    var localBackgroundPaths: [String] = []
    var connectionsMode: String? = nil
    var connectionsUsers: [ContactUserItem] = []
    var isLoadingConnections: Bool = false
    var activeViewerItem: OwnerProfileItem? = nil
    var errorMessage: String? = nil

    var id: String { userId }
}

extension TelefamViewModel {
    private var otherCacheRootDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("TelefamOtherCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func otherUserCacheDir(userId: String) -> URL {
        let safe = userId.replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "..", with: "_")
        let dir = otherCacheRootDirectory.appendingPathComponent("u_\(safe)", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    var currentOtherProfile: OtherProfileInstanceStateIOS? {
        otherProfileStack.last
    }

    func restoreOtherProfileLocalCache() {
        if let data = core.vaultGet(key: "viewer_nicknames_json"),
           let map = try? JSONDecoder().decode([String: String].self, from: data) {
            self.viewerNicknames = map
        }
    }

    func clearOtherProfileLocalCache() {
        core.vaultDelete(key: "viewer_nicknames_json")
        try? FileManager.default.removeItem(at: otherCacheRootDirectory)
        viewerNicknames = [:]
        otherProfileStack = []
        otherReportSheet = UserReportSheetStateIOS()
        otherProfileToast = nil
    }

    private func persistViewerNicknames() {
        if let data = try? JSONEncoder().encode(viewerNicknames) {
            let _ = core.vaultPut(key: "viewer_nicknames_json", data: data)
        }
    }

    func refreshViewerNicknames(quality: TelefamNetworkQuality) async {
        guard session != nil, quality != .offline else { return }
        if let map = try? await withAuthedRetry({ tok in
            try await self.api.fetchViewerNicknames(token: tok)
        }) {
            self.viewerNicknames = map
            persistViewerNicknames()
        }
    }

    private func updateTopOtherProfile(userId: String? = nil, _ mutate: (inout OtherProfileInstanceStateIOS) -> Void) {
        if let uid = userId {
            guard let idx = otherProfileStack.lastIndex(where: { $0.userId == uid }) else { return }
            mutate(&otherProfileStack[idx])
        } else {
            guard !otherProfileStack.isEmpty else { return }
            mutate(&otherProfileStack[otherProfileStack.count - 1])
        }
    }

    private func loadCachedOtherInstance(userId: String) -> OtherProfileInstanceStateIOS {
        var inst = OtherProfileInstanceStateIOS(userId: userId)
        let dir = otherUserCacheDir(userId: userId)
        let profFile = dir.appendingPathComponent("profile.json")
        if let data = try? Data(contentsOf: profFile),
           var cachedProf = try? JSONDecoder().decode(OtherUserProfileDTO.self, from: data) {
            let localNick = viewerNicknames[userId] ?? cachedProf.nickname
            cachedProf = OtherUserProfileDTO(
                user_id: cachedProf.user_id,
                full_name: cachedProf.full_name,
                nickname: localNick,
                username: cachedProf.username,
                location: cachedProf.location,
                bio: cachedProf.bio,
                avatar_fingerprint_hash: cachedProf.avatar_fingerprint_hash,
                avatar_url: cachedProf.avatar_url,
                followers_count: cachedProf.followers_count,
                following_count: cachedProf.following_count,
                subscribers_count: cachedProf.subscribers_count,
                posts_count: cachedProf.posts_count,
                is_following: cachedProf.is_following,
                follows_me: cachedProf.follows_me,
                relationship: cachedProf.relationship,
                is_blocked: cachedProf.is_blocked,
                is_blocked_by: cachedProf.is_blocked_by,
                is_muted: cachedProf.is_muted,
                background_photos: cachedProf.background_photos
            )
            inst.profile = cachedProf
            inst.isLoadingProfile = false
        } else if let c = cachedContacts.first(where: { $0.user_id == userId }) {
            inst.profile = OtherUserProfileDTO(
                user_id: c.user_id,
                full_name: c.full_name,
                nickname: viewerNicknames[userId] ?? "",
                username: c.username,
                location: c.location,
                bio: "",
                avatar_fingerprint_hash: c.avatar_fingerprint_hash,
                avatar_url: c.avatar_url,
                followers_count: 0,
                following_count: 0,
                subscribers_count: 0,
                posts_count: 0,
                is_following: c.is_following,
                follows_me: c.follows_me,
                relationship: c.relationship,
                is_blocked: false,
                is_blocked_by: false,
                is_muted: false,
                background_photos: []
            )
        }
        let avFile = dir.appendingPathComponent("avatar.jpg")
        if FileManager.default.fileExists(atPath: avFile.path) {
            inst.localAvatarPath = avFile.path
        }
        if let prof = inst.profile {
            var bgPaths: [String] = []
            for bg in prof.background_photos.prefix(5) {
                let p = dir.appendingPathComponent("bg_\(bg.id).jpg").path
                if FileManager.default.fileExists(atPath: p) {
                    bgPaths.append(p)
                }
            }
            inst.localBackgroundPaths = bgPaths
        }
        for tab in OtherProfileTabIOS.allCases {
            let f = dir.appendingPathComponent("items_\(tab.rawValue).json")
            if let data = try? Data(contentsOf: f),
               let items = try? JSONDecoder().decode([OwnerProfileItem].self, from: data) {
                inst.itemsByTab[tab] = items
            }
        }
        return inst
    }

    private func persistCachedOtherProfile(_ profile: OtherUserProfileDTO) {
        let dir = otherUserCacheDir(userId: profile.user_id)
        if let data = try? JSONEncoder().encode(profile) {
            try? data.write(to: dir.appendingPathComponent("profile.json"), options: .atomic)
        }
    }

    private func persistCachedOtherItems(userId: String, tab: OtherProfileTabIOS, items: [OwnerProfileItem]) {
        let dir = otherUserCacheDir(userId: userId)
        if let data = try? JSONEncoder().encode(items) {
            try? data.write(to: dir.appendingPathComponent("items_\(tab.rawValue).json"), options: .atomic)
        }
    }

    private func cacheOtherUserMedia(profile: OtherUserProfileDTO) async {
        guard session != nil else { return }
        let dir = otherUserCacheDir(userId: profile.user_id)

        // Avatar
        if !profile.avatar_url.isEmpty {
            let hashFile = dir.appendingPathComponent("avatar.hash")
            let avFile = dir.appendingPathComponent("avatar.jpg")
            let existingHash = (try? String(contentsOf: hashFile, encoding: .utf8)) ?? ""
            if !FileManager.default.fileExists(atPath: avFile.path) || existingHash != profile.avatar_fingerprint_hash {
                if let data = try? await withAuthedRetry({ tok in
                    try await self.api.downloadBinary(token: tok, pathOrURL: profile.avatar_url)
                }), UIImage(data: data) != nil {
                    try? data.write(to: avFile, options: .atomic)
                    try? profile.avatar_fingerprint_hash.write(to: hashFile, atomically: true, encoding: .utf8)
                    updateTopOtherProfile(userId: profile.user_id) { inst in
                        inst.localAvatarPath = avFile.path
                    }
                }
            }
        }

        // Background slides (up to 5)
        var resolvedPaths: [String] = []
        for bg in profile.background_photos.prefix(5) {
            let bgFile = dir.appendingPathComponent("bg_\(bg.id).jpg")
            if FileManager.default.fileExists(atPath: bgFile.path) {
                resolvedPaths.append(bgFile.path)
            } else if !bg.url.isEmpty,
                      let data = try? await withAuthedRetry({ tok in
                          try await self.api.downloadBinary(token: tok, pathOrURL: bg.url)
                      }), UIImage(data: data) != nil {
                try? data.write(to: bgFile, options: .atomic)
                resolvedPaths.append(bgFile.path)
            }
        }
        updateTopOtherProfile(userId: profile.user_id) { inst in
            inst.localBackgroundPaths = resolvedPaths
        }
    }

    func openUserProfile(userId: String, quality: TelefamNetworkQuality) {
        let trimmed = userId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        // Self-routing: dismiss modals/search/other-stack and open Owner Profile tab
        if trimmed == session?.user_id || trimmed == myProfile?.user_id {
            showModalFeedPlayer = false
            activeHashtagTag = nil
            activeAudioId = nil
            showFeedSearch = false
            ownerConnectionsMode = nil
            otherProfileStack = []
            feedPlayback.setFeedVisible(false)
            activeTab = .profile
            return
        }

        // Dismiss top overlays that would obscure the profile while keeping showFeedSearch underneath
        showModalFeedPlayer = false
        activeHashtagTag = nil
        activeAudioId = nil
        ownerConnectionsMode = nil
        feedPlayback.setFeedVisible(false)

        // Close any connections modal currently open on the previous top stack card
        if !otherProfileStack.isEmpty {
            otherProfileStack[otherProfileStack.count - 1].connectionsMode = nil
        }

        // Avoid pushing duplicate consecutive card for the exact same user
        if otherProfileStack.last?.userId == trimmed {
            Task { await refreshOtherProfile(quality: quality, isPullGesture: false) }
            return
        }

        let initial = loadCachedOtherInstance(userId: trimmed)
        otherProfileStack.append(initial)

        Task {
            await refreshOtherProfile(quality: quality, isPullGesture: false)
        }
    }

    func closeTopOtherProfile(quality: TelefamNetworkQuality) {
        guard !otherProfileStack.isEmpty else { return }
        otherProfileStack.removeLast()
        if otherProfileStack.isEmpty && activeTab == .feeds && !showFeedSearch && !showModalFeedPlayer {
            feedPlayback.setFeedVisible(true)
        }
        _ = quality
    }

    func closeAllOtherProfiles(quality: TelefamNetworkQuality) {
        otherProfileStack.removeAll()
        if activeTab == .feeds && !showFeedSearch && !showModalFeedPlayer {
            feedPlayback.setFeedVisible(true)
        }
        _ = quality
    }

    func refreshOtherProfile(quality: TelefamNetworkQuality, isPullGesture: Bool) async {
        guard let current = otherProfileStack.last, session != nil else { return }
        let uid = current.userId
        if isPullGesture {
            updateTopOtherProfile(userId: uid) { $0.isRefreshing = true }
        }
        defer {
            if isPullGesture {
                updateTopOtherProfile(userId: uid) { $0.isRefreshing = false }
            }
        }
        guard quality != .offline else {
            updateTopOtherProfile(userId: uid) { $0.isLoadingProfile = false }
            return
        }

        do {
            let remote = try await withAuthedRetry { tok in
                try await self.api.fetchOtherUserProfile(token: tok, userId: uid)
            }
            let nickTrimmed = remote.nickname.trimmingCharacters(in: .whitespacesAndNewlines)
            if nickTrimmed.isEmpty {
                viewerNicknames.removeValue(forKey: uid)
            } else {
                viewerNicknames[uid] = nickTrimmed
            }
            persistViewerNicknames()
            persistCachedOtherProfile(remote)

            updateTopOtherProfile(userId: uid) { inst in
                inst.profile = remote
                inst.isLoadingProfile = false
                inst.errorMessage = nil
            }
            await cacheOtherUserMedia(profile: remote)
            await loadOtherProfileItems(userId: uid, tab: current.activeTab, quality: quality)
        } catch let err as TelefamAPIError {
            updateTopOtherProfile(userId: uid) { inst in
                inst.isLoadingProfile = false
                if inst.profile == nil { inst.errorMessage = err.message }
            }
        } catch {
            updateTopOtherProfile(userId: uid) { inst in
                inst.isLoadingProfile = false
                if inst.profile == nil { inst.errorMessage = TelefamCoreBridge.sanitizeError(httpStatus: 0) }
            }
        }
    }

    func selectOtherProfileCategory(_ tab: OtherProfileTabIOS, quality: TelefamNetworkQuality) {
        guard let current = otherProfileStack.last else { return }
        let uid = current.userId
        updateTopOtherProfile(userId: uid) { $0.activeTab = tab }
        Task {
            await loadOtherProfileItems(userId: uid, tab: tab, quality: quality)
        }
    }

    func loadOtherProfileItems(userId: String, tab: OtherProfileTabIOS, quality: TelefamNetworkQuality) async {
        guard session != nil, quality != .offline else { return }
        updateTopOtherProfile(userId: userId) { $0.isLoadingItems = true }
        defer {
            updateTopOtherProfile(userId: userId) { $0.isLoadingItems = false }
        }
        if let page = try? await withAuthedRetry({ tok in
            try await self.api.fetchOtherUserItems(token: tok, userId: userId, tab: tab.rawValue, cursor: "", limit: 24)
        }) {
            persistCachedOtherItems(userId: userId, tab: tab, items: page.items)
            updateTopOtherProfile(userId: userId) { inst in
                inst.itemsByTab[tab] = page.items
            }
        }
    }

    func toggleOtherProfileFollow(quality: TelefamNetworkQuality) async {
        guard let current = otherProfileStack.last,
              let prof = current.profile else { return }
        if prof.is_blocked {
            await toggleOtherUserBlock(quality: quality)
            return
        }
        guard quality != .offline else {
            showOtherProfileToast("No internet")
            return
        }
        let uid = prof.user_id
        let nextFollowing = !prof.is_following
        let rel: String
        if nextFollowing && prof.follows_me { rel = "friends" }
        else if nextFollowing { rel = "following" }
        else if prof.follows_me { rel = "follow_back" }
        else { rel = "follow" }

        let optimistic = OtherUserProfileDTO(
            user_id: prof.user_id,
            full_name: prof.full_name,
            nickname: prof.nickname,
            username: prof.username,
            location: prof.location,
            bio: prof.bio,
            avatar_fingerprint_hash: prof.avatar_fingerprint_hash,
            avatar_url: prof.avatar_url,
            followers_count: max(0, prof.followers_count + (nextFollowing ? 1 : -1)),
            following_count: prof.following_count,
            subscribers_count: prof.subscribers_count,
            posts_count: prof.posts_count,
            is_following: nextFollowing,
            follows_me: prof.follows_me,
            relationship: rel,
            is_blocked: prof.is_blocked,
            is_blocked_by: prof.is_blocked_by,
            is_muted: prof.is_muted,
            background_photos: prof.background_photos
        )
        updateTopOtherProfile(userId: uid) {
            $0.profile = optimistic
            $0.isUpdatingFollow = true
        }
        mutateCreatorFollowingEverywhere(creatorId: uid, following: nextFollowing)

        do {
            let res = try await withAuthedRetry { tok in
                try await self.api.setFollow(token: tok, targetUserId: uid, following: nextFollowing)
            }
            if let curProf = otherProfileStack.last(where: { $0.userId == uid })?.profile {
                let confirmed = OtherUserProfileDTO(
                    user_id: curProf.user_id,
                    full_name: curProf.full_name,
                    nickname: curProf.nickname,
                    username: curProf.username,
                    location: curProf.location,
                    bio: curProf.bio,
                    avatar_fingerprint_hash: curProf.avatar_fingerprint_hash,
                    avatar_url: curProf.avatar_url,
                    followers_count: curProf.followers_count,
                    following_count: curProf.following_count,
                    subscribers_count: curProf.subscribers_count,
                    posts_count: curProf.posts_count,
                    is_following: res.is_following,
                    follows_me: curProf.follows_me,
                    relationship: res.relationship,
                    is_blocked: curProf.is_blocked,
                    is_blocked_by: curProf.is_blocked_by,
                    is_muted: curProf.is_muted,
                    background_photos: curProf.background_photos
                )
                updateTopOtherProfile(userId: uid) {
                    $0.profile = confirmed
                    $0.isUpdatingFollow = false
                }
                persistCachedOtherProfile(confirmed)
            }
            await refreshMyProfile(quality: quality)
        } catch {
            updateTopOtherProfile(userId: uid) {
                $0.profile = prof
                $0.isUpdatingFollow = false
            }
            mutateCreatorFollowingEverywhere(creatorId: uid, following: prof.is_following)
            showOtherProfileToast("Could not update follow status")
        }
    }

    func openOtherConnections(mode: String, quality: TelefamNetworkQuality) {
        guard let current = otherProfileStack.last else { return }
        let uid = current.userId
        updateTopOtherProfile(userId: uid) {
            $0.connectionsMode = mode
            $0.connectionsUsers = []
            $0.isLoadingConnections = true
        }
        guard quality != .offline else {
            updateTopOtherProfile(userId: uid) { $0.isLoadingConnections = false }
            return
        }
        Task {
            if let list = try? await withAuthedRetry({ tok in
                try await self.api.fetchOtherUserConnections(token: tok, userId: uid, kind: mode)
            }) {
                updateTopOtherProfile(userId: uid) {
                    $0.connectionsUsers = list
                    $0.isLoadingConnections = false
                }
            } else {
                updateTopOtherProfile(userId: uid) { $0.isLoadingConnections = false }
            }
        }
    }

    func closeOtherConnections() {
        updateTopOtherProfile { $0.connectionsMode = nil }
    }

    func toggleOtherConnectionFollow(_ target: ContactUserItem, quality: TelefamNetworkQuality) async {
        await toggleFollow(target, quality: quality)
        guard let uid = otherProfileStack.last?.userId else { return }
        let next = !target.is_following
        let rel: String
        if next && target.follows_me { rel = "friends" }
        else if next { rel = "following" }
        else if target.follows_me { rel = "follow_back" }
        else { rel = "follow" }

        updateTopOtherProfile(userId: uid) { inst in
            inst.connectionsUsers = inst.connectionsUsers.map { u in
                guard u.user_id == target.user_id else { return u }
                return ContactUserItem(
                    user_id: u.user_id,
                    full_name: u.full_name,
                    username: u.username,
                    location: u.location,
                    avatar_fingerprint_hash: u.avatar_fingerprint_hash,
                    avatar_url: u.avatar_url,
                    is_following: next,
                    follows_me: u.follows_me,
                    relationship: rel
                )
            }
        }
    }

    func setOtherUserNickname(_ rawNickname: String, quality: TelefamNetworkQuality) async {
        guard let current = otherProfileStack.last,
              let prof = current.profile else { return }
        guard quality != .offline else {
            showOtherProfileToast("No internet")
            return
        }
        let uid = prof.user_id
        let cleaned = String(rawNickname.trimmingCharacters(in: .whitespacesAndNewlines).prefix(50))
        do {
            let savedNick: String
            if cleaned.isEmpty {
                try await withAuthedRetry { tok in
                    try await self.api.deleteUserNickname(token: tok, userId: uid)
                }
                savedNick = ""
                viewerNicknames.removeValue(forKey: uid)
            } else {
                savedNick = try await withAuthedRetry { tok in
                    try await self.api.setUserNickname(token: tok, userId: uid, nickname: cleaned)
                }
                viewerNicknames[uid] = savedNick
            }
            persistViewerNicknames()
            let updated = OtherUserProfileDTO(
                user_id: prof.user_id,
                full_name: prof.full_name,
                nickname: savedNick,
                username: prof.username,
                location: prof.location,
                bio: prof.bio,
                avatar_fingerprint_hash: prof.avatar_fingerprint_hash,
                avatar_url: prof.avatar_url,
                followers_count: prof.followers_count,
                following_count: prof.following_count,
                subscribers_count: prof.subscribers_count,
                posts_count: prof.posts_count,
                is_following: prof.is_following,
                follows_me: prof.follows_me,
                relationship: prof.relationship,
                is_blocked: prof.is_blocked,
                is_blocked_by: prof.is_blocked_by,
                is_muted: prof.is_muted,
                background_photos: prof.background_photos
            )
            updateTopOtherProfile(userId: uid) { $0.profile = updated }
            persistCachedOtherProfile(updated)
            showOtherProfileToast(savedNick.isEmpty ? "Nickname removed" : "Nickname saved")
        } catch {
            showOtherProfileToast("Could not save nickname")
        }
    }

    func toggleOtherUserBlock(quality: TelefamNetworkQuality) async {
        guard let current = otherProfileStack.last,
              let prof = current.profile else { return }
        guard quality != .offline else {
            showOtherProfileToast("No internet")
            return
        }
        let uid = prof.user_id
        let nextBlocked = !prof.is_blocked
        updateTopOtherProfile(userId: uid) { $0.isUpdatingSafety = true }
        do {
            try await withAuthedRetry { tok in
                try await self.api.setUserBlocked(token: tok, userId: uid, blocked: nextBlocked)
            }
            if nextBlocked {
                removeCreatorVideosEverywhere(creatorId: uid)
                showOtherProfileToast("User blocked")
            } else {
                showOtherProfileToast("User unblocked")
            }
            await refreshOtherProfile(quality: quality, isPullGesture: false)
            updateTopOtherProfile(userId: uid) { $0.isUpdatingSafety = false }
        } catch {
            updateTopOtherProfile(userId: uid) { $0.isUpdatingSafety = false }
            showOtherProfileToast("Could not update block status")
        }
    }

    func toggleOtherUserMute(quality: TelefamNetworkQuality) async {
        guard let current = otherProfileStack.last,
              let prof = current.profile else { return }
        guard quality != .offline else {
            showOtherProfileToast("No internet")
            return
        }
        let uid = prof.user_id
        let nextMuted = !prof.is_muted
        updateTopOtherProfile(userId: uid) { $0.isUpdatingSafety = true }
        do {
            try await withAuthedRetry { tok in
                try await self.api.setUserMuted(token: tok, userId: uid, muted: nextMuted)
            }
            let updated = OtherUserProfileDTO(
                user_id: prof.user_id,
                full_name: prof.full_name,
                nickname: prof.nickname,
                username: prof.username,
                location: prof.location,
                bio: prof.bio,
                avatar_fingerprint_hash: prof.avatar_fingerprint_hash,
                avatar_url: prof.avatar_url,
                followers_count: prof.followers_count,
                following_count: prof.following_count,
                subscribers_count: prof.subscribers_count,
                posts_count: prof.posts_count,
                is_following: prof.is_following,
                follows_me: prof.follows_me,
                relationship: prof.relationship,
                is_blocked: prof.is_blocked,
                is_blocked_by: prof.is_blocked_by,
                is_muted: nextMuted,
                background_photos: prof.background_photos
            )
            updateTopOtherProfile(userId: uid) {
                $0.profile = updated
                $0.isUpdatingSafety = false
            }
            persistCachedOtherProfile(updated)
            showOtherProfileToast(nextMuted ? "User muted" : "User unmuted")
        } catch {
            updateTopOtherProfile(userId: uid) { $0.isUpdatingSafety = false }
            showOtherProfileToast("Could not update mute status")
        }
    }

    // MARK: - Multi-Step User Report Flow

    func openOtherUserReport() {
        guard let current = otherProfileStack.last else { return }
        let label = current.profile.map {
            let dn = displayName(forUserId: $0.user_id, fallback: $0.full_name)
            return dn.isEmpty ? "@\($0.username)" : dn
        } ?? "User"
        otherReportSheet = UserReportSheetStateIOS(
            isPresented: true,
            targetUserId: current.userId,
            targetLabel: label,
            step: 1
        )
    }

    func selectOtherReportCategory(_ cat: UserReportCategoryIOS) {
        otherReportSheet.selectedCategory = cat
        otherReportSheet.selectedSubReason = cat.subReasons.first ?? ""
        otherReportSheet.errorMessage = nil
        otherReportSheet.step = 2
    }

    func selectOtherReportSubReason(_ sub: String) {
        otherReportSheet.selectedSubReason = sub
    }

    func backOtherReportStep() {
        if otherReportSheet.step == 2 {
            otherReportSheet.step = 1
            otherReportSheet.errorMessage = nil
        } else {
            otherReportSheet.isPresented = false
        }
    }

    func submitOtherUserReport(quality: TelefamNetworkQuality) async {
        guard let cat = otherReportSheet.selectedCategory,
              !otherReportSheet.targetUserId.isEmpty else { return }
        guard quality != .offline else {
            otherReportSheet.errorMessage = "Internet connection required to submit a report."
            return
        }
        otherReportSheet.isSubmitting = true
        otherReportSheet.errorMessage = nil
        let targetId = otherReportSheet.targetUserId
        let sub = otherReportSheet.selectedSubReason
        let details = String(otherReportSheet.details.trimmingCharacters(in: .whitespacesAndNewlines).prefix(500))
        do {
            try await withAuthedRetry { tok in
                try await self.api.submitUserReport(
                    token: tok,
                    userId: targetId,
                    category: cat.rawValue,
                    subReason: sub,
                    details: details
                )
            }
            otherReportSheet.isSubmitting = false
            otherReportSheet.step = 3
        } catch let err as TelefamAPIError {
            otherReportSheet.isSubmitting = false
            otherReportSheet.errorMessage = err.message
        } catch {
            otherReportSheet.isSubmitting = false
            otherReportSheet.errorMessage = TelefamCoreBridge.sanitizeError(httpStatus: 0)
        }
    }

    func closeOtherReportSheet() {
        otherReportSheet.isPresented = false
    }

    // MARK: - Other Profile Grid Item Interaction

    func openOtherProfileItem(_ item: OwnerProfileItem, quality: TelefamNetworkQuality) {
        guard let current = otherProfileStack.last else { return }
        if let vid = item.video, !vid.video_id.isEmpty {
            let items = current.itemsByTab[current.activeTab] ?? []
            let videos = items.compactMap { $0.video }
            let idx = videos.firstIndex(where: { $0.video_id == vid.video_id }) ?? 0
            openModalFeedPlayer(videos: videos, initialIndex: idx, title: current.activeTab.title)
            return
        }
        let uid = current.userId
        updateTopOtherProfile(userId: uid) { $0.activeViewerItem = item }
        guard !item.post_id.isEmpty, quality != .offline else { return }
        Task {
            if let res = try? await withAuthedRetry({ tok in
                try await self.api.engagePost(token: tok, postId: item.post_id, action: "view", active: true)
            }) {
                patchOtherProfilePost(userId: uid, postId: item.post_id) { cur in
                    Self.copyOwnerItem(cur, likesCount: res.likes_count, viewsCount: res.views_count)
                }
            }
        }
    }

    func toggleOtherPostLike(_ item: OwnerProfileItem, quality: TelefamNetworkQuality) {
        guard let uid = otherProfileStack.last?.userId, !item.post_id.isEmpty else { return }
        let next = !item.is_liked
        patchOtherProfilePost(userId: uid, postId: item.post_id) { cur in
            Self.copyOwnerItem(
                cur,
                likesCount: max(0, cur.likes_count + (next ? 1 : -1)),
                isLiked: next
            )
        }
        guard quality != .offline else { return }
        Task {
            if let res = try? await withAuthedRetry({ tok in
                try await self.api.engagePost(token: tok, postId: item.post_id, action: "like", active: next)
            }) {
                patchOtherProfilePost(userId: uid, postId: item.post_id) { cur in
                    Self.copyOwnerItem(cur, likesCount: res.likes_count, viewsCount: res.views_count)
                }
            }
        }
    }

    func toggleOtherPostSave(_ item: OwnerProfileItem, quality: TelefamNetworkQuality) {
        guard let uid = otherProfileStack.last?.userId, !item.post_id.isEmpty else { return }
        let next = !item.is_saved
        patchOtherProfilePost(userId: uid, postId: item.post_id) { cur in
            Self.copyOwnerItem(cur, isSaved: next)
        }
        guard quality != .offline else { return }
        Task {
            let _ = try? await withAuthedRetry { tok in
                try await self.api.engagePost(token: tok, postId: item.post_id, action: "save", active: next)
            }
        }
    }

    private func patchOtherProfilePost(userId: String, postId: String, transform: (OwnerProfileItem) -> OwnerProfileItem) {
        updateTopOtherProfile(userId: userId) { inst in
            for tab in OtherProfileTabIOS.allCases {
                if let list = inst.itemsByTab[tab] {
                    inst.itemsByTab[tab] = list.map { $0.post_id == postId ? transform($0) : $0 }
                }
            }
            if let v = inst.activeViewerItem, v.post_id == postId {
                inst.activeViewerItem = transform(v)
            }
        }
    }

    private static func copyOwnerItem(
        _ cur: OwnerProfileItem,
        likesCount: Int64? = nil,
        viewsCount: Int64? = nil,
        isLiked: Bool? = nil,
        isSaved: Bool? = nil
    ) -> OwnerProfileItem {
        OwnerProfileItem(
            item_id: cur.item_id,
            post_id: cur.post_id,
            video_id: cur.video_id,
            post_type: cur.post_type,
            body: cur.body,
            bg_color_hex: cur.bg_color_hex,
            bg_theme_id: cur.bg_theme_id,
            font_family: cur.font_family,
            song_title: cur.song_title,
            song_artist: cur.song_artist,
            visibility: cur.visibility,
            thumbnail_url: cur.thumbnail_url,
            media_urls: cur.media_urls,
            media_count: cur.media_count,
            hashtags: cur.hashtags,
            likes_count: likesCount ?? cur.likes_count,
            views_count: viewsCount ?? cur.views_count,
            is_liked: isLiked ?? cur.is_liked,
            is_saved: isSaved ?? cur.is_saved,
            is_reposted: cur.is_reposted,
            created_at: cur.created_at,
            video: cur.video
        )
    }

    func showOtherProfileToast(_ msg: String) {
        otherProfileToast = msg
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_300_000_000)
            if self.otherProfileToast == msg {
                self.otherProfileToast = nil
            }
        }
    }
}
