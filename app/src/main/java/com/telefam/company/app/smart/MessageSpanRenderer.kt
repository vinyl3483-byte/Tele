package com.telefam.company.app.smart

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.LinkAnnotation
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextLinkStyles
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.telefam.company.app.R
import kotlinx.coroutines.delay

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun MessageSpanRenderer(
    text: String,
    isMine: Boolean,
    textColor: Color,
    linkColor: Color,
    otpHighlightBg: Color,
    textStyle: TextStyle,
    regionHint: String,
    modifier: Modifier = Modifier,
    onDetectionTapped: (SmartDetectionResult) -> Unit,
    onOtpCopied: (String) -> Unit
) {
    val context = LocalContext.current
    val detections = remember(text, regionHint) {
        SmartMessageDetector.detect(text, regionHint)
    }
    var copiedOtpCode by remember(text) { mutableStateOf<String?>(null) }

    LaunchedEffect(copiedOtpCode) {
        if (copiedOtpCode != null) {
            delay(1800L)
            copiedOtpCode = null
        }
    }

    val annotated: AnnotatedString = remember(text, detections, isMine, textColor, linkColor, otpHighlightBg) {
        buildAnnotatedString {
            append(text)
            detections.forEachIndexed { idx, det ->
                val start = det.startIndex.coerceIn(0, text.length)
                val end = det.endIndex.coerceIn(start, text.length)
                if (start >= end) return@forEachIndexed

                when (det.type) {
                    DetectionType.URL, DetectionType.EMAIL, DetectionType.PHONE -> {
                        val style = SpanStyle(
                            color = linkColor,
                            fontWeight = FontWeight.Medium,
                            textDecoration = TextDecoration.Underline
                        )
                        addLink(
                            clickable = LinkAnnotation.Clickable(
                                tag = "smart_${det.type.name}_$idx",
                                styles = TextLinkStyles(style = style)
                            ) {
                                onDetectionTapped(det)
                            },
                            start = start,
                            end = end
                        )
                    }
                    DetectionType.OTP -> {
                        val otpStyle = SpanStyle(
                            color = linkColor,
                            background = otpHighlightBg,
                            fontWeight = FontWeight.Bold,
                            fontFamily = FontFamily.Monospace
                        )
                        addLink(
                            clickable = LinkAnnotation.Clickable(
                                tag = "smart_otp_$idx",
                                styles = TextLinkStyles(style = otpStyle)
                            ) {
                                if (TelefamClipboardManager.copyText(context, "OTP", det.normalizedValue)) {
                                    copiedOtpCode = det.normalizedValue
                                    onOtpCopied(det.normalizedValue)
                                }
                            },
                            start = start,
                            end = end
                        )
                    }
                }
            }
        }
    }

    Text(
        text = annotated,
        style = textStyle.copy(color = textColor),
        modifier = modifier
    )

    val otpDetections = remember(detections) {
        detections.filter { it.type == DetectionType.OTP }.distinctBy { it.normalizedValue }
    }
    if (otpDetections.isNotEmpty()) {
        FlowRow(
            horizontalArrangement = Arrangement.spacedBy(6.dp),
            verticalArrangement = Arrangement.spacedBy(6.dp),
            modifier = Modifier.padding(top = 6.dp)
        ) {
            otpDetections.forEach { otp ->
                val isCopied = copiedOtpCode == otp.normalizedValue
                val scale by animateFloatAsState(
                    targetValue = if (isCopied) 1.05f else 1f,
                    animationSpec = spring(dampingRatio = 0.62f, stiffness = 460f),
                    label = "otp_copy_scale"
                )
                val chipBg by animateColorAsState(
                    targetValue = if (isCopied) {
                        Color(0xFF16A34A)
                    } else if (isMine) {
                        Color.White.copy(alpha = 0.22f)
                    } else {
                        MaterialTheme.colorScheme.primary.copy(alpha = 0.14f)
                    },
                    animationSpec = tween(220),
                    label = "otp_copy_bg"
                )
                val chipFg = if (isCopied || isMine) Color.White else linkColor

                Surface(
                    shape = RoundedCornerShape(14.dp),
                    color = chipBg,
                    modifier = Modifier
                        .graphicsLayer {
                            scaleX = scale
                            scaleY = scale
                        }
                        .clip(RoundedCornerShape(14.dp))
                        .border(
                            width = 1.dp,
                            color = chipFg.copy(alpha = if (isCopied) 0.45f else 0.28f),
                            shape = RoundedCornerShape(14.dp)
                        )
                        .clickable {
                            if (TelefamClipboardManager.copyText(context, "OTP", otp.normalizedValue)) {
                                copiedOtpCode = otp.normalizedValue
                                onOtpCopied(otp.normalizedValue)
                            }
                        }
                        .testTag("otp_copy_chip_${otp.normalizedValue}")
                ) {
                    AnimatedContent(
                        targetState = isCopied,
                        transitionSpec = { fadeIn(tween(150)) togetherWith fadeOut(tween(150)) },
                        label = "otp_chip_label"
                    ) { copied ->
                        Row(
                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 5.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(5.dp)
                        ) {
                            Icon(
                                imageVector = if (copied) Icons.Rounded.Check else Icons.Rounded.ContentCopy,
                                contentDescription = stringResource(id = R.string.smart_otp_copy),
                                tint = chipFg,
                                modifier = Modifier.size(14.dp)
                            )
                            Text(
                                text = if (copied) {
                                    stringResource(id = R.string.smart_otp_copied)
                                } else {
                                    "${otp.normalizedValue} • ${stringResource(id = R.string.smart_otp_copy)}"
                                },
                                color = chipFg,
                                fontSize = 12.sp,
                                fontWeight = FontWeight.SemiBold
                            )
                        }
                    }
                }
            }
        }
    }
}
