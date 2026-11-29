package com.telefam.company.app

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.viewModels
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalView
import androidx.core.content.ContextCompat
import androidx.core.view.WindowCompat
import androidx.credentials.CredentialManager
import androidx.credentials.CustomCredential
import androidx.credentials.GetCredentialRequest
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.lifecycleScope
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import com.telefam.company.app.network.UpdatePrivacySettingsRequest
import com.telefam.company.app.notifications.TelefamNotificationHelper
import com.telefam.company.app.ui.HomeTab
import com.telefam.company.app.ui.TelefamViewModel
import com.telefam.company.app.ui.cancelEditMessageChat
import com.telefam.company.app.ui.cancelReplyMessageChat
import com.telefam.company.app.ui.cancelVoiceRecordingChat
import com.telefam.company.app.ui.clearChatToast
import com.telefam.company.app.ui.clearMarkedConversationsChat
import com.telefam.company.app.ui.confirmForwardMessageChat
import com.telefam.company.app.ui.cycleVoiceViewOnceTimerChat
import com.telefam.company.app.ui.deleteMessageScopedChat
import com.telefam.company.app.ui.dismissForwardPickerChat
import com.telefam.company.app.ui.flagScreenshotAttemptChat
import com.telefam.company.app.ui.loadMediaLinksDocsChat
import com.telefam.company.app.ui.loadOlderChatMessages
import com.telefam.company.app.ui.loadStickersChat
import com.telefam.company.app.ui.openConversationFromNotification
import com.telefam.company.app.ui.openDirectChat
import com.telefam.company.app.ui.openReportPeerInChat
import com.telefam.company.app.ui.openForwardPickerChat
import com.telefam.company.app.ui.performBulkConversationActionChat
import com.telefam.company.app.ui.performConversationMemberActionChat
import com.telefam.company.app.ui.pinOrUnpinMessageChat
import com.telefam.company.app.ui.playMessageVoiceChat
import com.telefam.company.app.ui.safetyNumberForActiveChat
import com.telefam.company.app.ui.screens.AudioDiscoveryScreen
import com.telefam.company.app.ui.screens.AuthScreen
import com.telefam.company.app.ui.screens.FeedModalPlayerScreen
import com.telefam.company.app.ui.screens.FeedSearchScreen
import com.telefam.company.app.ui.screens.HashtagDiscoveryScreen
import com.telefam.company.app.ui.screens.LiveComingSoonScreen
import com.telefam.company.app.ui.screens.OtherProfileScreen
import com.telefam.company.app.ui.screens.PostCreatorScreen
import com.telefam.company.app.ui.screens.PrivacySettingsScreen
import com.telefam.company.app.ui.screens.ProfileSetupScreen
import com.telefam.company.app.ui.screens.ThemeSelectorScreen
import com.telefam.company.app.ui.screens.WorkspaceScreen
import com.telefam.company.app.ui.selectStickerTabChat
import com.telefam.company.app.ui.sendE2EEMessageChat
import com.telefam.company.app.ui.sendRecordedVoiceNoteChat
import com.telefam.company.app.ui.sendStickerChat
import com.telefam.company.app.ui.sendTypingIndicatorChat
import com.telefam.company.app.ui.showChatToast
import com.telefam.company.app.ui.theme.TelefamTheme
import com.telefam.company.app.ui.startEditMessageChat
import com.telefam.company.app.ui.startReplyToMessageChat
import com.telefam.company.app.ui.toggleBlockPeerInChat
import com.telefam.company.app.ui.toggleMarkConversationChat
import com.telefam.company.app.ui.toggleMessageReactionChat
import com.telefam.company.app.ui.toggleVoicePreviewPlayChat
import com.telefam.company.app.ui.toggleVoiceRecordingChat
import com.telefam.company.app.ui.toggleVoiceViewOnceChat
import com.telefam.company.app.ui.updateConversationThemeChat
import com.telefam.company.app.ui.updateStickerSearchChat
import kotlinx.coroutines.launch

class MainActivity : ComponentActivity() {

    private var screenCaptureCallback: Any? = null
    private var screenCaptureCallbackRegistered = false

    private val viewModel: TelefamViewModel by viewModels {
        val app = application as TelefamApplication
        TelefamViewModel.Factory(
            app.repository,
            app.feedRepository,
            app.networkMonitor,
            app.feedPlayerController
        )
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
            navigationBarStyle = SystemBarStyle.auto(
                android.graphics.Color.TRANSPARENT,
                android.graphics.Color.TRANSPARENT
            )
        )
        handleDeepLinkIntent(intent)

        setContent {
            val state by viewModel.uiState.collectAsStateWithLifecycle()
            val conversations by viewModel.conversations.collectAsStateWithLifecycle()
            val messages by viewModel.messages.collectAsStateWithLifecycle()
            val contacts by viewModel.contacts.collectAsStateWithLifecycle()
            val videoFeedState by viewModel.videoFeedState.collectAsStateWithLifecycle()
            val feedPlaybackState by viewModel.feedPlaybackState.collectAsStateWithLifecycle()
            val view = LocalView.current
            val lifecycleOwner = LocalLifecycleOwner.current
            val currentSession = state.session

            DisposableEffect(lifecycleOwner) {
                val observer = LifecycleEventObserver { _, event ->
                    when (event) {
                        Lifecycle.Event.ON_PAUSE -> viewModel.setAppForeground(false)
                        Lifecycle.Event.ON_RESUME -> viewModel.setAppForeground(true)
                        else -> Unit
                    }
                }
                lifecycleOwner.lifecycle.addObserver(observer)
                onDispose { lifecycleOwner.lifecycle.removeObserver(observer) }
            }

            val activeConversation = conversations.firstOrNull { it.id == state.selectedConversationId }

            var requestedNotifications by remember { mutableStateOf(false) }
            val notifPermissionLauncher = rememberLauncherForActivityResult(
                contract = ActivityResultContracts.RequestPermission()
            ) { granted ->
                if (granted) {
                    TelefamNotificationHelper.registerCurrentFcmToken(this@MainActivity)
                }
            }

            LaunchedEffect(currentSession?.userId, currentSession?.profileCompleted) {
                if (currentSession != null && currentSession.profileCompleted && !requestedNotifications) {
                    requestedNotifications = true
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                        ContextCompat.checkSelfPermission(
                            this@MainActivity,
                            Manifest.permission.POST_NOTIFICATIONS
                        ) != PackageManager.PERMISSION_GRANTED
                    ) {
                        notifPermissionLauncher.launch(Manifest.permission.POST_NOTIFICATIONS)
                    } else {
                        TelefamNotificationHelper.registerCurrentFcmToken(this@MainActivity)
                    }
                }
            }

            val isImmersiveDarkOverlay = currentSession != null &&
                currentSession.profileCompleted &&
                !state.isEditingProfile &&
                !state.postComposer.isOpen &&
                (
                    state.activeTab == HomeTab.FEEDS ||
                        videoFeedState.modalPlayer.isOpen ||
                        videoFeedState.search.isOpen ||
                        videoFeedState.hashtagDiscovery.isOpen ||
                        videoFeedState.audioDiscovery.isOpen ||
                        videoFeedState.isLiveScreenOpen
                    )

            val blockScreenshots = state.privacySettings.whoCanScreenshot.equals("nobody", ignoreCase = true) ||
                activeConversation?.allowScreenshot == false

            SideEffect {
                val window = (view.context as? Activity)?.window ?: return@SideEffect
                val controller = WindowCompat.getInsetsController(window, view)
                controller.isAppearanceLightStatusBars = false
                controller.isAppearanceLightNavigationBars = !state.isDarkTheme && !isImmersiveDarkOverlay
                if (blockScreenshots) {
                    window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                } else {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                }
            }

            TelefamTheme(darkTheme = state.isDarkTheme) {
                when {
                    !state.initialized -> {
                        Box(
                            modifier = Modifier.fillMaxSize(),
                            contentAlignment = Alignment.Center
                        ) {
                            CircularProgressIndicator(color = MaterialTheme.colorScheme.primary)
                        }
                    }

                    currentSession == null -> {
                        AuthScreen(
                            state = state,
                            onEmailChange = viewModel::updateEmail,
                            onSendOtp = viewModel::sendOtp,
                            onGoogleSignIn = ::launchGoogleSignIn,
                            onOtpDigitChange = viewModel::updateOtpDigit,
                            onVerifyOtp = { viewModel.verifyOtp() },
                            onResendOtp = viewModel::sendOtp,
                            onChangeEmail = viewModel::changeEmail
                        )
                    }

                    !currentSession.profileCompleted || state.isEditingProfile -> {
                        ProfileSetupScreen(
                            state = state.profileSetup,
                            onUpdateField = viewModel::updateProfileField,
                            onAvatarCropped = viewModel::setCroppedAvatar,
                            onSubmit = viewModel::submitProfileSetup,
                            onBack = {
                                if (state.isEditingProfile) viewModel.closeEditProfile()
                                else viewModel.signOut()
                            }
                        )
                    }

                    state.postComposer.isOpen -> {
                        PostCreatorScreen(
                            state = state.postComposer,
                            isDarkTheme = state.isDarkTheme,
                            contacts = contacts,
                            onClose = viewModel::closePostComposer,
                            onSelectMode = viewModel::selectPostMode,
                            onTextBodyChange = viewModel::updatePostTextBody,
                            onCaptionChange = viewModel::updatePostCaption,
                            onTogglePaletteMode = viewModel::togglePostPaletteMode,
                            onSelectBgColor = viewModel::selectPostBgColor,
                            onSelectImageTheme = viewModel::selectPostImageTheme,
                            onSelectFont = viewModel::selectPostFont,
                            onAddPhotos = viewModel::addSelectedPhotos,
                            onRemovePhoto = viewModel::removeSelectedPhoto,
                            onSelectVideo = viewModel::selectPostVideo,
                            onClearVideo = viewModel::clearSelectedVideo,
                            onUpdateTrim = viewModel::updateVideoTrim,
                            onSelectThumbFrame = viewModel::selectVideoThumbnailFrame,
                            onAutoSelectThumb = viewModel::autoSelectVideoThumbnail,
                            onToggleMuteAudio = viewModel::toggleMuteOriginalAudio,
                            onSongQueryChange = viewModel::searchSongs,
                            onSelectSong = viewModel::selectSong,
                            onToggleSongPreview = viewModel::toggleSongPreview,
                            onToggleTagContact = viewModel::toggleTagContact,
                            onHashtagQueryChange = viewModel::searchHashtags,
                            onToggleHashtag = viewModel::toggleHashtag,
                            onShare = viewModel::shareCurrentPost
                        )
                    }

                    else -> {
                        Box(modifier = Modifier.fillMaxSize()) {
                            WorkspaceScreen(
                                session = currentSession,
                                isDarkTheme = state.isDarkTheme,
                                activeTab = state.activeTab,
                                homeSearchQuery = state.searchQuery,
                                conversations = conversations,
                                selectedConversationId = state.selectedConversationId,
                                messages = messages,
                                contacts = contacts,
                                contactFilter = state.contactFilter,
                                contactSearchQuery = state.contactSearchQuery,
                                isLoadingContacts = state.isLoadingContacts,
                                hasMoreContacts = state.hasMoreContacts,
                                contactsToastMessage = state.contactsToastMessage,
                                myProfile = state.myProfile,
                                ownerProfileState = state.ownerProfile,
                                videoFeedState = videoFeedState,
                                feedPlaybackState = feedPlaybackState,
                                feedController = viewModel.feedController,
                                notifications = state.notifications,
                                onHomeSearchQueryChange = viewModel::updateSearchQuery,
                                onToggleTheme = viewModel::toggleTheme,
                                onSelectTab = viewModel::selectHomeTab,
                                onSelectConversation = viewModel::selectConversation,
                                onCreateConversation = viewModel::createConversation,
                                onSendMessage = viewModel::sendMessage,
                                onDeleteMessage = viewModel::deleteMessage,
                                onSelectContactFilter = viewModel::selectContactFilter,
                                onContactSearchQueryChange = viewModel::updateContactSearchQuery,
                                onToggleFollow = viewModel::toggleFollow,
                                onLoadMoreContacts = viewModel::loadMoreContacts,
                                onClearContactsToast = viewModel::clearContactsToast,
                                onAvatarCropped = viewModel::setCroppedAvatar,
                                onUploadBackgroundPhotos = viewModel::uploadOwnerBackgroundPhotos,
                                onDeleteBackgroundPhoto = viewModel::deleteOwnerBackgroundPhoto,
                                onSelectOwnerCategory = viewModel::selectOwnerProfileCategory,
                                onRefreshOwnerProfile = { viewModel.refreshOwnerProfile(isPullGesture = true) },
                                onOpenConnections = viewModel::openConnectionsSheet,
                                onCloseConnections = viewModel::closeConnectionsSheet,
                                onToggleConnectionFollow = viewModel::toggleConnectionFollow,
                                onOpenOwnerItem = viewModel::openOwnerItemViewer,
                                onCloseOwnerItemViewer = viewModel::closeOwnerItemViewer,
                                onToggleOwnerPostLike = viewModel::toggleOwnerPostLike,
                                onToggleOwnerPostSave = viewModel::toggleOwnerPostSave,
                                onToggleOwnerPostLock = viewModel::toggleOwnerPostLock,
                                onShowOwnerToast = viewModel::showOwnerProfileToast,
                                onClearOwnerToast = viewModel::clearOwnerProfileToast,
                                onOpenPost = viewModel::openPostComposer,
                                onOpenNotifications = viewModel::refreshNotifications,
                                onMarkNotificationsRead = viewModel::markNotificationsRead,
                                onSyncNow = viewModel::syncNow,
                                onEditProfile = viewModel::openEditProfile,
                                onOpenPrivacySettings = viewModel::openPrivacySettings,
                                onSignOut = viewModel::signOut,
                                onOpenUserProfile = viewModel::openUserProfile,
                                selectedChatThemeId = state.privacySettings.selectedThemeId,
                                copyMessagesAllowed = !state.privacySettings.copyMessages.equals("nobody", ignoreCase = true),
                                chatState = state.chatState,
                                privacySettings = state.privacySettings,
                                safetyNumber = viewModel.safetyNumberForActiveChat(),
                                onLoadOlderMessages = { viewModel.loadOlderChatMessages() },
                                onSendE2EEMessage = { viewModel.sendE2EEMessageChat(it) },
                                onSendSticker = { viewModel.sendStickerChat(it) },
                                onTypingChanged = { viewModel.sendTypingIndicatorChat(it) },
                                onSelectStickerTab = { viewModel.selectStickerTabChat(it) },
                                onStickerSearchChange = { viewModel.updateStickerSearchChat(it) },
                                onLoadMoreStickers = { viewModel.loadStickersChat(reset = false) },
                                onToggleVoiceRecord = { viewModel.toggleVoiceRecordingChat() },
                                onToggleVoicePreviewPlay = { viewModel.toggleVoicePreviewPlayChat() },
                                onCancelVoiceRecord = { viewModel.cancelVoiceRecordingChat() },
                                onToggleVoiceViewOnce = { viewModel.toggleVoiceViewOnceChat() },
                                onCycleVoiceViewOnceTimer = { viewModel.cycleVoiceViewOnceTimerChat() },
                                onSendRecordedVoice = { viewModel.sendRecordedVoiceNoteChat() },
                                onPlayVoiceMessage = { viewModel.playMessageVoiceChat(it) },
                                onConversationMemberAction = { cid, action, value ->
                                    viewModel.performConversationMemberActionChat(cid, action, value)
                                },
                                onToggleMarkConversation = { viewModel.toggleMarkConversationChat(it) },
                                onClearMarkedConversations = { viewModel.clearMarkedConversationsChat() },
                                onBulkConversationAction = { viewModel.performBulkConversationActionChat(it) },
                                onUpdateConversationTheme = { cid, themeId, hex ->
                                    viewModel.updateConversationThemeChat(cid, themeId, hex)
                                },
                                onLoadMediaLinksDocs = { viewModel.loadMediaLinksDocsChat(it) },
                                onBlockUserInChat = { viewModel.toggleBlockPeerInChat(it) },
                                onReportUserInChat = { viewModel.openReportPeerInChat(it) },
                                onShowChatToast = { viewModel.showChatToast(it) },
                                onClearChatToast = { viewModel.clearChatToast() },
                                onReplyToMessage = { viewModel.startReplyToMessageChat(it) },
                                onCancelReply = { viewModel.cancelReplyMessageChat() },
                                onStartEditMessage = { viewModel.startEditMessageChat(it) },
                                onCancelEdit = { viewModel.cancelEditMessageChat() },
                                onToggleMessageReaction = { m, e -> viewModel.toggleMessageReactionChat(m, e) },
                                onPinOrUnpinMessage = { cid, m -> viewModel.pinOrUnpinMessageChat(cid, m) },
                                onOpenForwardPicker = { viewModel.openForwardPickerChat(it) },
                                onDismissForwardPicker = { viewModel.dismissForwardPickerChat() },
                                onConfirmForward = { viewModel.confirmForwardMessageChat(it) },
                                onDeleteMessageScoped = { m, scope -> viewModel.deleteMessageScopedChat(m, scope) }
                            )

                            if (videoFeedState.isLiveScreenOpen) {
                                LiveComingSoonScreen(
                                    onClose = {
                                        viewModel.feedController.closeLiveScreen()
                                        if (state.activeTab == HomeTab.FEEDS && state.otherProfile.stack.isEmpty()) {
                                            viewModel.feedController.playActiveFeedVideoIfAvailable()
                                        }
                                    }
                                )
                            }

                            if (videoFeedState.search.isOpen) {
                                FeedSearchScreen(
                                    state = videoFeedState.search,
                                    feedController = viewModel.feedController,
                                    viewerNicknames = state.otherProfile.viewerNicknames,
                                    onClose = {
                                        viewModel.feedController.closeSearch()
                                        if (state.activeTab == HomeTab.FEEDS && state.otherProfile.stack.isEmpty()) {
                                            viewModel.feedController.playActiveFeedVideoIfAvailable()
                                        }
                                    }
                                )
                            }

                            state.otherProfile.top?.let { topOther ->
                                OtherProfileScreen(
                                    isDarkTheme = state.isDarkTheme,
                                    instance = topOther,
                                    reportSheet = state.otherProfile.reportSheet,
                                    toastMessage = state.otherProfile.toastMessage,
                                    onBack = viewModel::closeTopOtherProfile,
                                    onPullRefresh = { viewModel.refreshOtherProfile(isPullGesture = true) },
                                    onToggleFollow = viewModel::toggleOtherProfileFollow,
                                    onSelectCategory = viewModel::selectOtherProfileCategory,
                                    onOpenConnections = viewModel::openOtherProfileConnections,
                                    onCloseConnections = viewModel::closeOtherProfileConnections,
                                    onToggleConnectionFollow = viewModel::toggleOtherConnectionFollow,
                                    onOpenUserProfile = viewModel::openUserProfile,
                                    onSetNickname = viewModel::setOtherUserNickname,
                                    onToggleBlock = viewModel::toggleOtherUserBlock,
                                    onToggleMute = viewModel::toggleOtherUserMute,
                                    onOpenReport = viewModel::openOtherReportSheet,
                                    onSelectReportCategory = viewModel::selectOtherReportCategory,
                                    onSelectReportSubReason = viewModel::selectOtherReportSubReason,
                                    onUpdateReportDetails = viewModel::updateOtherReportDetails,
                                    onBackReportStep = viewModel::backOtherReportStep,
                                    onSubmitReport = viewModel::submitOtherReport,
                                    onCloseReportSheet = viewModel::closeOtherReportSheet,
                                    onOpenItem = viewModel::openOtherProfileItem,
                                    onCloseItemViewer = viewModel::closeOtherProfileItemViewer,
                                    onTogglePostLike = viewModel::toggleOtherPostLike,
                                    onTogglePostSave = viewModel::toggleOtherPostSave,
                                    onShowToast = viewModel::showOtherProfileToast,
                                    onClearToast = viewModel::clearOtherProfileToast,
                                    onMessageClick = { viewModel.openDirectChat(topOther.userId) }
                                )
                            }

                            if (videoFeedState.hashtagDiscovery.isOpen) {
                                HashtagDiscoveryScreen(
                                    state = videoFeedState.hashtagDiscovery,
                                    feedController = viewModel.feedController,
                                    onClose = {
                                        viewModel.feedController.closeHashtagDiscovery()
                                        if (state.activeTab == HomeTab.FEEDS &&
                                            !videoFeedState.search.isOpen &&
                                            state.otherProfile.stack.isEmpty()
                                        ) {
                                            viewModel.feedController.playActiveFeedVideoIfAvailable()
                                        }
                                    }
                                )
                            }

                            if (videoFeedState.audioDiscovery.isOpen) {
                                AudioDiscoveryScreen(
                                    state = videoFeedState.audioDiscovery,
                                    feedController = viewModel.feedController,
                                    onClose = {
                                        viewModel.feedController.closeAudioDiscovery()
                                        if (state.activeTab == HomeTab.FEEDS &&
                                            !videoFeedState.search.isOpen &&
                                            state.otherProfile.stack.isEmpty()
                                        ) {
                                            viewModel.feedController.playActiveFeedVideoIfAvailable()
                                        }
                                    }
                                )
                            }

                            if (videoFeedState.modalPlayer.isOpen) {
                                FeedModalPlayerScreen(
                                    state = videoFeedState.modalPlayer,
                                    playbackState = feedPlaybackState,
                                    feedController = viewModel.feedController,
                                    viewerNicknames = state.otherProfile.viewerNicknames,
                                    onClose = { viewModel.feedController.closeModalFeedPlayer() }
                                )
                            }

                            if (state.isPrivacySettingsOpen) {
                                PrivacySettingsScreen(
                                    isDarkTheme = state.isDarkTheme,
                                    settings = state.privacySettings,
                                    toastMessage = state.privacyToastMessage,
                                    onBack = viewModel::closePrivacySettings,
                                    onUpdateScreenshot = { v ->
                                        viewModel.updatePrivacySetting(UpdatePrivacySettingsRequest(whoCanScreenshot = v))
                                    },
                                    onUpdateOnline = { v ->
                                        viewModel.updatePrivacySetting(UpdatePrivacySettingsRequest(onlineIndicators = v))
                                    },
                                    onUpdateTyping = { v ->
                                        viewModel.updatePrivacySetting(UpdatePrivacySettingsRequest(typingIndicators = v))
                                    },
                                    onUpdateReadReceipt = { v ->
                                        viewModel.updatePrivacySetting(UpdatePrivacySettingsRequest(readReceipts = v))
                                    },
                                    onUpdateForward = { v ->
                                        viewModel.updatePrivacySetting(UpdatePrivacySettingsRequest(forwardMessage = v))
                                    },
                                    onUpdateCopy = { v ->
                                        viewModel.updatePrivacySetting(UpdatePrivacySettingsRequest(copyMessages = v))
                                    },
                                    onUpdateSaveMedia = { v ->
                                        viewModel.updatePrivacySetting(UpdatePrivacySettingsRequest(saveMedia = v))
                                    },
                                    onUpdateMessageRequest = { v ->
                                        viewModel.updatePrivacySetting(UpdatePrivacySettingsRequest(messageRequest = v))
                                    },
                                    onUpdateCall = { v ->
                                        viewModel.updatePrivacySetting(UpdatePrivacySettingsRequest(callPermission = v))
                                    },
                                    onUpdateChangeThemePermission = { v ->
                                        viewModel.updatePrivacySetting(UpdatePrivacySettingsRequest(changeThemePermission = v))
                                    },
                                    onOpenThemeSelector = viewModel::openThemeSelector,
                                    onClearToast = viewModel::clearPrivacyToast
                                )
                            }

                            if (state.isThemeSelectorOpen) {
                                val ownerName = state.myProfile?.fullName
                                    ?.takeIf { it.isNotBlank() }
                                    ?: currentSession.displayName.ifBlank { "Telefam User" }
                                ThemeSelectorScreen(
                                    isDarkTheme = state.isDarkTheme,
                                    selectedThemeId = state.privacySettings.selectedThemeId,
                                    ownerDisplayName = ownerName,
                                    onToggleAppThemeMode = viewModel::toggleTheme,
                                    onSelectTheme = viewModel::selectChatTheme,
                                    onClose = viewModel::closeThemeSelector
                                )
                            }
                        }
                    }
                }
            }
        }
    }

    override fun onStart() {
        super.onStart()
        registerScreenCaptureDetection()
    }

    override fun onStop() {
        unregisterScreenCaptureDetection()
        super.onStop()
    }

    override fun onDestroy() {
        unregisterScreenCaptureDetection()
        screenCaptureCallback = null
        super.onDestroy()
    }

    private fun registerScreenCaptureDetection() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE ||
            screenCaptureCallbackRegistered
        ) return
        if (checkSelfPermission(Manifest.permission.DETECT_SCREEN_CAPTURE) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            Log.i(SCREEN_CAPTURE_TAG, "Screenshot callback not registered: permission unavailable")
            return
        }

        try {
            val callback = screenCaptureCallback as? Activity.ScreenCaptureCallback
                ?: Activity.ScreenCaptureCallback {
                    viewModel.flagScreenshotAttemptChat()
                }.also { screenCaptureCallback = it }
            registerScreenCaptureCallback(mainExecutor, callback)
            screenCaptureCallbackRegistered = true
        } catch (error: SecurityException) {
            screenCaptureCallbackRegistered = false
            Log.w(SCREEN_CAPTURE_TAG, "Android denied screenshot callback registration", error)
        } catch (error: IllegalStateException) {
            screenCaptureCallbackRegistered = false
            Log.w(SCREEN_CAPTURE_TAG, "Screenshot callback unavailable in this activity state", error)
        }
    }

    private fun unregisterScreenCaptureDetection() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE ||
            !screenCaptureCallbackRegistered
        ) return
        try {
            val callback = screenCaptureCallback as? Activity.ScreenCaptureCallback ?: return
            unregisterScreenCaptureCallback(callback)
        } catch (error: SecurityException) {
            Log.w(SCREEN_CAPTURE_TAG, "Android denied screenshot callback cleanup", error)
        } catch (error: IllegalArgumentException) {
            Log.w(SCREEN_CAPTURE_TAG, "Screenshot callback was already unregistered", error)
        } finally {
            screenCaptureCallbackRegistered = false
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleDeepLinkIntent(intent)
    }

    private fun handleDeepLinkIntent(intent: Intent?) {
        val convId = intent?.getStringExtra(TelefamNotificationHelper.EXTRA_CONVERSATION_ID)
        if (!convId.isNullOrBlank()) {
            viewModel.openConversationFromNotification(convId)
            return
        }
        val uri = intent?.data ?: return
        val token = uri.getQueryParameter("token") ?: return
        val email = uri.getQueryParameter("email")
        viewModel.verifyOtp(magicToken = token, emailFromLink = email)
    }

    private fun launchGoogleSignIn() {
        val clientId = BuildConfig.TELEFAM_GOOGLE_WEB_CLIENT_ID
        if (clientId.isBlank() || clientId == "YOUR_GOOGLE_WEB_CLIENT_ID") {
            viewModel.reportSanitizedError(getString(R.string.error_generic))
            return
        }

        lifecycleScope.launch {
            try {
                val cm = CredentialManager.create(this@MainActivity)
                val googleOption = GetSignInWithGoogleOption.Builder(clientId).build()
                val request = GetCredentialRequest.Builder()
                    .addCredentialOption(googleOption)
                    .build()
                val result = cm.getCredential(this@MainActivity, request)
                val cred = result.credential
                if (cred is CustomCredential &&
                    cred.type == GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL
                ) {
                    val tokenCred = GoogleIdTokenCredential.createFrom(cred.data)
                    viewModel.signInWithGoogleToken(tokenCred.idToken)
                } else {
                    viewModel.reportSanitizedError(getString(R.string.error_generic))
                }
            } catch (_: Exception) {
                viewModel.reportSanitizedError(getString(R.string.error_generic))
            }
        }
    }

    private companion object {
        const val SCREEN_CAPTURE_TAG = "TelefamScreenCapture"
    }
}
