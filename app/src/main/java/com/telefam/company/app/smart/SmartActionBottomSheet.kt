package com.telefam.company.app.smart

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Chat
import androidx.compose.material.icons.automirrored.rounded.OpenInNew
import androidx.compose.material.icons.rounded.Call
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.Email
import androidx.compose.material.icons.rounded.Language
import androidx.compose.material.icons.rounded.PersonAdd
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.WarningAmber
import androidx.compose.material3.Button
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.telefam.company.app.R

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SmartActionBottomSheet(
    detection: SmartDetectionResult,
    onDismiss: () -> Unit,
    onOpenInAppBrowser: (String) -> Unit,
    onMessagePhone: (String) -> Unit,
    onShowToast: (String) -> Unit
) {
    val context = LocalContext.current
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = sheetState,
        modifier = Modifier.testTag("smart_action_bottom_sheet")
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .windowInsetsPadding(WindowInsets.navigationBars),
            contentAlignment = Alignment.Center
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .widthIn(max = 560.dp)
                    .padding(horizontal = 20.dp, vertical = 10.dp)
            ) {
                when (detection.type) {
                    DetectionType.EMAIL -> {
                        SmartHeaderRow(
                            icon = Icons.Rounded.Email,
                            iconBg = MaterialTheme.colorScheme.primary.copy(alpha = 0.14f),
                            iconTint = MaterialTheme.colorScheme.primary,
                            title = detection.originalText,
                            subtitle = null
                        )
                        Spacer(modifier = Modifier.height(12.dp))
                        HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.45f))
                        Spacer(modifier = Modifier.height(6.dp))

                        SmartSheetActionRow(
                            icon = Icons.Rounded.Email,
                            label = stringResource(id = R.string.smart_action_open_email),
                            testTag = "smart_email_open",
                            onClick = {
                                onDismiss()
                                if (!ExternalIntentHandler.openEmailApp(context, detection.normalizedValue)) {
                                    onShowToast(context.getString(R.string.error_generic))
                                }
                            }
                        )
                        SmartSheetActionRow(
                            icon = Icons.Rounded.ContentCopy,
                            label = stringResource(id = R.string.smart_action_copy_email),
                            testTag = "smart_email_copy",
                            onClick = {
                                TelefamClipboardManager.copyText(context, "Email", detection.originalText)
                                onDismiss()
                                onShowToast(context.getString(R.string.chat_msg_copied_toast))
                            }
                        )
                        SmartSheetActionRow(
                            icon = Icons.Rounded.Share,
                            label = stringResource(id = R.string.smart_action_share_email),
                            testTag = "smart_email_share",
                            onClick = {
                                onDismiss()
                                ExternalIntentHandler.shareText(context, detection.originalText, detection.originalText)
                            }
                        )
                        SmartSheetActionRow(
                            icon = Icons.Rounded.PersonAdd,
                            label = stringResource(id = R.string.smart_action_save_contact),
                            testTag = "smart_email_save_contact",
                            onClick = {
                                onDismiss()
                                if (!ContactActionHandler.saveContact(context, email = detection.normalizedValue)) {
                                    onShowToast(context.getString(R.string.error_generic))
                                }
                            }
                        )
                    }

                    DetectionType.PHONE -> {
                        val showNormalized = detection.normalizedValue != detection.originalText
                        SmartHeaderRow(
                            icon = Icons.Rounded.Call,
                            iconBg = Color(0xFF16A34A).copy(alpha = 0.14f),
                            iconTint = Color(0xFF16A34A),
                            title = detection.originalText,
                            subtitle = if (showNormalized) detection.normalizedValue else null
                        )
                        Spacer(modifier = Modifier.height(12.dp))
                        HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.45f))
                        Spacer(modifier = Modifier.height(6.dp))

                        SmartSheetActionRow(
                            icon = Icons.Rounded.Call,
                            label = stringResource(id = R.string.smart_action_call),
                            testTag = "smart_phone_call",
                            onClick = {
                                onDismiss()
                                if (!ExternalIntentHandler.openDialer(context, detection.normalizedValue)) {
                                    onShowToast(context.getString(R.string.error_generic))
                                }
                            }
                        )
                        SmartSheetActionRow(
                            icon = Icons.AutoMirrored.Rounded.Chat,
                            label = stringResource(id = R.string.smart_action_message),
                            testTag = "smart_phone_message",
                            onClick = {
                                onDismiss()
                                onMessagePhone(detection.normalizedValue)
                            }
                        )
                        SmartSheetActionRow(
                            icon = Icons.Rounded.ContentCopy,
                            label = stringResource(id = R.string.smart_action_copy_number),
                            testTag = "smart_phone_copy",
                            onClick = {
                                TelefamClipboardManager.copyText(context, "Phone", detection.normalizedValue)
                                onDismiss()
                                onShowToast(context.getString(R.string.chat_msg_copied_toast))
                            }
                        )
                        SmartSheetActionRow(
                            icon = Icons.Rounded.PersonAdd,
                            label = stringResource(id = R.string.smart_action_save_contact),
                            testTag = "smart_phone_save_contact",
                            onClick = {
                                onDismiss()
                                if (!ContactActionHandler.saveContact(context, phone = detection.normalizedValue)) {
                                    onShowToast(context.getString(R.string.error_generic))
                                }
                            }
                        )
                        SmartSheetActionRow(
                            icon = Icons.Rounded.Share,
                            label = stringResource(id = R.string.smart_action_share_number),
                            testTag = "smart_phone_share",
                            onClick = {
                                onDismiss()
                                ExternalIntentHandler.shareText(context, detection.normalizedValue, detection.originalText)
                            }
                        )
                    }

                    DetectionType.URL -> {
                        SmartHeaderRow(
                            icon = if (detection.isSuspicious) Icons.Rounded.WarningAmber else Icons.Rounded.Language,
                            iconBg = if (detection.isSuspicious) {
                                Color(0xFFF59E0B).copy(alpha = 0.16f)
                            } else {
                                MaterialTheme.colorScheme.primary.copy(alpha = 0.14f)
                            },
                            iconTint = if (detection.isSuspicious) Color(0xFFD97706) else MaterialTheme.colorScheme.primary,
                            title = detection.normalizedValue,
                            subtitle = detection.securityWarning
                        )
                        Spacer(modifier = Modifier.height(14.dp))
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(10.dp)
                        ) {
                            OutlinedButton(
                                onClick = {
                                    TelefamClipboardManager.copyText(context, "Link", detection.normalizedValue)
                                    onDismiss()
                                    onShowToast(context.getString(R.string.feed_link_copied))
                                },
                                modifier = Modifier
                                    .weight(1f)
                                    .height(48.dp)
                                    .testTag("smart_url_copy")
                            ) {
                                Text(stringResource(id = R.string.smart_action_copy_link))
                            }
                            Button(
                                onClick = {
                                    val target = detection.normalizedValue
                                    onDismiss()
                                    onOpenInAppBrowser(target)
                                },
                                modifier = Modifier
                                    .weight(1f)
                                    .height(48.dp)
                                    .testTag("smart_url_continue")
                            ) {
                                Text(stringResource(id = R.string.smart_link_continue))
                            }
                        }
                        Spacer(modifier = Modifier.height(8.dp))
                        SmartSheetActionRow(
                            icon = Icons.AutoMirrored.Rounded.OpenInNew,
                            label = stringResource(id = R.string.smart_action_open_external),
                            testTag = "smart_url_external",
                            onClick = {
                                onDismiss()
                                if (!ExternalIntentHandler.openExternalBrowser(context, detection.normalizedValue)) {
                                    onShowToast(context.getString(R.string.error_generic))
                                }
                            }
                        )
                    }

                    DetectionType.OTP -> Unit
                }

                Spacer(modifier = Modifier.height(14.dp))
            }
        }
    }
}

@Composable
private fun SmartHeaderRow(
    icon: ImageVector,
    iconBg: Color,
    iconTint: Color,
    title: String,
    subtitle: String?
) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Box(
            modifier = Modifier
                .size(44.dp)
                .clip(CircleShape)
                .background(iconBg),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                imageVector = icon,
                contentDescription = null,
                tint = iconTint,
                modifier = Modifier.size(22.dp)
            )
        }
        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = title,
                style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                maxLines = 2,
                overflow = TextOverflow.Ellipsis
            )
            if (!subtitle.isNullOrBlank()) {
                Spacer(modifier = Modifier.height(2.dp))
                Text(
                    text = subtitle,
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis
                )
            }
        }
    }
}

@Composable
private fun SmartSheetActionRow(
    icon: ImageVector,
    label: String,
    testTag: String,
    onClick: () -> Unit
) {
    Surface(
        color = Color.Transparent,
        shape = RoundedCornerShape(14.dp),
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(14.dp))
            .clickable(onClick = onClick)
            .testTag(testTag)
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 12.dp, vertical = 14.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Icon(
                imageVector = icon,
                contentDescription = label,
                tint = MaterialTheme.colorScheme.onSurface,
                modifier = Modifier.size(22.dp)
            )
            Text(
                text = label,
                style = MaterialTheme.typography.bodyLarge.copy(fontWeight = FontWeight.Medium),
                color = MaterialTheme.colorScheme.onSurface
            )
        }
    }
}
