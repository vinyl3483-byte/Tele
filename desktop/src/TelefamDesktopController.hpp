#ifndef TELEFAM_DESKTOP_CONTROLLER_HPP
#define TELEFAM_DESKTOP_CONTROLLER_HPP

#include "telefam_core.h"
#include "TelefamSignalEngine.hpp"

#include <QAbstractSocket>
#include <QNetworkAccessManager>
#include <QObject>
#include <QSet>
#include <QTimer>
#include <QUrl>
#include <QVariantList>
#include <QVariantMap>
#include <functional>

class QTcpSocket;

class TelefamDesktopController : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool authenticated READ authenticated NOTIFY sessionChanged)
    Q_PROPERTY(bool profileCompleted READ profileCompleted NOTIFY sessionChanged)
    Q_PROPERTY(bool isDarkTheme READ isDarkTheme NOTIFY themeChanged)
    Q_PROPERTY(int authStep READ authStep NOTIFY authStepChanged)
    Q_PROPERTY(QString email READ email WRITE setEmail NOTIFY emailChanged)
    Q_PROPERTY(qint64 cooldownSeconds READ cooldownSeconds NOTIFY cooldownChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY loadingChanged)
    Q_PROPERTY(QString errorMessage READ errorMessage NOTIFY errorChanged)
    Q_PROPERTY(QString networkLabel READ networkLabel NOTIFY networkChanged)
    Q_PROPERTY(QVariantList conversations READ conversations NOTIFY conversationsChanged)
    Q_PROPERTY(QString selectedConversationId READ selectedConversationId WRITE selectConversation NOTIFY selectedConversationChanged)
    Q_PROPERTY(QVariantList messages READ messages NOTIFY messagesChanged)
    Q_PROPERTY(int pendingSyncCount READ pendingSyncCount NOTIFY outboxChanged)
    Q_PROPERTY(QString deviceName READ deviceName CONSTANT)

    // Profile setup autofill & avatar preview
    Q_PROPERTY(QString profileFullName READ profileFullName NOTIFY profileSeedChanged)
    Q_PROPERTY(QString profileUsername READ profileUsername NOTIFY profileSeedChanged)
    Q_PROPERTY(QString profileCountryIso READ profileCountryIso NOTIFY profileSeedChanged)
    Q_PROPERTY(QString profileLocation READ profileLocation NOTIFY profileSeedChanged)
    Q_PROPERTY(QString avatarDataUrl READ avatarDataUrl NOTIFY avatarChanged)

    // Contacts, Feeds, Profile, Search & Notifications
    Q_PROPERTY(int activeTab READ activeTab NOTIFY activeTabChanged)
    Q_PROPERTY(QString homeSearchQuery READ homeSearchQuery WRITE setHomeSearchQuery NOTIFY homeSearchChanged)
    Q_PROPERTY(QVariantList filteredConversations READ filteredConversations NOTIFY conversationsChanged)
    Q_PROPERTY(QVariantList contacts READ contacts NOTIFY contactsChanged)
    Q_PROPERTY(QString contactFilter READ contactFilter NOTIFY contactsChanged)
    Q_PROPERTY(QString contactSearchQuery READ contactSearchQuery NOTIFY contactsChanged)
    Q_PROPERTY(bool contactsLoading READ contactsLoading NOTIFY contactsChanged)
    Q_PROPERTY(bool hasMoreContacts READ hasMoreContacts NOTIFY contactsChanged)
    Q_PROPERTY(QString toastMessage READ toastMessage NOTIFY toastChanged)
    Q_PROPERTY(bool isEditingProfile READ isEditingProfile NOTIFY editingProfileChanged)
    Q_PROPERTY(QVariantMap myProfile READ myProfile NOTIFY myProfileChanged)
    Q_PROPERTY(QVariantList feedPosts READ feedPosts NOTIFY feedChanged)
    Q_PROPERTY(bool feedLoading READ feedLoading NOTIFY feedChanged)
    Q_PROPERTY(QVariantList notifications READ notifications NOTIFY notificationsChanged)
    Q_PROPERTY(int unreadNotificationCount READ unreadNotificationCount NOTIFY notificationsChanged)

    // New Post composer state
    Q_PROPERTY(bool postComposerOpen READ postComposerOpen NOTIFY postComposerChanged)
    Q_PROPERTY(QVariantList postMusicResults READ postMusicResults NOTIFY postMusicChanged)
    Q_PROPERTY(bool postSearchingSongs READ postSearchingSongs NOTIFY postMusicChanged)
    Q_PROPERTY(QString postPlayingPreviewTrackId READ postPlayingPreviewTrackId NOTIFY postAudioChanged)
    Q_PROPERTY(QVariantList postHashtagResults READ postHashtagResults NOTIFY postHashtagsChanged)
    Q_PROPERTY(bool postSearchingHashtags READ postSearchingHashtags NOTIFY postHashtagsChanged)
    Q_PROPERTY(QVariantList postPhotos READ postPhotos NOTIFY postMediaChanged)
    Q_PROPERTY(QString postVideoPath READ postVideoPath NOTIFY postMediaChanged)
    Q_PROPERTY(qint64 postVideoDurationMs READ postVideoDurationMs NOTIFY postMediaChanged)
    Q_PROPERTY(QVariantList postVideoFrames READ postVideoFrames NOTIFY postMediaChanged)
    Q_PROPERTY(int postSelectedThumbIndex READ postSelectedThumbIndex NOTIFY postMediaChanged)
    Q_PROPERTY(qint64 postTrimStartMs READ postTrimStartMs NOTIFY postMediaChanged)
    Q_PROPERTY(qint64 postTrimEndMs READ postTrimEndMs NOTIFY postMediaChanged)
    Q_PROPERTY(QString postUploadStatus READ postUploadStatus NOTIFY postUploadChanged)
    Q_PROPERTY(int postUploadProgress READ postUploadProgress NOTIFY postUploadChanged)
    Q_PROPERTY(QString postErrorMessage READ postErrorMessage NOTIFY postUploadChanged)

    // Short-video Feed, Playback Prefetch, Discovery, Search & Safety
    Q_PROPERTY(bool hasMultimedia READ hasMultimedia CONSTANT)
    Q_PROPERTY(bool isOffline READ isOffline NOTIFY networkChanged)
    Q_PROPERTY(QString videoFeedTab READ videoFeedTab NOTIFY videoFeedChanged)
    Q_PROPERTY(QVariantList forYouVideos READ forYouVideos NOTIFY videoFeedChanged)
    Q_PROPERTY(QVariantList followingVideos READ followingVideos NOTIFY videoFeedChanged)
    Q_PROPERTY(QVariantList activeFeedVideos READ activeFeedVideos NOTIFY videoFeedChanged)
    Q_PROPERTY(int activeVideoIndex READ activeVideoIndex NOTIFY videoFeedChanged)
    Q_PROPERTY(bool videoFeedLoading READ videoFeedLoading NOTIFY videoFeedChanged)
    Q_PROPERTY(QString videoFeedError READ videoFeedError NOTIFY videoFeedChanged)
    Q_PROPERTY(bool feedMuted READ feedMuted WRITE setFeedMuted NOTIFY feedAudioStateChanged)
    Q_PROPERTY(bool feedSearchOpen READ feedSearchOpen NOTIFY feedDiscoveryChanged)
    Q_PROPERTY(QString feedSearchQuery READ feedSearchQuery NOTIFY feedDiscoveryChanged)
    Q_PROPERTY(int feedSearchTab READ feedSearchTab WRITE setFeedSearchTab NOTIFY feedDiscoveryChanged)
    Q_PROPERTY(bool feedSearching READ feedSearching NOTIFY feedDiscoveryChanged)
    Q_PROPERTY(QVariantMap feedSearchResults READ feedSearchResults NOTIFY feedDiscoveryChanged)
    Q_PROPERTY(QVariantList localRecentSearches READ localRecentSearches NOTIFY feedDiscoveryChanged)
    Q_PROPERTY(QString activeHashtagTag READ activeHashtagTag NOTIFY feedDiscoveryChanged)
    Q_PROPERTY(QVariantMap hashtagDiscovery READ hashtagDiscovery NOTIFY feedDiscoveryChanged)
    Q_PROPERTY(bool hashtagLoading READ hashtagLoading NOTIFY feedDiscoveryChanged)
    Q_PROPERTY(QString activeAudioId READ activeAudioId NOTIFY feedDiscoveryChanged)
    Q_PROPERTY(QVariantMap audioDiscovery READ audioDiscovery NOTIFY feedDiscoveryChanged)
    Q_PROPERTY(bool audioLoading READ audioLoading NOTIFY feedDiscoveryChanged)
    Q_PROPERTY(QVariantList modalFeedVideos READ modalFeedVideos NOTIFY feedDiscoveryChanged)
    Q_PROPERTY(int modalFeedIndex READ modalFeedIndex WRITE setModalFeedIndex NOTIFY feedDiscoveryChanged)
    Q_PROPERTY(QString modalFeedTitle READ modalFeedTitle NOTIFY feedDiscoveryChanged)
    Q_PROPERTY(bool modalFeedOpen READ modalFeedOpen NOTIFY feedDiscoveryChanged)
    Q_PROPERTY(bool liveComingSoonOpen READ liveComingSoonOpen WRITE setLiveComingSoonOpen NOTIFY feedDiscoveryChanged)
    Q_PROPERTY(QVariantList savedVideos READ savedVideos NOTIFY savedSafetyChanged)
    Q_PROPERTY(bool savedVideosLoading READ savedVideosLoading NOTIFY savedSafetyChanged)
    Q_PROPERTY(QVariantMap safetyPreferences READ safetyPreferences NOTIFY savedSafetyChanged)
    Q_PROPERTY(bool safetyLoading READ safetyLoading NOTIFY savedSafetyChanged)
    Q_PROPERTY(QVariantMap prefilledPostSong READ prefilledPostSong NOTIFY prefilledPostSongChanged)

    // Owner Profile state
    Q_PROPERTY(QString ownerActiveCategory READ ownerActiveCategory NOTIFY ownerProfileChanged)
    Q_PROPERTY(QVariantList ownerActiveItems READ ownerActiveItems NOTIFY ownerProfileChanged)
    Q_PROPERTY(bool ownerItemsLoading READ ownerItemsLoading NOTIFY ownerProfileChanged)
    Q_PROPERTY(bool ownerRefreshing READ ownerRefreshing NOTIFY ownerProfileChanged)
    Q_PROPERTY(bool ownerUploadingBackgrounds READ ownerUploadingBackgrounds NOTIFY ownerProfileChanged)
    Q_PROPERTY(QString ownerLocalAvatarUrl READ ownerLocalAvatarUrl NOTIFY ownerProfileChanged)
    Q_PROPERTY(QStringList ownerLocalBackgroundUrls READ ownerLocalBackgroundUrls NOTIFY ownerProfileChanged)
    Q_PROPERTY(QVariantList ownerBackgroundSlides READ ownerBackgroundSlides NOTIFY ownerProfileChanged)
    Q_PROPERTY(QString ownerConnectionsMode READ ownerConnectionsMode NOTIFY ownerConnectionsChanged)
    Q_PROPERTY(QVariantList ownerConnectionsUsers READ ownerConnectionsUsers NOTIFY ownerConnectionsChanged)
    Q_PROPERTY(bool ownerConnectionsLoading READ ownerConnectionsLoading NOTIFY ownerConnectionsChanged)
    Q_PROPERTY(QVariantMap ownerActiveViewerItem READ ownerActiveViewerItem NOTIFY ownerProfileChanged)

    // Other User Profile navigation stack, viewer nicknames & multi-step report state
    Q_PROPERTY(bool otherProfileOpen READ otherProfileOpen NOTIFY otherProfileChanged)
    Q_PROPERTY(QVariantMap otherProfile READ otherProfile NOTIFY otherProfileChanged)
    Q_PROPERTY(QString otherActiveCategory READ otherActiveCategory NOTIFY otherProfileChanged)
    Q_PROPERTY(QVariantList otherActiveItems READ otherActiveItems NOTIFY otherProfileChanged)
    Q_PROPERTY(bool otherProfileLoading READ otherProfileLoading NOTIFY otherProfileChanged)
    Q_PROPERTY(bool otherItemsLoading READ otherItemsLoading NOTIFY otherProfileChanged)
    Q_PROPERTY(bool otherRefreshing READ otherRefreshing NOTIFY otherProfileChanged)
    Q_PROPERTY(bool otherUpdatingFollow READ otherUpdatingFollow NOTIFY otherProfileChanged)
    Q_PROPERTY(bool otherUpdatingSafety READ otherUpdatingSafety NOTIFY otherProfileChanged)
    Q_PROPERTY(QString otherLocalAvatarUrl READ otherLocalAvatarUrl NOTIFY otherProfileChanged)
    Q_PROPERTY(QVariantList otherBackgroundSlides READ otherBackgroundSlides NOTIFY otherProfileChanged)
    Q_PROPERTY(QString otherErrorMessage READ otherErrorMessage NOTIFY otherProfileChanged)
    Q_PROPERTY(QVariantMap otherActiveViewerItem READ otherActiveViewerItem NOTIFY otherProfileChanged)
    Q_PROPERTY(QString otherConnectionsMode READ otherConnectionsMode NOTIFY otherConnectionsChanged)
    Q_PROPERTY(QVariantList otherConnectionsUsers READ otherConnectionsUsers NOTIFY otherConnectionsChanged)
    Q_PROPERTY(bool otherConnectionsLoading READ otherConnectionsLoading NOTIFY otherConnectionsChanged)
    Q_PROPERTY(bool otherReportOpen READ otherReportOpen NOTIFY otherReportChanged)
    Q_PROPERTY(int otherReportStep READ otherReportStep NOTIFY otherReportChanged)
    Q_PROPERTY(QString otherReportTargetLabel READ otherReportTargetLabel NOTIFY otherReportChanged)
    Q_PROPERTY(QString otherReportCategory READ otherReportCategory NOTIFY otherReportChanged)
    Q_PROPERTY(QString otherReportSubReason READ otherReportSubReason NOTIFY otherReportChanged)
    Q_PROPERTY(QString otherReportDetails READ otherReportDetails NOTIFY otherReportChanged)
    Q_PROPERTY(bool otherReportSubmitting READ otherReportSubmitting NOTIFY otherReportChanged)
    Q_PROPERTY(QString otherReportError READ otherReportError NOTIFY otherReportChanged)
    Q_PROPERTY(QVariantMap viewerNicknames READ viewerNicknames NOTIFY viewerNicknamesChanged)

    // Privacy Settings & 10 Dual-Mode Chat Themes
    Q_PROPERTY(QVariantMap privacySettings READ privacySettings NOTIFY privacySettingsChanged)
    Q_PROPERTY(QVariantList privacyThemes READ privacyThemes CONSTANT)
    Q_PROPERTY(bool privacySettingsOpen READ privacySettingsOpen NOTIFY privacyOverlayChanged)
    Q_PROPERTY(bool themeSelectorOpen READ themeSelectorOpen NOTIFY privacyOverlayChanged)
    Q_PROPERTY(QString activeChatThemeId READ activeChatThemeId NOTIFY privacySettingsChanged)

    // Individual E2EE Chat, Realtime WS, Stickers, Voice & Member Actions
    Q_PROPERTY(QVariantMap selectedConversation READ selectedConversation NOTIFY conversationsChanged)
    Q_PROPERTY(bool wsConnected READ wsConnected NOTIFY chatRealtimeChanged)
    Q_PROPERTY(bool selectedPeerTyping READ selectedPeerTyping NOTIFY chatRealtimeChanged)
    Q_PROPERTY(bool hasMoreMessages READ hasMoreMessages NOTIFY messagesChanged)
    Q_PROPERTY(bool loadingOlderMessages READ loadingOlderMessages NOTIFY messagesChanged)
    Q_PROPERTY(QString screenshotFlaggedNotice READ screenshotFlaggedNotice NOTIFY chatRealtimeChanged)
    Q_PROPERTY(bool chatScreenshotBlocked READ chatScreenshotBlocked NOTIFY chatRealtimeChanged)
    Q_PROPERTY(bool chatSelectionMode READ chatSelectionMode NOTIFY chatSelectionChanged)
    Q_PROPERTY(QStringList selectedConversationIds READ selectedConversationIds NOTIFY chatSelectionChanged)
    Q_PROPERTY(QString stickerTab READ stickerTab WRITE setStickerTab NOTIFY stickersChanged)
    Q_PROPERTY(QString stickerSearchQuery READ stickerSearchQuery WRITE setStickerSearchQuery NOTIFY stickersChanged)
    Q_PROPERTY(QVariantList stickerItems READ stickerItems NOTIFY stickersChanged)
    Q_PROPERTY(bool stickersLoading READ stickersLoading NOTIFY stickersChanged)
    Q_PROPERTY(bool stickerHasMore READ stickerHasMore NOTIFY stickersChanged)
    Q_PROPERTY(bool isRecordingVoice READ isRecordingVoice NOTIFY voiceChatChanged)
    Q_PROPERTY(bool isPausedVoicePreview READ isPausedVoicePreview NOTIFY voiceChatChanged)
    Q_PROPERTY(int voiceRecordingMs READ voiceRecordingMs NOTIFY voiceChatChanged)
    Q_PROPERTY(bool voiceViewOnce READ voiceViewOnce WRITE setVoiceViewOnce NOTIFY voiceChatChanged)
    Q_PROPERTY(int voiceViewOnceTimerSec READ voiceViewOnceTimerSec WRITE setVoiceViewOnceTimerSec NOTIFY voiceChatChanged)
    Q_PROPERTY(QString playingVoiceMessageId READ playingVoiceMessageId NOTIFY voiceChatChanged)
    Q_PROPERTY(int activeViewOnceRemainingSec READ activeViewOnceRemainingSec NOTIFY voiceChatChanged)
    Q_PROPERTY(QVariantList mediaFilterItems READ mediaFilterItems NOTIFY mediaFilterChanged)
    Q_PROPERTY(bool mediaFilterLoading READ mediaFilterLoading NOTIFY mediaFilterChanged)
    Q_PROPERTY(QString currentChatSafetyNumber READ currentChatSafetyNumber NOTIFY selectedConversationChanged)
    Q_PROPERTY(QVariantMap replyingToMessage READ replyingToMessage NOTIFY messageActionsChanged)
    Q_PROPERTY(QString replyingToSenderName READ replyingToSenderName NOTIFY messageActionsChanged)
    Q_PROPERTY(QVariantMap editingMessage READ editingMessage NOTIFY messageActionsChanged)
    Q_PROPERTY(bool browserOpen READ browserOpen NOTIFY browserStateChanged)
    Q_PROPERTY(QString browserUrl READ browserUrl NOTIFY browserStateChanged)
    Q_PROPERTY(QString browserTitle READ browserTitle NOTIFY browserStateChanged)
    Q_PROPERTY(QString browserPageText READ browserPageText NOTIFY browserStateChanged)
    Q_PROPERTY(double browserProgress READ browserProgress NOTIFY browserStateChanged)
    Q_PROPERTY(bool browserLoading READ browserLoading NOTIFY browserStateChanged)
    Q_PROPERTY(bool browserHasError READ browserHasError NOTIFY browserStateChanged)
    Q_PROPERTY(QString browserErrorText READ browserErrorText NOTIFY browserStateChanged)
    Q_PROPERTY(bool browserCanGoBack READ browserCanGoBack NOTIFY browserStateChanged)
    Q_PROPERTY(bool browserCanGoForward READ browserCanGoForward NOTIFY browserStateChanged)
    Q_PROPERTY(bool browserIsHttps READ browserIsHttps NOTIFY browserStateChanged)
    Q_PROPERTY(QString browserPendingDownloadUrl READ browserPendingDownloadUrl NOTIFY browserStateChanged)

public:
    explicit TelefamDesktopController(QObject* parent = nullptr);
    ~TelefamDesktopController() override;

    bool authenticated() const { return !accessToken_.isEmpty(); }
    bool profileCompleted() const { return profileCompleted_; }
    bool isDarkTheme() const { return isDarkTheme_; }
    int authStep() const { return authStep_; }
    QString email() const { return email_; }
    void setEmail(const QString& value);
    qint64 cooldownSeconds() const { return cooldownSeconds_; }
    bool loading() const { return loading_; }
    QString errorMessage() const { return errorMessage_; }
    QString networkLabel() const { return networkLabel_; }
    QVariantList conversations() const { return conversations_; }
    QString selectedConversationId() const { return selectedConversationId_; }
    QVariantList messages() const { return messages_; }
    int pendingSyncCount() const { return engine_ ? telefam_outbox_pending_count(engine_) : 0; }
    QString deviceName() const { return deviceName_; }

    QString profileFullName() const { return profileFullName_; }
    QString profileUsername() const { return profileUsername_; }
    QString profileCountryIso() const { return profileCountryIso_; }
    QString profileLocation() const { return profileLocation_; }
    QString avatarDataUrl() const { return avatarDataUrl_; }

    int activeTab() const { return activeTab_; }
    QString homeSearchQuery() const { return homeSearchQuery_; }
    void setHomeSearchQuery(const QString& query);
    QVariantList filteredConversations() const;
    QVariantList contacts() const { return filteredContacts_; }
    QString contactFilter() const { return contactFilter_; }
    QString contactSearchQuery() const { return contactSearchQuery_; }
    bool contactsLoading() const { return contactsLoading_; }
    bool hasMoreContacts() const { return hasMoreContacts_; }
    QString toastMessage() const { return toastMessage_; }
    bool isEditingProfile() const { return isEditingProfile_; }
    QVariantMap myProfile() const { return myProfile_; }
    QVariantList feedPosts() const;
    bool feedLoading() const { return feedLoading_; }
    QVariantList notifications() const { return notifications_; }
    int unreadNotificationCount() const;

    bool postComposerOpen() const { return postComposerOpen_; }
    QVariantList postMusicResults() const { return postMusicResults_; }
    bool postSearchingSongs() const { return postSearchingSongs_; }
    QString postPlayingPreviewTrackId() const { return postPlayingPreviewTrackId_; }
    QVariantList postHashtagResults() const { return postHashtagResults_; }
    bool postSearchingHashtags() const { return postSearchingHashtags_; }
    QVariantList postPhotos() const { return postPhotos_; }
    QString postVideoPath() const { return postVideoPath_; }
    qint64 postVideoDurationMs() const { return postVideoDurationMs_; }
    QVariantList postVideoFrames() const { return postVideoFrames_; }
    int postSelectedThumbIndex() const { return postSelectedThumbIndex_; }
    qint64 postTrimStartMs() const { return postTrimStartMs_; }
    qint64 postTrimEndMs() const { return postTrimEndMs_; }
    QString postUploadStatus() const { return postUploadStatus_; }
    int postUploadProgress() const { return postUploadProgress_; }
    QString postErrorMessage() const { return postErrorMessage_; }

    // Short-video Feed getters
    bool hasMultimedia() const;
    bool isOffline() const { return isOffline_; }
    QString videoFeedTab() const { return videoFeedTab_; }
    QVariantList forYouVideos() const { return forYouVideos_; }
    QVariantList followingVideos() const { return followingVideos_; }
    QVariantList activeFeedVideos() const { return videoFeedTab_ == QStringLiteral("following") ? followingVideos_ : forYouVideos_; }
    int activeVideoIndex() const { return videoFeedTab_ == QStringLiteral("following") ? activeFollowingIndex_ : activeForYouIndex_; }
    bool videoFeedLoading() const { return videoFeedLoading_; }
    QString videoFeedError() const { return videoFeedError_; }
    bool feedMuted() const { return feedMuted_; }
    void setFeedMuted(bool muted);
    bool feedSearchOpen() const { return feedSearchOpen_; }
    QString feedSearchQuery() const { return feedSearchQuery_; }
    int feedSearchTab() const { return feedSearchTab_; }
    void setFeedSearchTab(int tab);
    bool feedSearching() const { return feedSearching_; }
    QVariantMap feedSearchResults() const { return feedSearchResults_; }
    QVariantList localRecentSearches() const { return localRecentSearches_; }
    QString activeHashtagTag() const { return activeHashtagTag_; }
    QVariantMap hashtagDiscovery() const { return hashtagDiscovery_; }
    bool hashtagLoading() const { return hashtagLoading_; }
    QString activeAudioId() const { return activeAudioId_; }
    QVariantMap audioDiscovery() const { return audioDiscovery_; }
    bool audioLoading() const { return audioLoading_; }
    QVariantList modalFeedVideos() const { return modalFeedVideos_; }
    int modalFeedIndex() const { return modalFeedIndex_; }
    void setModalFeedIndex(int idx);
    QString modalFeedTitle() const { return modalFeedTitle_; }
    bool modalFeedOpen() const { return modalFeedOpen_; }
    bool liveComingSoonOpen() const { return liveComingSoonOpen_; }
    void setLiveComingSoonOpen(bool open);
    QVariantList savedVideos() const { return savedVideos_; }
    bool savedVideosLoading() const { return savedVideosLoading_; }
    QVariantMap safetyPreferences() const { return safetyPreferences_; }
    bool safetyLoading() const { return safetyLoading_; }
    QVariantMap prefilledPostSong() const { return prefilledPostSong_; }

    Q_INVOKABLE void toggleTheme();
    Q_INVOKABLE void selectTab(int tabIndex);
    Q_INVOKABLE void selectContactFilter(const QString& filter);
    Q_INVOKABLE void setContactSearchQuery(const QString& query);
    Q_INVOKABLE void refreshContacts(bool reset);
    Q_INVOKABLE void loadMoreContacts();
    Q_INVOKABLE void toggleFollow(const QString& targetUserId);
    Q_INVOKABLE void sendOtp(bool isResend);
    Q_INVOKABLE void verifyOtp(const QString& otp, const QString& magicToken = QString());
    Q_INVOKABLE void verifyGoogleIdToken(const QString& idToken);
    Q_INVOKABLE void changeEmail();
    Q_INVOKABLE void cropAndUploadAvatar(const QUrl& fileUrl, qreal zoom, qreal offsetXRatio, qreal offsetYRatio);
    Q_INVOKABLE void submitProfileSetup(
        const QString& fullName,
        const QString& username,
        const QString& countryIso,
        const QString& phoneNumber,
        const QString& gender,
        const QString& dobIso,
        const QString& location,
        const QString& bio
    );
    Q_INVOKABLE void selectConversation(const QString& id);
    Q_INVOKABLE void createConversation(const QString& title);
    Q_INVOKABLE void sendMessageOfflineFirst(const QString& body);
    Q_INVOKABLE void syncNow();
    Q_INVOKABLE void refreshFeedPosts();
    Q_INVOKABLE void refreshMyProfile();
    Q_INVOKABLE void refreshNotifications();
    Q_INVOKABLE void markNotificationsRead();
    Q_INVOKABLE void openEditProfile();
    Q_INVOKABLE void closeEditProfile();
    Q_INVOKABLE void signOut();

    // New Post composer actions
    Q_INVOKABLE void openPostComposer();
    Q_INVOKABLE void closePostComposer();
    Q_INVOKABLE void searchMusic(const QString& query);
    Q_INVOKABLE void toggleSongPreview(const QString& trackId, const QString& previewUrl);
    Q_INVOKABLE void stopAudioPreview();
    Q_INVOKABLE void searchHashtags(const QString& query);
    Q_INVOKABLE void addPostPhotos(const QList<QUrl>& fileUrls);
    Q_INVOKABLE void removePostPhoto(int index);
    Q_INVOKABLE void selectPostVideo(const QUrl& fileUrl);
    Q_INVOKABLE void clearPostVideo();
    Q_INVOKABLE void selectPostVideoThumb(int index);
    Q_INVOKABLE void autoSelectPostVideoThumb();
    Q_INVOKABLE void updatePostVideoTrim(qint64 startMs, qint64 endMs);
    Q_INVOKABLE void submitPost(
        const QString& postType,
        const QString& body,
        const QString& bgColorHex,
        const QString& bgThemeId,
        const QString& fontFamily,
        const QString& songId,
        const QString& songTitle,
        const QString& songArtist,
        const QString& songPreviewUrl,
        bool muteOriginalAudio,
        const QStringList& taggedUserIds,
        const QStringList& hashtags
    );

    // Short-video Feed, Discovery, Search, Safety & C++ Core helpers
    Q_INVOKABLE QString resolveMediaUrl(const QString& rawUrl) const;
    Q_INVOKABLE QVariantMap computeFeedFit(qreal containerW, qreal containerH, int videoW, int videoH, qreal explicitRatio) const;
    Q_INVOKABLE QString formatFeedCount(qint64 count) const;
    Q_INVOKABLE void selectVideoFeedTab(const QString& tab);
    Q_INVOKABLE void refreshVideoFeed(const QString& tab, bool reset);
    Q_INVOKABLE void onFeedVideoSettled(int index);
    Q_INVOKABLE void refreshSignedStreamUrl(const QString& videoId);
    Q_INVOKABLE void sendWatchProgress(const QString& videoId, qint64 watchMs, qint64 posMs, double completionPct, int rewatchDelta, bool isViewPing);
    Q_INVOKABLE void toggleVideoLike(const QString& videoId, bool forceLikeOnly = false);
    Q_INVOKABLE void toggleVideoSave(const QString& videoId);
    Q_INVOKABLE void shareVideo(const QString& videoId, const QString& streamUrl);
    Q_INVOKABLE void toggleFollowCreator(const QString& creatorId);
    Q_INVOKABLE void toggleVideoRepost(const QString& videoId);
    Q_INVOKABLE void markVideoNotInterested(const QString& videoId);
    Q_INVOKABLE void reportVideo(const QString& videoId, const QString& reason, const QString& details);
    Q_INVOKABLE void blockCreator(const QString& creatorId);
    Q_INVOKABLE void muteCreator(const QString& creatorId);
    Q_INVOKABLE void updateOwnerVideoDetails(const QString& videoId, const QString& title, const QString& description);
    Q_INVOKABLE void updateOwnerVideoVisibility(const QString& videoId, const QString& visibility);
    Q_INVOKABLE void deleteOwnerVideo(const QString& videoId);
    Q_INVOKABLE void openHashtagDiscovery(const QString& tag);
    Q_INVOKABLE void closeHashtagDiscovery();
    Q_INVOKABLE void loadMoreHashtagDiscovery();
    Q_INVOKABLE void openAudioDiscovery(const QString& audioId);
    Q_INVOKABLE void closeAudioDiscovery();
    Q_INVOKABLE void loadMoreAudioDiscovery();
    Q_INVOKABLE void useSoundInPostComposer(const QVariantMap& audioObj);
    Q_INVOKABLE void clearPrefilledPostSong();
    Q_INVOKABLE void openFeedSearch();
    Q_INVOKABLE void closeFeedSearch();
    Q_INVOKABLE void updateFeedSearchQuery(const QString& query);
    Q_INVOKABLE void executeFeedSearch(const QString& query, bool reset);
    Q_INVOKABLE void clearAllSearchHistory();
    Q_INVOKABLE void deleteRecentSearch(const QString& id, const QString& query);
    Q_INVOKABLE void openModalFeedPlayer(const QVariantList& videos, int initialIndex, const QString& title);
    Q_INVOKABLE void closeModalFeedPlayer();
    Q_INVOKABLE void loadSavedVideos();
    Q_INVOKABLE void loadSafetyPreferences();
    Q_INVOKABLE void unblockUserFromSafety(const QString& userId);
    Q_INVOKABLE void unmuteUserFromSafety(const QString& userId);

    // Owner Profile actions
    Q_INVOKABLE void copyToClipboard(const QString& text, const QString& toastMsg);
    Q_INVOKABLE void refreshOwnerProfile(bool isPullGesture);
    Q_INVOKABLE void selectOwnerCategory(const QString& category);
    Q_INVOKABLE void uploadOwnerBackgroundPhotos(const QList<QUrl>& fileUrls);
    Q_INVOKABLE void deleteOwnerBackgroundPhoto(const QString& bgId);
    Q_INVOKABLE void openOwnerConnections(const QString& mode);
    Q_INVOKABLE void closeOwnerConnections();
    Q_INVOKABLE void toggleOwnerConnectionFollow(const QString& targetUserId);
    Q_INVOKABLE void openOwnerGridItem(const QVariantMap& item);
    Q_INVOKABLE void closeOwnerGridViewer();
    Q_INVOKABLE void toggleOwnerPostLike(const QString& postId);
    Q_INVOKABLE void toggleOwnerPostSave(const QString& postId);
    Q_INVOKABLE void toggleOwnerPostLock(const QString& postId);

    QString ownerActiveCategory() const { return ownerActiveCategory_; }
    QVariantList ownerActiveItems() const;
    bool ownerItemsLoading() const { return ownerItemsLoading_; }
    bool ownerRefreshing() const { return ownerRefreshing_; }
    bool ownerUploadingBackgrounds() const { return ownerUploadingBackgrounds_; }
    QString ownerLocalAvatarUrl() const;
    QStringList ownerLocalBackgroundUrls() const { return ownerLocalBackgroundUrls_; }
    QVariantList ownerBackgroundSlides() const;
    QString ownerConnectionsMode() const { return ownerConnectionsMode_; }
    QVariantList ownerConnectionsUsers() const { return ownerConnectionsUsers_; }
    bool ownerConnectionsLoading() const { return ownerConnectionsLoading_; }
    QVariantMap ownerActiveViewerItem() const { return ownerActiveViewerItem_; }

    // Other User Profile getters & actions
    bool otherProfileOpen() const { return !otherProfileStack_.isEmpty(); }
    QVariantMap otherProfile() const;
    QString otherActiveCategory() const;
    QVariantList otherActiveItems() const;
    bool otherProfileLoading() const;
    bool otherItemsLoading() const;
    bool otherRefreshing() const;
    bool otherUpdatingFollow() const;
    bool otherUpdatingSafety() const;
    QString otherLocalAvatarUrl() const;
    QVariantList otherBackgroundSlides() const;
    QString otherErrorMessage() const;
    QVariantMap otherActiveViewerItem() const;
    QString otherConnectionsMode() const;
    QVariantList otherConnectionsUsers() const;
    bool otherConnectionsLoading() const;
    bool otherReportOpen() const { return otherReportOpen_; }
    int otherReportStep() const { return otherReportStep_; }
    QString otherReportTargetLabel() const { return otherReportTargetLabel_; }
    QString otherReportCategory() const { return otherReportCategory_; }
    QString otherReportSubReason() const { return otherReportSubReason_; }
    QString otherReportDetails() const { return otherReportDetails_; }
    bool otherReportSubmitting() const { return otherReportSubmitting_; }
    QString otherReportError() const { return otherReportError_; }
    QVariantMap viewerNicknames() const { return viewerNicknames_; }

    Q_INVOKABLE QString displayNameForUser(const QString& userId, const QString& fallback) const;
    Q_INVOKABLE void openUserProfile(const QString& userId);
    Q_INVOKABLE void closeTopOtherProfile();
    Q_INVOKABLE void closeAllOtherProfiles();
    Q_INVOKABLE void refreshOtherProfile(bool isPullGesture);
    Q_INVOKABLE void selectOtherCategory(const QString& category);
    Q_INVOKABLE void toggleOtherFollow();
    Q_INVOKABLE void openOtherConnections(const QString& mode);
    Q_INVOKABLE void closeOtherConnections();
    Q_INVOKABLE void toggleOtherConnectionFollow(const QString& targetUserId);
    Q_INVOKABLE void setOtherUserNickname(const QString& nickname);
    Q_INVOKABLE void toggleOtherBlock();
    Q_INVOKABLE void toggleOtherMute();
    Q_INVOKABLE void openOtherReport();
    Q_INVOKABLE void selectOtherReportCategory(const QString& category);
    Q_INVOKABLE void selectOtherReportSubReason(const QString& subReason);
    Q_INVOKABLE void setOtherReportDetails(const QString& details);
    Q_INVOKABLE void backOtherReportStep();
    Q_INVOKABLE void submitOtherReport();
    Q_INVOKABLE void closeOtherReport();
    Q_INVOKABLE void openOtherGridItem(const QVariantMap& item);
    Q_INVOKABLE void closeOtherGridViewer();
    Q_INVOKABLE void toggleOtherPostLike(const QString& postId);
    Q_INVOKABLE void toggleOtherPostSave(const QString& postId);

    // Privacy Settings & Themes
    QVariantMap privacySettings() const { return privacySettings_; }
    QVariantList privacyThemes() const { return privacyThemes_; }
    bool privacySettingsOpen() const { return privacySettingsOpen_; }
    bool themeSelectorOpen() const { return themeSelectorOpen_; }
    QString activeChatThemeId() const;

    Q_INVOKABLE void openPrivacySettings();
    Q_INVOKABLE void closePrivacySettings();
    Q_INVOKABLE void openThemeSelector();
    Q_INVOKABLE void closeThemeSelector();
    Q_INVOKABLE void refreshPrivacySettings();
    Q_INVOKABLE void updatePrivacySetting(const QString& key, const QVariant& value);
    Q_INVOKABLE void selectChatTheme(const QString& themeId);
    Q_INVOKABLE QVariantMap chatThemeById(const QString& themeId) const;

    // E2EE Chat, Realtime WS, Stickers, Voice & Conversation Actions
    QVariantMap selectedConversation() const;
    bool wsConnected() const { return wsConnected_; }
    bool selectedPeerTyping() const;
    bool hasMoreMessages() const { return hasMoreMessages_; }
    bool loadingOlderMessages() const { return loadingOlderMessages_; }
    QString screenshotFlaggedNotice() const { return screenshotFlaggedNotice_; }
    bool chatScreenshotBlocked() const;
    bool chatSelectionMode() const { return !selectedConversationIds_.isEmpty(); }
    QStringList selectedConversationIds() const { return selectedConversationIds_; }
    QString stickerTab() const { return stickerTab_; }
    void setStickerTab(const QString& tab);
    QString stickerSearchQuery() const { return stickerSearchQuery_; }
    void setStickerSearchQuery(const QString& q);
    QVariantList stickerItems() const { return stickerItems_; }
    bool stickersLoading() const { return stickersLoading_; }
    bool stickerHasMore() const { return stickerHasMore_; }
    bool isRecordingVoice() const { return isRecordingVoice_; }
    bool isPausedVoicePreview() const { return isPausedVoicePreview_; }
    int voiceRecordingMs() const { return voiceRecordingMs_; }
    bool voiceViewOnce() const { return voiceViewOnce_; }
    void setVoiceViewOnce(bool v);
    int voiceViewOnceTimerSec() const { return voiceViewOnceTimerSec_; }
    void setVoiceViewOnceTimerSec(int sec);
    QString playingVoiceMessageId() const { return playingVoiceMessageId_; }
    int activeViewOnceRemainingSec() const { return activeViewOnceRemainingSec_; }
    QVariantList mediaFilterItems() const { return mediaFilterItems_; }
    bool mediaFilterLoading() const { return mediaFilterLoading_; }
    QString currentChatSafetyNumber() const;

    Q_INVOKABLE void openDirectChat(const QString& targetUserId);
    Q_INVOKABLE void loadOlderMessages();
    Q_INVOKABLE void sendE2EEMessage(const QString& body, const QString& kind = QStringLiteral("text"));
    Q_INVOKABLE void sendTypingIndicator(bool isTyping);
    Q_INVOKABLE void ackConversationSeen(const QString& convId);
    Q_INVOKABLE void loadStickers(bool reset);
    Q_INVOKABLE void loadMoreStickers();
    Q_INVOKABLE void sendStickerMessage(const QVariantMap& stickerObj);
    Q_INVOKABLE void toggleVoiceRecording();
    Q_INVOKABLE void cancelVoiceRecording();
    Q_INVOKABLE void toggleVoicePreviewPlay();
    Q_INVOKABLE void sendRecordedVoiceNote();
    Q_INVOKABLE void playMessageVoice(const QString& messageId, bool isOutgoing, bool isViewOnce, int timerSec);
    Q_INVOKABLE void performConversationMemberAction(const QString& convId, const QString& action, bool value);
    Q_INVOKABLE void toggleConversationSelection(const QString& convId);
    Q_INVOKABLE void clearConversationSelection();
    Q_INVOKABLE void performBulkConversationAction(const QString& action);
    Q_INVOKABLE void updateActiveConversationTheme(const QString& themeId, const QString& bubbleColorHex);
    Q_INVOKABLE void loadMediaLinksDocs(const QString& kind);
    Q_INVOKABLE void flagScreenshotAttempt();
    Q_INVOKABLE void toggleBlockSelectedChatPeer();
    Q_INVOKABLE void playUiChime(const QString& kind);

    QVariantMap replyingToMessage() const { return replyingToMessage_; }
    QString replyingToSenderName() const { return replyingToSenderName_; }
    QVariantMap editingMessage() const { return editingMessage_; }
    Q_INVOKABLE void startReplyToMessage(const QVariantMap& msg);
    Q_INVOKABLE void cancelReplyMessage();
    Q_INVOKABLE void startEditMessage(const QVariantMap& msg);
    Q_INVOKABLE void cancelEditMessage();
    Q_INVOKABLE void toggleMessageReaction(const QString& messageId, const QString& emoji);
    Q_INVOKABLE void submitEditMessage(const QString& messageId, const QString& newBody);
    Q_INVOKABLE void deleteMessageScoped(const QString& messageId, const QString& scope);
    Q_INVOKABLE void pinOrUnpinMessage(const QString& conversationId, const QVariantMap& msg);
    Q_INVOKABLE void forwardMessageToConversations(const QString& sourceMsgId, const QVariantList& targetConvIds);

    bool browserOpen() const { return browserOpen_; }
    QString browserUrl() const { return browserUrl_; }
    QString browserTitle() const { return browserTitle_; }
    QString browserPageText() const { return browserPageText_; }
    double browserProgress() const { return browserProgress_; }
    bool browserLoading() const { return browserLoading_; }
    bool browserHasError() const { return browserHasError_; }
    QString browserErrorText() const { return browserErrorText_; }
    bool browserCanGoBack() const { return browserHistoryIndex_ > 0; }
    bool browserCanGoForward() const { return browserHistoryIndex_ + 1 < browserHistory_.size(); }
    bool browserIsHttps() const { return browserUrl_.startsWith(QStringLiteral("https://"), Qt::CaseInsensitive); }
    QString browserPendingDownloadUrl() const { return browserPendingDownloadUrl_; }

    Q_INVOKABLE QVariantList detectSmartEntities(const QString& text) const;
    Q_INVOKABLE QString formatMessageRichText(const QString& text, const QString& linkColorHex, const QString& otpBgHex) const;
    Q_INVOKABLE QVariantMap smartEntityAtLink(const QString& text, const QString& href) const;
    Q_INVOKABLE void openExternalBrowserUrl(const QString& rawUrl);
    Q_INVOKABLE void openExternalEmailApp(const QString& email);
    Q_INVOKABLE void openExternalDialer(const QString& phone);
    Q_INVOKABLE void openExternalSms(const QString& phone);
    Q_INVOKABLE void saveContactCard(const QString& phone, const QString& email);
    Q_INVOKABLE void openInAppBrowser(const QString& rawUrl);
    Q_INVOKABLE void closeInAppBrowser();
    Q_INVOKABLE void browserNavigate(const QString& rawUrl);
    Q_INVOKABLE void browserBack();
    Q_INVOKABLE void browserForward();
    Q_INVOKABLE void browserReload();
    Q_INVOKABLE void browserConfirmDownload();
    Q_INVOKABLE void browserDismissDownload();

signals:
    void sessionChanged();
    void themeChanged();
    void authStepChanged();
    void emailChanged();
    void cooldownChanged();
    void loadingChanged();
    void errorChanged();
    void networkChanged();
    void conversationsChanged();
    void selectedConversationChanged();
    void messagesChanged();
    void outboxChanged();
    void profileSeedChanged();
    void avatarChanged();
    void activeTabChanged();
    void homeSearchChanged();
    void contactsChanged();
    void toastChanged();
    void editingProfileChanged();
    void myProfileChanged();
    void feedChanged();
    void notificationsChanged();

    void postComposerChanged();
    void postMusicChanged();
    void postAudioChanged();
    void postHashtagsChanged();
    void postMediaChanged();
    void postUploadChanged();

    void videoFeedChanged();
    void feedAudioStateChanged();
    void feedDiscoveryChanged();
    void savedSafetyChanged();
    void prefilledPostSongChanged();
    void ownerProfileChanged();
    void ownerConnectionsChanged();
    void otherProfileChanged();
    void otherConnectionsChanged();
    void otherReportChanged();
    void viewerNicknamesChanged();
    void privacySettingsChanged();
    void privacyOverlayChanged();
    void chatRealtimeChanged();
    void chatSelectionChanged();
    void stickersChanged();
    void voiceChatChanged();
    void mediaFilterChanged();
    void messageActionsChanged();
    void browserStateChanged();

private:
    void postJson(const QString& path, const QJsonObject& body, bool authed,
                  std::function<void(int, const QByteArray&)> callback, bool allowRefresh = true);
    void sendCustomJson(const QByteArray& verb, const QString& path, const QByteArray& bodyBytes, bool authed,
                        std::function<void(int, const QByteArray&)> callback, bool allowRefresh = true);
    void getJson(const QString& path, std::function<void(int, const QByteArray&)> callback, bool allowRefresh = true);
    void initFeedSubsystem();
    void initOwnerProfileSubsystem();
    void restoreOwnerProfileCache();
    void clearOwnerProfileCache();
    void saveOwnerAvatarBytesLocally(const QByteArray& jpegBytes);
    void syncOwnerMediaToLocalCache(const QJsonObject& profileObj);
    void loadOwnerProfileItemsInternal(const QString& tab);
    void patchOwnerItemEverywhere(const QString& postId, const std::function<void(QVariantMap&)>& mutator);
    void initOtherProfileSubsystem();
    void restoreOtherProfileCache();
    void clearOtherProfileCache();
    void refreshViewerNicknames();
    void persistViewerNicknames();
    void loadOtherProfileRemote(const QString& userId, bool isPullGesture);
    void loadOtherProfileItemsInternal(const QString& userId, const QString& tab);
    void cacheOtherUserMedia(const QString& userId, const QJsonObject& profileObj);
    void patchOtherPostEverywhere(const QString& userId, const QString& postId, const std::function<void(QVariantMap&)>& mutator);
    void initPrivacySubsystem();
    void restorePrivacyCache();
    void clearPrivacyCache();
    void persistPrivacyCache();
    QVariantMap defaultPrivacySettingsMap() const;
    QVariantMap normalizePrivacySettingsMap(const QVariantMap& raw) const;
    void restoreEncryptedVideoFeedCaches();
    void clearEncryptedVideoFeedCaches();
    void persistVideoFeedCache(const QString& tab);
    void prefetchUpcomingVideos(const QVariantList& list, int currentIndex);
    void mutateVideoEverywhere(const QString& videoId, const std::function<void(QVariantMap&)>& mutator);
    void mutateCreatorFollowingEverywhere(const QString& creatorId, bool following);
    void removeVideoEverywhere(const QString& videoId);
    void removeCreatorVideosEverywhere(const QString& creatorId);
    void loadHashtagDiscoveryInternal(const QString& tag, bool reset);
    void loadAudioDiscoveryInternal(const QString& audioId, bool reset);
    void recordLocalRecentSearch(const QString& query);
    void refreshSessionAndThen(std::function<void(bool)> done);
    void persistSession(const QJsonObject& obj);
    void restoreSession();
    void seedProfileFromEmail(const QString& email);
    void setLoading(bool v);
    void setError(const QString& msg);
    void showToast(const QString& msg);
    void rebuildFilteredContacts();
    void persistContactsCache();
    void startCooldown(qint64 seconds);
    void uploadDraftAndCreatePost(const QJsonObject& draft, bool interactive);
    void enqueuePostDraft(const QJsonObject& draft);
    void flushQueuedPosts();
    QString computeQImageDHash(const QImage& img) const;

    telefam_engine_t* engine_ = nullptr;
    QNetworkAccessManager nam_;
    QTimer cooldownTimer_;
    QTimer contactSearchTimer_;
    QTimer toastTimer_;
    QString apiBase_;
    QString deviceFP_;
    QString hwAttest_;
    QString deviceName_;

    bool isDarkTheme_ = true;
    bool profileCompleted_ = false;
    bool isOffline_ = false;
    int authStep_ = 0; // 0 = Enter Email, 1 = Enter OTP
    QString email_;
    QString accessToken_;
    QString refreshToken_;
    QString userId_;
    qint64 cooldownSeconds_ = 0;
    bool loading_ = false;
    QString errorMessage_;
    QString networkLabel_ = QStringLiteral("Connected");
    QVariantList conversations_;
    QString selectedConversationId_;
    QVariantList messages_;

    QString profileFullName_;
    QString profileUsername_;
    QString profileCountryIso_ = QStringLiteral("KE");
    QString profileLocation_;
    QString avatarDataUrl_;
    QString avatarFingerprintHash_;
    QJsonObject lastSessionObj_;

    int activeTab_ = 0; // 0 = Chats, 1 = Contacts, 2 = Feeds, 3 = Profile
    QString homeSearchQuery_;
    QVariantList cachedContacts_;
    QVariantList filteredContacts_;
    QString contactFilter_ = QStringLiteral("all");
    QString contactSearchQuery_;
    bool contactsLoading_ = false;
    bool hasMoreContacts_ = false;
    QString contactsNextCursor_;
    QString toastMessage_;
    bool isEditingProfile_ = false;
    QVariantMap myProfile_;
    QVariantList feedPosts_;
    bool feedLoading_ = false;
    QVariantList notifications_;

    bool postComposerOpen_ = false;
    QVariantList postMusicResults_;
    bool postSearchingSongs_ = false;
    QString postPlayingPreviewTrackId_;
    QVariantList postHashtagResults_;
    bool postSearchingHashtags_ = false;
    QVariantList postPhotos_;
    QString postVideoPath_;
    qint64 postVideoDurationMs_ = 0;
    QVariantList postVideoFrames_;
    int postSelectedThumbIndex_ = -1;
    qint64 postTrimStartMs_ = 0;
    qint64 postTrimEndMs_ = 0;
    QString postUploadStatus_;
    int postUploadProgress_ = 0;
    QString postErrorMessage_;
    bool postQueueFlushing_ = false;
    QObject* mediaPlayerObj_ = nullptr;

    // Short-video Feed state
    QNetworkAccessManager prefetchNam_;
    QTimer feedSearchTimer_;
    QSet<QString> prefetchedVideoIds_;
    QString videoFeedTab_ = QStringLiteral("for_you");
    QVariantList forYouVideos_;
    QVariantList followingVideos_;
    QString forYouCursor_;
    QString followingCursor_;
    bool forYouHasMore_ = false;
    bool followingHasMore_ = false;
    bool videoFeedLoading_ = false;
    QString videoFeedError_;
    int activeForYouIndex_ = 0;
    int activeFollowingIndex_ = 0;
    bool feedMuted_ = false;

    bool feedSearchOpen_ = false;
    QString feedSearchQuery_;
    int feedSearchTab_ = 0;
    bool feedSearching_ = false;
    QVariantMap feedSearchResults_;
    QVariantList localRecentSearches_;

    QString activeHashtagTag_;
    QVariantMap hashtagDiscovery_;
    bool hashtagLoading_ = false;
    QString activeAudioId_;
    QVariantMap audioDiscovery_;
    bool audioLoading_ = false;

    QVariantList modalFeedVideos_;
    int modalFeedIndex_ = 0;
    QString modalFeedTitle_;
    bool modalFeedOpen_ = false;
    bool liveComingSoonOpen_ = false;

    QVariantList savedVideos_;
    bool savedVideosLoading_ = false;
    QVariantMap safetyPreferences_;
    bool safetyLoading_ = false;
    QVariantMap prefilledPostSong_;

    // Owner Profile state
    QString ownerCacheDir_;
    QString ownerActiveCategory_ = QStringLiteral("posts");
    QMap<QString, QVariantList> ownerItemsByCategory_;
    bool ownerItemsLoading_ = false;
    bool ownerRefreshing_ = false;
    bool ownerUploadingBackgrounds_ = false;
    QString ownerLocalAvatarUrl_;
    QStringList ownerLocalBackgroundUrls_;
    QString ownerConnectionsMode_;
    QVariantList ownerConnectionsUsers_;
    bool ownerConnectionsLoading_ = false;
    QVariantMap ownerActiveViewerItem_;

    // Other User Profile state
    struct OtherProfileStackEntry {
        QString userId;
        QVariantMap profile;
        QString activeCategory = QStringLiteral("posts");
        QMap<QString, QVariantList> itemsByCategory;
        bool profileLoading = true;
        bool itemsLoading = false;
        bool refreshing = false;
        bool updatingFollow = false;
        bool updatingSafety = false;
        QString localAvatarUrl;
        QStringList localBackgroundUrls;
        QString errorMessage;
        QString connectionsMode;
        QVariantList connectionsUsers;
        bool connectionsLoading = false;
        QVariantMap activeViewerItem;
    };
    QString otherCacheRootDir_;
    QList<OtherProfileStackEntry> otherProfileStack_;
    QVariantMap viewerNicknames_;
    bool otherReportOpen_ = false;
    QString otherReportTargetUserId_;
    QString otherReportTargetLabel_;
    int otherReportStep_ = 1;
    QString otherReportCategory_;
    QString otherReportSubReason_;
    QString otherReportDetails_;
    bool otherReportSubmitting_ = false;
    QString otherReportError_;

    // Privacy Settings & Chat Themes state
    QVariantMap privacySettings_;
    QVariantList privacyThemes_;
    bool privacySettingsOpen_ = false;
    bool themeSelectorOpen_ = false;

    // E2EE Signal, Realtime WS, Stickers, Voice & Pagination state
    void initChatSubsystem();
    void connectRealtimeWebSocket();
    void disconnectRealtimeWebSocket();
    void sendWsJson(const QJsonObject& obj);
    void uploadLocalE2EEBundle();
    void ensurePeerSessionAndSend(const QString& convId, const QString& peerId, const QString& mutId, const QString& kind, const QByteArray& plaintextJson, const QVariantMap& optimisticFields);
    QVariantMap decodeMessageObject(const QJsonObject& obj, const QString& peerId);
    void persistSignalStateToVault();
    void restoreSignalStateFromVault();
    void persistStickersCache(const QString& kind, const QVariantList& items);
    void restoreStickersCache(const QString& kind);
    void purgeUnsentMessageLocally(const QString& conversationId, const QString& messageId, const QJsonObject& payload);

    TelefamSignalEngine signalEngine_;
    bool e2eeBundleUploaded_ = false;
    QTcpSocket* wsSocket_ = nullptr;
    QByteArray wsReadBuffer_;
    bool wsHandshakeDone_ = false;
    bool wsConnected_ = false;
    QTimer wsReconnectTimer_;
    QTimer wsPingTimer_;
    QTimer typingExpiryTimer_;
    QMap<QString, qint64> typingPeersMs_;
    bool hasMoreMessages_ = false;
    bool loadingOlderMessages_ = false;
    QString screenshotFlaggedNotice_;
    QStringList selectedConversationIds_;

    QString stickerTab_ = QStringLiteral("sticker");
    QString stickerSearchQuery_;
    QVariantList stickerItems_;
    QString stickerCursor_;
    bool stickersLoading_ = false;
    bool stickerHasMore_ = false;
    QTimer stickerSearchTimer_;

    bool isRecordingVoice_ = false;
    bool isPausedVoicePreview_ = false;
    int voiceRecordingMs_ = 0;
    bool voiceViewOnce_ = false;
    int voiceViewOnceTimerSec_ = 10;
    QString recordedVoicePath_;
    QString playingVoiceMessageId_;
    int activeViewOnceRemainingSec_ = 0;
    QTimer voiceRecTimer_;
    QTimer viewOnceCountdownTimer_;
    QObject* voiceRecorderObj_ = nullptr;
    QObject* voicePlayerObj_ = nullptr;

    QVariantList mediaFilterItems_;
    bool mediaFilterLoading_ = false;
    QVariantMap replyingToMessage_;
    QString replyingToSenderName_;
    QVariantMap editingMessage_;

    void browserNavigateInternal(const QString& urlStr, bool pushHistory);
    QNetworkAccessManager browserNam_;
    QNetworkReply* browserActiveReply_ = nullptr;
    bool browserOpen_ = false;
    QString browserUrl_;
    QString browserTitle_;
    QString browserPageText_;
    double browserProgress_ = 0.0;
    bool browserLoading_ = false;
    bool browserHasError_ = false;
    QString browserErrorText_;
    QStringList browserHistory_;
    int browserHistoryIndex_ = -1;
    QString browserPendingDownloadUrl_;
};

#endif
