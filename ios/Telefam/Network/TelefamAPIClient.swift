import Foundation

struct AuthSessionPayload: Codable {
    let access_token: String
    let refresh_token: String
    let expires_in: Int64
    let user_id: String
    let email: String
    let display_name: String
    var profile_completed: Bool
}

struct SendOTPResponse: Codable {
    let accepted: Bool
    let cooldown_seconds: Int64
}

struct AvatarUploadResponse: Codable {
    let avatar_fingerprint_hash: String
}

struct ProfileSetupRequest: Codable {
    let full_name: String
    let username: String
    let country_iso: String
    let phone_number: String
    let gender: String
    let date_of_birth: String
    let location: String
    let bio: String
    let avatar_fingerprint_hash: String
}

struct ProfileSetupResponse: Codable {
    let user_id: String
    let full_name: String
    let username: String
    let profile_completed: Bool
}

struct ConversationItem: Codable, Identifiable, Equatable {
    let id: String
    var title: String
    var updated_at: Int64
    var peer_user_id: String? = nil
    var peer_full_name: String? = nil
    var peer_username: String? = nil
    var peer_avatar_url: String? = nil
    var peer_identity_pub: String? = nil
    var peer_online: Bool? = nil
    var peer_last_seen_ms: Int64? = nil
    var is_pinned: Bool? = nil
    var is_muted: Bool? = nil
    var is_archived: Bool? = nil
    var is_deleted: Bool? = nil
    var manual_unread: Bool? = nil
    var unread_count: Int? = nil
    var theme_id: String? = nil
    var bubble_color_hex: String? = nil
    var last_message_preview: String? = nil
    var last_message_status: String? = nil
    var last_message_sender_id: String? = nil
    var last_message_at: Int64? = nil
    var is_blocked: Bool? = nil
    var allow_screenshot: Bool? = nil
    var allow_online: Bool? = nil
    var allow_typing_indicators: Bool? = nil
    var allow_read_receipts: Bool? = nil
    var can_change_theme: Bool? = nil
    var allow_forward: Bool? = nil
    var allow_copy: Bool? = nil
    var pinned_message_id: String? = nil
    var pinned_message_preview: String? = nil
}

struct MessageReactionItemIOS: Codable, Equatable, Hashable {
    let user_id: String
    let emoji: String
}

struct ReactionUpdatePayloadIOS: Decodable {
    let message_id: String
    let conversation_id: String
    let reactions: [MessageReactionItemIOS]
}

struct DeleteMessageResultPayloadIOS: Decodable {
    let deleted: Bool?
    let scope: String?
    let conversation_id: String?
    let message_id: String?
    let last_message_id: String?
    let last_message_preview: String?
    let last_message_sender_id: String?
    let last_message_status: String?
    let last_message_at: Int64?
}

struct PinConversationResultPayloadIOS: Decodable {
    let conversation_id: String
    let pinned_message_id: String?
    let pinned_message_preview: String?
}

struct ForwardTargetRequestIOS: Encodable {
    let conversation_id: String
    let client_mutation_id: String
    let kind: String
    let e2ee_version: Int
    let ciphertext: String
    let e2ee_header: TelefamSignalEngineIOS.E2EEHeaderIOS
    let preview_hint: String
}

struct ChatMessageItem: Codable, Identifiable, Equatable {
    var id: String
    let conversation_id: String
    let sender_id: String
    let client_mutation_id: String
    var body: String
    let created_at: Int64
    var created_at_ms: Int64? = nil
    var kind: String? = nil
    var e2ee_version: Int? = nil
    var ciphertext: String? = nil
    var e2ee_header: TelefamSignalEngineIOS.E2EEHeaderIOS? = nil
    var delivery_status: String? = nil
    var is_view_once: Bool? = nil
    var view_once_timer_sec: Int? = nil
    var is_consumed: Bool? = nil
    var duration_ms: Int? = nil
    var sticker_id: String? = nil
    var sticker_title: String? = nil
    var sticker_emoji: String? = nil
    var anim_preset: String? = nil
    var primary_color: String? = nil
    var secondary_color: String? = nil
    var accent_color: String? = nil
    var preview_text: String? = nil
    var reply_to_message_id: String? = nil
    var reply_to_sender_name: String? = nil
    var reply_to_preview: String? = nil
    var is_forwarded: Bool? = nil
    var is_edited: Bool? = nil
    var edited_at: Int64? = nil
    var reactions: [MessageReactionItemIOS]? = nil
    var isPendingSync: Bool = false

    enum CodingKeys: String, CodingKey {
        case id, conversation_id, sender_id, client_mutation_id, body, created_at, created_at_ms
        case kind, e2ee_version, ciphertext, e2ee_header, delivery_status
        case is_view_once, view_once_timer_sec, is_consumed, duration_ms
        case sticker_id, sticker_title, sticker_emoji, anim_preset, primary_color, secondary_color, accent_color, preview_text
        case reply_to_message_id, reply_to_sender_name, reply_to_preview, is_forwarded, is_edited, edited_at, reactions
    }
}

struct OneTimePreKeyUploadIOS: Codable {
    let key_id: Int
    let public_key: String
}

struct E2EEBundleUploadPayloadIOS: Codable {
    let identity_key: String
    let signed_prekey_id: Int
    let signed_prekey: String
    let signed_prekey_sig: String
    let registration_id: Int
    let one_time_prekeys: [OneTimePreKeyUploadIOS]
}

struct E2EEBundleClaimedPayloadIOS: Codable {
    let user_id: String
    let identity_key: String
    let signed_prekey_id: Int
    let signed_prekey: String
    let signed_prekey_sig: String
    let registration_id: Int
    let one_time_prekey_id: Int?
    let one_time_prekey: String?
}

struct StickerItemIOS: Codable, Identifiable, Equatable {
    let id: String
    let pack_id: String?
    let kind: String
    let title: String
    let subtitle: String
    let emoji: String
    let anim_preset: String
    let primary_color: String
    let secondary_color: String
    let accent_color: String
}

struct StickersPagePayloadIOS: Codable {
    let stickers: [StickerItemIOS]
    let next_cursor: String
    let has_more: Bool
}

struct MessagesPagePayloadIOS: Codable {
    let messages: [ChatMessageItem]
    let has_more: Bool?
}

struct VoiceDownloadPayloadIOS: Codable {
    let message_id: String
    let audio_base64: String
    let duration_ms: Int
    let is_view_once: Bool
    let view_once_timer_sec: Int
}

struct ContactUserItem: Codable, Identifiable, Equatable {
    let user_id: String
    let full_name: String
    let username: String
    let location: String
    let avatar_fingerprint_hash: String
    var is_following: Bool
    var follows_me: Bool
    var relationship: String
    var risk_score: Int

    var id: String { user_id }
}

struct ContactsPagePayload: Codable {
    let contacts: [ContactUserItem]
    let next_cursor: String
    let has_more: Bool
}

struct FollowActionRequest: Codable {
    let target_user_id: String
    let follow: Bool
}

struct FollowActionResponse: Codable {
    let target_user_id: String
    let is_following: Bool
    let follows_me: Bool
    let relationship: String
    let risk_score: Int
}

struct MusicTrackItem: Codable, Identifiable, Equatable {
    let track_id: String
    let title: String
    let artist: String
    let artwork_url: String
    let preview_url: String
    let duration_sec: Int
    var id: String { track_id }
}

struct HashtagItem: Codable, Identifiable, Equatable {
    let tag: String
    let post_count: Int64
    var id: String { tag }
}

struct UploadedPhotoItem: Codable {
    let media_id: String
    let renamed_filename: String
    let content_id: String
    let width: Int
    let height: Int
    let perceptual_dhash: String
}

struct VideoQualityRenditionItem: Codable {
    let label: String
    let width: Int
    let height: Int
    let bitrate_kbps: Int
    let object_key: String
}

struct UploadedVideoItem: Codable {
    let media_id: String
    let renamed_filename: String
    let content_id: String
    let thumbnail_object_key: String
    let thumbnail_fingerprint: String
    let audio_fingerprint_hash: String
    let width: Int
    let height: Int
    let duration_ms: Int64
    let frame_count: Int
    let qualities: [VideoQualityRenditionItem]
}

struct CreatePostRequestIOS: Codable {
    let post_type: String
    let body: String
    let bg_color_hex: String
    let bg_theme_id: String
    let font_family: String
    let song_id: String
    let song_title: String
    let song_artist: String
    let song_preview_url: String
    let mute_original_audio: Bool
    let trim_start_ms: Int64
    let trim_end_ms: Int64
    let media_ids: [String]
    let tagged_user_ids: [String]
    let hashtags: [String]
}

struct CreatePostResponseIOS: Codable {
    let post_id: String
    let post_type: String
    let content_fingerprint_hash: String
    let status: String
}

struct BackgroundPhotoItem: Codable, Identifiable, Equatable {
    let id: String
    let sort_order: Int
    let fingerprint_hash: String
    let width: Int
    let height: Int
    let url: String
}

struct MyProfilePayload: Codable, Equatable {
    let user_id: String
    let email: String
    let full_name: String
    let username: String
    let country_iso: String
    let phone_number: String
    let gender: String
    let date_of_birth: String
    let location: String
    let bio: String
    let avatar_fingerprint_hash: String
    let profile_completed: Bool
    let avatar_url: String?
    let followers_count: Int64?
    let following_count: Int64?
    let posts_count: Int64?
    let views_count: Int64?
    let likes_count: Int64?
    let background_photos: [BackgroundPhotoItem]?

    var safeFollowersCount: Int64 { followers_count ?? 0 }
    var safeFollowingCount: Int64 { following_count ?? 0 }
    var safePostsCount: Int64 { posts_count ?? 0 }
    var safeViewsCount: Int64 { views_count ?? 0 }
    var safeLikesCount: Int64 { likes_count ?? 0 }
    var safeBackgroundPhotos: [BackgroundPhotoItem] { background_photos ?? [] }
}

struct OwnerProfileItem: Codable, Identifiable, Equatable {
    let item_id: String
    let post_id: String
    let video_id: String
    let post_type: String
    let body: String
    let bg_color_hex: String
    let bg_theme_id: String
    let font_family: String
    let song_title: String
    let song_artist: String
    let visibility: String
    let thumbnail_url: String
    let media_urls: [String]
    let media_count: Int
    let hashtags: [String]
    let likes_count: Int64
    let views_count: Int64
    let is_liked: Bool
    let is_saved: Bool
    let is_reposted: Bool
    let created_at: Int64
    let video: FeedVideoItem?

    var id: String {
        if !item_id.isEmpty { return item_id }
        if !post_id.isEmpty { return post_id }
        if !video_id.isEmpty { return video_id }
        return video?.video_id ?? UUID().uuidString
    }

    init(
        item_id: String = "",
        post_id: String,
        video_id: String = "",
        post_type: String,
        body: String = "",
        bg_color_hex: String = "",
        bg_theme_id: String = "",
        font_family: String = "",
        song_title: String = "",
        song_artist: String = "",
        visibility: String = "public",
        thumbnail_url: String = "",
        media_urls: [String] = [],
        media_count: Int = 0,
        hashtags: [String] = [],
        likes_count: Int64 = 0,
        views_count: Int64 = 0,
        is_liked: Bool = false,
        is_saved: Bool = false,
        is_reposted: Bool = false,
        created_at: Int64 = 0,
        video: FeedVideoItem? = nil
    ) {
        self.item_id = item_id
        self.post_id = post_id
        self.video_id = video_id
        self.post_type = post_type
        self.body = body
        self.bg_color_hex = bg_color_hex
        self.bg_theme_id = bg_theme_id
        self.font_family = font_family
        self.song_title = song_title
        self.song_artist = song_artist
        self.visibility = visibility
        self.thumbnail_url = thumbnail_url
        self.media_urls = media_urls
        self.media_count = media_count
        self.hashtags = hashtags
        self.likes_count = likes_count
        self.views_count = views_count
        self.is_liked = is_liked
        self.is_saved = is_saved
        self.is_reposted = is_reposted
        self.created_at = created_at
        self.video = video
    }

    private enum CodingKeys: String, CodingKey {
        case item_id, post_id, video_id, media_type, post_type, body, bg_color_hex, bg_theme_id
        case font_family, song_title, song_artist, visibility, thumbnail_url, photo_urls, media_urls
        case media_count, hashtags, likes_count, views_count, is_liked, is_saved, is_reposted
        case created_at, video
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let pid = try c.decodeIfPresent(String.self, forKey: .post_id) ?? ""
        let vid = try c.decodeIfPresent(String.self, forKey: .video_id) ?? ""
        let iid = try c.decodeIfPresent(String.self, forKey: .item_id) ?? ""
        self.post_id = pid
        self.video_id = vid
        self.item_id = !iid.isEmpty ? iid : (!pid.isEmpty ? pid : vid)
        let mType = try c.decodeIfPresent(String.self, forKey: .media_type)
        let pType = try c.decodeIfPresent(String.self, forKey: .post_type)
        self.post_type = (mType?.isEmpty == false ? mType! : (pType ?? "text"))
        self.body = try c.decodeIfPresent(String.self, forKey: .body) ?? ""
        self.bg_color_hex = try c.decodeIfPresent(String.self, forKey: .bg_color_hex) ?? ""
        self.bg_theme_id = try c.decodeIfPresent(String.self, forKey: .bg_theme_id) ?? ""
        self.font_family = try c.decodeIfPresent(String.self, forKey: .font_family) ?? ""
        self.song_title = try c.decodeIfPresent(String.self, forKey: .song_title) ?? ""
        self.song_artist = try c.decodeIfPresent(String.self, forKey: .song_artist) ?? ""
        self.visibility = try c.decodeIfPresent(String.self, forKey: .visibility) ?? "public"
        self.thumbnail_url = try c.decodeIfPresent(String.self, forKey: .thumbnail_url) ?? ""
        let photos = try c.decodeIfPresent([String].self, forKey: .photo_urls)
        let medias = try c.decodeIfPresent([String].self, forKey: .media_urls)
        let urls = (photos?.isEmpty == false ? photos! : (medias ?? []))
        self.media_urls = urls
        self.media_count = try c.decodeIfPresent(Int.self, forKey: .media_count) ?? urls.count
        self.hashtags = try c.decodeIfPresent([String].self, forKey: .hashtags) ?? []
        self.likes_count = try c.decodeIfPresent(Int64.self, forKey: .likes_count) ?? 0
        self.views_count = try c.decodeIfPresent(Int64.self, forKey: .views_count) ?? 0
        self.is_liked = try c.decodeIfPresent(Bool.self, forKey: .is_liked) ?? false
        self.is_saved = try c.decodeIfPresent(Bool.self, forKey: .is_saved) ?? false
        self.is_reposted = try c.decodeIfPresent(Bool.self, forKey: .is_reposted) ?? false
        self.created_at = try c.decodeIfPresent(Int64.self, forKey: .created_at) ?? 0
        self.video = try c.decodeIfPresent(FeedVideoItem.self, forKey: .video)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(item_id, forKey: .item_id)
        try c.encode(post_id, forKey: .post_id)
        try c.encode(video_id, forKey: .video_id)
        try c.encode(post_type, forKey: .media_type)
        try c.encode(post_type, forKey: .post_type)
        try c.encode(body, forKey: .body)
        try c.encode(bg_color_hex, forKey: .bg_color_hex)
        try c.encode(bg_theme_id, forKey: .bg_theme_id)
        try c.encode(font_family, forKey: .font_family)
        try c.encode(song_title, forKey: .song_title)
        try c.encode(song_artist, forKey: .song_artist)
        try c.encode(visibility, forKey: .visibility)
        try c.encode(thumbnail_url, forKey: .thumbnail_url)
        try c.encode(media_urls, forKey: .photo_urls)
        try c.encode(media_urls, forKey: .media_urls)
        try c.encode(media_count, forKey: .media_count)
        try c.encode(hashtags, forKey: .hashtags)
        try c.encode(likes_count, forKey: .likes_count)
        try c.encode(views_count, forKey: .views_count)
        try c.encode(is_liked, forKey: .is_liked)
        try c.encode(is_saved, forKey: .is_saved)
        try c.encode(is_reposted, forKey: .is_reposted)
        try c.encode(created_at, forKey: .created_at)
        try c.encodeIfPresent(video, forKey: .video)
    }
}

struct OwnerProfileItemsPage: Codable {
    let items: [OwnerProfileItem]
    let next_cursor: String
    let has_more: Bool
}

struct OtherUserProfileDTO: Codable, Equatable {
    let user_id: String
    let full_name: String
    let nickname: String
    let username: String
    let location: String
    let bio: String
    let avatar_fingerprint_hash: String
    let avatar_url: String
    let followers_count: Int64
    let following_count: Int64
    let subscribers_count: Int64
    let posts_count: Int64
    let is_following: Bool
    let follows_me: Bool
    let relationship: String
    let is_blocked: Bool
    let is_blocked_by: Bool
    let is_muted: Bool
    let background_photos: [BackgroundPhotoItem]

    var safeDisplayName: String {
        let nick = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        return nick.isEmpty ? full_name : nick
    }
}

struct ViewerNicknamesResponseDTO: Codable {
    let nicknames: [String: String]
}

struct SetUserNicknameRequest: Codable {
    let nickname: String
}

struct SetUserNicknameResponse: Codable {
    let nickname: String
}

struct SubmitUserReportRequest: Codable {
    let category: String
    let sub_reason: String
    let details: String
}

struct OtherUserConnectionsResponseDTO: Codable {
    let contacts: [ContactUserItem]
}

struct PostEngageResponse: Codable {
    let likes_count: Int64
    let views_count: Int64
}

struct FeedPostItem: Codable, Identifiable, Equatable {
    let post_id: String
    let author_id: String
    let author_name: String
    let author_handle: String
    let post_type: String
    let body: String
    let bg_color_hex: String
    let bg_theme_id: String
    let font_family: String
    let song_title: String
    let song_artist: String
    let media_count: Int
    let hashtags: [String]?
    let created_at: Int64

    var id: String { post_id }
}

struct NotificationItem: Codable, Identifiable, Equatable {
    let id: String
    let kind: String
    let actor_name: String
    let message: String
    let is_read: Bool
    let created_at: Int64
}

struct PrivacyOptionChoiceDTO: Codable, Equatable {
    let value: String
    let label: String
    let enabled: Bool
}

struct PrivacySettingsPayload: Codable, Equatable {
    var user_id: String = ""
    var who_can_screenshot: String = "anyone"
    var online_indicators: String = "anyone"
    var typing_indicators: String = "anyone"
    var read_receipts: Bool = true
    var forward_message: String = "anyone"
    var copy_messages: String = "everyone"
    var save_media: String = "anyone"
    var message_request: Bool = true
    var call_permission: String = "everyone"
    var change_theme_permission: String = "default"
    var selected_theme_id: String = "classic_home"
    var updated_at: String = ""
    var available_options: [String: [PrivacyOptionChoiceDTO]]? = nil

    static let defaultValue = PrivacySettingsPayload()
}

struct UpdatePrivacySettingsPayload: Codable {
    var who_can_screenshot: String? = nil
    var online_indicators: String? = nil
    var typing_indicators: String? = nil
    var read_receipts: Bool? = nil
    var forward_message: String? = nil
    var copy_messages: String? = nil
    var save_media: String? = nil
    var message_request: Bool? = nil
    var call_permission: String? = nil
    var change_theme_permission: String? = nil
    var selected_theme_id: String? = nil
}

struct StreamVariantItem: Codable, Equatable {
    let label: String
    let width: Int
    let height: Int
    let bitrate_kbps: Int
    let codec: String
    let container: String
    let signed_url: String
}

struct AudioSummaryItem: Codable, Identifiable, Equatable {
    let audio_id: String
    let external_track_id: String
    let title: String
    let artist: String
    let artwork_url: String
    let preview_url: String
    let duration_ms: Int64
    let is_original: Bool
    let usage_count: Int64
    var id: String { audio_id.isEmpty ? title : audio_id }
}

struct FeedVideoItem: Codable, Identifiable, Equatable {
    let video_id: String
    let post_id: String
    let creator_id: String
    let creator_name: String
    let creator_username: String
    let creator_avatar_hash: String
    var is_following_creator: Bool
    let is_owner: Bool
    var title: String
    var description: String
    let recommendation_label: String
    let original_width: Int
    let original_height: Int
    let aspect_ratio: Double
    let duration_ms: Int64
    let codec: String
    let file_size: Int64
    var visibility: String
    var thumbnail_url: String
    var stream_url: String
    var fallback_mp4_url: String
    var stream_type: String
    var url_expires_at: Int64
    var variants: [StreamVariantItem]
    let audio: AudioSummaryItem
    let hashtags: [String]
    var likes_count: Int64
    var comments_count: Int64
    var shares_count: Int64
    var saves_count: Int64
    var reposts_count: Int64
    var views_count: Int64
    var is_liked: Bool
    var is_saved: Bool
    var is_reposted: Bool
    let created_at: Int64

    var id: String { video_id }
}

struct VideoFeedPagePayload: Codable {
    let videos: [FeedVideoItem]
    let next_cursor: String
    let has_more: Bool
}

struct RefreshedStreamPayload: Codable {
    let video_id: String
    let stream_url: String
    let fallback_mp4_url: String
    let thumbnail_url: String
    let stream_type: String
    let url_expires_at: Int64
    let variants: [StreamVariantItem]
}

struct WatchProgressPayload: Codable {
    let watch_duration_ms: Int64
    let last_position_ms: Int64
    let completion_pct: Double
    let rewatch_delta: Int
}

struct VideoLikeResponse: Codable {
    let likes_count: Int64
    let is_liked: Bool
}

struct VideoSaveResponse: Codable {
    let saves_count: Int64
    let is_saved: Bool
}

struct VideoShareResponse: Codable {
    let shares_count: Int64
}

struct VideoRepostResponse: Codable {
    let reposts_count: Int64
    let is_reposted: Bool
}

struct UpdateOwnerVideoPayload: Codable {
    let title: String?
    let description: String?
    let visibility: String?
}

struct HashtagDiscoveryPayload: Codable {
    let tag: String
    let video_count: Int64
    let views_count: Int64
    let videos: [FeedVideoItem]
    let next_cursor: String
    let has_more: Bool
}

struct AudioDiscoveryPayload: Codable {
    let audio: AudioSummaryItem
    let videos: [FeedVideoItem]
    let next_cursor: String
    let has_more: Bool
}

struct CreatorSearchItem: Codable, Identifiable, Equatable {
    let user_id: String
    let full_name: String
    let username: String
    let avatar_fingerprint_hash: String
    var is_following: Bool
    var id: String { user_id }
}

struct RecentSearchItem: Codable, Identifiable, Equatable {
    let id: String
    let query: String
}

struct FeedSearchPayload: Codable {
    let query: String
    let videos: [FeedVideoItem]
    let hashtags: [HashtagItem]
    let creators: [CreatorSearchItem]
    let audios: [AudioSummaryItem]
    let recent_searches: [RecentSearchItem]
    let trending: [String]
    let next_cursor: String
    let has_more: Bool
}

struct SafetyUserItem: Codable, Identifiable, Equatable {
    let user_id: String
    let full_name: String
    let username: String
    let avatar_fingerprint_hash: String
    var id: String { user_id }
}

struct SafetyPreferencesPayload: Codable {
    let muted_users: [SafetyUserItem]
    let blocked_users: [SafetyUserItem]
}

enum TelefamAPIError: Error {
    case sanitized(String)
    case unauthorized(String)

    var message: String {
        switch self {
        case .sanitized(let m), .unauthorized(let m): return m
        }
    }
}

private final class UploadProgressDelegate: NSObject, URLSessionTaskDelegate {
    private let onProgress: (Int) -> Void

    init(onProgress: @escaping (Int) -> Void) {
        self.onProgress = onProgress
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didSendBodyData bytesSent: Int64,
        totalBytesSent: Int64,
        totalBytesExpectedToSend: Int64
    ) {
        guard totalBytesExpectedToSend > 0 else { return }
        let pct = min(92, max(2, Int((totalBytesSent * 90) / totalBytesExpectedToSend)))
        onProgress(pct)
    }
}

final class TelefamAPIClient {
    private let baseURL: URL
    private let session: URLSession
    private let uploadConfig: URLSessionConfiguration

    private static let fallbackBaseURL: URL = {
        var comps = URLComponents()
        comps.scheme = "https"
        comps.host = "api.telefam.app"
        return comps.url ?? URL(fileURLWithPath: "/")
    }()

    private static func isAllowedBaseURL(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), let host = url.host?.lowercased() else {
            return false
        }
        if scheme == "https" { return !host.isEmpty }
        if scheme == "http" { return host == "localhost" || host == "127.0.0.1" }
        return false
    }

    init(baseURL: URL? = nil) {
        if let provided = baseURL, Self.isAllowedBaseURL(provided) {
            self.baseURL = provided
        } else if let raw = Bundle.main.object(forInfoDictionaryKey: "TELEFAM_API_BASE_URL") as? String {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, let parsed = URL(string: trimmed), Self.isAllowedBaseURL(parsed) {
                self.baseURL = parsed
            } else {
                self.baseURL = Self.fallbackBaseURL
            }
        } else {
            self.baseURL = Self.fallbackBaseURL
        }
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 30
        config.waitsForConnectivity = false
        self.session = URLSession(configuration: config)

        let uConfig = URLSessionConfiguration.default
        uConfig.timeoutIntervalForRequest = 120
        uConfig.timeoutIntervalForResource = 120
        uConfig.waitsForConnectivity = false
        self.uploadConfig = uConfig
    }

    func sendOTP(email: String, deviceFP: String, hwAttest: String, deviceName: String) async throws -> SendOTPResponse {
        let body: [String: String] = [
            "email": email,
            "device_fingerprint": deviceFP,
            "hardware_attestation": hwAttest,
            "device_name": deviceName,
            "platform": "ios"
        ]
        return try await post(path: "/v1/auth/otp/send", body: body, token: nil)
    }

    func verifyOTP(email: String, otp: String, magicToken: String?, deviceFP: String, hwAttest: String, deviceName: String) async throws -> AuthSessionPayload {
        var body: [String: String] = [
            "email": email,
            "otp": otp,
            "device_fingerprint": deviceFP,
            "hardware_attestation": hwAttest,
            "device_name": deviceName,
            "platform": "ios"
        ]
        if let magicToken { body["magic_token"] = magicToken }
        return try await post(path: "/v1/auth/otp/verify", body: body, token: nil)
    }

    func verifyOAuth(provider: String, idToken: String, deviceFP: String, hwAttest: String, deviceName: String) async throws -> AuthSessionPayload {
        let body: [String: String] = [
            "id_token": idToken,
            "device_fingerprint": deviceFP,
            "hardware_attestation": hwAttest,
            "device_name": deviceName,
            "platform": "ios"
        ]
        return try await post(path: "/v1/auth/oauth/\(provider)", body: body, token: nil)
    }

    func refreshSession(refreshToken: String, deviceFP: String, hwAttest: String) async throws -> AuthSessionPayload {
        let body: [String: String] = [
            "refresh_token": refreshToken,
            "device_fingerprint": deviceFP,
            "hardware_attestation": hwAttest,
            "platform": "ios"
        ]
        return try await post(path: "/v1/auth/refresh", body: body, token: nil)
    }

    func logoutSession(token: String) async {
        struct EmptyReq: Encodable {}
        struct EmptyRes: Decodable {}
        let _: EmptyRes? = try? await post(path: "/v1/auth/logout", body: EmptyReq(), token: token)
    }

    func getMyProfile(token: String) async throws -> MyProfilePayload {
        try await get(path: "/v1/profile/me", token: token)
    }

    func listFeedPosts(token: String, query: String, limit: Int = 30) async throws -> [FeedPostItem] {
        guard var components = URLComponents(url: baseURL.appendingPathComponent("/v1/posts/feed"), resolvingAgainstBaseURL: false) else {
            return []
        }
        components.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "limit", value: String(limit))
        ]
        guard let url = components.url else { return [] }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await perform(req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw Self.mapHTTPError(code)
        }
        struct Wrapper: Codable { let posts: [FeedPostItem]? }
        return try JSONDecoder().decode(Wrapper.self, from: data).posts ?? []
    }

    func listNotifications(token: String) async throws -> [NotificationItem] {
        struct Wrapper: Codable { let notifications: [NotificationItem]? }
        let res: Wrapper = try await get(path: "/v1/notifications", token: token)
        return res.notifications ?? []
    }

    func markNotificationsRead(token: String) async throws {
        struct EmptyReq: Encodable {}
        struct OkRes: Decodable { let ok: Bool? }
        let _: OkRes = try await post(path: "/v1/notifications/read", body: EmptyReq(), token: token)
    }

    func uploadAvatar(token: String, jpegData: Data) async throws -> AvatarUploadResponse {
        var req = URLRequest(url: baseURL.appendingPathComponent("/v1/profile/avatar"))
        req.httpMethod = "POST"
        req.setValue("image/jpeg", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.httpBody = jpegData
        let (data, response) = try await perform(req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw TelefamAPIError.sanitized(TelefamCoreBridge.sanitizeError(httpStatus: Int32(code)))
        }
        return try JSONDecoder().decode(AvatarUploadResponse.self, from: data)
    }

    func setupProfile(token: String, request: ProfileSetupRequest) async throws -> MyProfilePayload {
        try await post(path: "/v1/profile/setup", body: request, token: token)
    }

    func downloadBinary(token: String, pathOrURL: String) async throws -> Data {
        guard let url = resolveMediaURL(pathOrURL) else {
            throw TelefamAPIError.sanitized(TelefamCoreBridge.sanitizeError(httpStatus: 400))
        }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await perform(req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw Self.mapHTTPError(code)
        }
        return data
    }

    func uploadBackgroundPhotos(token: String, photosJPEG: [Data]) async throws -> [BackgroundPhotoItem] {
        let boundary = "Boundary-\(UUID().uuidString)"
        var body = Data()
        for (idx, jpeg) in photosJPEG.enumerated() {
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"photos\"; filename=\"bg_\(idx).jpg\"\r\n".data(using: .utf8)!)
            body.append("Content-Type: image/jpeg\r\n\r\n".data(using: .utf8)!)
            body.append(jpeg)
            body.append("\r\n".data(using: .utf8)!)
        }
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)

        var req = URLRequest(url: baseURL.appendingPathComponent("/v1/profile/backgrounds"))
        req.httpMethod = "POST"
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let uploadSession = URLSession(configuration: uploadConfig)
        defer { uploadSession.finishTasksAndInvalidate() }

        let (data, response) = try await uploadSession.upload(for: req, from: body)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw Self.mapHTTPError(code)
        }
        struct Wrapper: Decodable { let background_photos: [BackgroundPhotoItem]? }
        return try JSONDecoder().decode(Wrapper.self, from: data).background_photos ?? []
    }

    func deleteBackgroundPhoto(token: String, backgroundId: String) async throws -> [BackgroundPhotoItem] {
        struct Wrapper: Decodable { let background_photos: [BackgroundPhotoItem]? }
        let res: Wrapper = try await sendNoBody(method: "DELETE", path: "/v1/profile/backgrounds/\(backgroundId)", token: token)
        return res.background_photos ?? []
    }

    func getOwnerProfileItems(token: String, tab: String, cursor: String = "", limit: Int = 30) async throws -> OwnerProfileItemsPage {
        try await getWithQuery(path: "/v1/profile/me/items", items: [
            URLQueryItem(name: "tab", value: tab),
            URLQueryItem(name: "cursor", value: cursor),
            URLQueryItem(name: "limit", value: String(limit))
        ], token: token)
    }

    func setPostVisibility(token: String, postId: String, visibility: String) async throws {
        let _: EmptyOKPayload = try await sendJSON(
            method: "PATCH",
            path: "/v1/profile/posts/\(postId)/visibility",
            body: ["visibility": visibility],
            token: token
        )
    }

    func engagePost(token: String, postId: String, action: String, active: Bool) async throws -> PostEngageResponse {
        struct Req: Encodable {
            let action: String
            let active: Bool
        }
        return try await sendJSON(
            method: "POST",
            path: "/v1/profile/posts/\(postId)/engage",
            body: Req(action: action, active: active),
            token: token
        )
    }

    func listConversations(token: String) async throws -> [ConversationItem] {
        struct Wrapper: Codable { let conversations: [ConversationItem]? }
        let res: Wrapper = try await get(path: "/v1/conversations", token: token)
        return res.conversations ?? []
    }

    func createConversation(token: String, title: String) async throws -> ConversationItem {
        try await post(path: "/v1/conversations", body: ["title": title], token: token)
    }

    func openDirectConversation(token: String, targetUserId: String) async throws -> ConversationItem {
        struct Wrapper: Codable { let conversation: ConversationItem }
        let res: Wrapper = try await post(path: "/v1/conversations/direct", body: ["target_user_id": targetUserId], token: token)
        return res.conversation
    }

    func listMessages(token: String, conversationId: String) async throws -> [ChatMessageItem] {
        let res: MessagesPagePayloadIOS = try await get(path: "/v1/conversations/\(conversationId)/messages", token: token)
        return res.messages
    }

    func listMessagesPaginated(token: String, conversationId: String, beforeMs: Int64? = nil, kind: String? = nil, limit: Int = 30) async throws -> MessagesPagePayloadIOS {
        var items = [URLQueryItem(name: "limit", value: String(limit))]
        if let beforeMs, beforeMs > 0 { items.append(URLQueryItem(name: "before_ms", value: String(beforeMs))) }
        if let kind, !kind.isEmpty { items.append(URLQueryItem(name: "kind", value: kind)) }
        return try await getWithQuery(path: "/v1/conversations/\(conversationId)/messages", items: items, token: token)
    }

    func ackConversationSeen(token: String, conversationId: String) async throws {
        struct Req: Encodable { let seen: Bool }
        let _: EmptyOKPayload = try await sendJSON(method: "POST", path: "/v1/conversations/\(conversationId)/ack", body: Req(seen: true), token: token)
    }

    func sendE2EEMessage(
        token: String,
        conversationId: String,
        clientMutationId: String,
        kind: String,
        ciphertext: String,
        header: TelefamSignalEngineIOS.E2EEHeaderIOS,
        isViewOnce: Bool = false,
        viewOnceTimerSec: Int = 0,
        replyToMessageId: String? = nil,
        replyToSenderName: String? = nil,
        replyToPreview: String? = nil,
        previewHint: String? = nil
    ) async throws -> ChatMessageItem {
        struct Req: Encodable {
            let client_mutation_id: String
            let kind: String
            let e2ee_version: Int
            let ciphertext: String
            let e2ee_header: TelefamSignalEngineIOS.E2EEHeaderIOS
            let is_view_once: Bool
            let view_once_timer_sec: Int
            let reply_to_message_id: String?
            let reply_to_sender_name: String?
            let reply_to_preview: String?
            let preview_hint: String?
        }
        struct Wrapper: Codable { let message: ChatMessageItem }
        let req = Req(
            client_mutation_id: clientMutationId,
            kind: kind,
            e2ee_version: 3,
            ciphertext: ciphertext,
            e2ee_header: header,
            is_view_once: isViewOnce,
            view_once_timer_sec: viewOnceTimerSec,
            reply_to_message_id: replyToMessageId,
            reply_to_sender_name: replyToSenderName,
            reply_to_preview: replyToPreview,
            preview_hint: previewHint
        )
        let res: Wrapper = try await post(path: "/v1/conversations/\(conversationId)/messages", body: req, token: token)
        return res.message
    }

    func toggleMessageReaction(token: String, messageId: String, emoji: String) async throws -> ReactionUpdatePayloadIOS {
        let clean = messageId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? messageId
        return try await sendJSON(method: "PUT", path: "/v1/messages/\(clean)/reaction", body: ["emoji": emoji], token: token)
    }

    func editMessage(
        token: String,
        messageId: String,
        ciphertext: String,
        header: TelefamSignalEngineIOS.E2EEHeaderIOS,
        previewHint: String
    ) async throws -> ChatMessageItem {
        struct Req: Encodable {
            let body: String
            let ciphertext: String
            let is_e2ee: Bool
            let e2ee_version: Int
            let e2ee_header: TelefamSignalEngineIOS.E2EEHeaderIOS
            let preview_hint: String
        }
        struct Wrapper: Codable { let message: ChatMessageItem }
        let clean = messageId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? messageId
        let req = Req(
            body: "",
            ciphertext: ciphertext,
            is_e2ee: true,
            e2ee_version: 3,
            e2ee_header: header,
            preview_hint: previewHint
        )
        let res: Wrapper = try await sendJSON(method: "PATCH", path: "/v1/messages/\(clean)", body: req, token: token)
        return res.message
    }

    func deleteMessageScoped(token: String, messageId: String, scope: String) async throws -> DeleteMessageResultPayloadIOS {
        let clean = messageId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? messageId
        guard var comps = URLComponents(url: baseURL.appendingPathComponent("/v1/messages/\(clean)"), resolvingAgainstBaseURL: false) else {
            throw TelefamAPIError.sanitized(TelefamCoreBridge.sanitizeError(httpStatus: 400))
        }
        comps.queryItems = [URLQueryItem(name: "scope", value: scope)]
        guard let url = comps.url else {
            throw TelefamAPIError.sanitized(TelefamCoreBridge.sanitizeError(httpStatus: 400))
        }
        var req = URLRequest(url: url)
        req.httpMethod = "DELETE"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await perform(req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw Self.mapHTTPError(code)
        }
        return try JSONDecoder().decode(DeleteMessageResultPayloadIOS.self, from: data)
    }

    func pinConversationMessage(token: String, conversationId: String, messageId: String) async throws -> PinConversationResultPayloadIOS {
        let clean = conversationId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? conversationId
        return try await sendJSON(
            method: "POST",
            path: "/v1/conversations/\(clean)/pin",
            body: ["message_id": messageId],
            token: token
        )
    }

    func forwardMessage(token: String, sourceMessageId: String, targets: [ForwardTargetRequestIOS]) async throws -> [ChatMessageItem] {
        struct Req: Encodable { let targets: [ForwardTargetRequestIOS] }
        struct Wrapper: Codable { let messages: [ChatMessageItem]? }
        let clean = sourceMessageId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? sourceMessageId
        let res: Wrapper = try await sendJSON(
            method: "POST",
            path: "/v1/messages/\(clean)/forward",
            body: Req(targets: targets),
            token: token
        )
        return res.messages ?? []
    }

    func sendVoiceNote(
        token: String,
        conversationId: String,
        clientMutationId: String,
        audioBase64: String,
        durationMs: Int,
        isViewOnce: Bool,
        viewOnceTimerSec: Int,
        ciphertext: String,
        header: TelefamSignalEngineIOS.E2EEHeaderIOS
    ) async throws -> ChatMessageItem {
        struct Req: Encodable {
            let client_mutation_id: String
            let audio_base64: String
            let duration_ms: Int
            let is_view_once: Bool
            let view_once_timer_sec: Int
            let e2ee_version: Int
            let ciphertext: String
            let e2ee_header: TelefamSignalEngineIOS.E2EEHeaderIOS
        }
        struct Wrapper: Codable { let message: ChatMessageItem }
        let req = Req(
            client_mutation_id: clientMutationId,
            audio_base64: audioBase64,
            duration_ms: durationMs,
            is_view_once: isViewOnce,
            view_once_timer_sec: viewOnceTimerSec,
            e2ee_version: 3,
            ciphertext: ciphertext,
            e2ee_header: header
        )
        let res: Wrapper = try await post(path: "/v1/conversations/\(conversationId)/voice", body: req, token: token)
        return res.message
    }

    func downloadVoiceNote(token: String, messageId: String) async throws -> VoiceDownloadPayloadIOS {
        try await get(path: "/v1/messages/\(messageId)/voice", token: token)
    }

    func consumeViewOnceVoice(token: String, messageId: String) async throws {
        let _: EmptyOKPayload = try await sendNoBody(method: "POST", path: "/v1/messages/\(messageId)/consume-view-once", token: token)
    }

    func updateConversationMember(token: String, conversationId: String, patch: [String: Bool]) async throws {
        let _: EmptyOKPayload = try await sendJSON(method: "PATCH", path: "/v1/conversations/\(conversationId)/member", body: patch, token: token)
    }

    func bulkConversationAction(token: String, conversationIds: [String], action: String) async throws {
        struct Req: Encodable { let conversation_ids: [String]; let action: String }
        let _: EmptyOKPayload = try await sendJSON(method: "POST", path: "/v1/conversations/bulk", body: Req(conversation_ids: conversationIds, action: action), token: token)
    }

    func updateConversationTheme(token: String, conversationId: String, themeId: String, bubbleColorHex: String) async throws {
        let _: EmptyOKPayload = try await sendJSON(
            method: "PATCH",
            path: "/v1/conversations/\(conversationId)/theme",
            body: ["theme_id": themeId, "bubble_color_hex": bubbleColorHex],
            token: token
        )
    }

    func reportScreenshotAttempt(token: String, conversationId: String) async throws {
        let _: EmptyOKPayload = try await sendNoBody(method: "POST", path: "/v1/conversations/\(conversationId)/screenshot-flagged", token: token)
    }

    func uploadE2EEBundle(token: String, payload: E2EEBundleUploadPayloadIOS) async throws {
        let _: EmptyOKPayload = try await sendJSON(method: "PUT", path: "/v1/e2ee/keys/bundle", body: payload, token: token)
    }

    func claimE2EEBundle(token: String, peerUserId: String) async throws -> E2EEBundleClaimedPayloadIOS {
        try await get(path: "/v1/e2ee/keys/bundle/\(peerUserId)", token: token)
    }

    func listStickers(token: String, kind: String, query: String, cursor: String, limit: Int = 24) async throws -> StickersPagePayloadIOS {
        var items = [
            URLQueryItem(name: "kind", value: kind),
            URLQueryItem(name: "limit", value: String(limit))
        ]
        if !query.isEmpty { items.append(URLQueryItem(name: "q", value: query)) }
        if !cursor.isEmpty { items.append(URLQueryItem(name: "cursor", value: cursor)) }
        return try await getWithQuery(path: "/v1/stickers", items: items, token: token)
    }

    func registerPushToken(token: String, fcmToken: String) async throws {
        let _: EmptyOKPayload = try await sendJSON(
            method: "POST",
            path: "/v1/devices/push-token",
            body: ["platform": "ios", "token": fcmToken],
            token: token
        )
    }

    func webSocketURL(token: String) -> URL? {
        guard var comps = URLComponents(url: baseURL.appendingPathComponent("/v1/ws"), resolvingAgainstBaseURL: false) else {
            return nil
        }
        comps.scheme = (comps.scheme?.lowercased() == "https") ? "wss" : "ws"
        comps.queryItems = [URLQueryItem(name: "token", value: token)]
        return comps.url
    }

    func listContacts(token: String, filter: String, query: String, cursor: String, limit: Int = 30) async throws -> ContactsPagePayload {
        guard var components = URLComponents(url: baseURL.appendingPathComponent("/v1/contacts"), resolvingAgainstBaseURL: false) else {
            throw TelefamAPIError.sanitized(TelefamCoreBridge.sanitizeError(httpStatus: 400))
        }
        components.queryItems = [
            URLQueryItem(name: "filter", value: filter),
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "cursor", value: cursor),
            URLQueryItem(name: "limit", value: String(limit))
        ]
        guard let url = components.url else {
            throw TelefamAPIError.sanitized(TelefamCoreBridge.sanitizeError(httpStatus: 400))
        }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await perform(req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw TelefamAPIError.sanitized(TelefamCoreBridge.sanitizeError(httpStatus: Int32(code)))
        }
        return try JSONDecoder().decode(ContactsPagePayload.self, from: data)
    }

    func setFollowState(token: String, targetUserId: String, follow: Bool) async throws -> FollowActionResponse {
        var req = URLRequest(url: baseURL.appendingPathComponent("/v1/contacts/follow"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.httpBody = try JSONEncoder().encode(FollowActionRequest(target_user_id: targetUserId, follow: follow))
        let (data, response) = try await perform(req)
        guard let http = response as? HTTPURLResponse else {
            throw TelefamAPIError.sanitized(TelefamCoreBridge.sanitizeError(httpStatus: 0))
        }
        if http.statusCode == 429 {
            throw TelefamAPIError.sanitized("Try again later")
        }
        guard (200...299).contains(http.statusCode) else {
            throw TelefamAPIError.sanitized(TelefamCoreBridge.sanitizeError(httpStatus: Int32(http.statusCode)))
        }
        return try JSONDecoder().decode(FollowActionResponse.self, from: data)
    }

    func syncMutationsRaw(token: String, mutationsArrayJSON: String) async throws -> [String] {
        var req = URLRequest(url: baseURL.appendingPathComponent("/v1/sync/mutations"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.httpBody = "{\"mutations\":\(mutationsArrayJSON)}".data(using: .utf8)

        let (data, response) = try await perform(req)
        guard let http = response as? HTTPURLResponse else {
            throw TelefamAPIError.sanitized(TelefamCoreBridge.sanitizeError(httpStatus: 0))
        }
        guard (200...299).contains(http.statusCode) else {
            throw TelefamAPIError.sanitized(TelefamCoreBridge.sanitizeError(httpStatus: Int32(http.statusCode)))
        }
        struct AckRes: Codable { let acked_ids: [String]? }
        let decoded = try JSONDecoder().decode(AckRes.self, from: data)
        return decoded.acked_ids ?? []
    }

    func searchMusic(token: String, query: String) async throws -> [MusicTrackItem] {
        guard var components = URLComponents(url: baseURL.appendingPathComponent("/v1/music/search"), resolvingAgainstBaseURL: false) else {
            return []
        }
        components.queryItems = [URLQueryItem(name: "q", value: query)]
        guard let url = components.url else { return [] }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await perform(req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw TelefamAPIError.sanitized(TelefamCoreBridge.sanitizeError(httpStatus: Int32(code)))
        }
        struct Wrapper: Codable { let tracks: [MusicTrackItem]? }
        return try JSONDecoder().decode(Wrapper.self, from: data).tracks ?? []
    }

    func searchHashtags(token: String, query: String) async throws -> [HashtagItem] {
        guard var components = URLComponents(url: baseURL.appendingPathComponent("/v1/hashtags/search"), resolvingAgainstBaseURL: false) else {
            return []
        }
        components.queryItems = [URLQueryItem(name: "q", value: query)]
        guard let url = components.url else { return [] }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await perform(req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw TelefamAPIError.sanitized(TelefamCoreBridge.sanitizeError(httpStatus: Int32(code)))
        }
        struct Wrapper: Codable { let hashtags: [HashtagItem]? }
        return try JSONDecoder().decode(Wrapper.self, from: data).hashtags ?? []
    }

    func uploadPostPhotos(
        token: String,
        photosJPEG: [Data],
        onProgress: @escaping (Int) -> Void
    ) async throws -> [UploadedPhotoItem] {
        let boundary = "Boundary-\(UUID().uuidString)"
        var body = Data()
        for (idx, jpeg) in photosJPEG.enumerated() {
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"photos\"; filename=\"photo_\(idx).jpg\"\r\n".data(using: .utf8)!)
            body.append("Content-Type: image/jpeg\r\n\r\n".data(using: .utf8)!)
            body.append(jpeg)
            body.append("\r\n".data(using: .utf8)!)
        }
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)

        var req = URLRequest(url: baseURL.appendingPathComponent("/v1/posts/media/photos"))
        req.httpMethod = "POST"
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let delegate = UploadProgressDelegate(onProgress: onProgress)
        let uploadSession = URLSession(configuration: uploadConfig, delegate: delegate, delegateQueue: nil)
        defer { uploadSession.finishTasksAndInvalidate() }

        let (data, response) = try await uploadSession.upload(for: req, from: body)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw TelefamAPIError.sanitized(TelefamCoreBridge.sanitizeError(httpStatus: Int32(code)))
        }
        struct Wrapper: Codable { let media: [UploadedPhotoItem]? }
        return try JSONDecoder().decode(Wrapper.self, from: data).media ?? []
    }

    func uploadPostVideo(
        token: String,
        videoFileURL: URL,
        thumbnailJPEG: Data?,
        trimStartMs: Int64,
        trimEndMs: Int64,
        thumbnailAtMs: Int64,
        muteOriginalAudio: Bool,
        songPreviewURL: String,
        onProgress: @escaping (Int) -> Void
    ) async throws -> UploadedVideoItem {
        let boundary = "Boundary-\(UUID().uuidString)"
        let tempMultipartURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("upload_\(UUID().uuidString).multipart")
        defer { try? FileManager.default.removeItem(at: tempMultipartURL) }

        FileManager.default.createFile(atPath: tempMultipartURL.path, contents: nil)
        let outHandle = try FileHandle(forWritingTo: tempMultipartURL)
        defer { try? outHandle.close() }

        func appendTextField(_ name: String, _ value: String) throws {
            let part = "--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"\r\n\r\n\(value)\r\n"
            if let d = part.data(using: .utf8) { try outHandle.write(contentsOf: d) }
        }

        try appendTextField("trim_start_ms", String(trimStartMs))
        try appendTextField("trim_end_ms", String(trimEndMs))
        try appendTextField("thumbnail_at_ms", String(thumbnailAtMs))
        try appendTextField("mute_original_audio", muteOriginalAudio ? "true" : "false")
        try appendTextField("song_preview_url", songPreviewURL)

        if let thumb = thumbnailJPEG {
            try outHandle.write(contentsOf: "--\(boundary)\r\nContent-Disposition: form-data; name=\"thumbnail\"; filename=\"thumb.jpg\"\r\nContent-Type: image/jpeg\r\n\r\n".data(using: .utf8)!)
            try outHandle.write(contentsOf: thumb)
            try outHandle.write(contentsOf: "\r\n".data(using: .utf8)!)
        }

        try outHandle.write(contentsOf: "--\(boundary)\r\nContent-Disposition: form-data; name=\"video\"; filename=\"video.mp4\"\r\nContent-Type: video/mp4\r\n\r\n".data(using: .utf8)!)
        let inHandle = try FileHandle(forReadingFrom: videoFileURL)
        defer { try? inHandle.close() }
        while true {
            let chunk = try inHandle.read(upToCount: 65536) ?? Data()
            if chunk.isEmpty { break }
            try outHandle.write(contentsOf: chunk)
        }
        try outHandle.write(contentsOf: "\r\n--\(boundary)--\r\n".data(using: .utf8)!)
        try outHandle.close()

        var req = URLRequest(url: baseURL.appendingPathComponent("/v1/posts/media/video"))
        req.httpMethod = "POST"
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let delegate = UploadProgressDelegate(onProgress: onProgress)
        let uploadSession = URLSession(configuration: uploadConfig, delegate: delegate, delegateQueue: nil)
        defer { uploadSession.finishTasksAndInvalidate() }

        let (data, response) = try await uploadSession.upload(for: req, fromFile: tempMultipartURL)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw TelefamAPIError.sanitized(TelefamCoreBridge.sanitizeError(httpStatus: Int32(code)))
        }
        return try JSONDecoder().decode(UploadedVideoItem.self, from: data)
    }

    func createPost(token: String, request: CreatePostRequestIOS) async throws -> CreatePostResponseIOS {
        try await post(path: "/v1/posts", body: request, token: token)
    }

    // MARK: - Short-Video Feed, Discovery, Search & Safety

    func resolveMediaURL(_ rawPathOrURL: String) -> URL? {
        let trimmed = rawPathOrURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.hasPrefix("https://") || trimmed.hasPrefix("http://") {
            return URL(string: trimmed)
        }
        let clean = trimmed.hasPrefix("/") ? String(trimmed.dropFirst()) : trimmed
        return baseURL.appendingPathComponent(clean)
    }

    func getForYouFeed(token: String, cursor: String = "", limit: Int = 15) async throws -> VideoFeedPagePayload {
        try await getWithQuery(path: "/v1/feed/for-you", items: [
            URLQueryItem(name: "cursor", value: cursor),
            URLQueryItem(name: "limit", value: String(limit))
        ], token: token)
    }

    func getFollowingFeed(token: String, cursor: String = "", limit: Int = 15) async throws -> VideoFeedPagePayload {
        try await getWithQuery(path: "/v1/feed/following", items: [
            URLQueryItem(name: "cursor", value: cursor),
            URLQueryItem(name: "limit", value: String(limit))
        ], token: token)
    }

    func refreshStreamURL(token: String, videoId: String) async throws -> RefreshedStreamPayload {
        try await get(path: "/v1/videos/\(videoId)/refresh-stream-url", token: token)
    }

    func recordVideoView(token: String, videoId: String, progress: WatchProgressPayload) async throws {
        let _: EmptyOKPayload = try await sendJSON(method: "POST", path: "/v1/videos/\(videoId)/view", body: progress, token: token)
    }

    func recordWatchProgress(token: String, videoId: String, progress: WatchProgressPayload) async throws {
        let _: EmptyOKPayload = try await sendJSON(method: "POST", path: "/v1/videos/\(videoId)/watch-progress", body: progress, token: token)
    }

    func setVideoLiked(token: String, videoId: String, liked: Bool) async throws -> VideoLikeResponse {
        try await sendNoBody(method: liked ? "POST" : "DELETE", path: "/v1/videos/\(videoId)/like", token: token)
    }

    func setVideoSaved(token: String, videoId: String, saved: Bool) async throws -> VideoSaveResponse {
        try await sendNoBody(method: saved ? "POST" : "DELETE", path: "/v1/videos/\(videoId)/save", token: token)
    }

    func shareVideo(token: String, videoId: String, channel: String = "link") async throws -> VideoShareResponse {
        try await post(path: "/v1/videos/\(videoId)/share", body: ["channel": channel], token: token)
    }

    func setVideoReposted(token: String, videoId: String, reposted: Bool) async throws -> VideoRepostResponse {
        try await sendNoBody(method: reposted ? "POST" : "DELETE", path: "/v1/videos/\(videoId)/repost", token: token)
    }

    func markNotInterested(token: String, videoId: String) async throws {
        let _: EmptyOKPayload = try await sendNoBody(method: "POST", path: "/v1/videos/\(videoId)/not-interested", token: token)
    }

    func reportVideo(token: String, videoId: String, reason: String, details: String) async throws {
        let _: EmptyOKPayload = try await sendJSON(
            method: "POST",
            path: "/v1/videos/\(videoId)/report",
            body: ["reason": reason, "details": details],
            token: token
        )
    }

    func updateOwnerVideo(token: String, videoId: String, payload: UpdateOwnerVideoPayload) async throws -> FeedVideoItem {
        try await sendJSON(method: "PATCH", path: "/v1/videos/\(videoId)", body: payload, token: token)
    }

    func deleteOwnerVideo(token: String, videoId: String) async throws {
        let _: EmptyOKPayload = try await sendNoBody(method: "DELETE", path: "/v1/videos/\(videoId)", token: token)
    }

    func setUserBlocked(token: String, userId: String, blocked: Bool) async throws {
        let _: EmptyOKPayload = try await sendNoBody(method: blocked ? "POST" : "DELETE", path: "/v1/users/\(userId)/block", token: token)
    }

    func setUserMuted(token: String, userId: String, muted: Bool) async throws {
        let _: EmptyOKPayload = try await sendNoBody(method: muted ? "POST" : "DELETE", path: "/v1/users/\(userId)/mute", token: token)
    }

    func listSavedVideos(token: String, cursor: String = "", limit: Int = 21) async throws -> VideoFeedPagePayload {
        try await getWithQuery(path: "/v1/me/saved-videos", items: [
            URLQueryItem(name: "cursor", value: cursor),
            URLQueryItem(name: "limit", value: String(limit))
        ], token: token)
    }

    func listSafetyPreferences(token: String) async throws -> SafetyPreferencesPayload {
        try await get(path: "/v1/me/safety", token: token)
    }

    // MARK: - Other User Profile, Nicknames & Reports

    func fetchViewerNicknames(token: String) async throws -> [String: String] {
        let res: ViewerNicknamesResponseDTO = try await get(path: "/v1/profile/nicknames", token: token)
        return res.nicknames
    }

    func fetchOtherUserProfile(token: String, userId: String) async throws -> OtherUserProfileDTO {
        let clean = userId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? userId
        return try await get(path: "/v1/users/\(clean)/profile", token: token)
    }

    func fetchOtherUserItems(
        token: String,
        userId: String,
        tab: String,
        cursor: String = "",
        limit: Int = 24
    ) async throws -> OwnerProfileItemsPage {
        let clean = userId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? userId
        return try await getWithQuery(path: "/v1/users/\(clean)/items", items: [
            URLQueryItem(name: "tab", value: tab),
            URLQueryItem(name: "cursor", value: cursor),
            URLQueryItem(name: "limit", value: String(limit))
        ], token: token)
    }

    func fetchOtherUserConnections(token: String, userId: String, kind: String) async throws -> [ContactUserItem] {
        let clean = userId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? userId
        let res: OtherUserConnectionsResponseDTO = try await getWithQuery(
            path: "/v1/users/\(clean)/connections",
            items: [URLQueryItem(name: "kind", value: kind)],
            token: token
        )
        return res.contacts
    }

    func setUserNickname(token: String, userId: String, nickname: String) async throws -> String {
        let clean = userId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? userId
        let res: SetUserNicknameResponse = try await sendJSON(
            method: "PUT",
            path: "/v1/users/\(clean)/nickname",
            body: SetUserNicknameRequest(nickname: nickname),
            token: token
        )
        return res.nickname
    }

    func deleteUserNickname(token: String, userId: String) async throws {
        let clean = userId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? userId
        let _: EmptyOKPayload = try await sendNoBody(
            method: "DELETE",
            path: "/v1/users/\(clean)/nickname",
            token: token
        )
    }

    func submitUserReport(
        token: String,
        userId: String,
        category: String,
        subReason: String,
        details: String
    ) async throws {
        let clean = userId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? userId
        let _: EmptyOKPayload = try await sendJSON(
            method: "POST",
            path: "/v1/users/\(clean)/report",
            body: SubmitUserReportRequest(category: category, sub_reason: subReason, details: details),
            token: token
        )
    }

    func getHashtagDiscovery(token: String, tag: String, cursor: String = "", limit: Int = 21) async throws -> HashtagDiscoveryPayload {
        let clean = tag.replacingOccurrences(of: "#", with: "")
            .addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? tag
        return try await getWithQuery(path: "/v1/hashtags/\(clean)/videos", items: [
            URLQueryItem(name: "cursor", value: cursor),
            URLQueryItem(name: "limit", value: String(limit))
        ], token: token)
    }

    func getAudioDiscovery(token: String, audioId: String, cursor: String = "", limit: Int = 21) async throws -> AudioDiscoveryPayload {
        let clean = audioId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? audioId
        return try await getWithQuery(path: "/v1/audios/\(clean)/videos", items: [
            URLQueryItem(name: "cursor", value: cursor),
            URLQueryItem(name: "limit", value: String(limit))
        ], token: token)
    }

    func searchAll(token: String, query: String, cursor: String = "", limit: Int = 20) async throws -> FeedSearchPayload {
        try await getWithQuery(path: "/v1/search", items: [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "cursor", value: cursor),
            URLQueryItem(name: "limit", value: String(limit))
        ], token: token)
    }

    func clearSearchHistory(token: String) async throws {
        let _: EmptyOKPayload = try await sendNoBody(method: "DELETE", path: "/v1/search/history", token: token)
    }

    func deleteSearchHistoryItem(token: String, id: String) async throws {
        let _: EmptyOKPayload = try await sendNoBody(method: "DELETE", path: "/v1/search/history/\(id)", token: token)
    }

    // MARK: - Privacy Settings & Chat Themes

    func fetchPrivacySettings(token: String) async throws -> PrivacySettingsPayload {
        try await get(path: "/v1/privacy/settings", token: token)
    }

    func updatePrivacySettings(token: String, payload: UpdatePrivacySettingsPayload) async throws -> PrivacySettingsPayload {
        try await sendJSON(method: "PUT", path: "/v1/privacy/settings", body: payload, token: token)
    }

    private struct EmptyOKPayload: Decodable {
        let ok: Bool?
    }

    private static func mapHTTPError(_ code: Int) -> TelefamAPIError {
        let msg = TelefamCoreBridge.sanitizeError(httpStatus: Int32(code))
        return code == 401 ? .unauthorized(msg) : .sanitized(msg)
    }

    private func get<T: Decodable>(path: String, token: String?) async throws -> T {
        var req = URLRequest(url: baseURL.appendingPathComponent(path))
        req.httpMethod = "GET"
        if let token { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        let (data, response) = try await perform(req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw Self.mapHTTPError(code)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func getWithQuery<T: Decodable>(path: String, items: [URLQueryItem], token: String?) async throws -> T {
        guard var components = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false) else {
            throw TelefamAPIError.sanitized(TelefamCoreBridge.sanitizeError(httpStatus: 400))
        }
        components.queryItems = items
        guard let url = components.url else {
            throw TelefamAPIError.sanitized(TelefamCoreBridge.sanitizeError(httpStatus: 400))
        }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        if let token { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        let (data, response) = try await perform(req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw Self.mapHTTPError(code)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func post<B: Encodable, T: Decodable>(path: String, body: B, token: String?) async throws -> T {
        try await sendJSON(method: "POST", path: path, body: body, token: token)
    }

    private func sendJSON<B: Encodable, T: Decodable>(method: String, path: String, body: B, token: String?) async throws -> T {
        var req = URLRequest(url: baseURL.appendingPathComponent(path))
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        req.httpBody = try JSONEncoder().encode(body)
        let (data, response) = try await perform(req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw Self.mapHTTPError(code)
        }
        if data.isEmpty, T.self == EmptyOKPayload.self {
            return EmptyOKPayload(ok: true) as! T
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func sendNoBody<T: Decodable>(method: String, path: String, token: String?) async throws -> T {
        var req = URLRequest(url: baseURL.appendingPathComponent(path))
        req.httpMethod = method
        if let token { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        let (data, response) = try await perform(req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw Self.mapHTTPError(code)
        }
        if data.isEmpty, T.self == EmptyOKPayload.self {
            return EmptyOKPayload(ok: true) as! T
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func perform(_ req: URLRequest) async throws -> (Data, URLResponse) {
        do {
            return try await session.data(for: req)
        } catch {
            throw TelefamAPIError.sanitized(TelefamCoreBridge.sanitizeError(httpStatus: 0))
        }
    }
}
