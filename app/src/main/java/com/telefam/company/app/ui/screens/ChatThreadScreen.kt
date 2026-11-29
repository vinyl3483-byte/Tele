package com.telefam.company.app.ui.screens

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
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
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.Forward
import androidx.compose.material.icons.automirrored.rounded.Reply
import androidx.compose.material.icons.automirrored.rounded.Send
import androidx.compose.material.icons.rounded.AttachFile
import androidx.compose.material.icons.rounded.Call
import androidx.compose.material.icons.rounded.CardGiftcard
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.Delete
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Edit
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.Mic
import androidx.compose.material.icons.rounded.MoreVert
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.PushPin
import androidx.compose.material.icons.rounded.RadioButtonUnchecked
import androidx.compose.material.icons.rounded.SentimentSatisfiedAlt
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import coil.compose.AsyncImage
import com.telefam.company.app.R
import com.telefam.company.app.data.ConversationModel
import com.telefam.company.app.data.MessageModel
import com.telefam.company.app.network.PrivacySettingsDto
import com.telefam.company.app.network.StickerItemDto
import com.telefam.company.app.network.TelefamNetworkClient
import com.telefam.company.app.ui.ChatFeatureUiState
import com.telefam.company.app.ui.components.AnimatedStickerCanvas
import com.telefam.company.app.ui.components.StickerPickerBottomSheet
import com.telefam.company.app.ui.components.parseHexColorOrNull
import com.telefam.company.app.ui.components.swipeBackEdge
import com.telefam.company.app.smart.DetectionType
import com.telefam.company.app.smart.ExternalIntentHandler
import com.telefam.company.app.smart.MessageSpanRenderer
import com.telefam.company.app.smart.SmartActionBottomSheet
import com.telefam.company.app.smart.SmartDetectionResult
import com.telefam.company.app.smart.TelefamInAppBrowser
import com.telefam.company.app.ui.theme.ChatThemeWallpaperCanvas
import com.telefam.company.app.ui.theme.TelefamChatThemes
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.roundToInt
import kotlin.math.sin

private val QUICK_REACTION_EMOJIS = listOf("❤️", "👍", "👎", "🔥", "🥰", "👏", "😁")
private val EXTENDED_REACTION_EMOJIS = listOf(
    "❤️", "👍", "👎", "🔥", "🥰", "👏", "😁", "😂", "😮", "😢",
    "🙏", "🎉", "🤩", "💯", "🤝", "⚡", "🥳", "🤯", "🫡", "💔",
    "😎", "🤗", "🤔", "👀", "🚀", "💎", "🌹", "🕊️"
)

private val CHAT_BUBBLE_SWATCHES = listOf(
    "" to "Theme Default",
    "#2895EE" to "Telegram Blue",
    "#C81010" to "Telefam Crimson",
    "#7C3AED" to "Royal Violet",
    "#059669" to "Emerald",
    "#D97706" to "Amber",
    "#DB2777" to "Rose",
    "#0891B2" to "Teal"
)

@OptIn(ExperimentalMaterial3Api::class, ExperimentalFoundationApi::class)
@Composable
fun ChatThreadScreen(
    conversation: ConversationModel,
    currentUserId: String,
    messages: List<MessageModel>,
    chatState: ChatFeatureUiState,
    privacySettings: PrivacySettingsDto,
    isDarkTheme: Boolean,
    defaultThemeId: String,
    safetyNumber: String,
    showBackButton: Boolean,
    onBack: () -> Unit,
    onOpenPeerProfile: (String) -> Unit,
    onLoadOlderMessages: () -> Unit,
    onSendMessage: (String) -> Unit,
    onSendSticker: (StickerItemDto) -> Unit,
    onDeleteMessage: (String) -> Unit,
    onTypingChanged: (Boolean) -> Unit,
    onSelectStickerTab: (String) -> Unit,
    onStickerSearchChange: (String) -> Unit,
    onLoadMoreStickers: () -> Unit,
    onToggleVoiceRecord: () -> Unit,
    onToggleVoicePreviewPlay: () -> Unit,
    onCancelVoiceRecord: () -> Unit,
    onToggleVoiceViewOnce: () -> Unit,
    onCycleVoiceViewOnceTimer: () -> Unit,
    onSendRecordedVoice: () -> Unit,
    onPlayVoiceMessage: (MessageModel) -> Unit,
    onUpdateConversationTheme: (String, String) -> Unit,
    onLoadMediaLinksDocs: (String) -> Unit,
    onBlockToggle: (ConversationModel) -> Unit,
    onReportPeer: (String) -> Unit,
    onShowToast: (String) -> Unit,
    conversations: List<ConversationModel> = emptyList(),
    onReplyToMessage: (MessageModel) -> Unit = {},
    onCancelReply: () -> Unit = {},
    onStartEditMessage: (MessageModel) -> Unit = {},
    onCancelEdit: () -> Unit = {},
    onToggleReaction: (MessageModel, String) -> Unit = { _, _ -> },
    onPinOrUnpinMessage: (String, MessageModel?) -> Unit = { _, _ -> },
    onOpenForwardPicker: (MessageModel) -> Unit = {},
    onDismissForwardPicker: () -> Unit = {},
    onConfirmForward: (List<ConversationModel>) -> Unit = {},
    onDeleteMessageScoped: (MessageModel, String) -> Unit = { _, _ -> }
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val clipboard = LocalClipboardManager.current
    val haptics = LocalHapticFeedback.current
    val listState = rememberLazyListState()

    var draft by remember(conversation.id) { mutableStateOf("") }
    var isTypingSent by remember(conversation.id) { mutableStateOf(false) }
    var showMoreMenu by remember { mutableStateOf(false) }
    var showStickerSheet by remember { mutableStateOf(false) }
    var showThemeSheet by remember { mutableStateOf(false) }
    var showMediaSheet by remember { mutableStateOf(false) }
    var mediaTabKind by remember { mutableStateOf("image") }
    var showSafetyDialog by remember { mutableStateOf(false) }
    var comingSoonTitle by remember { mutableStateOf<String?>(null) }
    var greetingAnimating by remember { mutableStateOf(false) }
    var selectedMsgForMenu by remember { mutableStateOf<MessageModel?>(null) }
    var msgPendingDeleteConfirm by remember { mutableStateOf<MessageModel?>(null) }
    var msgPendingExtendedEmoji by remember { mutableStateOf<MessageModel?>(null) }
    var activeSmartDetection by remember { mutableStateOf<SmartDetectionResult?>(null) }
    var activeInAppBrowserUrl by remember { mutableStateOf<String?>(null) }
    val userRegionHint = remember { Locale.getDefault().country.ifBlank { "KE" } }

    LaunchedEffect(chatState.editingMessage?.id) {
        val ed = chatState.editingMessage
        if (ed != null) {
            draft = ed.body
        }
    }

    // 3D Book Page-Turn Transition state
    val bookProgress = remember(conversation.id) { Animatable(1f) }
    var isClosingBook by remember(conversation.id) { mutableStateOf(false) }
    val density = LocalDensity.current.density

    LaunchedEffect(conversation.id) {
        bookProgress.snapTo(1f)
        bookProgress.animateTo(
            targetValue = 0f,
            animationSpec = tween(durationMillis = 360, easing = FastOutSlowInEasing)
        )
    }

    fun triggerBookExit(afterExit: () -> Unit) {
        if (isClosingBook) return
        isClosingBook = true
        scope.launch {
            bookProgress.animateTo(
                targetValue = 1f,
                animationSpec = tween(durationMillis = 300, easing = FastOutSlowInEasing)
            )
            afterExit()
        }
    }

    if (showBackButton) {
        BackHandler {
            when {
                activeInAppBrowserUrl != null -> activeInAppBrowserUrl = null
                activeSmartDetection != null -> activeSmartDetection = null
                selectedMsgForMenu != null -> selectedMsgForMenu = null
                msgPendingExtendedEmoji != null -> msgPendingExtendedEmoji = null
                chatState.editingMessage != null -> {
                    draft = ""
                    onCancelEdit()
                }
                chatState.replyingToMessage != null -> onCancelReply()
                else -> triggerBookExit(onBack)
            }
        }
    }

    val recordAudioPermissionLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.RequestPermission()
    ) { granted ->
        if (granted) {
            onToggleVoiceRecord()
        } else {
            onShowToast("Microphone permission is required for voice notes")
        }
    }

    val activeThemeId = conversation.themeId.takeIf { it.isNotBlank() } ?: defaultThemeId
    val chatTheme = TelefamChatThemes.byId(activeThemeId)
    val palette = chatTheme.palette(isDarkTheme)
    val customBubbleColor = parseHexColorOrNull(conversation.bubbleColorHex)
    val outgoingBrush = if (customBubbleColor != null) {
        Brush.horizontalGradient(listOf(customBubbleColor, customBubbleColor.copy(alpha = 0.86f)))
    } else {
        Brush.horizontalGradient(listOf(palette.outgoingStart, palette.outgoingEnd))
    }

    val peerDisplayName = conversation.peerFullName.ifBlank { conversation.title }
    val isPeerTyping = chatState.typingConversations.containsKey(conversation.id) &&
        conversation.allowTypingIndicators &&
        !privacySettings.typingIndicators.equals("nobody", ignoreCase = true)

    val statusText = when {
        isPeerTyping -> stringResource(id = R.string.chat_status_typing)
        conversation.peerOnline &&
            conversation.allowOnline &&
            !privacySettings.onlineIndicators.equals("nobody", ignoreCase = true) ->
            stringResource(id = R.string.chat_status_online)
        conversation.peerLastSeenMs > 0L &&
            conversation.allowOnline &&
            !privacySettings.onlineIndicators.equals("nobody", ignoreCase = true) ->
            formatPeerLastSeen(conversation.peerLastSeenMs)
        else -> stringResource(id = R.string.chat_last_seen_recently)
    }

    val copyAllowed = conversation.allowCopy &&
        !privacySettings.copyMessages.equals("nobody", ignoreCase = true)
    val forwardAllowed = conversation.allowForward &&
        !privacySettings.forwardMessage.equals("nobody", ignoreCase = true)
    val effectiveReadReceipts = conversation.allowReadReceipts && privacySettings.readReceipts

    // Typing debounce off
    LaunchedEffect(draft) {
        if (draft.isNotEmpty() && !isTypingSent) {
            isTypingSent = true
            onTypingChanged(true)
        } else if (draft.isEmpty() && isTypingSent) {
            isTypingSent = false
            onTypingChanged(false)
        }
        if (draft.isNotEmpty()) {
            delay(2500L)
            if (isTypingSent) {
                isTypingSent = false
                onTypingChanged(false)
            }
        }
    }

    // Auto-scroll to newest message on initial load or new messages appended
    LaunchedEffect(messages.size, conversation.id) {
        if (messages.isNotEmpty()) {
            listState.animateScrollToItem(messages.lastIndex)
        }
    }

    val pillDarkBg = Color(0xFF1E2632).copy(alpha = 0.78f)
    val pillBorder = Color.White.copy(alpha = 0.14f)

    Box(
        modifier = Modifier
            .fillMaxSize()
            .graphicsLayer {
                val p = bookProgress.value
                rotationY = -28f * p
                translationX = size.width * 0.12f * p
                alpha = (1f - p * 0.45f).coerceIn(0f, 1f)
                cameraDistance = 14f * density
                transformOrigin = TransformOrigin(0f, 0.5f)
            }
            .swipeBackEdge(enabled = showBackButton) { triggerBookExit(onBack) }
            .testTag("chat_thread_screen")
    ) {
        // 1. Full-Bleed Doodle Wallpaper
        ChatThemeWallpaperCanvas(
            theme = chatTheme,
            isDark = isDarkTheme,
            modifier = Modifier.fillMaxSize()
        )

        // Subtle vignette so floating translucent pills match screenshot contrast
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(
                    Brush.verticalGradient(
                        colors = listOf(
                            Color.Black.copy(alpha = 0.18f),
                            Color.Transparent,
                            Color.Black.copy(alpha = 0.22f)
                        )
                    )
                )
        )

        Column(
            modifier = Modifier
                .fillMaxSize()
                .imePadding()
        ) {
            // 2. Floating Translucent Top Bar (matches reference screenshot pills)
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .windowInsetsPadding(WindowInsets.statusBars)
                    .padding(horizontal = 12.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                if (showBackButton) {
                    IconButton(
                        onClick = { triggerBookExit(onBack) },
                        modifier = Modifier
                            .size(48.dp)
                            .clip(CircleShape)
                            .background(pillDarkBg)
                            .border(1.dp, pillBorder, CircleShape)
                            .testTag("chat_back_button")
                    ) {
                        Icon(
                            imageVector = Icons.AutoMirrored.Rounded.ArrowBack,
                            contentDescription = "Back",
                            tint = Color.White,
                            modifier = Modifier.size(22.dp)
                        )
                    }
                }

                // Center Peer Capsule Pill (tappable -> 3D book flip to OtherProfile)
                Row(
                    modifier = Modifier
                        .weight(1f)
                        .height(50.dp)
                        .clip(RoundedCornerShape(25.dp))
                        .background(pillDarkBg)
                        .border(1.dp, pillBorder, RoundedCornerShape(25.dp))
                        .clickable {
                            if (conversation.peerUserId.isNotBlank()) {
                                triggerBookExit { onOpenPeerProfile(conversation.peerUserId) }
                            }
                        }
                        .padding(horizontal = 8.dp)
                        .testTag("chat_peer_profile_pill"),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    ChatAvatarCircle(
                        name = peerDisplayName,
                        avatarUrl = conversation.peerAvatarUrl,
                        sizeDp = 36.dp
                    )
                    Spacer(modifier = Modifier.width(10.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = peerDisplayName,
                            color = Color.White,
                            fontSize = 15.5.sp,
                            fontWeight = FontWeight.SemiBold,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                        Text(
                            text = statusText,
                            color = if (isPeerTyping || statusText == stringResource(id = R.string.chat_status_online)) {
                                Color(0xFF60B8FF)
                            } else {
                                Color.White.copy(alpha = 0.68f)
                            },
                            fontSize = 12.sp,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                    }
                }

                // Right Capsule Pill (Call + 3-Dots)
                Box {
                    Row(
                        modifier = Modifier
                            .height(50.dp)
                            .clip(RoundedCornerShape(25.dp))
                            .background(pillDarkBg)
                            .border(1.dp, pillBorder, RoundedCornerShape(25.dp))
                            .padding(horizontal = 4.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        IconButton(
                            onClick = { comingSoonTitle = context.getString(R.string.chat_call_coming_soon) },
                            modifier = Modifier
                                .size(48.dp)
                                .testTag("chat_call_button")
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.Call,
                                contentDescription = stringResource(id = R.string.chat_call_cd),
                                tint = Color.White,
                                modifier = Modifier.size(21.dp)
                            )
                        }
                        IconButton(
                            onClick = { showMoreMenu = true },
                            modifier = Modifier
                                .size(48.dp)
                                .testTag("chat_more_button")
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.MoreVert,
                                contentDescription = "More chat options",
                                tint = Color.White,
                                modifier = Modifier.size(21.dp)
                            )
                        }
                    }

                    DropdownMenu(
                        expanded = showMoreMenu,
                        onDismissRequest = { showMoreMenu = false }
                    ) {
                        DropdownMenuItem(
                            text = { Text(stringResource(id = R.string.chat_menu_media_links_docs)) },
                            onClick = {
                                showMoreMenu = false
                                showMediaSheet = true
                                onLoadMediaLinksDocs(mediaTabKind)
                            }
                        )
                        DropdownMenuItem(
                            text = { Text(stringResource(id = R.string.chat_menu_change_theme)) },
                            onClick = {
                                showMoreMenu = false
                                if (conversation.canChangeTheme) {
                                    showThemeSheet = true
                                } else {
                                    onShowToast("Theme change restricted by privacy settings")
                                }
                            }
                        )
                        DropdownMenuItem(
                            text = { Text(stringResource(id = R.string.chat_menu_safety_number)) },
                            onClick = {
                                showMoreMenu = false
                                showSafetyDialog = true
                            }
                        )
                        if (conversation.peerUserId.isNotBlank()) {
                            DropdownMenuItem(
                                text = {
                                    Text(
                                        text = if (conversation.isBlocked) {
                                            stringResource(id = R.string.chat_menu_unblock)
                                        } else {
                                            stringResource(id = R.string.chat_menu_block)
                                        },
                                        color = MaterialTheme.colorScheme.error
                                    )
                                },
                                onClick = {
                                    showMoreMenu = false
                                    onBlockToggle(conversation)
                                }
                            )
                            DropdownMenuItem(
                                text = {
                                    Text(
                                        text = stringResource(id = R.string.chat_menu_report),
                                        color = MaterialTheme.colorScheme.error
                                    )
                                },
                                onClick = {
                                    showMoreMenu = false
                                    onReportPeer(conversation.peerUserId)
                                }
                            )
                        }
                    }
                }
            }

            // Pinned Message Banner (tappable to scroll to pinned message)
            AnimatedVisibility(
                visible = conversation.pinnedMessageId.isNotBlank(),
                enter = fadeIn(),
                exit = fadeOut()
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 12.dp, vertical = 2.dp)
                        .clip(RoundedCornerShape(14.dp))
                        .background(pillDarkBg)
                        .border(1.dp, pillBorder, RoundedCornerShape(14.dp))
                        .clickable {
                            val idx = messages.indexOfFirst { it.id == conversation.pinnedMessageId }
                            if (idx >= 0) {
                                val targetIndex = if (chatState.hasMoreMessages) idx + 1 else idx
                                scope.launch { listState.animateScrollToItem(targetIndex) }
                            }
                        }
                        .padding(horizontal = 12.dp, vertical = 8.dp)
                        .testTag("chat_pinned_banner"),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    Box(
                        modifier = Modifier
                            .width(3.dp)
                            .height(28.dp)
                            .clip(RoundedCornerShape(2.dp))
                            .background(Color(0xFF4CA9F7))
                    )
                    Icon(
                        imageVector = Icons.Rounded.PushPin,
                        contentDescription = null,
                        tint = Color(0xFF4CA9F7),
                        modifier = Modifier.size(16.dp)
                    )
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = stringResource(id = R.string.chat_msg_pinned_label),
                            color = Color(0xFF4CA9F7),
                            fontSize = 11.5.sp,
                            fontWeight = FontWeight.SemiBold
                        )
                        Text(
                            text = conversation.pinnedMessagePreview.ifBlank { "Pinned message" },
                            color = Color.White.copy(alpha = 0.90f),
                            fontSize = 12.5.sp,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                    }
                    IconButton(
                        onClick = { onPinOrUnpinMessage(conversation.id, null) },
                        modifier = Modifier
                            .size(32.dp)
                            .testTag("chat_unpin_banner_button")
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.Close,
                            contentDescription = stringResource(id = R.string.chat_msg_unpin),
                            tint = Color.White.copy(alpha = 0.72f),
                            modifier = Modifier.size(16.dp)
                        )
                    }
                }
            }

            // Quiet "Screenshot flagged" subtle indicator (no noisy copy)
            AnimatedVisibility(
                visible = !chatState.screenshotFlaggedNotice.isNullOrBlank(),
                enter = fadeIn(),
                exit = fadeOut()
            ) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(bottom = 4.dp),
                    contentAlignment = Alignment.Center
                ) {
                    Surface(
                        shape = RoundedCornerShape(14.dp),
                        color = Color(0xFF1F2733).copy(alpha = 0.82f)
                    ) {
                        Text(
                            text = chatState.screenshotFlaggedNotice.orEmpty(),
                            color = Color.White.copy(alpha = 0.90f),
                            fontSize = 11.5.sp,
                            modifier = Modifier.padding(horizontal = 12.dp, vertical = 4.dp)
                        )
                    }
                }
            }

            // 3. Messages Timeline or Empty Greeting Center Card
            Box(
                modifier = Modifier
                    .weight(1f)
                    .fillMaxWidth()
            ) {
                if (messages.isEmpty()) {
                    val greetingScale by animateFloatAsState(
                        targetValue = if (greetingAnimating) 1.42f else 1f,
                        animationSpec = spring(dampingRatio = 0.52f, stiffness = 380f),
                        label = "pigeon_pop"
                    )
                    Box(
                        modifier = Modifier.fillMaxSize(),
                        contentAlignment = Alignment.Center
                    ) {
                        Column(
                            modifier = Modifier
                                .widthIn(max = 264.dp)
                                .clip(RoundedCornerShape(24.dp))
                                .background(Color(0xFF1B232E).copy(alpha = 0.72f))
                                .border(1.dp, Color.White.copy(alpha = 0.08f), RoundedCornerShape(24.dp))
                                .padding(horizontal = 24.dp, vertical = 22.dp)
                                .testTag("chat_empty_greeting_card"),
                            horizontalAlignment = Alignment.CenterHorizontally
                        ) {
                            Text(
                                text = stringResource(id = R.string.chat_empty_card_title),
                                color = Color.White,
                                fontSize = 15.5.sp,
                                fontWeight = FontWeight.Bold,
                                textAlign = TextAlign.Center
                            )
                            Spacer(modifier = Modifier.height(8.dp))
                            Text(
                                text = stringResource(id = R.string.chat_empty_card_subtitle),
                                color = Color.White.copy(alpha = 0.82f),
                                fontSize = 13.5.sp,
                                textAlign = TextAlign.Center,
                                lineHeight = 18.sp
                            )
                            Spacer(modifier = Modifier.height(14.dp))
                            Box(
                                modifier = Modifier
                                    .size(144.dp)
                                    .graphicsLayer {
                                        scaleX = greetingScale
                                        scaleY = greetingScale
                                    }
                                    .clip(RoundedCornerShape(20.dp))
                                    .clickable {
                                        if (!greetingAnimating) {
                                            greetingAnimating = true
                                            scope.launch {
                                                delay(260L)
                                                onSendSticker(
                                                    StickerItemDto(
                                                        id = "pigeon_wave",
                                                        kind = "sticker",
                                                        title = "Hello!",
                                                        subtitle = "Waving pigeon",
                                                        emoji = "🕊️",
                                                        animPreset = "wave",
                                                        primaryColor = "#4298F5",
                                                        secondaryColor = "#9E44C8",
                                                        accentColor = "#28C964"
                                                    )
                                                )
                                                greetingAnimating = false
                                            }
                                        }
                                    }
                                    .testTag("chat_greeting_pigeon_button"),
                                contentAlignment = Alignment.Center
                            ) {
                                AnimatedStickerCanvas(
                                    stickerId = "pigeon_wave",
                                    animPreset = "wave",
                                    emoji = "🕊️",
                                    primaryHex = "#4298F5",
                                    secondaryHex = "#9E44C8",
                                    accentHex = "#28C964",
                                    sizeDp = 136.dp,
                                    isPlaying = true
                                )
                            }
                        }
                    }
                } else {
                    LazyColumn(
                        state = listState,
                        modifier = Modifier
                            .fillMaxSize()
                            .testTag("chat_messages_list"),
                        contentPadding = PaddingValues(horizontal = 12.dp, vertical = 10.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        if (chatState.hasMoreMessages) {
                            item(key = "load_older_header") {
                                Box(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .padding(vertical = 6.dp),
                                    contentAlignment = Alignment.Center
                                ) {
                                    if (chatState.isLoadingOlderMessages) {
                                        Row(
                                            verticalAlignment = Alignment.CenterVertically,
                                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                                        ) {
                                            CircularProgressIndicator(
                                                modifier = Modifier.size(16.dp),
                                                strokeWidth = 2.dp,
                                                color = Color.White
                                            )
                                            Text(
                                                text = stringResource(id = R.string.chat_loading_history),
                                                color = Color.White.copy(alpha = 0.8f),
                                                fontSize = 12.sp
                                            )
                                        }
                                    } else {
                                        Surface(
                                            shape = RoundedCornerShape(16.dp),
                                            color = pillDarkBg,
                                            modifier = Modifier
                                                .clickable(onClick = onLoadOlderMessages)
                                                .testTag("chat_load_older_button")
                                        ) {
                                            Text(
                                                text = stringResource(id = R.string.chat_load_older),
                                                color = Color.White,
                                                fontSize = 12.sp,
                                                fontWeight = FontWeight.Medium,
                                                modifier = Modifier.padding(horizontal = 14.dp, vertical = 7.dp)
                                            )
                                        }
                                    }
                                }
                            }
                        }

                        items(messages, key = { it.id }) { msg ->
                            val isMine = msg.senderId == currentUserId
                            ChatMessageRow(
                                msg = msg,
                                currentUserId = currentUserId,
                                isMine = isMine,
                                outgoingBrush = outgoingBrush,
                                palette = palette,
                                peerDisplayName = peerDisplayName,
                                peerAvatarUrl = conversation.peerAvatarUrl,
                                allowReadReceipts = effectiveReadReceipts,
                                isPlayingVoice = chatState.playingVoiceMessageId == msg.id,
                                activeViewOnceRemainingSec = if (chatState.playingVoiceMessageId == msg.id) {
                                    chatState.activeViewOnceRemainingSec
                                } else {
                                    0
                                },
                                onPlayVoice = { onPlayVoiceMessage(msg) },
                                onSwipeToReply = {
                                    haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                                    onReplyToMessage(msg)
                                },
                                onJumpToMessage = { targetId ->
                                    val idx = messages.indexOfFirst { it.id == targetId }
                                    if (idx >= 0) {
                                        val scrollIdx = if (chatState.hasMoreMessages) idx + 1 else idx
                                        scope.launch { listState.animateScrollToItem(scrollIdx) }
                                    }
                                },
                                onToggleReaction = { emoji -> onToggleReaction(msg, emoji) },
                                regionHint = userRegionHint,
                                onSmartDetectionTapped = { det ->
                                    when (det.type) {
                                        DetectionType.URL -> {
                                            if (det.isSuspicious) {
                                                activeSmartDetection = det
                                            } else {
                                                activeInAppBrowserUrl = det.normalizedValue
                                            }
                                        }
                                        DetectionType.EMAIL, DetectionType.PHONE -> {
                                            activeSmartDetection = det
                                        }
                                        DetectionType.OTP -> Unit
                                    }
                                },
                                onOtpCopied = {
                                    onShowToast(context.getString(R.string.smart_otp_copied))
                                },
                                onLongClick = {
                                    haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                                    selectedMsgForMenu = msg
                                },
                                modifier = Modifier.animateItem()
                            )
                        }
                    }
                }
            }

            // Reply / Edit Preview Banner above composer
            val activeReply = chatState.replyingToMessage
            val activeEdit = chatState.editingMessage
            AnimatedVisibility(
                visible = (activeReply != null || activeEdit != null) && !chatState.isRecordingVoice,
                enter = fadeIn(),
                exit = fadeOut()
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 12.dp)
                        .padding(bottom = 2.dp)
                        .clip(RoundedCornerShape(16.dp))
                        .background(pillDarkBg)
                        .border(1.dp, pillBorder, RoundedCornerShape(16.dp))
                        .padding(horizontal = 12.dp, vertical = 8.dp)
                        .testTag("chat_composer_mode_strip"),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    Icon(
                        imageVector = if (activeEdit != null) Icons.Rounded.Edit else Icons.AutoMirrored.Rounded.Reply,
                        contentDescription = null,
                        tint = Color(0xFF4CA9F7),
                        modifier = Modifier.size(18.dp)
                    )
                    Box(
                        modifier = Modifier
                            .width(2.5.dp)
                            .height(28.dp)
                            .clip(RoundedCornerShape(2.dp))
                            .background(Color(0xFF4CA9F7))
                    )
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = if (activeEdit != null) {
                                stringResource(id = R.string.chat_msg_editing)
                            } else {
                                stringResource(
                                    id = R.string.chat_msg_replying_to,
                                    chatState.replyingToSenderName.ifBlank { peerDisplayName }
                                )
                            },
                            color = Color(0xFF4CA9F7),
                            fontSize = 12.sp,
                            fontWeight = FontWeight.SemiBold,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                        Text(
                            text = (activeEdit?.body ?: activeReply?.previewText?.ifBlank { activeReply.body }).orEmpty(),
                            color = Color.White.copy(alpha = 0.85f),
                            fontSize = 12.5.sp,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                    }
                    IconButton(
                        onClick = {
                            if (activeEdit != null) {
                                draft = ""
                                onCancelEdit()
                            } else {
                                onCancelReply()
                            }
                        },
                        modifier = Modifier
                            .size(32.dp)
                            .testTag("chat_composer_mode_cancel")
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.Close,
                            contentDescription = "Cancel",
                            tint = Color.White.copy(alpha = 0.78f),
                            modifier = Modifier.size(17.dp)
                        )
                    }
                }
            }

            // 4. Floating Translucent Bottom Capsule Composer
            if (chatState.isRecordingVoice) {
                VoiceRecordingComposerBar(
                    isPaused = chatState.isPausedVoicePreview,
                    recordingMs = chatState.voiceRecordingMs,
                    isViewOnce = chatState.voiceViewOnce,
                    viewOnceTimerSec = chatState.voiceViewOnceTimerSec,
                    pillBg = pillDarkBg,
                    pillBorder = pillBorder,
                    onCancel = onCancelVoiceRecord,
                    onTogglePausePlay = onToggleVoiceRecord,
                    onToggleViewOnce = onToggleVoiceViewOnce,
                    onCycleViewOnceTimer = onCycleVoiceViewOnceTimer,
                    onSend = onSendRecordedVoice
                )
            } else {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 12.dp, vertical = 10.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Row(
                        modifier = Modifier
                            .weight(1f)
                            .heightIn(min = 50.dp)
                            .clip(RoundedCornerShape(26.dp))
                            .background(pillDarkBg)
                            .border(1.dp, pillBorder, RoundedCornerShape(26.dp))
                            .padding(horizontal = 4.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        IconButton(
                            onClick = {
                                showStickerSheet = true
                                onSelectStickerTab(chatState.stickerTab)
                            },
                            modifier = Modifier
                                .size(48.dp)
                                .testTag("chat_stickers_button")
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.SentimentSatisfiedAlt,
                                contentDescription = stringResource(id = R.string.chat_stickers_cd),
                                tint = Color.White.copy(alpha = 0.85f),
                                modifier = Modifier.size(22.dp)
                            )
                        }

                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .padding(vertical = 10.dp),
                            contentAlignment = Alignment.CenterStart
                        ) {
                            if (draft.isEmpty()) {
                                Text(
                                    text = stringResource(id = R.string.chat_message_placeholder),
                                    color = Color.White.copy(alpha = 0.55f),
                                    fontSize = 15.5.sp
                                )
                            }
                            BasicTextField(
                                value = draft,
                                onValueChange = { draft = it },
                                textStyle = MaterialTheme.typography.bodyLarge.copy(
                                    color = Color.White,
                                    fontSize = 15.5.sp
                                ),
                                cursorBrush = SolidColor(Color(0xFF4BA3F7)),
                                maxLines = 5,
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .testTag("message_input")
                            )
                        }

                        IconButton(
                            onClick = { comingSoonTitle = context.getString(R.string.chat_gift_coming_soon) },
                            modifier = Modifier
                                .size(48.dp)
                                .testTag("chat_gift_button")
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.CardGiftcard,
                                contentDescription = stringResource(id = R.string.chat_gift_cd),
                                tint = Color.White.copy(alpha = 0.82f),
                                modifier = Modifier.size(20.dp)
                            )
                        }

                        IconButton(
                            onClick = { comingSoonTitle = context.getString(R.string.chat_attach_coming_soon) },
                            modifier = Modifier
                                .size(48.dp)
                                .testTag("chat_attach_button")
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.AttachFile,
                                contentDescription = stringResource(id = R.string.chat_attach_cd),
                                tint = Color.White.copy(alpha = 0.82f),
                                modifier = Modifier.size(20.dp)
                            )
                        }
                    }

                    val hasText = draft.trim().isNotEmpty()
                    IconButton(
                        onClick = {
                            if (hasText) {
                                val textToSend = draft
                                draft = ""
                                onTypingChanged(false)
                                onSendMessage(textToSend)
                            } else {
                                val granted = ContextCompat.checkSelfPermission(
                                    context,
                                    Manifest.permission.RECORD_AUDIO
                                ) == PackageManager.PERMISSION_GRANTED
                                if (granted) {
                                    onToggleVoiceRecord()
                                } else {
                                    recordAudioPermissionLauncher.launch(Manifest.permission.RECORD_AUDIO)
                                }
                            }
                        },
                        modifier = Modifier
                            .size(50.dp)
                            .clip(CircleShape)
                            .background(Color(0xFF3A9FF5))
                            .testTag(if (hasText) "send_message_button" else "chat_mic_button")
                    ) {
                        Icon(
                            imageVector = if (hasText) Icons.AutoMirrored.Rounded.Send else Icons.Rounded.Mic,
                            contentDescription = stringResource(
                                id = if (hasText) R.string.chat_send_cd else R.string.chat_mic_cd
                            ),
                            tint = Color.White,
                            modifier = Modifier.size(22.dp)
                        )
                    }
                }
            }
        }
    }

    // Telegram-Style Message Long-Press Action Overlay (Top Emojis Pill + Chevron + Thought Dots + Dark Action Card)
    AnimatedVisibility(
        visible = selectedMsgForMenu != null,
        enter = fadeIn(animationSpec = tween(160)) + scaleIn(initialScale = 0.94f, animationSpec = tween(180)),
        exit = fadeOut(animationSpec = tween(130)) + scaleOut(targetScale = 0.95f, animationSpec = tween(130))
    ) {
        selectedMsgForMenu?.let { msg ->
            val isStickerLike = msg.kind == "sticker" || msg.kind == "gif" || msg.kind == "clip"
            val isVoice = msg.kind == "voice" || msg.kind == "voice_note"
            val isMine = msg.senderId == currentUserId
            val isPinned = conversation.pinnedMessageId == msg.id
            val showCopy = copyAllowed && !isStickerLike && !isVoice && msg.body.isNotBlank()
            val showForward = forwardAllowed && !msg.isConsumed
            val showEdit = isMine && !isStickerLike && !isVoice && !msg.isConsumed
            val myEmoji = msg.reactions.firstOrNull { it.userId == currentUserId }?.emoji

            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(Color.Black.copy(alpha = 0.54f))
                    .clickable(
                        interactionSource = remember { MutableInteractionSource() },
                        indication = null
                    ) { selectedMsgForMenu = null }
                    .padding(horizontal = 18.dp, vertical = 24.dp),
                contentAlignment = Alignment.Center
            ) {
                Column(
                    horizontalAlignment = Alignment.CenterHorizontally,
                    modifier = Modifier.clickable(
                        interactionSource = remember { MutableInteractionSource() },
                        indication = null
                    ) {}
                ) {
                    // Floating Top Emoji Reaction Pill + Expand Chevron
                    Box(modifier = Modifier.wrapContentSizeOrIntrinsic()) {
                        Column(horizontalAlignment = Alignment.End) {
                            Surface(
                                shape = RoundedCornerShape(28.dp),
                                color = Color(0xFF232E3C),
                                shadowElevation = 12.dp,
                                modifier = Modifier.testTag("message_reaction_bar")
                            ) {
                                Row(
                                    modifier = Modifier.padding(horizontal = 10.dp, vertical = 7.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(4.dp)
                                ) {
                                    QUICK_REACTION_EMOJIS.forEach { emoji ->
                                        val isActiveEmoji = myEmoji == emoji
                                        Box(
                                            modifier = Modifier
                                                .size(38.dp)
                                                .clip(CircleShape)
                                                .background(
                                                    if (isActiveEmoji) Color(0xFF3A9FF5).copy(alpha = 0.34f)
                                                    else Color.Transparent
                                                )
                                                .clickable {
                                                    onToggleReaction(msg, emoji)
                                                    selectedMsgForMenu = null
                                                }
                                                .testTag("reaction_emoji_$emoji"),
                                            contentAlignment = Alignment.Center
                                        ) {
                                            Text(text = emoji, fontSize = 23.sp)
                                        }
                                    }
                                    Box(
                                        modifier = Modifier
                                            .size(34.dp)
                                            .clip(CircleShape)
                                            .background(Color.White.copy(alpha = 0.14f))
                                            .clickable {
                                                selectedMsgForMenu = null
                                                msgPendingExtendedEmoji = msg
                                            }
                                            .testTag("reaction_expand_button"),
                                        contentAlignment = Alignment.Center
                                    ) {
                                        Icon(
                                            imageVector = Icons.Rounded.KeyboardArrowDown,
                                            contentDescription = "More reactions",
                                            tint = Color.White,
                                            modifier = Modifier.size(20.dp)
                                        )
                                    }
                                }
                            }
                            // Thought-bubble tail dots matching reference screenshot
                            Box(
                                modifier = Modifier
                                    .padding(end = 36.dp, top = 2.dp)
                                    .size(9.dp)
                                    .clip(CircleShape)
                                    .background(Color(0xFF232E3C))
                            )
                            Box(
                                modifier = Modifier
                                    .padding(end = 44.dp, top = 2.dp, bottom = 4.dp)
                                    .size(5.dp)
                                    .clip(CircleShape)
                                    .background(Color(0xFF232E3C))
                            )
                        }
                    }

                    // Dark Rounded Action Menu Card
                    Surface(
                        shape = RoundedCornerShape(18.dp),
                        color = Color(0xFF232E3C),
                        shadowElevation = 14.dp,
                        modifier = Modifier
                            .width(238.dp)
                            .testTag("message_long_press_menu")
                    ) {
                        Column(modifier = Modifier.padding(vertical = 6.dp)) {
                            MessageContextMenuRow(
                                icon = Icons.AutoMirrored.Rounded.Reply,
                                label = stringResource(id = R.string.chat_msg_reply),
                                testTag = "msg_action_reply",
                                onClick = {
                                    selectedMsgForMenu = null
                                    onReplyToMessage(msg)
                                }
                            )
                            if (showCopy) {
                                MessageContextMenuRow(
                                    icon = Icons.Rounded.ContentCopy,
                                    label = stringResource(id = R.string.chat_msg_copy),
                                    testTag = "msg_action_copy",
                                    onClick = {
                                        clipboard.setText(AnnotatedString(msg.body))
                                        selectedMsgForMenu = null
                                        onShowToast(context.getString(R.string.chat_msg_copied_toast))
                                    }
                                )
                            }
                            if (showForward) {
                                MessageContextMenuRow(
                                    icon = Icons.AutoMirrored.Rounded.Forward,
                                    label = stringResource(id = R.string.chat_msg_forward),
                                    testTag = "msg_action_forward",
                                    onClick = {
                                        selectedMsgForMenu = null
                                        onOpenForwardPicker(msg)
                                    }
                                )
                            }
                            MessageContextMenuRow(
                                icon = Icons.Rounded.PushPin,
                                label = stringResource(
                                    id = if (isPinned) R.string.chat_msg_unpin else R.string.chat_msg_pin
                                ),
                                testTag = "msg_action_pin",
                                onClick = {
                                    selectedMsgForMenu = null
                                    onPinOrUnpinMessage(conversation.id, if (isPinned) null else msg)
                                }
                            )
                            if (showEdit) {
                                MessageContextMenuRow(
                                    icon = Icons.Rounded.Edit,
                                    label = stringResource(id = R.string.chat_msg_edit),
                                    testTag = "msg_action_edit",
                                    onClick = {
                                        selectedMsgForMenu = null
                                        onStartEditMessage(msg)
                                    }
                                )
                            }
                            MessageContextMenuRow(
                                icon = Icons.Rounded.DeleteOutline,
                                label = stringResource(id = R.string.chat_msg_delete),
                                testTag = "msg_action_delete",
                                onClick = {
                                    selectedMsgForMenu = null
                                    msgPendingDeleteConfirm = msg
                                }
                            )
                        }
                    }
                }
            }
        }
    }

    // Delete Scope Dialog: Delete for me vs Delete for everyone (Zero watermark unsend)
    msgPendingDeleteConfirm?.let { msg ->
        val isMine = msg.senderId == currentUserId
        AlertDialog(
            onDismissRequest = { msgPendingDeleteConfirm = null },
            title = { Text(stringResource(id = R.string.chat_msg_delete_title)) },
            text = { Text(stringResource(id = R.string.chat_msg_delete_desc)) },
            confirmButton = {
                Column(
                    modifier = Modifier.fillMaxWidth(),
                    verticalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    if (isMine) {
                        Button(
                            onClick = {
                                onDeleteMessageScoped(msg, "everyone")
                                msgPendingDeleteConfirm = null
                            },
                            colors = ButtonDefaults.buttonColors(
                                containerColor = MaterialTheme.colorScheme.error,
                                contentColor = Color.White
                            ),
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(46.dp)
                                .testTag("delete_for_everyone_button")
                        ) {
                            Text(stringResource(id = R.string.chat_msg_delete_for_everyone))
                        }
                    }
                    OutlinedButton(
                        onClick = {
                            onDeleteMessageScoped(msg, "me")
                            msgPendingDeleteConfirm = null
                        },
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(46.dp)
                            .testTag("delete_for_me_button")
                    ) {
                        Text(stringResource(id = R.string.chat_msg_delete_for_me))
                    }
                    TextButton(
                        onClick = { msgPendingDeleteConfirm = null },
                        modifier = Modifier.align(Alignment.End)
                    ) {
                        Text("Cancel")
                    }
                }
            }
        )
    }

    // Extended Emoji Reaction Bottom Sheet (opened by chevron ⌄)
    msgPendingExtendedEmoji?.let { msg ->
        ModalBottomSheet(
            onDismissRequest = { msgPendingExtendedEmoji = null },
            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .windowInsetsPadding(WindowInsets.navigationBars)
                    .padding(horizontal = 16.dp, vertical = 10.dp)
            ) {
                Text(
                    text = "Choose reaction",
                    style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold)
                )
                Spacer(modifier = Modifier.height(12.dp))
                LazyVerticalGrid(
                    columns = GridCells.Fixed(7),
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(220.dp)
                ) {
                    items(EXTENDED_REACTION_EMOJIS) { em ->
                        Box(
                            modifier = Modifier
                                .size(44.dp)
                                .clip(CircleShape)
                                .clickable {
                                    onToggleReaction(msg, em)
                                    msgPendingExtendedEmoji = null
                                },
                            contentAlignment = Alignment.Center
                        ) {
                            Text(text = em, fontSize = 24.sp)
                        }
                    }
                }
            }
        }
    }

    // Forward Message Target Picker Sheet
    chatState.forwardingMessage?.let {
        var selectedForwardIds by remember(it.id) { mutableStateOf<Set<String>>(emptySet()) }
        val forwardCandidates = remember(conversations) {
            conversations.filter { c -> !c.isDeleted && !c.isBlocked }
        }
        ModalBottomSheet(
            onDismissRequest = onDismissForwardPicker,
            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = 280.dp, max = 520.dp)
                    .windowInsetsPadding(WindowInsets.navigationBars)
                    .padding(horizontal = 16.dp, vertical = 10.dp)
            ) {
                Text(
                    text = stringResource(id = R.string.chat_msg_forward_to),
                    style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold)
                )
                Spacer(modifier = Modifier.height(10.dp))
                LazyColumn(
                    modifier = Modifier
                        .weight(1f, fill = false)
                        .fillMaxWidth(),
                    verticalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    items(forwardCandidates, key = { c -> c.id }) { targetConv ->
                        val checked = selectedForwardIds.contains(targetConv.id)
                        val title = targetConv.peerFullName.ifBlank { targetConv.title }
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(14.dp))
                                .clickable {
                                    selectedForwardIds = if (checked) {
                                        selectedForwardIds - targetConv.id
                                    } else {
                                        selectedForwardIds + targetConv.id
                                    }
                                }
                                .padding(horizontal = 10.dp, vertical = 10.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(12.dp)
                        ) {
                            ChatAvatarCircle(name = title, avatarUrl = targetConv.peerAvatarUrl, sizeDp = 40.dp)
                            Text(
                                text = title,
                                style = MaterialTheme.typography.bodyLarge,
                                modifier = Modifier.weight(1f),
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                            Icon(
                                imageVector = if (checked) Icons.Rounded.CheckCircle else Icons.Rounded.RadioButtonUnchecked,
                                contentDescription = null,
                                tint = if (checked) Color(0xFF3A9FF5) else MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                    }
                }
                Spacer(modifier = Modifier.height(12.dp))
                Button(
                    onClick = {
                        val chosen = forwardCandidates.filter { c -> selectedForwardIds.contains(c.id) }
                        onConfirmForward(chosen)
                    },
                    enabled = selectedForwardIds.isNotEmpty(),
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(48.dp)
                        .testTag("confirm_forward_button")
                ) {
                    Text(stringResource(id = R.string.chat_msg_forward_send, selectedForwardIds.size))
                }
                Spacer(modifier = Modifier.height(8.dp))
            }
        }
    }

    if (showStickerSheet) {
        StickerPickerBottomSheet(
            activeTab = chatState.stickerTab,
            searchQuery = chatState.stickerSearchQuery,
            items = chatState.stickerItems,
            isLoading = chatState.isLoadingStickers,
            hasMore = chatState.stickerHasMore,
            onSelectTab = onSelectStickerTab,
            onSearchQueryChange = onStickerSearchChange,
            onLoadMore = onLoadMoreStickers,
            onSendSticker = onSendSticker,
            onDismiss = { showStickerSheet = false }
        )
    }

    if (showThemeSheet) {
        var pickedThemeId by remember(activeThemeId) { mutableStateOf(activeThemeId) }
        var pickedBubbleHex by remember(conversation.bubbleColorHex) { mutableStateOf(conversation.bubbleColorHex) }
        ModalBottomSheet(
            onDismissRequest = { showThemeSheet = false },
            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .windowInsetsPadding(WindowInsets.navigationBars)
                    .padding(horizontal = 16.dp, vertical = 10.dp)
            ) {
                Text(
                    text = stringResource(id = R.string.chat_menu_change_theme),
                    style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold)
                )
                Spacer(modifier = Modifier.height(12.dp))
                LazyVerticalGrid(
                    columns = GridCells.Fixed(5),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(170.dp)
                ) {
                    items(TelefamChatThemes.all, key = { it.id }) { spec ->
                        val isSelected = pickedThemeId == spec.id
                        val p = spec.palette(isDarkTheme)
                        Column(
                            modifier = Modifier
                                .clip(RoundedCornerShape(14.dp))
                                .border(
                                    width = if (isSelected) 2.dp else 1.dp,
                                    color = if (isSelected) p.selectionBorder else MaterialTheme.colorScheme.outlineVariant,
                                    shape = RoundedCornerShape(14.dp)
                                )
                                .clickable { pickedThemeId = spec.id }
                                .padding(6.dp),
                            horizontalAlignment = Alignment.CenterHorizontally
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(34.dp)
                                    .clip(CircleShape)
                                    .background(Brush.linearGradient(listOf(p.outgoingStart, p.outgoingEnd))),
                                contentAlignment = Alignment.Center
                            ) {
                                Text(spec.emoji, fontSize = 16.sp)
                            }
                            Spacer(modifier = Modifier.height(4.dp))
                            Text(
                                text = spec.name,
                                fontSize = 10.sp,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                        }
                    }
                }

                Spacer(modifier = Modifier.height(10.dp))
                Text(
                    text = "Bubble Accent Color",
                    style = MaterialTheme.typography.labelLarge
                )
                Spacer(modifier = Modifier.height(8.dp))
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    CHAT_BUBBLE_SWATCHES.forEach { (hex, label) ->
                        val swatchColor = parseHexColorOrNull(hex) ?: TelefamChatThemes.byId(pickedThemeId).palette(isDarkTheme).outgoingStart
                        val selected = pickedBubbleHex.equals(hex, ignoreCase = true)
                        Box(
                            modifier = Modifier
                                .size(34.dp)
                                .clip(CircleShape)
                                .background(swatchColor)
                                .border(
                                    width = if (selected) 2.5.dp else 1.dp,
                                    color = if (selected) Color.White else Color.Black.copy(alpha = 0.25f),
                                    shape = CircleShape
                                )
                                .clickable { pickedBubbleHex = hex },
                            contentAlignment = Alignment.Center
                        ) {
                            if (selected) {
                                Icon(
                                    imageVector = Icons.Rounded.Check,
                                    contentDescription = label,
                                    tint = Color.White,
                                    modifier = Modifier.size(16.dp)
                                )
                            }
                        }
                    }
                }

                Spacer(modifier = Modifier.height(16.dp))
                Button(
                    onClick = {
                        onUpdateConversationTheme(pickedThemeId, pickedBubbleHex)
                        showThemeSheet = false
                    },
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(48.dp)
                ) {
                    Text("Apply Theme")
                }
                Spacer(modifier = Modifier.height(10.dp))
            }
        }
    }

    if (showMediaSheet) {
        ModalBottomSheet(
            onDismissRequest = { showMediaSheet = false },
            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = 320.dp, max = 520.dp)
                    .windowInsetsPadding(WindowInsets.navigationBars)
                    .padding(horizontal = 16.dp, vertical = 10.dp)
            ) {
                Text(
                    text = stringResource(id = R.string.chat_menu_media_links_docs),
                    style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold)
                )
                Spacer(modifier = Modifier.height(10.dp))
                val mediaTabs = listOf(
                    "image" to "Media",
                    "link" to "Links",
                    "file" to "Docs",
                    "voice" to "Voice"
                )
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    mediaTabs.forEach { (kind, title) ->
                        val active = mediaTabKind == kind
                        Surface(
                            shape = RoundedCornerShape(16.dp),
                            color = if (active) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.surfaceVariant,
                            modifier = Modifier
                                .weight(1f)
                                .height(38.dp)
                                .clickable {
                                    mediaTabKind = kind
                                    onLoadMediaLinksDocs(kind)
                                }
                        ) {
                            Box(contentAlignment = Alignment.Center) {
                                Text(
                                    text = title,
                                    fontSize = 12.5.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = if (active) Color.White else MaterialTheme.colorScheme.onSurfaceVariant
                                )
                            }
                        }
                    }
                }
                Spacer(modifier = Modifier.height(12.dp))
                if (chatState.isLoadingMediaFilter) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(160.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        CircularProgressIndicator()
                    }
                } else if (chatState.mediaFilterItems.isEmpty()) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(160.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        Text(
                            text = "No shared items in this category yet.",
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                } else {
                    LazyColumn(
                        verticalArrangement = Arrangement.spacedBy(8.dp),
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        items(chatState.mediaFilterItems, key = { it.id }) { item ->
                            Surface(
                                shape = RoundedCornerShape(12.dp),
                                color = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.55f),
                                modifier = Modifier.fillMaxWidth()
                            ) {
                                Column(modifier = Modifier.padding(12.dp)) {
                                    Text(
                                        text = item.body.ifBlank { item.previewText },
                                        maxLines = 2,
                                        overflow = TextOverflow.Ellipsis,
                                        style = MaterialTheme.typography.bodyMedium
                                    )
                                    Spacer(modifier = Modifier.height(2.dp))
                                    Text(
                                        text = formatMessageTime(item.createdAtMs),
                                        style = MaterialTheme.typography.labelSmall,
                                        color = MaterialTheme.colorScheme.onSurfaceVariant
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    if (showSafetyDialog) {
        AlertDialog(
            onDismissRequest = { showSafetyDialog = false },
            title = { Text(stringResource(id = R.string.chat_menu_safety_number)) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text(
                        text = "End-to-end Signal X3DH / Double Ratchet verification code with $peerDisplayName:",
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    Surface(
                        shape = RoundedCornerShape(12.dp),
                        color = MaterialTheme.colorScheme.surfaceVariant
                    ) {
                        Text(
                            text = safetyNumber.ifBlank { "Establishing peer session…" },
                            style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                            modifier = Modifier.padding(14.dp)
                        )
                    }
                }
            },
            confirmButton = {
                TextButton(onClick = { showSafetyDialog = false }) {
                    Text("Done")
                }
            }
        )
    }

    comingSoonTitle?.let { featureTitle ->
        AlertDialog(
            onDismissRequest = { comingSoonTitle = null },
            title = { Text(featureTitle) },
            text = {
                Text(stringResource(id = R.string.chat_coming_soon_desc, featureTitle))
            },
            confirmButton = {
                TextButton(onClick = { comingSoonTitle = null }) {
                    Text("OK")
                }
            }
        )
    }

    activeSmartDetection?.let { det ->
        SmartActionBottomSheet(
            detection = det,
            onDismiss = { activeSmartDetection = null },
            onOpenInAppBrowser = { targetUrl ->
                activeInAppBrowserUrl = targetUrl
            },
            onMessagePhone = { phone ->
                if (!ExternalIntentHandler.openSmsComposer(context, phone)) {
                    onShowToast(context.getString(R.string.error_generic))
                }
            },
            onShowToast = onShowToast
        )
    }

    activeInAppBrowserUrl?.let { targetUrl ->
        TelefamInAppBrowser(
            initialUrl = targetUrl,
            onClose = { activeInAppBrowserUrl = null },
            onShowToast = onShowToast
        )
    }
}

@Composable
private fun Modifier.wrapContentSizeOrIntrinsic(): Modifier = this

@Composable
private fun MessageContextMenuRow(
    icon: ImageVector,
    label: String,
    testTag: String,
    onClick: () -> Unit
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
            .padding(horizontal = 18.dp, vertical = 12.dp)
            .testTag(testTag),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        Icon(
            imageVector = icon,
            contentDescription = label,
            tint = Color.White.copy(alpha = 0.92f),
            modifier = Modifier.size(21.dp)
        )
        Text(
            text = label,
            color = Color.White.copy(alpha = 0.96f),
            fontSize = 15.5.sp,
            fontWeight = FontWeight.Normal
        )
    }
}

@OptIn(ExperimentalFoundationApi::class, ExperimentalLayoutApi::class)
@Composable
private fun ChatMessageRow(
    msg: MessageModel,
    currentUserId: String,
    isMine: Boolean,
    outgoingBrush: Brush,
    palette: com.telefam.company.app.ui.theme.ChatThemePalette,
    peerDisplayName: String,
    peerAvatarUrl: String,
    allowReadReceipts: Boolean,
    isPlayingVoice: Boolean,
    activeViewOnceRemainingSec: Int,
    onPlayVoice: () -> Unit,
    onSwipeToReply: () -> Unit,
    onJumpToMessage: (String) -> Unit,
    onToggleReaction: (String) -> Unit,
    regionHint: String,
    onSmartDetectionTapped: (SmartDetectionResult) -> Unit,
    onOtpCopied: (String) -> Unit,
    onLongClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val isStickerLike = msg.kind == "sticker" || msg.kind == "gif" || msg.kind == "clip"
    val isVoice = msg.kind == "voice" || msg.kind == "voice_note"
    var expandedLongText by remember(msg.id) { mutableStateOf(false) }

    val density = LocalDensity.current
    val maxSwipePx = with(density) { 64.dp.toPx() }
    val triggerSwipePx = with(density) { 44.dp.toPx() }
    var dragOffsetPx by remember(msg.id) { mutableFloatStateOf(0f) }
    var triggeredHaptic by remember(msg.id) { mutableStateOf(false) }
    val animatedOffset by animateFloatAsState(
        targetValue = dragOffsetPx,
        animationSpec = spring(dampingRatio = 0.78f, stiffness = 500f),
        label = "swipe_reply_offset"
    )

    val swipeModifier = Modifier
        .pointerInput(msg.id) {
            detectHorizontalDragGestures(
                onDragStart = { triggeredHaptic = false },
                onDragEnd = {
                    if (abs(dragOffsetPx) >= triggerSwipePx) {
                        onSwipeToReply()
                    }
                    dragOffsetPx = 0f
                    triggeredHaptic = false
                },
                onDragCancel = {
                    dragOffsetPx = 0f
                    triggeredHaptic = false
                },
                onHorizontalDrag = { _, dragAmount ->
                    val next = (dragOffsetPx + dragAmount).coerceIn(-maxSwipePx, maxSwipePx)
                    dragOffsetPx = next
                    if (!triggeredHaptic && abs(next) >= triggerSwipePx) {
                        triggeredHaptic = true
                    }
                }
            )
        }
        .offset { IntOffset(animatedOffset.roundToInt(), 0) }

    val groupedReactions = remember(msg.reactions, currentUserId) {
        msg.reactions.groupBy { it.emoji }.map { (emoji, list) ->
            Triple(emoji, list.size, list.any { it.userId == currentUserId })
        }
    }

    Box(modifier = modifier.fillMaxWidth()) {
        if (abs(animatedOffset) > 10f) {
            val iconAlign = if (animatedOffset < 0f) Alignment.CenterEnd else Alignment.CenterStart
            Box(
                modifier = Modifier
                    .align(iconAlign)
                    .padding(horizontal = 12.dp)
                    .size(32.dp)
                    .clip(CircleShape)
                    .background(Color(0xFF1F2733).copy(alpha = 0.78f)),
                contentAlignment = Alignment.Center
            ) {
                Icon(
                    imageVector = Icons.AutoMirrored.Rounded.Reply,
                    contentDescription = "Reply",
                    tint = Color.White,
                    modifier = Modifier.size(18.dp)
                )
            }
        }

        Column(
            modifier = Modifier
                .fillMaxWidth()
                .then(swipeModifier),
            horizontalAlignment = if (isMine) Alignment.End else Alignment.Start
        ) {
            if (isStickerLike) {
                Column(
                    horizontalAlignment = if (isMine) Alignment.End else Alignment.Start,
                    modifier = Modifier
                        .combinedClickable(
                            onClick = {},
                            onLongClick = onLongClick
                        )
                        .padding(vertical = 2.dp)
                ) {
                    if (msg.isForwarded) {
                        Surface(
                            shape = RoundedCornerShape(10.dp),
                            color = Color.Black.copy(alpha = 0.42f)
                        ) {
                            Text(
                                text = "Forwarded",
                                fontSize = 10.5.sp,
                                fontStyle = FontStyle.Italic,
                                color = Color.White.copy(alpha = 0.88f),
                                modifier = Modifier.padding(horizontal = 8.dp, vertical = 2.dp)
                            )
                        }
                    }
                    if (msg.replyToMessageId.isNotBlank()) {
                        Surface(
                            shape = RoundedCornerShape(10.dp),
                            color = Color.Black.copy(alpha = 0.46f),
                            modifier = Modifier
                                .widthIn(max = 220.dp)
                                .padding(bottom = 4.dp)
                                .clickable { onJumpToMessage(msg.replyToMessageId) }
                        ) {
                            Row(
                                modifier = Modifier.padding(horizontal = 8.dp, vertical = 5.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(6.dp)
                            ) {
                                Box(
                                    modifier = Modifier
                                        .width(2.5.dp)
                                        .height(24.dp)
                                        .background(Color(0xFF4CA9F7))
                                )
                                Column {
                                    Text(
                                        text = msg.replyToSenderName.ifBlank { "Reply" },
                                        fontSize = 11.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = Color(0xFF4CA9F7),
                                        maxLines = 1
                                    )
                                    Text(
                                        text = msg.replyToPreview,
                                        fontSize = 11.5.sp,
                                        color = Color.White.copy(alpha = 0.85f),
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis
                                    )
                                }
                            }
                        }
                    }
                    AnimatedStickerCanvas(
                        stickerId = msg.stickerId.ifBlank { "pigeon_wave" },
                        animPreset = msg.animPreset.ifBlank { "bounce" },
                        emoji = msg.stickerEmoji.ifBlank { "🕊️" },
                        primaryHex = msg.primaryColor.ifBlank { "#4298F5" },
                        secondaryHex = msg.secondaryColor.ifBlank { "#9E44C8" },
                        accentHex = msg.accentColor.ifBlank { "#28C964" },
                        sizeDp = 138.dp,
                        isPlaying = true
                    )
                    Surface(
                        shape = RoundedCornerShape(10.dp),
                        color = Color.Black.copy(alpha = 0.42f)
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 8.dp, vertical = 3.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(4.dp)
                        ) {
                            Text(
                                text = formatMessageTime(msg.createdAtMs),
                                fontSize = 10.5.sp,
                                color = Color.White.copy(alpha = 0.88f)
                            )
                            if (isMine) {
                                MessageDeliveryIndicator(
                                    status = if (msg.isPendingSync) "sending" else msg.deliveryStatus,
                                    peerDisplayName = peerDisplayName,
                                    peerAvatarUrl = peerAvatarUrl,
                                    allowReadReceipts = allowReadReceipts,
                                    tint = Color.White
                                )
                            }
                        }
                    }
                }
            } else {
                val bubbleShape = RoundedCornerShape(
                    topStart = 18.dp,
                    topEnd = 18.dp,
                    bottomStart = if (isMine) 18.dp else 4.dp,
                    bottomEnd = if (isMine) 4.dp else 18.dp
                )
                Box(
                    modifier = Modifier
                        .widthIn(min = 84.dp, max = 310.dp)
                        .clip(bubbleShape)
                        .then(
                            if (isMine) Modifier.background(outgoingBrush)
                            else Modifier.background(palette.incomingBubble)
                        )
                        .combinedClickable(
                            onClick = { if (isVoice) onPlayVoice() },
                            onLongClick = onLongClick
                        )
                        .padding(horizontal = 13.dp, vertical = 9.dp)
                        .testTag("chat_bubble_${msg.id}")
                ) {
                    val textColor = if (isMine) palette.outgoingText else palette.incomingText
                    val metaColor = if (isMine) palette.outgoingMeta else palette.incomingMeta

                    Column {
                        if (msg.isForwarded) {
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(4.dp),
                                modifier = Modifier.padding(bottom = 3.dp)
                            ) {
                                Icon(
                                    imageVector = Icons.AutoMirrored.Rounded.Forward,
                                    contentDescription = null,
                                    tint = metaColor,
                                    modifier = Modifier.size(12.dp)
                                )
                                Text(
                                    text = stringResource(id = R.string.chat_msg_forwarded_tag),
                                    fontSize = 11.sp,
                                    fontStyle = FontStyle.Italic,
                                    fontWeight = FontWeight.Medium,
                                    color = metaColor
                                )
                            }
                        }
                        if (msg.replyToMessageId.isNotBlank()) {
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(bottom = 6.dp)
                                    .clip(RoundedCornerShape(8.dp))
                                    .background(Color.Black.copy(alpha = if (isMine) 0.16f else 0.12f))
                                    .clickable { onJumpToMessage(msg.replyToMessageId) }
                                    .padding(horizontal = 8.dp, vertical = 5.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(7.dp)
                            ) {
                                Box(
                                    modifier = Modifier
                                        .width(2.5.dp)
                                        .height(26.dp)
                                        .clip(RoundedCornerShape(2.dp))
                                        .background(if (isMine) Color.White else Color(0xFF4CA9F7))
                                )
                                Column {
                                    Text(
                                        text = msg.replyToSenderName.ifBlank { "Reply" },
                                        fontSize = 11.5.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = if (isMine) Color.White else Color(0xFF4CA9F7),
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis
                                    )
                                    Text(
                                        text = msg.replyToPreview,
                                        fontSize = 12.sp,
                                        color = textColor.copy(alpha = 0.85f),
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis
                                    )
                                }
                            }
                        }

                        if (isVoice) {
                            if (msg.isConsumed) {
                                Text(
                                    text = stringResource(id = R.string.chat_voice_removed),
                                    style = MaterialTheme.typography.bodyMedium,
                                    color = textColor.copy(alpha = 0.72f)
                                )
                            } else {
                                Row(
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(10.dp)
                                ) {
                                    Box(
                                        modifier = Modifier
                                            .size(38.dp)
                                            .clip(CircleShape)
                                            .background(Color.White.copy(alpha = if (isMine) 0.22f else 0.14f)),
                                        contentAlignment = Alignment.Center
                                    ) {
                                        Icon(
                                            imageVector = if (isPlayingVoice) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                                            contentDescription = "Play voice note",
                                            tint = textColor,
                                            modifier = Modifier.size(20.dp)
                                        )
                                    }
                                    Column(modifier = Modifier.weight(1f)) {
                                        Row(
                                            verticalAlignment = Alignment.CenterVertically,
                                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                                        ) {
                                            Text(
                                                text = if (activeViewOnceRemainingSec > 0) {
                                                    "${activeViewOnceRemainingSec}s"
                                                } else {
                                                    formatDurationMs(msg.durationMs.coerceAtLeast(1000))
                                                },
                                                style = MaterialTheme.typography.labelLarge,
                                                color = textColor
                                            )
                                            if (msg.isViewOnce) {
                                                Box(
                                                    modifier = Modifier
                                                        .size(20.dp)
                                                        .clip(CircleShape)
                                                        .border(1.4.dp, textColor, CircleShape),
                                                    contentAlignment = Alignment.Center
                                                ) {
                                                    Text(
                                                        text = "1",
                                                        fontSize = 10.sp,
                                                        fontWeight = FontWeight.Bold,
                                                        color = textColor
                                                    )
                                                }
                                            }
                                        }
                                        Text(
                                            text = if (msg.isViewOnce) "View-once voice (${msg.viewOnceTimerSec.coerceAtLeast(5)}s)"
                                            else "Voice note",
                                            fontSize = 11.sp,
                                            color = metaColor
                                        )
                                    }
                                }
                            }
                        } else {
                            val isLong = msg.body.length > 220
                            val displayed = if (isLong && !expandedLongText) {
                                msg.body.take(220) + "…"
                            } else {
                                msg.body
                            }
                            val linkColor = if (isMine) Color(0xFFE0F2FE) else palette.senderNameColor
                            val otpHighlightBg = if (isMine) {
                                Color.White.copy(alpha = 0.20f)
                            } else {
                                palette.senderNameColor.copy(alpha = 0.16f)
                            }
                            MessageSpanRenderer(
                                text = displayed,
                                isMine = isMine,
                                textColor = textColor,
                                linkColor = linkColor,
                                otpHighlightBg = otpHighlightBg,
                                textStyle = MaterialTheme.typography.bodyLarge.copy(fontSize = 15.sp, lineHeight = 20.sp),
                                regionHint = regionHint,
                                onDetectionTapped = onSmartDetectionTapped,
                                onOtpCopied = onOtpCopied
                            )
                            if (isLong) {
                                Spacer(modifier = Modifier.height(3.dp))
                                Text(
                                    text = stringResource(id = if (expandedLongText) R.string.feed_read_less else R.string.feed_read_more),
                                    style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.SemiBold),
                                    color = metaColor,
                                    modifier = Modifier.clickable { expandedLongText = !expandedLongText }
                                )
                            }
                        }

                        Spacer(modifier = Modifier.height(4.dp))
                        Row(
                            modifier = Modifier.align(Alignment.End),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(5.dp)
                        ) {
                            if (msg.isEdited) {
                                Text(
                                    text = stringResource(id = R.string.chat_msg_edited_tag),
                                    fontSize = 10.sp,
                                    fontStyle = FontStyle.Italic,
                                    color = metaColor
                                )
                            }
                            Text(
                                text = formatMessageTime(msg.createdAtMs),
                                fontSize = 10.5.sp,
                                color = metaColor
                            )
                            if (isMine) {
                                MessageDeliveryIndicator(
                                    status = if (msg.isPendingSync) "sending" else msg.deliveryStatus,
                                    peerDisplayName = peerDisplayName,
                                    peerAvatarUrl = peerAvatarUrl,
                                    allowReadReceipts = allowReadReceipts,
                                    tint = metaColor
                                )
                            }
                        }
                    }
                }
            }

            if (groupedReactions.isNotEmpty()) {
                Spacer(modifier = Modifier.height(4.dp))
                FlowRow(
                    horizontalArrangement = Arrangement.spacedBy(5.dp),
                    verticalArrangement = Arrangement.spacedBy(4.dp),
                    modifier = Modifier.padding(horizontal = 2.dp)
                ) {
                    groupedReactions.forEach { (emoji, count, isSelected) ->
                        Surface(
                            shape = RoundedCornerShape(14.dp),
                            color = if (isSelected) Color(0xFF3A9FF5).copy(alpha = 0.86f) else Color(0xFF1F2733).copy(alpha = 0.80f),
                            modifier = Modifier
                                .border(
                                    width = 1.dp,
                                    color = if (isSelected) Color(0xFF81C6FF) else Color.White.copy(alpha = 0.14f),
                                    shape = RoundedCornerShape(14.dp)
                                )
                                .clickable { onToggleReaction(emoji) }
                                .testTag("bubble_reaction_${msg.id}_$emoji")
                        ) {
                            Row(
                                modifier = Modifier.padding(horizontal = 8.dp, vertical = 3.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(4.dp)
                            ) {
                                Text(text = emoji, fontSize = 13.5.sp)
                                if (count > 1) {
                                    Text(
                                        text = count.toString(),
                                        fontSize = 11.5.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = Color.White
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun MessageDeliveryIndicator(
    status: String,
    peerDisplayName: String,
    peerAvatarUrl: String,
    allowReadReceipts: Boolean,
    tint: Color
) {
    val effective = when (status.lowercase()) {
        "seen" -> if (allowReadReceipts) "seen" else "delivered"
        "delivered" -> "delivered"
        "sending", "queued" -> "sending"
        "failed" -> "failed"
        else -> "sent"
    }

    when (effective) {
        "failed" -> {
            Icon(
                imageVector = Icons.Rounded.Close,
                contentDescription = "Failed to send",
                tint = MaterialTheme.colorScheme.error,
                modifier = Modifier.size(14.dp)
            )
        }
        "sending" -> {
            val inf = rememberInfiniteTransition(label = "clock_tick")
            val handAngle by inf.animateFloat(
                initialValue = 0f,
                targetValue = 360f,
                animationSpec = infiniteRepeatable(
                    animation = tween(1600, easing = LinearEasing),
                    repeatMode = RepeatMode.Restart
                ),
                label = "clock_hand"
            )
            Canvas(modifier = Modifier.size(14.dp)) {
                val c = Offset(size.width / 2f, size.height / 2f)
                val r = size.minDimension * 0.44f
                drawCircle(tint, radius = r, center = c, style = Stroke(width = 1.6f))
                val rad = (handAngle - 90f) * Math.PI / 180.0
                drawLine(
                    color = tint,
                    start = c,
                    end = Offset(c.x + cos(rad).toFloat() * r * 0.65f, c.y + sin(rad).toFloat() * r * 0.65f),
                    strokeWidth = 1.6f,
                    cap = StrokeCap.Round
                )
            }
        }
        "sent" -> {
            Icon(
                imageVector = Icons.Rounded.Check,
                contentDescription = "Sent",
                tint = tint,
                modifier = Modifier.size(14.dp)
            )
        }
        "delivered" -> {
            Box(
                modifier = Modifier
                    .size(15.dp)
                    .clip(CircleShape)
                    .background(Color(0xFFE53935)),
                contentAlignment = Alignment.Center
            ) {
                Icon(
                    imageVector = Icons.Rounded.Check,
                    contentDescription = "Delivered",
                    tint = Color.White,
                    modifier = Modifier.size(10.dp)
                )
            }
        }
        "seen" -> {
            ChatAvatarCircle(
                name = peerDisplayName,
                avatarUrl = peerAvatarUrl,
                sizeDp = 15.dp,
                fontSizeSp = 7.5f
            )
        }
    }
}

@Composable
private fun VoiceRecordingComposerBar(
    isPaused: Boolean,
    recordingMs: Int,
    isViewOnce: Boolean,
    viewOnceTimerSec: Int,
    pillBg: Color,
    pillBorder: Color,
    onCancel: () -> Unit,
    onTogglePausePlay: () -> Unit,
    onToggleViewOnce: () -> Unit,
    onCycleViewOnceTimer: () -> Unit,
    onSend: () -> Unit
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 12.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        Row(
            modifier = Modifier
                .weight(1f)
                .height(52.dp)
                .clip(RoundedCornerShape(26.dp))
                .background(pillBg)
                .border(1.dp, pillBorder, RoundedCornerShape(26.dp))
                .padding(horizontal = 6.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            IconButton(
                onClick = onCancel,
                modifier = Modifier
                    .size(44.dp)
                    .testTag("voice_cancel_button")
            ) {
                Icon(
                    imageVector = Icons.Rounded.Delete,
                    contentDescription = "Cancel voice note",
                    tint = Color(0xFFFF6B6B),
                    modifier = Modifier.size(20.dp)
                )
            }
            Box(
                modifier = Modifier
                    .size(8.dp)
                    .clip(CircleShape)
                    .background(if (isPaused) Color.Gray else Color(0xFFFF4B4B))
            )
            Spacer(modifier = Modifier.width(8.dp))
            Text(
                text = formatDurationMs(recordingMs),
                color = Color.White,
                fontSize = 14.sp,
                fontWeight = FontWeight.SemiBold,
                modifier = Modifier.weight(1f)
            )
            IconButton(
                onClick = onTogglePausePlay,
                modifier = Modifier
                    .size(44.dp)
                    .testTag("voice_pause_preview_button")
            ) {
                Icon(
                    imageVector = if (isPaused) Icons.Rounded.PlayArrow else Icons.Rounded.Pause,
                    contentDescription = if (isPaused) "Preview voice note" else "Pause recording",
                    tint = Color.White,
                    modifier = Modifier.size(20.dp)
                )
            }
            // View-once toggle "1"
            Box(
                modifier = Modifier
                    .size(34.dp)
                    .clip(CircleShape)
                    .background(if (isViewOnce) Color(0xFF3A9FF5) else Color.White.copy(alpha = 0.14f))
                    .border(1.2.dp, Color.White.copy(alpha = 0.8f), CircleShape)
                    .clickable(onClick = onToggleViewOnce)
                    .testTag("voice_view_once_toggle"),
                contentAlignment = Alignment.Center
            ) {
                Text(
                    text = "1",
                    color = Color.White,
                    fontSize = 12.sp,
                    fontWeight = FontWeight.Bold
                )
            }
            if (isViewOnce) {
                Spacer(modifier = Modifier.width(6.dp))
                Surface(
                    shape = RoundedCornerShape(12.dp),
                    color = Color(0xFF3A9FF5).copy(alpha = 0.35f),
                    modifier = Modifier
                        .clickable(onClick = onCycleViewOnceTimer)
                        .testTag("voice_view_once_timer")
                ) {
                    Text(
                        text = "${viewOnceTimerSec}s",
                        color = Color.White,
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        modifier = Modifier.padding(horizontal = 8.dp, vertical = 4.dp)
                    )
                }
            }
        }

        IconButton(
            onClick = onSend,
            modifier = Modifier
                .size(50.dp)
                .clip(CircleShape)
                .background(Color(0xFF3A9FF5))
                .testTag("voice_send_button")
        ) {
            Icon(
                imageVector = Icons.AutoMirrored.Rounded.Send,
                contentDescription = stringResource(id = R.string.chat_send_cd),
                tint = Color.White,
                modifier = Modifier.size(22.dp)
            )
        }
    }
}

@Composable
fun ChatAvatarCircle(
    name: String,
    avatarUrl: String,
    sizeDp: androidx.compose.ui.unit.Dp,
    fontSizeSp: Float = 13f
) {
    val resolved = TelefamNetworkClient.resolveMediaUrl(avatarUrl)
    val initials = name.trim().split(Regex("\\s+"))
        .filter { it.isNotEmpty() }
        .take(2)
        .joinToString("") { it.take(1).uppercase() }
        .ifBlank { "TF" }

    if (resolved.isNotBlank()) {
        AsyncImage(
            model = resolved,
            contentDescription = name,
            contentScale = ContentScale.Crop,
            modifier = Modifier
                .size(sizeDp)
                .clip(CircleShape)
                .background(Color(0xFF3B82F6))
        )
    } else {
        Box(
            modifier = Modifier
                .size(sizeDp)
                .clip(CircleShape)
                .background(
                    Brush.linearGradient(
                        listOf(Color(0xFF4CA9F7), Color(0xFF2874C8))
                    )
                ),
            contentAlignment = Alignment.Center
        ) {
            Text(
                text = initials,
                color = Color.White,
                fontSize = fontSizeSp.sp,
                fontWeight = FontWeight.Bold,
                maxLines = 1
            )
        }
    }
}

private fun formatMessageTime(ms: Long): String {
    if (ms <= 0L) return ""
    val fmt = SimpleDateFormat("HH:mm", Locale.getDefault())
    return fmt.format(Date(ms))
}

private fun formatPeerLastSeen(ms: Long): String {
    val diffSec = ((System.currentTimeMillis() - ms) / 1000L).coerceAtLeast(0L)
    return when {
        diffSec < 60L -> "last seen just now"
        diffSec < 3600L -> "last seen ${diffSec / 60L}m ago"
        diffSec < 86400L -> "last seen ${diffSec / 3600L}h ago"
        else -> "last seen ${SimpleDateFormat("MMM d", Locale.getDefault()).format(Date(ms))}"
    }
}

private fun formatDurationMs(ms: Int): String {
    val totalSec = (ms / 1000).coerceAtLeast(0)
    val min = totalSec / 60
    val sec = totalSec % 60
    return String.format(Locale.US, "%d:%02d", min, sec)
}
