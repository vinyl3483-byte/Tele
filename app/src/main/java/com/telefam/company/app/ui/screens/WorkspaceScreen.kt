package com.telefam.company.app.ui.screens

import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.itemsIndexed
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.ui.layout.ContentScale
import coil.compose.AsyncImage
import com.telefam.company.app.R
import com.telefam.company.app.data.ContactModel
import com.telefam.company.app.data.ConversationModel
import com.telefam.company.app.data.MessageModel
import com.telefam.company.app.feed.FeedFormatter
import com.telefam.company.app.feed.FeedPlaybackState
import com.telefam.company.app.network.AuthSessionDto
import com.telefam.company.app.network.MyProfileDto
import com.telefam.company.app.network.NotificationDto
import com.telefam.company.app.network.TelefamNetworkClient
import android.graphics.Bitmap
import android.net.Uri
import com.telefam.company.app.network.OwnerProfileItemDto
import com.telefam.company.app.ui.ContactFilter
import com.telefam.company.app.ui.FeedController
import com.telefam.company.app.ui.HomeTab
import com.telefam.company.app.ui.OwnerProfileTab
import com.telefam.company.app.ui.OwnerProfileUiState
import com.telefam.company.app.ui.VideoFeedUiState
import com.telefam.company.app.ui.components.swipeBackEdge
import com.telefam.company.app.ui.theme.ChatThemeWallpaperCanvas
import com.telefam.company.app.ui.theme.TelefamChatThemes
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.combinedClickable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Archive
import androidx.compose.material.icons.rounded.CheckBox
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Delete
import androidx.compose.material.icons.rounded.MarkChatRead
import androidx.compose.material.icons.rounded.MarkChatUnread
import androidx.compose.material.icons.rounded.NotificationsOff
import androidx.compose.material.icons.rounded.Palette
import androidx.compose.material.icons.rounded.PushPin
import androidx.compose.material3.Checkbox
import androidx.compose.material3.Icon
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.text.AnnotatedString
import com.telefam.company.app.network.PrivacySettingsDto
import com.telefam.company.app.network.StickerItemDto
import com.telefam.company.app.ui.ChatFeatureUiState
import com.telefam.company.app.ui.components.parseHexColorOrNull
import kotlinx.coroutines.flow.distinctUntilChanged
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

@Composable
fun WorkspaceScreen(
    session: AuthSessionDto,
    isDarkTheme: Boolean,
    activeTab: HomeTab,
    homeSearchQuery: String,
    conversations: List<ConversationModel>,
    selectedConversationId: String?,
    messages: List<MessageModel>,
    contacts: List<ContactModel>,
    contactFilter: ContactFilter,
    contactSearchQuery: String,
    isLoadingContacts: Boolean,
    hasMoreContacts: Boolean,
    contactsToastMessage: String?,
    myProfile: MyProfileDto?,
    ownerProfileState: OwnerProfileUiState,
    videoFeedState: VideoFeedUiState,
    feedPlaybackState: FeedPlaybackState,
    feedController: FeedController,
    notifications: List<NotificationDto>,
    onHomeSearchQueryChange: (String) -> Unit,
    onToggleTheme: () -> Unit,
    onSelectTab: (HomeTab) -> Unit,
    onSelectConversation: (String?) -> Unit,
    onCreateConversation: (String) -> Unit,
    onSendMessage: (String) -> Unit,
    onDeleteMessage: (String) -> Unit,
    onSelectContactFilter: (ContactFilter) -> Unit,
    onContactSearchQueryChange: (String) -> Unit,
    onToggleFollow: (ContactModel) -> Unit,
    onLoadMoreContacts: () -> Unit,
    onClearContactsToast: () -> Unit,
    onAvatarCropped: (Bitmap) -> Unit,
    onUploadBackgroundPhotos: (List<Uri>) -> Unit,
    onDeleteBackgroundPhoto: (String) -> Unit,
    onSelectOwnerCategory: (OwnerProfileTab) -> Unit,
    onRefreshOwnerProfile: () -> Unit,
    onOpenConnections: (String) -> Unit,
    onCloseConnections: () -> Unit,
    onToggleConnectionFollow: (ContactModel) -> Unit,
    onOpenOwnerItem: (OwnerProfileItemDto) -> Unit,
    onCloseOwnerItemViewer: () -> Unit,
    onToggleOwnerPostLike: (OwnerProfileItemDto) -> Unit,
    onToggleOwnerPostSave: (OwnerProfileItemDto) -> Unit,
    onToggleOwnerPostLock: (OwnerProfileItemDto) -> Unit,
    onShowOwnerToast: (String) -> Unit,
    onClearOwnerToast: () -> Unit,
    onOpenPost: () -> Unit,
    onOpenNotifications: () -> Unit,
    onMarkNotificationsRead: () -> Unit,
    onSyncNow: () -> Unit,
    onEditProfile: () -> Unit,
    onOpenPrivacySettings: () -> Unit = {},
    onSignOut: () -> Unit,
    onOpenUserProfile: (String) -> Unit = {},
    selectedChatThemeId: String = "classic_home",
    copyMessagesAllowed: Boolean = true,
    chatState: ChatFeatureUiState = ChatFeatureUiState(),
    privacySettings: PrivacySettingsDto = PrivacySettingsDto(),
    safetyNumber: String = "",
    onLoadOlderMessages: () -> Unit = {},
    onSendE2EEMessage: (String) -> Unit = onSendMessage,
    onSendSticker: (StickerItemDto) -> Unit = {},
    onTypingChanged: (Boolean) -> Unit = {},
    onSelectStickerTab: (String) -> Unit = {},
    onStickerSearchChange: (String) -> Unit = {},
    onLoadMoreStickers: () -> Unit = {},
    onToggleVoiceRecord: () -> Unit = {},
    onToggleVoicePreviewPlay: () -> Unit = {},
    onCancelVoiceRecord: () -> Unit = {},
    onToggleVoiceViewOnce: () -> Unit = {},
    onCycleVoiceViewOnceTimer: () -> Unit = {},
    onSendRecordedVoice: () -> Unit = {},
    onPlayVoiceMessage: (MessageModel) -> Unit = {},
    onConversationMemberAction: (String, String, Boolean) -> Unit = { _, _, _ -> },
    onToggleMarkConversation: (String) -> Unit = {},
    onClearMarkedConversations: () -> Unit = {},
    onBulkConversationAction: (String) -> Unit = {},
    onUpdateConversationTheme: (String, String, String) -> Unit = { _, _, _ -> },
    onLoadMediaLinksDocs: (String) -> Unit = {},
    onBlockUserInChat: (ConversationModel) -> Unit = {},
    onReportUserInChat: (String) -> Unit = {},
    onShowChatToast: (String) -> Unit = {},
    onClearChatToast: () -> Unit = {},
    onReplyToMessage: (MessageModel) -> Unit = {},
    onCancelReply: () -> Unit = {},
    onStartEditMessage: (MessageModel) -> Unit = {},
    onCancelEdit: () -> Unit = {},
    onToggleMessageReaction: (MessageModel, String) -> Unit = { _, _ -> },
    onPinOrUnpinMessage: (String, MessageModel?) -> Unit = { _, _ -> },
    onOpenForwardPicker: (MessageModel) -> Unit = {},
    onDismissForwardPicker: () -> Unit = {},
    onConfirmForward: (List<ConversationModel>) -> Unit = {},
    onDeleteMessageScoped: (MessageModel, String) -> Unit = { _, _ -> }
) {
    var showNewChatDialog by remember { mutableStateOf(false) }
    var showNotificationsDialog by remember { mutableStateOf(false) }
    var showMoreMenu by remember { mutableStateOf(false) }
    var isBottomBarVisible by remember { mutableStateOf(true) }
    val snackbarHostState = remember { SnackbarHostState() }

    LaunchedEffect(activeTab) {
        isBottomBarVisible = true
    }

    LaunchedEffect(contactsToastMessage) {
        if (!contactsToastMessage.isNullOrBlank()) {
            snackbarHostState.currentSnackbarData?.dismiss()
            snackbarHostState.showSnackbar(contactsToastMessage)
            onClearContactsToast()
        }
    }

    LaunchedEffect(ownerProfileState.toastMessage) {
        val msg = ownerProfileState.toastMessage
        if (!msg.isNullOrBlank()) {
            snackbarHostState.currentSnackbarData?.dismiss()
            snackbarHostState.showSnackbar(msg)
            onClearOwnerToast()
        }
    }

    LaunchedEffect(chatState.chatToastMessage) {
        val msg = chatState.chatToastMessage
        if (!msg.isNullOrBlank()) {
            snackbarHostState.currentSnackbarData?.dismiss()
            snackbarHostState.showSnackbar(msg)
            onClearChatToast()
        }
    }

    val filteredConversations = remember(conversations, homeSearchQuery) {
        val q = homeSearchQuery.trim().lowercase()
        if (q.isEmpty()) conversations else conversations.filter {
            it.title.lowercase().contains(q) ||
                it.peerFullName.lowercase().contains(q) ||
                it.peerUsername.lowercase().contains(q) ||
                it.lastMessagePreview.lowercase().contains(q)
        }
    }

    val unreadCount = remember(notifications) { notifications.count { !it.isRead } }

    val selectedConversation = remember(conversations, selectedConversationId) {
        conversations.firstOrNull { it.id == selectedConversationId }
    }

    val isImmersiveFeed = activeTab == HomeTab.FEEDS
    val isEdgeToEdgeProfile = activeTab == HomeTab.PROFILE
    BoxWithConstraints(modifier = Modifier.fillMaxSize()) {
        val isWide = maxWidth >= 600.dp
        val isFullScreenThread = !isWide && activeTab == HomeTab.CHATS && selectedConversation != null
        val rootModifier = Modifier
            .fillMaxSize()
            .background(
                when {
                    isImmersiveFeed -> Color.Black
                    isEdgeToEdgeProfile || isFullScreenThread -> MaterialTheme.colorScheme.background
                    else -> MaterialTheme.colorScheme.primary
                }
            )
            .let { m ->
                if (isImmersiveFeed || isEdgeToEdgeProfile || isFullScreenThread) m
                else m.windowInsetsPadding(WindowInsets.statusBars)
            }
            .windowInsetsPadding(WindowInsets.navigationBars)

        Box(modifier = rootModifier) {
            Box(modifier = Modifier.fillMaxSize()) {
                Column(modifier = Modifier.fillMaxSize()) {
                    when {
                        activeTab == HomeTab.FEEDS || activeTab == HomeTab.PROFILE || isFullScreenThread -> Unit
                        activeTab == HomeTab.CONTACTS -> {
                            ContactsTopBar(
                                isDarkTheme = isDarkTheme,
                                searchQuery = contactSearchQuery,
                                activeFilter = contactFilter,
                                onSearchQueryChange = onContactSearchQueryChange,
                                onSelectFilter = onSelectContactFilter,
                                onToggleTheme = onToggleTheme
                            )
                        }
                        else -> {
                            HomeTopBar(
                                isDarkTheme = isDarkTheme,
                                searchQuery = homeSearchQuery,
                                unreadCount = unreadCount,
                                showMoreMenu = showMoreMenu,
                                onSearchQueryChange = onHomeSearchQueryChange,
                                onToggleTheme = onToggleTheme,
                                onNotificationsClick = {
                                    onOpenNotifications()
                                    showNotificationsDialog = true
                                },
                                onMoreClick = { showMoreMenu = true },
                                onDismissMoreMenu = { showMoreMenu = false },
                                onSyncClick = {
                                    showMoreMenu = false
                                    onSyncNow()
                                },
                                onEditProfileClick = {
                                    showMoreMenu = false
                                    onEditProfile()
                                },
                                onPrivacySettingsClick = {
                                    showMoreMenu = false
                                    onOpenPrivacySettings()
                                },
                                onSignOutClick = {
                                    showMoreMenu = false
                                    onSignOut()
                                }
                            )
                        }
                    }

                    val bodyShape = if (activeTab == HomeTab.CONTACTS || isImmersiveFeed || isEdgeToEdgeProfile || isFullScreenThread) {
                        RoundedCornerShape(0.dp)
                    } else {
                        RoundedCornerShape(topStart = 24.dp, topEnd = 24.dp)
                    }

                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .fillMaxWidth()
                            .clip(bodyShape)
                            .background(if (isImmersiveFeed) Color.Black else MaterialTheme.colorScheme.background)
                    ) {
                        if (isWide) {
                            Row(modifier = Modifier.fillMaxSize()) {
                                HomeNavigationRail(
                                    isDarkTheme = isDarkTheme || isImmersiveFeed,
                                    activeTab = activeTab,
                                    onChatsClick = {
                                        onSelectTab(HomeTab.CHATS)
                                        onSelectConversation(null)
                                    },
                                    onContactsClick = { onSelectTab(HomeTab.CONTACTS) },
                                    onOpenPost = onOpenPost,
                                    onFeedsClick = { onSelectTab(HomeTab.FEEDS) },
                                    onProfileClick = { onSelectTab(HomeTab.PROFILE) }
                                )
                                HorizontalDivider(
                                    modifier = Modifier
                                        .width(1.dp)
                                        .fillMaxHeight(),
                                    color = if (isImmersiveFeed) Color(0xFF1F222A) else MaterialTheme.colorScheme.outlineVariant
                                )
                                when (activeTab) {
                                    HomeTab.CONTACTS -> {
                                        BackHandler { onSelectTab(HomeTab.CHATS) }
                                        ContactsScreenContent(
                                            modifier = Modifier
                                                .weight(1f)
                                                .fillMaxHeight(),
                                            isDarkTheme = isDarkTheme,
                                            contacts = contacts,
                                            activeFilter = contactFilter,
                                            isLoading = isLoadingContacts,
                                            hasMore = hasMoreContacts,
                                            onToggleFollow = onToggleFollow,
                                            onOpenProfile = { contact -> onOpenUserProfile(contact.userId) },
                                            onLoadMore = onLoadMoreContacts,
                                            onBottomBarVisibilityChange = { isBottomBarVisible = it }
                                        )
                                    }

                                    HomeTab.FEEDS -> {
                                        BackHandler { onSelectTab(HomeTab.CHATS) }
                                        FeedScreen(
                                            feedState = videoFeedState,
                                            playbackState = feedPlaybackState,
                                            feedController = feedController,
                                            bottomOverlayPadding = 8.dp,
                                            isActiveTab = true,
                                            modifier = Modifier
                                                .weight(1f)
                                                .fillMaxHeight()
                                        )
                                    }

                                    HomeTab.PROFILE -> {
                                        BackHandler { onSelectTab(HomeTab.CHATS) }
                                        OwnerProfileScreen(
                                            modifier = Modifier
                                                .weight(1f)
                                                .fillMaxHeight(),
                                            isDarkTheme = isDarkTheme,
                                            session = session,
                                            profile = myProfile,
                                            ownerState = ownerProfileState,
                                            bottomNavInsetPadding = 16.dp,
                                            onEditProfile = onEditProfile,
                                            onAvatarCropped = onAvatarCropped,
                                            onUploadBackgroundPhotos = onUploadBackgroundPhotos,
                                            onDeleteBackgroundPhoto = onDeleteBackgroundPhoto,
                                            onSelectCategory = onSelectOwnerCategory,
                                            onPullRefresh = onRefreshOwnerProfile,
                                            onOpenConnections = onOpenConnections,
                                            onCloseConnections = onCloseConnections,
                                            onToggleConnectionFollow = onToggleConnectionFollow,
                                            onOpenItem = onOpenOwnerItem,
                                            onCloseItemViewer = onCloseOwnerItemViewer,
                                            onTogglePostLike = onToggleOwnerPostLike,
                                            onTogglePostSave = onToggleOwnerPostSave,
                                            onTogglePostLock = onToggleOwnerPostLock,
                                            onShowToast = onShowOwnerToast,
                                            onBottomBarVisibilityChange = { isBottomBarVisible = it },
                                            onOpenUserProfile = onOpenUserProfile
                                        )
                                    }

                                    HomeTab.CHATS -> {
                                        if (filteredConversations.isEmpty()) {
                                            EmptyHomeConversations(
                                                modifier = Modifier
                                                    .weight(1f)
                                                    .fillMaxHeight(),
                                                onStartChat = { showNewChatDialog = true }
                                            )
                                        } else {
                                            ConversationListPane(
                                                modifier = Modifier
                                                    .width(340.dp)
                                                    .fillMaxHeight(),
                                                conversations = filteredConversations,
                                                currentUserId = session.userId,
                                                selectedId = selectedConversationId,
                                                isDarkTheme = isDarkTheme,
                                                chatState = chatState,
                                                privacySettings = privacySettings,
                                                onSelectConversation = { onSelectConversation(it) },
                                                onNewChatClick = { showNewChatDialog = true },
                                                onRefresh = onSyncNow,
                                                onMemberAction = onConversationMemberAction,
                                                onToggleMark = onToggleMarkConversation,
                                                onClearMarked = onClearMarkedConversations,
                                                onBulkAction = onBulkConversationAction,
                                                onUpdateTheme = onUpdateConversationTheme,
                                                onShowToast = onShowChatToast,
                                                onBottomBarVisibilityChange = { isBottomBarVisible = it }
                                            )
                                            HorizontalDivider(
                                                modifier = Modifier
                                                    .width(1.dp)
                                                    .fillMaxHeight(),
                                                color = MaterialTheme.colorScheme.outlineVariant
                                            )
                                            Box(
                                                modifier = Modifier
                                                    .weight(1f)
                                                    .fillMaxHeight()
                                            ) {
                                                if (selectedConversation != null) {
                                                    ChatThreadScreen(
                                                        conversation = selectedConversation,
                                                        currentUserId = session.userId,
                                                        messages = messages,
                                                        chatState = chatState,
                                                        privacySettings = privacySettings,
                                                        isDarkTheme = isDarkTheme,
                                                        defaultThemeId = selectedChatThemeId,
                                                        safetyNumber = safetyNumber,
                                                        showBackButton = false,
                                                        onBack = { onSelectConversation(null) },
                                                        onOpenPeerProfile = onOpenUserProfile,
                                                        onLoadOlderMessages = onLoadOlderMessages,
                                                        onSendMessage = onSendE2EEMessage,
                                                        onSendSticker = onSendSticker,
                                                        onDeleteMessage = onDeleteMessage,
                                                        onTypingChanged = onTypingChanged,
                                                        onSelectStickerTab = onSelectStickerTab,
                                                        onStickerSearchChange = onStickerSearchChange,
                                                        onLoadMoreStickers = onLoadMoreStickers,
                                                        onToggleVoiceRecord = onToggleVoiceRecord,
                                                        onToggleVoicePreviewPlay = onToggleVoicePreviewPlay,
                                                        onCancelVoiceRecord = onCancelVoiceRecord,
                                                        onToggleVoiceViewOnce = onToggleVoiceViewOnce,
                                                        onCycleVoiceViewOnceTimer = onCycleVoiceViewOnceTimer,
                                                        onSendRecordedVoice = onSendRecordedVoice,
                                                        onPlayVoiceMessage = onPlayVoiceMessage,
                                                        onUpdateConversationTheme = { th, hex ->
                                                            onUpdateConversationTheme(selectedConversation.id, th, hex)
                                                        },
                                                        onLoadMediaLinksDocs = onLoadMediaLinksDocs,
                                                        onBlockToggle = onBlockUserInChat,
                                                        onReportPeer = onReportUserInChat,
                                                        onShowToast = onShowChatToast,
                                                        conversations = conversations,
                                                        onReplyToMessage = onReplyToMessage,
                                                        onCancelReply = onCancelReply,
                                                        onStartEditMessage = onStartEditMessage,
                                                        onCancelEdit = onCancelEdit,
                                                        onToggleReaction = onToggleMessageReaction,
                                                        onPinOrUnpinMessage = onPinOrUnpinMessage,
                                                        onOpenForwardPicker = onOpenForwardPicker,
                                                        onDismissForwardPicker = onDismissForwardPicker,
                                                        onConfirmForward = onConfirmForward,
                                                        onDeleteMessageScoped = onDeleteMessageScoped
                                                    )
                                                } else {
                                                    EmptyHomeConversations(
                                                        modifier = Modifier.fillMaxSize(),
                                                        onStartChat = { showNewChatDialog = true }
                                                    )
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        } else {
                            when (activeTab) {
                                HomeTab.CONTACTS -> {
                                    BackHandler { onSelectTab(HomeTab.CHATS) }
                                    ContactsScreenContent(
                                        modifier = Modifier
                                            .fillMaxSize()
                                            .swipeBackEdge { onSelectTab(HomeTab.CHATS) },
                                        isDarkTheme = isDarkTheme,
                                        contacts = contacts,
                                        activeFilter = contactFilter,
                                        isLoading = isLoadingContacts,
                                        hasMore = hasMoreContacts,
                                        onToggleFollow = onToggleFollow,
                                        onOpenProfile = { contact -> onOpenUserProfile(contact.userId) },
                                        onLoadMore = onLoadMoreContacts,
                                        onBottomBarVisibilityChange = { isBottomBarVisible = it }
                                    )
                                }

                                HomeTab.FEEDS -> {
                                    BackHandler { onSelectTab(HomeTab.CHATS) }
                                    FeedScreen(
                                        feedState = videoFeedState,
                                        playbackState = feedPlaybackState,
                                        feedController = feedController,
                                        bottomOverlayPadding = 66.dp,
                                        isActiveTab = true,
                                        modifier = Modifier.fillMaxSize()
                                    )
                                }

                                HomeTab.PROFILE -> {
                                    BackHandler { onSelectTab(HomeTab.CHATS) }
                                    OwnerProfileScreen(
                                        modifier = Modifier
                                            .fillMaxSize()
                                            .swipeBackEdge { onSelectTab(HomeTab.CHATS) },
                                        isDarkTheme = isDarkTheme,
                                        session = session,
                                        profile = myProfile,
                                        ownerState = ownerProfileState,
                                        bottomNavInsetPadding = 74.dp,
                                        onEditProfile = onEditProfile,
                                        onAvatarCropped = onAvatarCropped,
                                        onUploadBackgroundPhotos = onUploadBackgroundPhotos,
                                        onDeleteBackgroundPhoto = onDeleteBackgroundPhoto,
                                        onSelectCategory = onSelectOwnerCategory,
                                        onPullRefresh = onRefreshOwnerProfile,
                                        onOpenConnections = onOpenConnections,
                                        onCloseConnections = onCloseConnections,
                                        onToggleConnectionFollow = onToggleConnectionFollow,
                                        onOpenItem = onOpenOwnerItem,
                                        onCloseItemViewer = onCloseOwnerItemViewer,
                                        onTogglePostLike = onToggleOwnerPostLike,
                                        onTogglePostSave = onToggleOwnerPostSave,
                                        onTogglePostLock = onToggleOwnerPostLock,
                                        onShowToast = onShowOwnerToast,
                                        onBottomBarVisibilityChange = { isBottomBarVisible = it },
                                        onOpenUserProfile = onOpenUserProfile
                                    )
                                }

                                HomeTab.CHATS -> {
                                    if (selectedConversation != null) {
                                        ChatThreadScreen(
                                            conversation = selectedConversation,
                                            currentUserId = session.userId,
                                            messages = messages,
                                            chatState = chatState,
                                            privacySettings = privacySettings,
                                            isDarkTheme = isDarkTheme,
                                            defaultThemeId = selectedChatThemeId,
                                            safetyNumber = safetyNumber,
                                            showBackButton = true,
                                            onBack = { onSelectConversation(null) },
                                            onOpenPeerProfile = onOpenUserProfile,
                                            onLoadOlderMessages = onLoadOlderMessages,
                                            onSendMessage = onSendE2EEMessage,
                                            onSendSticker = onSendSticker,
                                            onDeleteMessage = onDeleteMessage,
                                            onTypingChanged = onTypingChanged,
                                            onSelectStickerTab = onSelectStickerTab,
                                            onStickerSearchChange = onStickerSearchChange,
                                            onLoadMoreStickers = onLoadMoreStickers,
                                            onToggleVoiceRecord = onToggleVoiceRecord,
                                            onToggleVoicePreviewPlay = onToggleVoicePreviewPlay,
                                            onCancelVoiceRecord = onCancelVoiceRecord,
                                            onToggleVoiceViewOnce = onToggleVoiceViewOnce,
                                            onCycleVoiceViewOnceTimer = onCycleVoiceViewOnceTimer,
                                            onSendRecordedVoice = onSendRecordedVoice,
                                            onPlayVoiceMessage = onPlayVoiceMessage,
                                            onUpdateConversationTheme = { th, hex ->
                                                onUpdateConversationTheme(selectedConversation.id, th, hex)
                                            },
                                            onLoadMediaLinksDocs = onLoadMediaLinksDocs,
                                            onBlockToggle = onBlockUserInChat,
                                            onReportPeer = onReportUserInChat,
                                            onShowToast = onShowChatToast,
                                            conversations = conversations,
                                            onReplyToMessage = onReplyToMessage,
                                            onCancelReply = onCancelReply,
                                            onStartEditMessage = onStartEditMessage,
                                            onCancelEdit = onCancelEdit,
                                            onToggleReaction = onToggleMessageReaction,
                                            onPinOrUnpinMessage = onPinOrUnpinMessage,
                                            onOpenForwardPicker = onOpenForwardPicker,
                                            onDismissForwardPicker = onDismissForwardPicker,
                                            onConfirmForward = onConfirmForward,
                                            onDeleteMessageScoped = onDeleteMessageScoped
                                        )
                                    } else if (filteredConversations.isEmpty()) {
                                        EmptyHomeConversations(
                                            modifier = Modifier.fillMaxSize(),
                                            onStartChat = { showNewChatDialog = true }
                                        )
                                    } else {
                                        ConversationListPane(
                                            modifier = Modifier.fillMaxSize(),
                                            conversations = filteredConversations,
                                            currentUserId = session.userId,
                                            selectedId = selectedConversationId,
                                            isDarkTheme = isDarkTheme,
                                            chatState = chatState,
                                            privacySettings = privacySettings,
                                            onSelectConversation = { onSelectConversation(it) },
                                            onNewChatClick = { showNewChatDialog = true },
                                            onRefresh = onSyncNow,
                                            onMemberAction = onConversationMemberAction,
                                            onToggleMark = onToggleMarkConversation,
                                            onClearMarked = onClearMarkedConversations,
                                            onBulkAction = onBulkConversationAction,
                                            onUpdateTheme = onUpdateConversationTheme,
                                            onShowToast = onShowChatToast,
                                            onBottomBarVisibilityChange = { isBottomBarVisible = it }
                                        )
                                    }
                                }
                            }
                        }
                    }
                }

                val shouldShowBottomNav = !isWide &&
                    (activeTab != HomeTab.CHATS || selectedConversation == null) &&
                    isBottomBarVisible

                AnimatedVisibility(
                    visible = shouldShowBottomNav,
                    enter = slideInVertically(initialOffsetY = { it }) + fadeIn(),
                    exit = slideOutVertically(targetOffsetY = { it }) + fadeOut(),
                    modifier = Modifier.align(Alignment.BottomCenter)
                ) {
                    HomeBottomNavBar(
                        isDarkTheme = isDarkTheme || isImmersiveFeed,
                        activeTab = activeTab,
                        onChatsClick = { onSelectTab(HomeTab.CHATS) },
                        onContactsClick = { onSelectTab(HomeTab.CONTACTS) },
                        onOpenPost = onOpenPost,
                        onFeedsClick = { onSelectTab(HomeTab.FEEDS) },
                        onProfileClick = { onSelectTab(HomeTab.PROFILE) }
                    )
                }
            }
        }

        SnackbarHost(
            hostState = snackbarHostState,
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .padding(bottom = 78.dp, start = 16.dp, end = 16.dp)
        )
    }

    if (showNewChatDialog) {
        var titleDraft by remember { mutableStateOf("") }
        AlertDialog(
            onDismissRequest = { showNewChatDialog = false },
            title = { Text(stringResource(id = R.string.home_start_chat)) },
            text = {
                OutlinedTextField(
                    value = titleDraft,
                    onValueChange = { titleDraft = it },
                    singleLine = true,
                    placeholder = { Text("Recipient name or email") },
                    modifier = Modifier
                        .fillMaxWidth()
                        .testTag("new_chat_title_input")
                )
            },
            confirmButton = {
                Button(
                    onClick = {
                        onCreateConversation(titleDraft)
                        showNewChatDialog = false
                    },
                    colors = ButtonDefaults.buttonColors(
                        containerColor = MaterialTheme.colorScheme.primary
                    ),
                    modifier = Modifier.testTag("confirm_new_chat_button")
                ) {
                    Text("Create")
                }
            },
            dismissButton = {
                TextButton(onClick = { showNewChatDialog = false }) {
                    Text("Cancel")
                }
            }
        )
    }

    if (showNotificationsDialog) {
        AlertDialog(
            onDismissRequest = { showNotificationsDialog = false },
            title = { Text(stringResource(id = R.string.notifications_title)) },
            text = {
                if (notifications.isEmpty()) {
                    Text(
                        text = stringResource(id = R.string.notifications_empty),
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                } else {
                    LazyColumn(
                        modifier = Modifier
                            .fillMaxWidth()
                            .heightIn(max = 320.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        items(notifications, key = { it.id }) { item ->
                            Surface(
                                shape = RoundedCornerShape(12.dp),
                                color = if (item.isRead) MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.4f)
                                else MaterialTheme.colorScheme.primary.copy(alpha = 0.12f)
                            ) {
                                Column(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .padding(12.dp)
                                ) {
                                    Text(
                                        text = item.actorName.ifBlank { "Telefam" },
                                        style = MaterialTheme.typography.labelLarge,
                                        color = MaterialTheme.colorScheme.onSurface
                                    )
                                    Spacer(modifier = Modifier.height(2.dp))
                                    Text(
                                        text = item.message,
                                        style = MaterialTheme.typography.bodySmall,
                                        color = MaterialTheme.colorScheme.onSurfaceVariant
                                    )
                                }
                            }
                        }
                    }
                }
            },
            confirmButton = {
                if (unreadCount > 0) {
                    TextButton(onClick = {
                        onMarkNotificationsRead()
                        showNotificationsDialog = false
                    }) {
                        Text(stringResource(id = R.string.notifications_mark_read))
                    }
                }
            },
            dismissButton = {
                TextButton(onClick = { showNotificationsDialog = false }) {
                    Text(stringResource(id = R.string.post_done))
                }
            }
        )
    }
}

@Composable
private fun HomeTopBar(
    isDarkTheme: Boolean,
    searchQuery: String,
    unreadCount: Int,
    showMoreMenu: Boolean,
    onSearchQueryChange: (String) -> Unit,
    onToggleTheme: () -> Unit,
    onNotificationsClick: () -> Unit,
    onMoreClick: () -> Unit,
    onDismissMoreMenu: () -> Unit,
    onSyncClick: () -> Unit,
    onEditProfileClick: () -> Unit,
    onPrivacySettingsClick: () -> Unit,
    onSignOutClick: () -> Unit
) {
    val pillBg = if (isDarkTheme) Color(0xFF1E1F24) else Color(0xFFA60B0B)
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 14.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        Row(
            modifier = Modifier
                .weight(1f)
                .height(46.dp)
                .clip(RoundedCornerShape(23.dp))
                .background(pillBg)
                .border(1.dp, Color.White.copy(alpha = 0.08f), RoundedCornerShape(23.dp))
                .padding(horizontal = 14.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Image(
                painter = painterResource(id = R.drawable.ic_search),
                contentDescription = null,
                colorFilter = ColorFilter.tint(Color.White.copy(alpha = 0.72f)),
                modifier = Modifier.size(18.dp)
            )
            Spacer(modifier = Modifier.width(8.dp))
            Box(
                modifier = Modifier.weight(1f),
                contentAlignment = Alignment.CenterStart
            ) {
                if (searchQuery.isEmpty()) {
                    Text(
                        text = stringResource(id = R.string.home_search_hint),
                        style = MaterialTheme.typography.bodyMedium,
                        color = Color.White.copy(alpha = 0.75f),
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
                BasicTextField(
                    value = searchQuery,
                    onValueChange = onSearchQueryChange,
                    singleLine = true,
                    textStyle = MaterialTheme.typography.bodyMedium.copy(color = Color.White),
                    cursorBrush = SolidColor(Color.White),
                    modifier = Modifier
                        .fillMaxWidth()
                        .testTag("home_search_input")
                )
            }
            if (searchQuery.isNotEmpty()) {
                Image(
                    painter = painterResource(id = R.drawable.ic_close_white),
                    contentDescription = "Clear",
                    modifier = Modifier
                        .size(16.dp)
                        .clickable { onSearchQueryChange("") }
                )
            }
        }

        Box(
            modifier = Modifier
                .heightIn(min = 48.dp)
                .clip(RoundedCornerShape(24.dp))
                .clickable(onClick = onToggleTheme)
                .testTag("theme_toggle_button"),
            contentAlignment = Alignment.Center
        ) {
            Row(
                modifier = Modifier
                    .height(38.dp)
                    .clip(RoundedCornerShape(19.dp))
                    .background(pillBg)
                    .border(1.dp, Color.White.copy(alpha = 0.12f), RoundedCornerShape(19.dp))
                    .padding(horizontal = 13.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                Image(
                    painter = painterResource(id = if (isDarkTheme) R.drawable.ic_moon else R.drawable.ic_sun),
                    contentDescription = null,
                    modifier = Modifier.size(15.dp)
                )
                Text(
                    text = if (isDarkTheme) stringResource(id = R.string.home_theme_dark)
                    else stringResource(id = R.string.home_theme_light),
                    style = MaterialTheme.typography.labelLarge.copy(fontSize = 12.sp),
                    color = Color.White
                )
            }
        }

        Box(contentAlignment = Alignment.TopEnd) {
            IconButton(
                onClick = onNotificationsClick,
                modifier = Modifier
                    .size(48.dp)
                    .testTag("notifications_button")
            ) {
                Image(
                    painter = painterResource(id = R.drawable.ic_bell),
                    contentDescription = "Notifications",
                    modifier = Modifier.size(22.dp)
                )
            }
            if (unreadCount > 0) {
                Box(
                    modifier = Modifier
                        .padding(top = 10.dp, end = 10.dp)
                        .size(9.dp)
                        .clip(CircleShape)
                        .background(Color.White)
                )
            }
        }

        Box {
            IconButton(
                onClick = onMoreClick,
                modifier = Modifier
                    .size(48.dp)
                    .testTag("more_options_button")
            ) {
                Image(
                    painter = painterResource(id = R.drawable.ic_more_vert),
                    contentDescription = "More options",
                    modifier = Modifier.size(22.dp)
                )
            }
            DropdownMenu(
                expanded = showMoreMenu,
                onDismissRequest = onDismissMoreMenu
            ) {
                DropdownMenuItem(
                    text = { Text(stringResource(id = R.string.action_sync)) },
                    leadingIcon = {
                        Image(
                            painter = painterResource(id = R.drawable.ic_sync),
                            contentDescription = null,
                            colorFilter = ColorFilter.tint(MaterialTheme.colorScheme.onSurface),
                            modifier = Modifier.size(18.dp)
                        )
                    },
                    onClick = onSyncClick
                )
                DropdownMenuItem(
                    text = { Text(stringResource(id = R.string.action_edit_profile)) },
                    leadingIcon = {
                        Image(
                            painter = painterResource(id = R.drawable.ic_nav_profile),
                            contentDescription = null,
                            colorFilter = ColorFilter.tint(MaterialTheme.colorScheme.onSurface),
                            modifier = Modifier.size(18.dp)
                        )
                    },
                    onClick = onEditProfileClick
                )
                DropdownMenuItem(
                    text = { Text(stringResource(id = R.string.action_privacy_settings)) },
                    leadingIcon = {
                        Box(
                            modifier = Modifier
                                .size(18.dp)
                                .clip(CircleShape)
                                .background(MaterialTheme.colorScheme.primary.copy(alpha = 0.14f)),
                            contentAlignment = Alignment.Center
                        ) {
                            Text("🔒", fontSize = 11.sp)
                        }
                    },
                    modifier = Modifier.testTag("menu_privacy_settings"),
                    onClick = onPrivacySettingsClick
                )
                DropdownMenuItem(
                    text = { Text(stringResource(id = R.string.action_sign_out), color = MaterialTheme.colorScheme.primary) },
                    leadingIcon = {
                        Image(
                            painter = painterResource(id = R.drawable.ic_sign_out),
                            contentDescription = null,
                            colorFilter = ColorFilter.tint(MaterialTheme.colorScheme.primary),
                            modifier = Modifier.size(18.dp)
                        )
                    },
                    onClick = onSignOutClick
                )
            }
        }
    }
}

@Composable
private fun EmptyHomeConversations(
    modifier: Modifier,
    onStartChat: () -> Unit
) {
    Box(
        modifier = modifier.padding(horizontal = 32.dp),
        contentAlignment = Alignment.Center
    ) {
        Column(
            modifier = Modifier.widthIn(max = 360.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Box(
                modifier = Modifier
                    .size(72.dp)
                    .clip(CircleShape)
                    .background(MaterialTheme.colorScheme.primary.copy(alpha = 0.14f)),
                contentAlignment = Alignment.Center
            ) {
                Image(
                    painter = painterResource(id = R.drawable.ic_chat_bubbles_red),
                    contentDescription = null,
                    modifier = Modifier.size(32.dp)
                )
            }
            Spacer(modifier = Modifier.height(18.dp))
            Text(
                text = stringResource(id = R.string.home_empty_title),
                style = MaterialTheme.typography.titleLarge,
                color = MaterialTheme.colorScheme.onBackground,
                textAlign = TextAlign.Center
            )
            Spacer(modifier = Modifier.height(8.dp))
            Text(
                text = stringResource(id = R.string.home_empty_subtitle),
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                textAlign = TextAlign.Center
            )
            Spacer(modifier = Modifier.height(22.dp))
            Button(
                onClick = onStartChat,
                shape = RoundedCornerShape(24.dp),
                colors = ButtonDefaults.buttonColors(
                    containerColor = MaterialTheme.colorScheme.primary,
                    contentColor = Color.White
                ),
                contentPadding = PaddingValues(horizontal = 24.dp, vertical = 12.dp),
                modifier = Modifier
                    .height(48.dp)
                    .testTag("start_chat_button")
            ) {
                Image(
                    painter = painterResource(id = R.drawable.ic_chat_plus_white),
                    contentDescription = null,
                    modifier = Modifier.size(18.dp)
                )
                Spacer(modifier = Modifier.width(8.dp))
                Text(
                    text = stringResource(id = R.string.home_start_chat),
                    style = MaterialTheme.typography.labelLarge
                )
            }
        }
    }
}

@Composable
private fun HomeBottomNavBar(
    isDarkTheme: Boolean,
    activeTab: HomeTab,
    onChatsClick: () -> Unit,
    onContactsClick: () -> Unit,
    onOpenPost: () -> Unit,
    onFeedsClick: () -> Unit,
    onProfileClick: () -> Unit
) {
    val barBg = if (isDarkTheme) Color(0xFF16181C) else Color.White
    val inactiveTint = MaterialTheme.colorScheme.onSurfaceVariant
    val activeColor = MaterialTheme.colorScheme.primary
    val chatsActive = activeTab == HomeTab.CHATS
    val contactsActive = activeTab == HomeTab.CONTACTS
    val feedsActive = activeTab == HomeTab.FEEDS
    val profileActive = activeTab == HomeTab.PROFILE

    Surface(
        color = barBg,
        shadowElevation = 6.dp
    ) {
        Column(modifier = Modifier.fillMaxWidth()) {
            HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(66.dp)
                    .padding(horizontal = 6.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceEvenly
            ) {
                BottomNavItem(
                    iconRes = if (chatsActive) R.drawable.ic_nav_chats else R.drawable.ic_nav_chats_outline,
                    label = stringResource(id = R.string.nav_chats),
                    tint = if (chatsActive) activeColor else inactiveTint,
                    isActive = chatsActive,
                    useIconTint = true,
                    onClick = onChatsClick,
                    modifier = Modifier
                        .weight(1f)
                        .testTag("nav_chats_tab")
                )
                BottomNavItem(
                    iconRes = if (contactsActive) R.drawable.ic_nav_contacts_active else R.drawable.ic_nav_contacts,
                    label = stringResource(id = R.string.nav_contacts),
                    tint = if (contactsActive) activeColor else inactiveTint,
                    isActive = contactsActive,
                    useIconTint = true,
                    onClick = onContactsClick,
                    modifier = Modifier
                        .weight(1f)
                        .testTag("nav_contacts_tab")
                )
                Column(
                    modifier = Modifier
                        .weight(1f)
                        .clickable(onClick = onOpenPost)
                        .testTag("nav_post_tab"),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.Center
                ) {
                    Box(
                        modifier = Modifier
                            .offset(y = (-4).dp)
                            .size(40.dp)
                            .clip(CircleShape)
                            .background(activeColor),
                        contentAlignment = Alignment.Center
                    ) {
                        Image(
                            painter = painterResource(id = R.drawable.ic_add),
                            contentDescription = stringResource(id = R.string.nav_post),
                            modifier = Modifier.size(20.dp)
                        )
                    }
                    Text(
                        text = stringResource(id = R.string.nav_post),
                        style = MaterialTheme.typography.labelSmall,
                        color = inactiveTint
                    )
                }
                BottomNavItem(
                    iconRes = R.drawable.ic_nav_feeds,
                    label = stringResource(id = R.string.nav_feeds),
                    tint = if (feedsActive) activeColor else inactiveTint,
                    isActive = feedsActive,
                    useIconTint = true,
                    onClick = onFeedsClick,
                    modifier = Modifier
                        .weight(1f)
                        .testTag("nav_feeds_tab")
                )
                BottomNavItem(
                    iconRes = R.drawable.ic_nav_profile,
                    label = stringResource(id = R.string.nav_profile),
                    tint = if (profileActive) activeColor else inactiveTint,
                    isActive = profileActive,
                    useIconTint = true,
                    onClick = onProfileClick,
                    modifier = Modifier
                        .weight(1f)
                        .testTag("nav_profile_tab")
                )
            }
        }
    }
}

@Composable
private fun BottomNavItem(
    iconRes: Int,
    label: String,
    tint: Color,
    isActive: Boolean,
    useIconTint: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    Column(
        modifier = modifier
            .height(54.dp)
            .clickable(onClick = onClick),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center
    ) {
        Image(
            painter = painterResource(id = iconRes),
            contentDescription = label,
            colorFilter = if (useIconTint) ColorFilter.tint(tint) else null,
            modifier = Modifier.size(22.dp)
        )
        Spacer(modifier = Modifier.height(3.dp))
        Text(
            text = label,
            style = MaterialTheme.typography.labelSmall.copy(
                fontWeight = if (isActive) FontWeight.SemiBold else FontWeight.Normal
            ),
            color = tint
        )
    }
}

@Composable
private fun HomeNavigationRail(
    isDarkTheme: Boolean,
    activeTab: HomeTab,
    onChatsClick: () -> Unit,
    onContactsClick: () -> Unit,
    onOpenPost: () -> Unit,
    onFeedsClick: () -> Unit,
    onProfileClick: () -> Unit
) {
    val railBg = if (isDarkTheme) Color(0xFF16181C) else MaterialTheme.colorScheme.surfaceVariant
    val inactiveTint = MaterialTheme.colorScheme.onSurfaceVariant
    val activeColor = MaterialTheme.colorScheme.primary
    val chatsActive = activeTab == HomeTab.CHATS
    val contactsActive = activeTab == HomeTab.CONTACTS
    val feedsActive = activeTab == HomeTab.FEEDS
    val profileActive = activeTab == HomeTab.PROFILE

    Column(
        modifier = Modifier
            .width(84.dp)
            .fillMaxHeight()
            .background(railBg)
            .padding(vertical = 18.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(18.dp)
    ) {
        BottomNavItem(
            iconRes = if (chatsActive) R.drawable.ic_nav_chats else R.drawable.ic_nav_chats_outline,
            label = stringResource(id = R.string.nav_chats),
            tint = if (chatsActive) activeColor else inactiveTint,
            isActive = chatsActive,
            useIconTint = true,
            onClick = onChatsClick,
            modifier = Modifier.testTag("rail_chats_tab")
        )
        BottomNavItem(
            iconRes = if (contactsActive) R.drawable.ic_nav_contacts_active else R.drawable.ic_nav_contacts,
            label = stringResource(id = R.string.nav_contacts),
            tint = if (contactsActive) activeColor else inactiveTint,
            isActive = contactsActive,
            useIconTint = true,
            onClick = onContactsClick,
            modifier = Modifier.testTag("rail_contacts_tab")
        )
        Box(
            modifier = Modifier
                .size(48.dp)
                .clip(CircleShape)
                .background(activeColor)
                .clickable(onClick = onOpenPost)
                .testTag("rail_post_tab"),
            contentAlignment = Alignment.Center
        ) {
            Image(
                painter = painterResource(id = R.drawable.ic_add),
                contentDescription = stringResource(id = R.string.nav_post),
                modifier = Modifier.size(20.dp)
            )
        }
        BottomNavItem(
            iconRes = R.drawable.ic_nav_feeds,
            label = stringResource(id = R.string.nav_feeds),
            tint = if (feedsActive) activeColor else inactiveTint,
            isActive = feedsActive,
            useIconTint = true,
            onClick = onFeedsClick,
            modifier = Modifier.testTag("rail_feeds_tab")
        )
        BottomNavItem(
            iconRes = R.drawable.ic_nav_profile,
            label = stringResource(id = R.string.nav_profile),
            tint = if (profileActive) activeColor else inactiveTint,
            isActive = profileActive,
            useIconTint = true,
            onClick = onProfileClick,
            modifier = Modifier.testTag("rail_profile_tab")
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class, ExperimentalFoundationApi::class)
@Composable
private fun ConversationListPane(
    modifier: Modifier,
    conversations: List<ConversationModel>,
    currentUserId: String,
    selectedId: String?,
    isDarkTheme: Boolean,
    chatState: ChatFeatureUiState,
    privacySettings: PrivacySettingsDto,
    onSelectConversation: (String) -> Unit,
    onNewChatClick: () -> Unit,
    onRefresh: () -> Unit,
    onMemberAction: (String, String, Boolean) -> Unit,
    onToggleMark: (String) -> Unit,
    onClearMarked: () -> Unit,
    onBulkAction: (String) -> Unit,
    onUpdateTheme: (String, String, String) -> Unit,
    onShowToast: (String) -> Unit,
    onBottomBarVisibilityChange: (Boolean) -> Unit
) {
    val listState = rememberLazyListState()
    var prevIndex by remember { mutableIntStateOf(0) }
    var prevOffset by remember { mutableIntStateOf(0) }
    var isRefreshing by remember { mutableStateOf(false) }
    var menuConversationId by remember { mutableStateOf<String?>(null) }
    var themePickerConversation by remember { mutableStateOf<ConversationModel?>(null) }
    val markModeActive = chatState.selectedConversationIds.isNotEmpty()

    LaunchedEffect(listState) {
        snapshotFlow {
            Triple(
                listState.isScrollInProgress,
                listState.firstVisibleItemIndex,
                listState.firstVisibleItemScrollOffset
            )
        }.distinctUntilChanged().collect { (scrolling, index, offset) ->
            if (!scrolling) {
                onBottomBarVisibilityChange(true)
            } else {
                val movingDown = index > prevIndex || (index == prevIndex && offset > prevOffset + 6)
                val movingUp = index < prevIndex || (index == prevIndex && offset < prevOffset - 6)
                if (movingDown) onBottomBarVisibilityChange(false)
                else if (movingUp) onBottomBarVisibilityChange(true)
            }
            prevIndex = index
            prevOffset = offset
        }
    }

    Box(modifier = modifier.background(MaterialTheme.colorScheme.background)) {
        Column(modifier = Modifier.fillMaxSize()) {
            AnimatedVisibility(visible = markModeActive) {
                Surface(
                    color = MaterialTheme.colorScheme.primaryContainer,
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 14.dp, vertical = 8.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            IconButton(
                                onClick = onClearMarked,
                                modifier = Modifier.size(40.dp)
                            ) {
                                Icon(Icons.Rounded.Close, contentDescription = "Cancel mark")
                            }
                            Text(
                                text = "${chatState.selectedConversationIds.size} selected",
                                style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.Bold)
                            )
                        }
                        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                            IconButton(
                                onClick = { onBulkAction("archive") },
                                modifier = Modifier
                                    .size(44.dp)
                                    .testTag("home_bulk_archive_button")
                            ) {
                                Icon(
                                    imageVector = Icons.Rounded.Archive,
                                    contentDescription = stringResource(id = R.string.chat_home_archive)
                                )
                            }
                            IconButton(
                                onClick = { onBulkAction("delete") },
                                modifier = Modifier
                                    .size(44.dp)
                                    .testTag("home_bulk_delete_button")
                            ) {
                                Icon(
                                    imageVector = Icons.Rounded.Delete,
                                    contentDescription = stringResource(id = R.string.chat_home_delete),
                                    tint = MaterialTheme.colorScheme.error
                                )
                            }
                        }
                    }
                }
            }

            PullToRefreshBox(
                isRefreshing = isRefreshing,
                onRefresh = {
                    isRefreshing = true
                    onRefresh()
                    isRefreshing = false
                },
                modifier = Modifier
                    .weight(1f)
                    .fillMaxWidth()
            ) {
                LazyColumn(
                    state = listState,
                    modifier = Modifier
                        .fillMaxSize()
                        .testTag("home_conversations_list"),
                    contentPadding = PaddingValues(top = 10.dp, start = 12.dp, end = 12.dp, bottom = 86.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    items(conversations, key = { it.id }) { conv ->
                        val isSelected = conv.id == selectedId
                        val isMarked = chatState.selectedConversationIds.contains(conv.id)
                        val displayTitle = conv.peerFullName.ifBlank { conv.title }
                        val isTyping = chatState.typingConversations.containsKey(conv.id) &&
                            conv.allowTypingIndicators &&
                            !privacySettings.typingIndicators.equals("nobody", ignoreCase = true)
                        val showOnlineDot = conv.peerOnline &&
                            conv.allowOnline &&
                            !privacySettings.onlineIndicators.equals("nobody", ignoreCase = true)
                        val previewLine = if (isTyping) {
                            stringResource(id = R.string.chat_status_typing)
                        } else {
                            conv.lastMessagePreview.ifBlank { "End-to-end encrypted chat" }
                        }
                        val hasUnread = conv.unreadCount > 0 || conv.manualUnread
                        val isLastMine = conv.lastMessageSenderId == currentUserId && currentUserId.isNotBlank()
                        val allowReadReceipts = conv.allowReadReceipts && privacySettings.readReceipts

                        Box(modifier = Modifier.animateItem()) {
                            Surface(
                                shape = RoundedCornerShape(16.dp),
                                color = when {
                                    isMarked -> MaterialTheme.colorScheme.primary.copy(alpha = 0.16f)
                                    isSelected -> MaterialTheme.colorScheme.primaryContainer
                                    else -> MaterialTheme.colorScheme.surface
                                },
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .combinedClickable(
                                        onClick = {
                                            if (markModeActive) onToggleMark(conv.id)
                                            else onSelectConversation(conv.id)
                                        },
                                        onLongClick = { menuConversationId = conv.id }
                                    )
                                    .testTag("conversation_item_${conv.id}")
                            ) {
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .padding(horizontal = 12.dp, vertical = 12.dp),
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    if (markModeActive) {
                                        Checkbox(
                                            checked = isMarked,
                                            onCheckedChange = { onToggleMark(conv.id) }
                                        )
                                        Spacer(modifier = Modifier.width(6.dp))
                                    }

                                    Box(modifier = Modifier.size(48.dp)) {
                                        ChatAvatarCircle(
                                            name = displayTitle,
                                            avatarUrl = conv.peerAvatarUrl,
                                            sizeDp = 48.dp,
                                            fontSizeSp = 15f
                                        )
                                        if (showOnlineDot) {
                                            Box(
                                                modifier = Modifier
                                                    .size(13.dp)
                                                    .align(Alignment.BottomEnd)
                                                    .clip(CircleShape)
                                                    .background(Color(0xFF22C55E))
                                                    .border(2.dp, MaterialTheme.colorScheme.surface, CircleShape)
                                            )
                                        }
                                    }

                                    Spacer(modifier = Modifier.width(12.dp))

                                    Column(modifier = Modifier.weight(1f)) {
                                        Row(
                                            modifier = Modifier.fillMaxWidth(),
                                            verticalAlignment = Alignment.CenterVertically,
                                            horizontalArrangement = Arrangement.SpaceBetween
                                        ) {
                                            Row(
                                                verticalAlignment = Alignment.CenterVertically,
                                                horizontalArrangement = Arrangement.spacedBy(4.dp),
                                                modifier = Modifier.weight(1f)
                                            ) {
                                                Text(
                                                    text = displayTitle,
                                                    style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                                                    color = MaterialTheme.colorScheme.onSurface,
                                                    maxLines = 1,
                                                    overflow = TextOverflow.Ellipsis
                                                )
                                                if (conv.isPinned) {
                                                    Icon(
                                                        imageVector = Icons.Rounded.PushPin,
                                                        contentDescription = "Pinned",
                                                        tint = MaterialTheme.colorScheme.primary,
                                                        modifier = Modifier.size(14.dp)
                                                    )
                                                }
                                                if (conv.isMuted) {
                                                    Icon(
                                                        imageVector = Icons.Rounded.NotificationsOff,
                                                        contentDescription = "Muted",
                                                        tint = MaterialTheme.colorScheme.onSurfaceVariant,
                                                        modifier = Modifier.size(14.dp)
                                                    )
                                                }
                                            }
                                            val ts = if (conv.lastMessageAt > 0L) conv.lastMessageAt else conv.updatedAtMs
                                            if (ts > 0L) {
                                                Text(
                                                    text = formatConversationTimestamp(ts),
                                                    style = MaterialTheme.typography.labelSmall,
                                                    color = MaterialTheme.colorScheme.onSurfaceVariant
                                                )
                                            }
                                        }

                                        Spacer(modifier = Modifier.height(3.dp))

                                        Row(
                                            modifier = Modifier.fillMaxWidth(),
                                            verticalAlignment = Alignment.CenterVertically,
                                            horizontalArrangement = Arrangement.SpaceBetween
                                        ) {
                                            Row(
                                                verticalAlignment = Alignment.CenterVertically,
                                                horizontalArrangement = Arrangement.spacedBy(5.dp),
                                                modifier = Modifier.weight(1f)
                                            ) {
                                                if (isLastMine && !isTyping) {
                                                    MessageDeliveryIndicator(
                                                        status = conv.lastMessageStatus,
                                                        peerDisplayName = displayTitle,
                                                        peerAvatarUrl = conv.peerAvatarUrl,
                                                        allowReadReceipts = allowReadReceipts,
                                                        tint = MaterialTheme.colorScheme.onSurfaceVariant
                                                    )
                                                }
                                                Text(
                                                    text = previewLine,
                                                    style = MaterialTheme.typography.bodySmall,
                                                    color = if (isTyping) MaterialTheme.colorScheme.primary
                                                    else MaterialTheme.colorScheme.onSurfaceVariant,
                                                    maxLines = 1,
                                                    overflow = TextOverflow.Ellipsis
                                                )
                                            }

                                            if (hasUnread) {
                                                Spacer(modifier = Modifier.width(8.dp))
                                                Box(
                                                    modifier = Modifier
                                                        .clip(RoundedCornerShape(10.dp))
                                                        .background(
                                                            if (conv.isMuted) MaterialTheme.colorScheme.outline
                                                            else MaterialTheme.colorScheme.primary
                                                        )
                                                        .padding(horizontal = 7.dp, vertical = 2.dp),
                                                    contentAlignment = Alignment.Center
                                                ) {
                                                    Text(
                                                        text = if (conv.unreadCount > 0) conv.unreadCount.toString() else "1",
                                                        color = Color.White,
                                                        fontSize = 11.sp,
                                                        fontWeight = FontWeight.Bold
                                                    )
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            DropdownMenu(
                                expanded = menuConversationId == conv.id,
                                onDismissRequest = { menuConversationId = null }
                            ) {
                                DropdownMenuItem(
                                    text = {
                                        Text(
                                            stringResource(
                                                id = if (conv.isPinned) R.string.chat_home_unpin else R.string.chat_home_pin
                                            )
                                        )
                                    },
                                    leadingIcon = { Icon(Icons.Rounded.PushPin, contentDescription = null) },
                                    onClick = {
                                        menuConversationId = null
                                        onMemberAction(conv.id, "pin", !conv.isPinned)
                                    }
                                )
                                DropdownMenuItem(
                                    text = {
                                        Text(
                                            stringResource(
                                                id = if (conv.isMuted) R.string.chat_home_unmute else R.string.chat_home_mute
                                            )
                                        )
                                    },
                                    leadingIcon = { Icon(Icons.Rounded.NotificationsOff, contentDescription = null) },
                                    onClick = {
                                        menuConversationId = null
                                        onMemberAction(conv.id, "mute", !conv.isMuted)
                                    }
                                )
                                DropdownMenuItem(
                                    text = {
                                        Text(
                                            stringResource(
                                                id = if (hasUnread) R.string.chat_home_mark_read else R.string.chat_home_mark_unread
                                            )
                                        )
                                    },
                                    leadingIcon = {
                                        Icon(
                                            if (hasUnread) Icons.Rounded.MarkChatRead else Icons.Rounded.MarkChatUnread,
                                            contentDescription = null
                                        )
                                    },
                                    onClick = {
                                        menuConversationId = null
                                        onMemberAction(conv.id, "unread", !hasUnread)
                                    }
                                )
                                DropdownMenuItem(
                                    text = { Text(stringResource(id = R.string.chat_home_change_theme)) },
                                    leadingIcon = { Icon(Icons.Rounded.Palette, contentDescription = null) },
                                    onClick = {
                                        menuConversationId = null
                                        if (conv.canChangeTheme) themePickerConversation = conv
                                        else onShowToast("Theme change restricted by privacy settings")
                                    }
                                )
                                DropdownMenuItem(
                                    text = { Text(stringResource(id = R.string.chat_home_mark)) },
                                    leadingIcon = { Icon(Icons.Rounded.CheckBox, contentDescription = null) },
                                    onClick = {
                                        menuConversationId = null
                                        onToggleMark(conv.id)
                                    }
                                )
                                DropdownMenuItem(
                                    text = { Text(stringResource(id = R.string.chat_home_archive)) },
                                    leadingIcon = { Icon(Icons.Rounded.Archive, contentDescription = null) },
                                    onClick = {
                                        menuConversationId = null
                                        onMemberAction(conv.id, "archive", true)
                                    }
                                )
                                DropdownMenuItem(
                                    text = {
                                        Text(
                                            stringResource(id = R.string.chat_home_delete),
                                            color = MaterialTheme.colorScheme.error
                                        )
                                    },
                                    leadingIcon = {
                                        Icon(
                                            Icons.Rounded.Delete,
                                            contentDescription = null,
                                            tint = MaterialTheme.colorScheme.error
                                        )
                                    },
                                    onClick = {
                                        menuConversationId = null
                                        onMemberAction(conv.id, "delete", true)
                                    }
                                )
                            }
                        }
                    }
                }
            }
        }

        FloatingActionButton(
            onClick = onNewChatClick,
            containerColor = MaterialTheme.colorScheme.primary,
            contentColor = Color.White,
            modifier = Modifier
                .align(Alignment.BottomEnd)
                .padding(bottom = 82.dp, end = 18.dp)
                .testTag("new_chat_fab")
        ) {
            Image(
                painter = painterResource(id = R.drawable.ic_add),
                contentDescription = stringResource(id = R.string.home_start_chat),
                modifier = Modifier.size(22.dp)
            )
        }
    }

    themePickerConversation?.let { targetConv ->
        ModalBottomSheet(
            onDismissRequest = { themePickerConversation = null },
            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .windowInsetsPadding(WindowInsets.navigationBars)
                    .padding(horizontal = 16.dp, vertical = 10.dp)
            ) {
                Text(
                    text = stringResource(id = R.string.chat_home_change_theme),
                    style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold)
                )
                Spacer(modifier = Modifier.height(10.dp))
                LazyVerticalGrid(
                    columns = GridCells.Fixed(5),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(180.dp)
                ) {
                    itemsIndexed(TelefamChatThemes.all, key = { _, item -> item.id }) { _, spec ->
                        val palette = spec.palette(isDarkTheme)
                        val selected = targetConv.themeId == spec.id
                        Column(
                            modifier = Modifier
                                .clip(RoundedCornerShape(14.dp))
                                .border(
                                    width = if (selected) 2.dp else 1.dp,
                                    color = if (selected) palette.selectionBorder else MaterialTheme.colorScheme.outlineVariant,
                                    shape = RoundedCornerShape(14.dp)
                                )
                                .clickable {
                                    onUpdateTheme(targetConv.id, spec.id, targetConv.bubbleColorHex)
                                    themePickerConversation = null
                                }
                                .padding(6.dp),
                            horizontalAlignment = Alignment.CenterHorizontally
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(34.dp)
                                    .clip(CircleShape)
                                    .background(Brush.linearGradient(listOf(palette.outgoingStart, palette.outgoingEnd))),
                                contentAlignment = Alignment.Center
                            ) {
                                Text(spec.emoji, fontSize = 16.sp)
                            }
                            Spacer(modifier = Modifier.height(4.dp))
                            Text(spec.name, fontSize = 10.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        }
                    }
                }
                Spacer(modifier = Modifier.height(14.dp))
            }
        }
    }
}

private fun formatConversationTimestamp(ms: Long): String {
    if (ms <= 0L) return ""
    val now = System.currentTimeMillis()
    val pattern = if (now - ms < 86_400_000L) "HH:mm" else "MMM d"
    return SimpleDateFormat(pattern, Locale.getDefault()).format(Date(ms))
}

