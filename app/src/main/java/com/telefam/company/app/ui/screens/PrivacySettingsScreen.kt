package com.telefam.company.app.ui.screens

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.telefam.company.app.R
import com.telefam.company.app.network.PrivacySettingsDto
import com.telefam.company.app.ui.theme.TelefamChatThemes

private enum class PrivacyIconKind {
    CAMERA,
    ONLINE_DOT,
    TYPING_BUBBLE,
    READ_RECEIPT,
    FORWARD_ARROW,
    COPY_SHEETS,
    SAVE_MEDIA,
    MESSAGE_REQUEST,
    CALL_PHONE,
    THEME_PALETTE
}

private val PrivacyCrimson = Color(0xFFD90707)
private val PrivacyCrimsonDark = Color(0xFFB30505)

@Composable
fun PrivacySettingsScreen(
    isDarkTheme: Boolean,
    settings: PrivacySettingsDto,
    toastMessage: String?,
    onBack: () -> Unit,
    onUpdateScreenshot: (String) -> Unit,
    onUpdateOnline: (String) -> Unit,
    onUpdateTyping: (String) -> Unit,
    onUpdateReadReceipt: (Boolean) -> Unit,
    onUpdateForward: (String) -> Unit,
    onUpdateCopy: (String) -> Unit,
    onUpdateSaveMedia: (String) -> Unit,
    onUpdateMessageRequest: (Boolean) -> Unit,
    onUpdateCall: (String) -> Unit,
    onUpdateChangeThemePermission: (String) -> Unit,
    onOpenThemeSelector: () -> Unit,
    onClearToast: () -> Unit
) {
    BackHandler { onBack() }

    val snackbarHostState = remember { SnackbarHostState() }
    LaunchedEffect(toastMessage) {
        if (!toastMessage.isNullOrBlank()) {
            snackbarHostState.currentSnackbarData?.dismiss()
            snackbarHostState.showSnackbar(toastMessage)
            onClearToast()
        }
    }

    val screenBg = if (isDarkTheme) Color(0xFF121316) else Color(0xFFF6F7F9)
    val cardBg = if (isDarkTheme) Color(0xFF1B1D22) else Color.White
    val cardBorder = if (isDarkTheme) Color(0xFF2B2E36) else Color(0xFFEBECEF)
    val titleColor = if (isDarkTheme) Color(0xFFF3F4F6) else Color(0xFF111827)
    val subColor = if (isDarkTheme) Color(0xFF9CA3AF) else Color(0xFF6B7280)
    val pillBg = if (isDarkTheme) Color(0xFF3A181B) else Color(0xFFFDECEC)
    val pillBorder = if (isDarkTheme) Color(0xFF6B2328) else Color(0xFFF8D0D0)
    val noteBg = if (isDarkTheme) Color(0xFF2B1518) else Color(0xFFFDECEF)
    val noteBorder = if (isDarkTheme) Color(0xFF5C2127) else Color(0xFFF8D4D8)
    val activeTheme = TelefamChatThemes.byId(settings.selectedThemeId)

    fun dropdownOptions(settingKey: String, defaults: List<Pair<String, String>>): List<Pair<String, String>> {
        val fromApi = settings.availableOptions[settingKey].orEmpty()
            .filter { it.enabled }
            .map { it.value to it.label }
        return if (fromApi.isNotEmpty()) fromApi else defaults
    }

    Scaffold(
        containerColor = screenBg,
        contentWindowInsets = WindowInsets(0, 0, 0, 0),
        snackbarHost = { SnackbarHost(hostState = snackbarHostState) }
    ) { innerPadding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding)
                .windowInsetsPadding(WindowInsets.navigationBars)
        ) {
            PrivacyWaveHeader(
                onBack = onBack,
                onLockBadgeClick = onOpenThemeSelector
            )

            Box(
                modifier = Modifier
                    .weight(1f)
                    .fillMaxWidth(),
                contentAlignment = Alignment.TopCenter
            ) {
                LazyColumn(
                    modifier = Modifier
                        .fillMaxSize()
                        .widthIn(max = 680.dp),
                    contentPadding = PaddingValues(horizontal = 14.dp, vertical = 12.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    // Top Shield Intro Card
                    item {
                        Surface(
                            shape = RoundedCornerShape(16.dp),
                            color = cardBg,
                            border = BorderStroke(1.dp, cardBorder),
                            shadowElevation = if (isDarkTheme) 0.dp else 1.dp,
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(horizontal = 16.dp, vertical = 14.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(14.dp)
                            ) {
                                ShieldLockGraphic(modifier = Modifier.size(40.dp))
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(
                                        text = stringResource(id = R.string.privacy_hero_title),
                                        style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                                        color = titleColor
                                    )
                                    Spacer(modifier = Modifier.height(2.dp))
                                    Text(
                                        text = stringResource(id = R.string.privacy_hero_subtitle),
                                        style = MaterialTheme.typography.bodySmall,
                                        color = subColor
                                    )
                                }
                            }
                        }
                    }

                    // Crimson Pill Section Banner
                    item {
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(vertical = 2.dp)
                                .clip(RoundedCornerShape(20.dp))
                                .background(
                                    Brush.horizontalGradient(
                                        listOf(Color(0xFFE00808), Color(0xFFC20606))
                                    )
                                )
                                .padding(horizontal = 18.dp, vertical = 9.dp)
                        ) {
                            Text(
                                text = stringResource(id = R.string.privacy_section_options),
                                color = Color.White,
                                fontWeight = FontWeight.Bold,
                                fontSize = 15.sp
                            )
                        }
                    }

                    // 1. Who Can Screenshot
                    item {
                        PrivacyDropdownRow(
                            iconKind = PrivacyIconKind.CAMERA,
                            title = stringResource(id = R.string.privacy_screenshot_title),
                            subtitle = stringResource(id = R.string.privacy_screenshot_sub),
                            currentValue = settings.whoCanScreenshot,
                            options = dropdownOptions("who_can_screenshot", listOf("anyone" to "Anyone", "nobody" to "Nobody")),
                            cardBg = cardBg,
                            cardBorder = cardBorder,
                            titleColor = titleColor,
                            subColor = subColor,
                            pillBg = pillBg,
                            pillBorder = pillBorder,
                            testTag = "privacy_dropdown_screenshot",
                            onSelect = onUpdateScreenshot
                        )
                    }

                    // 2. Online Indicators
                    item {
                        PrivacyDropdownRow(
                            iconKind = PrivacyIconKind.ONLINE_DOT,
                            title = stringResource(id = R.string.privacy_online_title),
                            subtitle = stringResource(id = R.string.privacy_online_sub),
                            currentValue = settings.onlineIndicators,
                            options = dropdownOptions("online_indicators", listOf("anyone" to "Anyone", "nobody" to "Nobody")),
                            cardBg = cardBg,
                            cardBorder = cardBorder,
                            titleColor = titleColor,
                            subColor = subColor,
                            pillBg = pillBg,
                            pillBorder = pillBorder,
                            testTag = "privacy_dropdown_online",
                            onSelect = onUpdateOnline
                        )
                    }

                    // 3. Typing Indicators
                    item {
                        PrivacyDropdownRow(
                            iconKind = PrivacyIconKind.TYPING_BUBBLE,
                            title = stringResource(id = R.string.privacy_typing_title),
                            subtitle = stringResource(id = R.string.privacy_typing_sub),
                            currentValue = settings.typingIndicators,
                            options = dropdownOptions("typing_indicators", listOf("anyone" to "Anyone", "nobody" to "Nobody")),
                            cardBg = cardBg,
                            cardBorder = cardBorder,
                            titleColor = titleColor,
                            subColor = subColor,
                            pillBg = pillBg,
                            pillBorder = pillBorder,
                            testTag = "privacy_dropdown_typing",
                            onSelect = onUpdateTyping
                        )
                    }

                    // 4. Read Receipt
                    item {
                        PrivacyToggleRow(
                            iconKind = PrivacyIconKind.READ_RECEIPT,
                            title = stringResource(id = R.string.privacy_read_receipt_title),
                            subtitle = stringResource(id = R.string.privacy_read_receipt_sub),
                            checked = settings.readReceipts,
                            cardBg = cardBg,
                            cardBorder = cardBorder,
                            titleColor = titleColor,
                            subColor = subColor,
                            isDarkTheme = isDarkTheme,
                            testTag = "privacy_switch_read_receipt",
                            onCheckedChange = onUpdateReadReceipt
                        )
                    }

                    // 5. Forward Message
                    item {
                        PrivacyDropdownRow(
                            iconKind = PrivacyIconKind.FORWARD_ARROW,
                            title = stringResource(id = R.string.privacy_forward_title),
                            subtitle = stringResource(id = R.string.privacy_forward_sub),
                            currentValue = settings.forwardMessage,
                            options = dropdownOptions("forward_message", listOf("anyone" to "Anyone", "nobody" to "Nobody")),
                            cardBg = cardBg,
                            cardBorder = cardBorder,
                            titleColor = titleColor,
                            subColor = subColor,
                            pillBg = pillBg,
                            pillBorder = pillBorder,
                            testTag = "privacy_dropdown_forward",
                            onSelect = onUpdateForward
                        )
                    }

                    // 6. Copy
                    item {
                        PrivacyDropdownRow(
                            iconKind = PrivacyIconKind.COPY_SHEETS,
                            title = stringResource(id = R.string.privacy_copy_title),
                            subtitle = stringResource(id = R.string.privacy_copy_sub),
                            currentValue = settings.copyMessages,
                            options = dropdownOptions("copy_messages", listOf("everyone" to "Everyone", "nobody" to "Nobody")),
                            cardBg = cardBg,
                            cardBorder = cardBorder,
                            titleColor = titleColor,
                            subColor = subColor,
                            pillBg = pillBg,
                            pillBorder = pillBorder,
                            testTag = "privacy_dropdown_copy",
                            onSelect = onUpdateCopy
                        )
                    }

                    // 7. Save Media
                    item {
                        PrivacyDropdownRow(
                            iconKind = PrivacyIconKind.SAVE_MEDIA,
                            title = stringResource(id = R.string.privacy_save_media_title),
                            subtitle = stringResource(id = R.string.privacy_save_media_sub),
                            currentValue = settings.saveMedia,
                            options = dropdownOptions("save_media", listOf("anyone" to "Anyone", "nobody" to "Nobody")),
                            cardBg = cardBg,
                            cardBorder = cardBorder,
                            titleColor = titleColor,
                            subColor = subColor,
                            pillBg = pillBg,
                            pillBorder = pillBorder,
                            testTag = "privacy_dropdown_save_media",
                            onSelect = onUpdateSaveMedia
                        )
                    }

                    // 8. Message Request
                    item {
                        PrivacyToggleRow(
                            iconKind = PrivacyIconKind.MESSAGE_REQUEST,
                            title = stringResource(id = R.string.privacy_message_request_title),
                            subtitle = stringResource(id = R.string.privacy_message_request_sub),
                            checked = settings.messageRequest,
                            cardBg = cardBg,
                            cardBorder = cardBorder,
                            titleColor = titleColor,
                            subColor = subColor,
                            isDarkTheme = isDarkTheme,
                            testTag = "privacy_switch_message_request",
                            onCheckedChange = onUpdateMessageRequest
                        )
                    }

                    // 9. Call
                    item {
                        PrivacyDropdownRow(
                            iconKind = PrivacyIconKind.CALL_PHONE,
                            title = stringResource(id = R.string.privacy_call_title),
                            subtitle = stringResource(id = R.string.privacy_call_sub),
                            currentValue = settings.callPermission,
                            options = dropdownOptions("call_permission", listOf("everyone" to "Everyone", "nobody" to "Nobody")),
                            cardBg = cardBg,
                            cardBorder = cardBorder,
                            titleColor = titleColor,
                            subColor = subColor,
                            pillBg = pillBg,
                            pillBorder = pillBorder,
                            testTag = "privacy_dropdown_call",
                            onSelect = onUpdateCall
                        )
                    }

                    // 10. Change Theme (with dropdown + quick launch into 10 Themes selector)
                    item {
                        Surface(
                            shape = RoundedCornerShape(16.dp),
                            color = cardBg,
                            border = BorderStroke(1.dp, cardBorder),
                            shadowElevation = if (isDarkTheme) 0.dp else 1.dp,
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Column(modifier = Modifier.fillMaxWidth()) {
                                PrivacyDropdownRowInner(
                                    iconKind = PrivacyIconKind.THEME_PALETTE,
                                    title = stringResource(id = R.string.privacy_theme_title),
                                    subtitle = stringResource(id = R.string.privacy_theme_sub),
                                    currentValue = settings.changeThemePermission,
                                    options = dropdownOptions(
                                        "change_theme_permission",
                                        listOf("default" to "Default", "anyone" to "Anyone", "nobody" to "Nobody")
                                    ),
                                    titleColor = titleColor,
                                    subColor = subColor,
                                    pillBg = pillBg,
                                    pillBorder = pillBorder,
                                    testTag = "privacy_dropdown_change_theme",
                                    onTitleAreaClick = onOpenThemeSelector,
                                    onSelect = onUpdateChangeThemePermission
                                )

                                // Compact inline theme picker chip inside Change Theme card
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clickable(onClick = onOpenThemeSelector)
                                        .padding(start = 60.dp, end = 14.dp, bottom = 12.dp)
                                        .testTag("privacy_open_theme_selector"),
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.SpaceBetween
                                ) {
                                    Row(
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                                    ) {
                                        Text(text = activeTheme.emoji, fontSize = 16.sp)
                                        Text(
                                            text = "Active: ${activeTheme.name}",
                                            fontSize = 12.sp,
                                            fontWeight = FontWeight.Medium,
                                            color = subColor
                                        )
                                    }
                                    Surface(
                                        shape = RoundedCornerShape(14.dp),
                                        color = pillBg,
                                        border = BorderStroke(1.dp, pillBorder)
                                    ) {
                                        Text(
                                            text = stringResource(id = R.string.privacy_select_theme_cta) + "  ›",
                                            color = if (isDarkTheme) Color(0xFFFF8C8C) else PrivacyCrimson,
                                            fontSize = 12.sp,
                                            fontWeight = FontWeight.SemiBold,
                                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 5.dp)
                                        )
                                    }
                                }
                            }
                        }
                    }

                    // Bottom Note Banner
                    item {
                        Surface(
                            shape = RoundedCornerShape(16.dp),
                            color = noteBg,
                            border = BorderStroke(1.dp, noteBorder),
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(top = 2.dp, bottom = 14.dp)
                        ) {
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(horizontal = 16.dp, vertical = 14.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(14.dp)
                            ) {
                                InfoCircleRedIcon(modifier = Modifier.size(28.dp))
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(
                                        text = stringResource(id = R.string.privacy_note_label),
                                        color = if (isDarkTheme) Color(0xFFFF8A8A) else PrivacyCrimson,
                                        fontWeight = FontWeight.Bold,
                                        fontSize = 14.sp
                                    )
                                    Spacer(modifier = Modifier.height(2.dp))
                                    Text(
                                        text = stringResource(id = R.string.privacy_note_body),
                                        color = if (isDarkTheme) Color(0xFFE5CDD0) else Color(0xFF3F2B30),
                                        fontSize = 12.5.sp,
                                        lineHeight = 17.sp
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
private fun PrivacyWaveHeader(
    onBack: () -> Unit,
    onLockBadgeClick: () -> Unit
) {
    Box(
        modifier = Modifier
            .fillMaxWidth()
            .background(
                Brush.verticalGradient(
                    listOf(Color(0xFFE50909), Color(0xFFC20606))
                )
            )
            .windowInsetsPadding(WindowInsets.statusBars)
    ) {
        // Curved crimson wave silhouette matching Image 1
        Canvas(
            modifier = Modifier
                .fillMaxWidth()
                .height(84.dp)
        ) {
            val w = size.width
            val h = size.height
            val wave1 = Path().apply {
                moveTo(0f, h * 0.25f)
                cubicTo(w * 0.28f, h * 0.85f, w * 0.65f, -h * 0.05f, w, h * 0.55f)
                lineTo(w, h)
                lineTo(0f, h)
                close()
            }
            drawPath(wave1, color = Color(0x28000000))

            val bottomCut = Path().apply {
                moveTo(0f, h * 0.82f)
                cubicTo(w * 0.25f, h * 1.04f, w * 0.72f, h * 0.66f, w, h * 0.90f)
                lineTo(w, h)
                lineTo(0f, h)
                close()
            }
            drawPath(bottomCut, color = Color(0x16FFFFFF))
        }

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .height(74.dp)
                .padding(horizontal = 16.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            Box(
                modifier = Modifier
                    .size(48.dp)
                    .clip(CircleShape)
                    .clickable(onClick = onBack)
                    .testTag("privacy_back_button"),
                contentAlignment = Alignment.Center
            ) {
                Box(
                    modifier = Modifier
                        .size(38.dp)
                        .clip(CircleShape)
                        .background(Color(0x66000000)),
                    contentAlignment = Alignment.Center
                ) {
                    Canvas(modifier = Modifier.size(16.dp)) {
                        val p = Path().apply {
                            moveTo(size.width * 0.65f, size.height * 0.15f)
                            lineTo(size.width * 0.25f, size.height * 0.5f)
                            lineTo(size.width * 0.65f, size.height * 0.85f)
                        }
                        drawPath(
                            p,
                            color = Color.White,
                            style = Stroke(width = 3.2f, cap = StrokeCap.Round, join = StrokeJoin.Round)
                        )
                    }
                }
            }

            Text(
                text = stringResource(id = R.string.privacy_title),
                color = Color.White,
                fontWeight = FontWeight.Bold,
                fontSize = 20.sp
            )

            Box(
                modifier = Modifier
                    .size(48.dp)
                    .clip(CircleShape)
                    .clickable(onClick = onLockBadgeClick)
                    .semantics { contentDescription = "Themes & Privacy Lock" }
                    .testTag("privacy_header_lock_button"),
                contentAlignment = Alignment.Center
            ) {
                Box(
                    modifier = Modifier
                        .size(38.dp)
                        .clip(CircleShape)
                        .background(Color(0x66000000)),
                    contentAlignment = Alignment.Center
                ) {
                    Canvas(modifier = Modifier.size(18.dp)) {
                        drawRoundRect(
                            color = Color.White,
                            topLeft = Offset(size.width * 0.2f, size.height * 0.44f),
                            size = Size(size.width * 0.6f, size.height * 0.46f),
                            cornerRadius = CornerRadius(4f)
                        )
                        drawArc(
                            color = Color.White,
                            startAngle = 180f,
                            sweepAngle = 180f,
                            useCenter = false,
                            topLeft = Offset(size.width * 0.3f, size.height * 0.12f),
                            size = Size(size.width * 0.4f, size.height * 0.52f),
                            style = Stroke(width = 2.8f, cap = StrokeCap.Round)
                        )
                        drawCircle(
                            color = Color(0xFF7F0404),
                            radius = 2.2f,
                            center = Offset(size.width * 0.5f, size.height * 0.66f)
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun PrivacyDropdownRow(
    iconKind: PrivacyIconKind,
    title: String,
    subtitle: String,
    currentValue: String,
    options: List<Pair<String, String>>,
    cardBg: Color,
    cardBorder: Color,
    titleColor: Color,
    subColor: Color,
    pillBg: Color,
    pillBorder: Color,
    testTag: String,
    onSelect: (String) -> Unit
) {
    Surface(
        shape = RoundedCornerShape(16.dp),
        color = cardBg,
        border = BorderStroke(1.dp, cardBorder),
        shadowElevation = 0.5.dp,
        modifier = Modifier.fillMaxWidth()
    ) {
        PrivacyDropdownRowInner(
            iconKind = iconKind,
            title = title,
            subtitle = subtitle,
            currentValue = currentValue,
            options = options,
            titleColor = titleColor,
            subColor = subColor,
            pillBg = pillBg,
            pillBorder = pillBorder,
            testTag = testTag,
            onTitleAreaClick = null,
            onSelect = onSelect
        )
    }
}

@Composable
private fun PrivacyDropdownRowInner(
    iconKind: PrivacyIconKind,
    title: String,
    subtitle: String,
    currentValue: String,
    options: List<Pair<String, String>>,
    titleColor: Color,
    subColor: Color,
    pillBg: Color,
    pillBorder: Color,
    testTag: String,
    onTitleAreaClick: (() -> Unit)?,
    onSelect: (String) -> Unit
) {
    var expanded by remember { mutableStateOf(false) }
    val displayLabel = options.firstOrNull { it.first.equals(currentValue, ignoreCase = true) }?.second
        ?: currentValue.replaceFirstChar { it.uppercase() }

    Row(
        modifier = Modifier
            .fillMaxWidth()
            .let { mod -> if (onTitleAreaClick != null) mod.clickable(onClick = onTitleAreaClick) else mod }
            .padding(horizontal = 14.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        PrivacyOptionGraphic(kind = iconKind, modifier = Modifier.size(34.dp))

        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = title,
                color = titleColor,
                fontWeight = FontWeight.Bold,
                fontSize = 15.sp,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            Spacer(modifier = Modifier.height(2.dp))
            Text(
                text = subtitle,
                color = subColor,
                fontSize = 12.sp,
                lineHeight = 16.sp
            )
        }

        Box {
            Surface(
                shape = RoundedCornerShape(20.dp),
                color = pillBg,
                border = BorderStroke(1.dp, pillBorder),
                modifier = Modifier
                    .clip(RoundedCornerShape(20.dp))
                    .clickable { expanded = true }
                    .testTag(testTag)
            ) {
                Row(
                    modifier = Modifier.padding(horizontal = 13.dp, vertical = 8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    Text(
                        text = displayLabel,
                        color = PrivacyCrimson,
                        fontWeight = FontWeight.SemiBold,
                        fontSize = 13.sp
                    )
                    Canvas(modifier = Modifier.size(10.dp)) {
                        val p = Path().apply {
                            moveTo(size.width * 0.12f, size.height * 0.30f)
                            lineTo(size.width * 0.50f, size.height * 0.72f)
                            lineTo(size.width * 0.88f, size.height * 0.30f)
                        }
                        drawPath(
                            p,
                            color = PrivacyCrimson,
                            style = Stroke(width = 2.4f, cap = StrokeCap.Round, join = StrokeJoin.Round)
                        )
                    }
                }
            }

            DropdownMenu(
                expanded = expanded,
                onDismissRequest = { expanded = false }
            ) {
                options.forEach { (value, label) ->
                    val selected = value.equals(currentValue, ignoreCase = true)
                    DropdownMenuItem(
                        text = {
                            Text(
                                text = label,
                                fontWeight = if (selected) FontWeight.Bold else FontWeight.Normal,
                                color = if (selected) PrivacyCrimson else MaterialTheme.colorScheme.onSurface
                            )
                        },
                        onClick = {
                            expanded = false
                            if (!selected) onSelect(value)
                        }
                    )
                }
            }
        }
    }
}

@Composable
private fun PrivacyToggleRow(
    iconKind: PrivacyIconKind,
    title: String,
    subtitle: String,
    checked: Boolean,
    cardBg: Color,
    cardBorder: Color,
    titleColor: Color,
    subColor: Color,
    isDarkTheme: Boolean,
    testTag: String,
    onCheckedChange: (Boolean) -> Unit
) {
    Surface(
        shape = RoundedCornerShape(16.dp),
        color = cardBg,
        border = BorderStroke(1.dp, cardBorder),
        shadowElevation = 0.5.dp,
        modifier = Modifier.fillMaxWidth()
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 14.dp, vertical = 12.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            PrivacyOptionGraphic(kind = iconKind, modifier = Modifier.size(34.dp))

            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = title,
                    color = titleColor,
                    fontWeight = FontWeight.Bold,
                    fontSize = 15.sp
                )
                Spacer(modifier = Modifier.height(2.dp))
                Text(
                    text = subtitle,
                    color = subColor,
                    fontSize = 12.sp,
                    lineHeight = 16.sp
                )
            }

            Switch(
                checked = checked,
                onCheckedChange = onCheckedChange,
                modifier = Modifier.testTag(testTag),
                colors = SwitchDefaults.colors(
                    checkedThumbColor = Color.White,
                    checkedTrackColor = PrivacyCrimson,
                    uncheckedThumbColor = Color.White,
                    uncheckedTrackColor = if (isDarkTheme) Color(0xFF3F434E) else Color(0xFFD1D5DB),
                    uncheckedBorderColor = Color.Transparent
                )
            )
        }
    }
}

@Composable
private fun ShieldLockGraphic(modifier: Modifier = Modifier) {
    Canvas(modifier = modifier) {
        val w = size.width
        val h = size.height
        val shield = Path().apply {
            moveTo(w * 0.5f, h * 0.06f)
            lineTo(w * 0.9f, h * 0.22f)
            quadraticTo(w * 0.9f, h * 0.68f, w * 0.5f, h * 0.94f)
            quadraticTo(w * 0.1f, h * 0.68f, w * 0.1f, h * 0.22f)
            close()
        }
        drawPath(shield, color = Color(0xFFD90707))
        // White lock inside shield
        drawRoundRect(
            color = Color.White,
            topLeft = Offset(w * 0.34f, h * 0.45f),
            size = Size(w * 0.32f, h * 0.26f),
            cornerRadius = CornerRadius(4f)
        )
        drawArc(
            color = Color.White,
            startAngle = 180f,
            sweepAngle = 180f,
            useCenter = false,
            topLeft = Offset(w * 0.39f, h * 0.29f),
            size = Size(w * 0.22f, h * 0.26f),
            style = Stroke(width = 3.2f, cap = StrokeCap.Round)
        )
        drawCircle(color = Color(0xFFD90707), radius = 2.6f, center = Offset(w * 0.5f, h * 0.57f))
    }
}

@Composable
private fun InfoCircleRedIcon(modifier: Modifier = Modifier) {
    Canvas(modifier = modifier) {
        drawCircle(color = Color(0xFFE00808))
        drawCircle(
            color = Color.White,
            radius = size.minDimension * 0.08f,
            center = Offset(size.width * 0.5f, size.height * 0.30f)
        )
        drawLine(
            color = Color.White,
            start = Offset(size.width * 0.5f, size.height * 0.44f),
            end = Offset(size.width * 0.5f, size.height * 0.72f),
            strokeWidth = size.minDimension * 0.13f,
            cap = StrokeCap.Round
        )
    }
}

@Composable
private fun PrivacyOptionGraphic(kind: PrivacyIconKind, modifier: Modifier = Modifier) {
    Canvas(modifier = modifier) {
        val w = size.width
        val h = size.height
        when (kind) {
            PrivacyIconKind.CAMERA -> {
                val red = Color(0xFFF40B0B)
                val body = Path().apply {
                    moveTo(w * 0.12f, h * 0.34f)
                    lineTo(w * 0.31f, h * 0.34f)
                    lineTo(w * 0.38f, h * 0.22f)
                    lineTo(w * 0.62f, h * 0.22f)
                    lineTo(w * 0.69f, h * 0.34f)
                    lineTo(w * 0.88f, h * 0.34f)
                    lineTo(w * 0.88f, h * 0.80f)
                    lineTo(w * 0.12f, h * 0.80f)
                    close()
                }
                drawPath(body, red)
                drawCircle(Color.White, radius = w * 0.14f, center = Offset(w * 0.5f, h * 0.57f))
                drawCircle(red, radius = w * 0.085f, center = Offset(w * 0.5f, h * 0.57f))
            }

            PrivacyIconKind.ONLINE_DOT -> {
                drawCircle(Color(0xFF00C805), radius = w * 0.34f, center = Offset(w * 0.5f, h * 0.5f))
            }

            PrivacyIconKind.TYPING_BUBBLE -> {
                val blue = Color(0xFF0D74FF)
                drawRoundRect(
                    color = blue,
                    topLeft = Offset(w * 0.12f, h * 0.20f),
                    size = Size(w * 0.76f, h * 0.52f),
                    cornerRadius = CornerRadius(12f)
                )
                val tail = Path().apply {
                    moveTo(w * 0.26f, h * 0.68f)
                    lineTo(w * 0.20f, h * 0.86f)
                    lineTo(w * 0.42f, h * 0.70f)
                    close()
                }
                drawPath(tail, blue)
                for (dx in listOf(0.34f, 0.50f, 0.66f)) {
                    drawCircle(Color.White, radius = w * 0.055f, center = Offset(w * dx, h * 0.46f))
                }
            }

            PrivacyIconKind.READ_RECEIPT -> {
                val st = Stroke(width = 4.2f, cap = StrokeCap.Round, join = StrokeJoin.Round)
                val blue = Color(0xFF0D74FF)
                val p1 = Path().apply {
                    moveTo(w * 0.10f, h * 0.54f)
                    lineTo(w * 0.28f, h * 0.72f)
                    lineTo(w * 0.62f, h * 0.32f)
                }
                val p2 = Path().apply {
                    moveTo(w * 0.36f, h * 0.56f)
                    lineTo(w * 0.52f, h * 0.72f)
                    lineTo(w * 0.88f, h * 0.30f)
                }
                drawPath(p1, blue, style = st)
                drawPath(p2, blue, style = st)
            }

            PrivacyIconKind.FORWARD_ARROW -> {
                val p = Path().apply {
                    moveTo(w * 0.14f, h * 0.78f)
                    quadraticTo(w * 0.18f, h * 0.40f, w * 0.58f, h * 0.40f)
                    lineTo(w * 0.58f, h * 0.22f)
                    lineTo(w * 0.90f, h * 0.50f)
                    lineTo(w * 0.58f, h * 0.78f)
                    lineTo(w * 0.58f, h * 0.58f)
                    quadraticTo(w * 0.32f, h * 0.58f, w * 0.14f, h * 0.78f)
                    close()
                }
                drawPath(p, Color(0xFFF40B0B))
            }

            PrivacyIconKind.COPY_SHEETS -> {
                val purple = Color(0xFF8E17E8)
                val st = Stroke(width = 3.8f, cap = StrokeCap.Round, join = StrokeJoin.Round)
                drawRoundRect(
                    color = purple,
                    topLeft = Offset(w * 0.20f, h * 0.14f),
                    size = Size(w * 0.46f, h * 0.56f),
                    cornerRadius = CornerRadius(6f),
                    style = st
                )
                drawRoundRect(
                    color = purple,
                    topLeft = Offset(w * 0.36f, h * 0.30f),
                    size = Size(w * 0.46f, h * 0.56f),
                    cornerRadius = CornerRadius(6f)
                )
                drawRoundRect(
                    color = Color.White,
                    topLeft = Offset(w * 0.42f, h * 0.36f),
                    size = Size(w * 0.34f, h * 0.44f),
                    cornerRadius = CornerRadius(4f)
                )
            }

            PrivacyIconKind.SAVE_MEDIA -> {
                val green = Color(0xFF00B836)
                val st = Stroke(width = 4.2f, cap = StrokeCap.Round, join = StrokeJoin.Round)
                drawLine(green, Offset(w * 0.5f, h * 0.16f), Offset(w * 0.5f, h * 0.62f), strokeWidth = 4.5f, cap = StrokeCap.Round)
                val head = Path().apply {
                    moveTo(w * 0.32f, h * 0.44f)
                    lineTo(w * 0.50f, h * 0.64f)
                    lineTo(w * 0.68f, h * 0.44f)
                }
                drawPath(head, green, style = st)
                val tray = Path().apply {
                    moveTo(w * 0.16f, h * 0.62f)
                    lineTo(w * 0.16f, h * 0.82f)
                    lineTo(w * 0.84f, h * 0.82f)
                    lineTo(w * 0.84f, h * 0.62f)
                }
                drawPath(tray, green, style = st)
            }

            PrivacyIconKind.MESSAGE_REQUEST -> {
                val orange = Color(0xFFFF9100)
                drawRoundRect(
                    color = orange,
                    topLeft = Offset(w * 0.14f, h * 0.25f),
                    size = Size(w * 0.72f, h * 0.50f),
                    cornerRadius = CornerRadius(8f)
                )
                val flap = Path().apply {
                    moveTo(w * 0.18f, h * 0.31f)
                    lineTo(w * 0.50f, h * 0.55f)
                    lineTo(w * 0.82f, h * 0.31f)
                }
                drawPath(flap, Color.White, style = Stroke(width = 3.2f, cap = StrokeCap.Round, join = StrokeJoin.Round))
            }

            PrivacyIconKind.CALL_PHONE -> {
                val green = Color(0xFF00B836)
                val p = Path().apply {
                    moveTo(w * 0.28f, h * 0.18f)
                    quadraticTo(w * 0.14f, h * 0.32f, w * 0.24f, h * 0.50f)
                    quadraticTo(w * 0.40f, h * 0.76f, w * 0.68f, h * 0.84f)
                    quadraticTo(w * 0.84f, h * 0.82f, w * 0.84f, h * 0.66f)
                    lineTo(w * 0.66f, h * 0.58f)
                    lineTo(w * 0.56f, h * 0.66f)
                    quadraticTo(w * 0.42f, h * 0.58f, w * 0.36f, h * 0.44f)
                    lineTo(w * 0.44f, h * 0.34f)
                    close()
                }
                drawPath(p, green)
            }

            PrivacyIconKind.THEME_PALETTE -> {
                val purple = Color(0xFF9317EA)
                drawCircle(purple, radius = w * 0.36f, center = Offset(w * 0.48f, h * 0.50f))
                // Thumb hole cutout
                drawCircle(Color.White, radius = w * 0.09f, center = Offset(w * 0.62f, h * 0.64f))
                drawCircle(Color.White, radius = w * 0.055f, center = Offset(w * 0.34f, h * 0.40f))
                drawCircle(Color.White, radius = w * 0.055f, center = Offset(w * 0.50f, h * 0.30f))
                drawCircle(Color.White, radius = w * 0.055f, center = Offset(w * 0.66f, h * 0.42f))
                drawCircle(Color.White, radius = w * 0.055f, center = Offset(w * 0.32f, h * 0.58f))
            }
        }
    }
}
