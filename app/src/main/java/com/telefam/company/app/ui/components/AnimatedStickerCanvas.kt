package com.telefam.company.app.ui.components

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin

fun parseHexColorOrNull(hex: String?): Color? {
    val cleaned = hex?.trim()?.removePrefix("#").orEmpty()
    if (cleaned.length != 6 && cleaned.length != 8) return null
    val parsed = cleaned.toLongOrNull(16) ?: return null
    val argb = if (cleaned.length == 6) (0xFF000000L or parsed) else parsed
    return Color(argb.toInt())
}

@Composable
fun AnimatedStickerCanvas(
    stickerId: String,
    animPreset: String,
    emoji: String,
    primaryHex: String,
    secondaryHex: String,
    accentHex: String,
    sizeDp: Dp = 140.dp,
    isPlaying: Boolean = true,
    modifier: Modifier = Modifier
) {
    val primary = parseHexColorOrNull(primaryHex) ?: Color(0xFF4298F5)
    val secondary = parseHexColorOrNull(secondaryHex) ?: Color(0xFF9E44C8)
    val accent = parseHexColorOrNull(accentHex) ?: Color(0xFF28C964)
    val isPigeon = stickerId.contains("pigeon", ignoreCase = true)

    val transition = rememberInfiniteTransition(label = "sticker_anim_$stickerId")
    val phase by transition.animateFloat(
        initialValue = 0f,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 1600, easing = LinearEasing),
            repeatMode = RepeatMode.Restart
        ),
        label = "sticker_phase"
    )
    val waveSwing by transition.animateFloat(
        initialValue = -16f,
        targetValue = 16f,
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 680),
            repeatMode = RepeatMode.Reverse
        ),
        label = "wave_swing"
    )
    val pulse by transition.animateFloat(
        initialValue = 0.92f,
        targetValue = 1.08f,
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 820),
            repeatMode = RepeatMode.Reverse
        ),
        label = "sticker_pulse"
    )

    val activeWave = if (isPlaying) waveSwing else 0f
    val activePulse = if (isPlaying) pulse else 1f
    val activePhase = if (isPlaying) phase else 0f
    val preset = animPreset.trim().lowercase()

    val motionModifier = when (preset) {
        "heart_pulse", "pulse" -> Modifier.graphicsLayer {
            scaleX = activePulse
            scaleY = activePulse
        }
        "bounce" -> Modifier.graphicsLayer {
            val bounceY = -kotlin.math.abs(sin(activePhase * PI).toFloat()) * 14f
            translationY = bounceY
            scaleX = 1f + (0.04f * cos(activePhase * 2 * PI).toFloat())
            scaleY = 1f - (0.04f * cos(activePhase * 2 * PI).toFloat())
        }
        "float" -> Modifier.graphicsLayer {
            translationY = sin(activePhase * 2 * PI).toFloat() * 10f
            rotationZ = sin(activePhase * 2 * PI).toFloat() * 4f
        }
        "spin" -> Modifier.graphicsLayer {
            rotationZ = activePhase * 360f
        }
        "shake" -> Modifier.graphicsLayer {
            rotationZ = sin(activePhase * 6 * PI).toFloat() * 9f
        }
        else -> Modifier.graphicsLayer {
            translationY = sin(activePhase * 2 * PI).toFloat() * 4f
            rotationZ = if (isPigeon) activeWave * 0.14f else activeWave * 0.25f
        }
    }

    Box(
        modifier = modifier
            .size(sizeDp)
            .semantics { contentDescription = if (isPigeon) "Animated greeting pigeon" else "Animated sticker" },
        contentAlignment = Alignment.Center
    ) {
        if (isPigeon) {
            Canvas(modifier = Modifier.fillMaxSize().then(motionModifier)) {
                drawPigeonGreeting(
                    primaryBlue = primary,
                    shirtPurple = secondary,
                    scarfGreen = accent,
                    waveAngle = activeWave,
                    phase = activePhase
                )
            }
        } else {
            Canvas(modifier = Modifier.fillMaxSize().then(motionModifier)) {
                val c = Offset(size.width * 0.5f, size.height * 0.5f)
                val r = size.minDimension * 0.36f
                // Transparent vector aura rings + floating sparkles around emoji (no solid box background)
                drawCircle(
                    brush = Brush.radialGradient(
                        colors = listOf(primary.copy(alpha = 0.28f), Color.Transparent),
                        center = c,
                        radius = r * 1.35f
                    ),
                    radius = r * 1.35f,
                    center = c
                )
                drawCircle(
                    color = accent.copy(alpha = 0.52f),
                    radius = r * 1.05f,
                    center = c,
                    style = Stroke(width = size.minDimension * 0.025f)
                )
                for (i in 0 until 4) {
                    val angle = ((i * 90f) + activePhase * 120f) * PI / 180.0
                    val dist = r * 1.2f
                    val sx = c.x + cos(angle).toFloat() * dist
                    val sy = c.y + sin(angle).toFloat() * dist
                    drawCircle(
                        color = if (i % 2 == 0) accent else secondary,
                        radius = size.minDimension * 0.032f,
                        center = Offset(sx, sy)
                    )
                }
            }
            Text(
                text = emoji.ifBlank { "✨" },
                fontSize = (sizeDp.value * 0.50f).sp,
                modifier = motionModifier
            )
        }
    }
}

private fun DrawScope.drawPigeonGreeting(
    primaryBlue: Color,
    shirtPurple: Color,
    scarfGreen: Color,
    waveAngle: Float,
    phase: Float
) {
    val w = size.width
    val h = size.height
    val outline = Color(0xFF1F2430)
    val blueDark = Color(0xFF2874C8)
    val blueLight = Color(0xFF6BB7FF)
    val shirtShadow = Color(0xFF71289C)
    val scarfDark = Color(0xFF159B49)
    val skinTone = Color(0xFFFFCBA8)
    val outlineWidth = (w * 0.022f).coerceAtLeast(1.8f)
    val stroke = Stroke(width = outlineWidth, cap = StrokeCap.Round, join = StrokeJoin.Round)

    // Subtle animated motion lines beside waving hand
    val arcAlpha = (0.45f + 0.35f * sin(phase * 2 * PI).toFloat()).coerceIn(0.2f, 0.9f)
    drawArc(
        color = Color.White.copy(alpha = arcAlpha),
        startAngle = 155f,
        sweepAngle = 55f,
        useCenter = false,
        topLeft = Offset(w * 0.14f, h * 0.34f),
        size = Size(w * 0.18f, h * 0.24f),
        style = Stroke(width = outlineWidth * 0.85f, cap = StrokeCap.Round)
    )

    // Purple t-shirt torso
    val torsoPath = Path().apply {
        moveTo(w * 0.24f, h * 0.94f)
        quadraticTo(w * 0.22f, h * 0.62f, w * 0.36f, h * 0.56f)
        lineTo(w * 0.66f, h * 0.56f)
        quadraticTo(w * 0.80f, h * 0.62f, w * 0.78f, h * 0.94f)
        close()
    }
    drawPath(
        path = torsoPath,
        brush = Brush.verticalGradient(listOf(shirtPurple, shirtShadow))
    )
    drawPath(torsoPath, color = outline, style = stroke)

    // Right shoulder sleeve & relaxed arm
    val rightSleeve = Path().apply {
        moveTo(w * 0.68f, h * 0.58f)
        quadraticTo(w * 0.84f, h * 0.64f, w * 0.84f, h * 0.80f)
        lineTo(w * 0.72f, h * 0.82f)
        close()
    }
    drawPath(rightSleeve, color = shirtPurple)
    drawPath(rightSleeve, color = outline, style = stroke)

    // Pigeon head + neck silhouette
    val headPath = Path().apply {
        moveTo(w * 0.36f, h * 0.58f)
        cubicTo(w * 0.33f, h * 0.32f, w * 0.38f, h * 0.12f, w * 0.54f, h * 0.12f)
        cubicTo(w * 0.72f, h * 0.12f, w * 0.74f, h * 0.36f, w * 0.68f, h * 0.58f)
        close()
    }
    drawPath(
        path = headPath,
        brush = Brush.verticalGradient(listOf(blueLight, primaryBlue, blueDark))
    )
    drawPath(headPath, color = outline, style = stroke)

    // Small pigeon crest feather at crown
    val crest = Path().apply {
        moveTo(w * 0.52f, h * 0.12f)
        quadraticTo(w * 0.56f, h * 0.04f, w * 0.61f, h * 0.10f)
        quadraticTo(w * 0.58f, h * 0.14f, w * 0.54f, h * 0.14f)
        close()
    }
    drawPath(crest, color = blueLight)
    drawPath(crest, color = outline, style = stroke)

    // Two expressive orange eyes + dark pupils + white highlight
    val leftEye = Offset(w * 0.50f, h * 0.27f)
    val rightEye = Offset(w * 0.61f, h * 0.26f)
    listOf(leftEye to w * 0.056f, rightEye to w * 0.048f).forEach { (center, rad) ->
        drawCircle(color = Color(0xFFF59E0B), radius = rad, center = center)
        drawCircle(color = outline, radius = rad, center = center, style = Stroke(width = outlineWidth * 0.8f))
        drawCircle(color = outline, radius = rad * 0.48f, center = center)
        drawCircle(color = Color.White, radius = rad * 0.20f, center = Offset(center.x - rad * 0.22f, center.y - rad * 0.22f))
    }

    // White/grey cere & dark beak
    drawOval(
        color = Color(0xFFE5EDF5),
        topLeft = Offset(w * 0.52f, h * 0.32f),
        size = Size(w * 0.12f, h * 0.06f)
    )
    drawOval(
        color = outline,
        topLeft = Offset(w * 0.52f, h * 0.32f),
        size = Size(w * 0.12f, h * 0.06f),
        style = Stroke(width = outlineWidth * 0.7f)
    )
    val beak = Path().apply {
        moveTo(w * 0.56f, h * 0.36f)
        lineTo(w * 0.68f, h * 0.40f)
        lineTo(w * 0.55f, h * 0.44f)
        close()
    }
    drawPath(beak, color = Color(0xFF475569))
    drawPath(beak, color = outline, style = stroke)

    // Green cozy scarf wrapped around neck + draped tail
    val scarfTail = Path().apply {
        moveTo(w * 0.50f, h * 0.60f)
        quadraticTo(w * 0.46f, h * 0.82f, w * 0.42f, h * 0.90f)
        lineTo(w * 0.55f, h * 0.91f)
        quadraticTo(w * 0.58f, h * 0.78f, w * 0.59f, h * 0.60f)
        close()
    }
    drawPath(scarfTail, color = scarfDark)
    drawPath(scarfTail, color = outline, style = stroke)

    val scarfCollar = Path().apply {
        moveTo(w * 0.32f, h * 0.55f)
        quadraticTo(w * 0.51f, h * 0.66f, w * 0.71f, h * 0.53f)
        quadraticTo(w * 0.73f, h * 0.64f, w * 0.68f, h * 0.68f)
        quadraticTo(w * 0.51f, h * 0.76f, w * 0.31f, h * 0.64f)
        close()
    }
    drawPath(
        path = scarfCollar,
        brush = Brush.horizontalGradient(listOf(scarfGreen, scarfDark))
    )
    drawPath(scarfCollar, color = outline, style = stroke)

    // Animated waving left arm & raised hand
    val pivot = Offset(w * 0.34f, h * 0.66f)
    rotate(degrees = waveAngle, pivot = pivot) {
        // Upper forearm
        drawLine(
            color = skinTone,
            start = Offset(w * 0.32f, h * 0.72f),
            end = Offset(w * 0.30f, h * 0.50f),
            strokeWidth = w * 0.11f,
            cap = StrokeCap.Round
        )
        drawLine(
            color = outline,
            start = Offset(w * 0.27f, h * 0.70f),
            end = Offset(w * 0.25f, h * 0.50f),
            strokeWidth = outlineWidth,
            cap = StrokeCap.Round
        )
        drawLine(
            color = outline,
            start = Offset(w * 0.37f, h * 0.70f),
            end = Offset(w * 0.35f, h * 0.50f),
            strokeWidth = outlineWidth,
            cap = StrokeCap.Round
        )

        // Open palm & fingers waving
        val palmTopLeft = Offset(w * 0.23f, h * 0.38f)
        drawRoundRect(
            color = skinTone,
            topLeft = palmTopLeft,
            size = Size(w * 0.14f, h * 0.14f),
            cornerRadius = CornerRadius(w * 0.06f, w * 0.06f)
        )
        drawRoundRect(
            color = outline,
            topLeft = palmTopLeft,
            size = Size(w * 0.14f, h * 0.14f),
            cornerRadius = CornerRadius(w * 0.06f, w * 0.06f),
            style = stroke
        )
        for (f in 0 until 4) {
            val fx = w * (0.245f + f * 0.032f)
            drawLine(
                color = skinTone,
                start = Offset(fx, h * 0.40f),
                end = Offset(fx, h * 0.31f),
                strokeWidth = w * 0.025f,
                cap = StrokeCap.Round
            )
            drawLine(
                color = outline,
                start = Offset(fx, h * 0.40f),
                end = Offset(fx, h * 0.31f),
                strokeWidth = outlineWidth * 0.65f,
                cap = StrokeCap.Round
            )
        }
    }
}
