package com.telefam.company.app.ui.theme

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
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
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.sp
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin

data class ChatThemePalette(
    val wallpaperTop: Color,
    val wallpaperBottom: Color,
    val patternStroke: Color,
    val patternAccent: Color,
    val incomingBubble: Color,
    val incomingText: Color,
    val incomingMeta: Color,
    val senderNameColor: Color,
    val outgoingStart: Color,
    val outgoingEnd: Color,
    val outgoingText: Color,
    val outgoingMeta: Color,
    val selectionBorder: Color
)

enum class ChatDoodleStyle {
    CLASSIC_ICONS,
    NATURE_MEADOW,
    WINTER_SNOW,
    OCEAN_CRYSTAL,
    MATH_CHALKBOARD,
    FLORAL_CRYSTAL,
    HEARTS_KAWAII,
    FESTIVE_HEARTH,
    RETRO_ARCADE,
    TELEFAM_SPARKLES
}

data class ChatThemeSpec(
    val id: String,
    val name: String,
    val emoji: String,
    val doodleStyle: ChatDoodleStyle,
    val light: ChatThemePalette,
    val dark: ChatThemePalette
) {
    fun palette(isDark: Boolean): ChatThemePalette = if (isDark) dark else light
}

object TelefamChatThemes {
    val all: List<ChatThemeSpec> = listOf(
        ChatThemeSpec(
            id = "classic_home",
            name = "Classic",
            emoji = "🏠",
            doodleStyle = ChatDoodleStyle.CLASSIC_ICONS,
            light = ChatThemePalette(
                wallpaperTop = Color(0xFFEEF3F8),
                wallpaperBottom = Color(0xFFE1EAF4),
                patternStroke = Color(0xFF88A4C2),
                patternAccent = Color(0xFF5D89B8),
                incomingBubble = Color(0xFFFFFFFF),
                incomingText = Color(0xFF111827),
                incomingMeta = Color(0xFF6B7280),
                senderNameColor = Color(0xFF1D7ED8),
                outgoingStart = Color(0xFF2895EE),
                outgoingEnd = Color(0xFF1A73E8),
                outgoingText = Color.White,
                outgoingMeta = Color(0xFFE5F2FF),
                selectionBorder = Color(0xFF2A96F3)
            ),
            dark = ChatThemePalette(
                wallpaperTop = Color(0xFF121C27),
                wallpaperBottom = Color(0xFF0D151F),
                patternStroke = Color(0xFF2E4964),
                patternAccent = Color(0xFF3E658C),
                incomingBubble = Color(0xFF202D3A),
                incomingText = Color(0xFFF8FAFC),
                incomingMeta = Color(0xFF8FA1B3),
                senderNameColor = Color(0xFF49B6FF),
                outgoingStart = Color(0xFF2995EE),
                outgoingEnd = Color(0xFF1E78C8),
                outgoingText = Color.White,
                outgoingMeta = Color(0xFFD7ECFF),
                selectionBorder = Color(0xFF4BA3F7)
            )
        ),
        ChatThemeSpec(
            id = "spring_chick",
            name = "Meadow",
            emoji = "🐣",
            doodleStyle = ChatDoodleStyle.NATURE_MEADOW,
            light = ChatThemePalette(
                wallpaperTop = Color(0xFFEFF6F0),
                wallpaperBottom = Color(0xFFE0EDE2),
                patternStroke = Color(0xFF6E9A7A),
                patternAccent = Color(0xFF4F8760),
                incomingBubble = Color(0xFFFFFFFF),
                incomingText = Color(0xFF132419),
                incomingMeta = Color(0xFF5E7565),
                senderNameColor = Color(0xFF3D7A58),
                outgoingStart = Color(0xFF629F7C),
                outgoingEnd = Color(0xFF43785B),
                outgoingText = Color.White,
                outgoingMeta = Color(0xFFE2F4EA),
                selectionBorder = Color(0xFF558E6F)
            ),
            dark = ChatThemePalette(
                wallpaperTop = Color(0xFF101914),
                wallpaperBottom = Color(0xFF0B120E),
                patternStroke = Color(0xFF3B6349),
                patternAccent = Color(0xFF558C68),
                incomingBubble = Color(0xFF232E27),
                incomingText = Color(0xFFF1F8F3),
                incomingMeta = Color(0xFF8CA695),
                senderNameColor = Color(0xFF79C398),
                outgoingStart = Color(0xFF5A9474),
                outgoingEnd = Color(0xFF417259),
                outgoingText = Color.White,
                outgoingMeta = Color(0xFFDCF2E6),
                selectionBorder = Color(0xFF6BB089)
            )
        ),
        ChatThemeSpec(
            id = "winter_frost",
            name = "Frost",
            emoji = "☃️",
            doodleStyle = ChatDoodleStyle.WINTER_SNOW,
            light = ChatThemePalette(
                wallpaperTop = Color(0xFFEDF5FB),
                wallpaperBottom = Color(0xFFDCEBF6),
                patternStroke = Color(0xFF6DA6CC),
                patternAccent = Color(0xFF4A8BB8),
                incomingBubble = Color(0xFFFFFFFF),
                incomingText = Color(0xFF0F2233),
                incomingMeta = Color(0xFF5D7991),
                senderNameColor = Color(0xFF2B7DB3),
                outgoingStart = Color(0xFF64A8CE),
                outgoingEnd = Color(0xFF3B82B8),
                outgoingText = Color.White,
                outgoingMeta = Color(0xFFE3F2FC),
                selectionBorder = Color(0xFF599CC4)
            ),
            dark = ChatThemePalette(
                wallpaperTop = Color(0xFF0B131D),
                wallpaperBottom = Color(0xFF080F17),
                patternStroke = Color(0xFF386187),
                patternAccent = Color(0xFF5288B8),
                incomingBubble = Color(0xFF1F2B38),
                incomingText = Color(0xFFF0F7FC),
                incomingMeta = Color(0xFF8EA6BC),
                senderNameColor = Color(0xFF7AC0E8),
                outgoingStart = Color(0xFF66A6C9),
                outgoingEnd = Color(0xFF467DA8),
                outgoingText = Color.White,
                outgoingMeta = Color(0xFFDFF0FA),
                selectionBorder = Color(0xFF72B6DC)
            )
        ),
        ChatThemeSpec(
            id = "ocean_gem",
            name = "Aqua",
            emoji = "💎",
            doodleStyle = ChatDoodleStyle.OCEAN_CRYSTAL,
            light = ChatThemePalette(
                wallpaperTop = Color(0xFFEBF8F7),
                wallpaperBottom = Color(0xFFD7F0EE),
                patternStroke = Color(0xFF5BB2AE),
                patternAccent = Color(0xFF2D939E),
                incomingBubble = Color(0xFFFFFFFF),
                incomingText = Color(0xFF0F2729),
                incomingMeta = Color(0xFF54797B),
                senderNameColor = Color(0xFF188C8C),
                outgoingStart = Color(0xFF4BB9B2),
                outgoingEnd = Color(0xFF248899),
                outgoingText = Color.White,
                outgoingMeta = Color(0xFFDCF7F5),
                selectionBorder = Color(0xFF3AA7A7)
            ),
            dark = ChatThemePalette(
                wallpaperTop = Color(0xFF0B171B),
                wallpaperBottom = Color(0xFF081115),
                patternStroke = Color(0xFF2B606B),
                patternAccent = Color(0xFF3B848C),
                incomingBubble = Color(0xFF222D32),
                incomingText = Color(0xFFF0FAFA),
                incomingMeta = Color(0xFF8CAAB0),
                senderNameColor = Color(0xFF5DD6CE),
                outgoingStart = Color(0xFF4CB8B0),
                outgoingEnd = Color(0xFF2B8B9C),
                outgoingText = Color.White,
                outgoingMeta = Color(0xFFDDF8F6),
                selectionBorder = Color(0xFF4EC2BC)
            )
        ),
        ChatThemeSpec(
            id = "scholar_slate",
            name = "Academy",
            emoji = "👨‍🏫",
            doodleStyle = ChatDoodleStyle.MATH_CHALKBOARD,
            light = ChatThemePalette(
                wallpaperTop = Color(0xFFEEF3F4),
                wallpaperBottom = Color(0xFFDFE8EA),
                patternStroke = Color(0xFF6B8F98),
                patternAccent = Color(0xFF4D737C),
                incomingBubble = Color(0xFFFFFFFF),
                incomingText = Color(0xFF17262A),
                incomingMeta = Color(0xFF5E747A),
                senderNameColor = Color(0xFF3B7380),
                outgoingStart = Color(0xFF6699A3),
                outgoingEnd = Color(0xFF477685),
                outgoingText = Color.White,
                outgoingMeta = Color(0xFFE4F1F4),
                selectionBorder = Color(0xFF588C97)
            ),
            dark = ChatThemePalette(
                wallpaperTop = Color(0xFF10181A),
                wallpaperBottom = Color(0xFF0B1113),
                patternStroke = Color(0xFF476E73),
                patternAccent = Color(0xFF619299),
                incomingBubble = Color(0xFF252E30),
                incomingText = Color(0xFFF3F7F8),
                incomingMeta = Color(0xFF8EA3A8),
                senderNameColor = Color(0xFF7EB9C4),
                outgoingStart = Color(0xFF5F949E),
                outgoingEnd = Color(0xFF467282),
                outgoingText = Color.White,
                outgoingMeta = Color(0xFFDFEFF2),
                selectionBorder = Color(0xFF6DA6B2)
            )
        ),
        ChatThemeSpec(
            id = "rose_bloom",
            name = "Blossom",
            emoji = "🌷",
            doodleStyle = ChatDoodleStyle.FLORAL_CRYSTAL,
            light = ChatThemePalette(
                wallpaperTop = Color(0xFFFBF0F4),
                wallpaperBottom = Color(0xFFF5E0E8),
                patternStroke = Color(0xFFC47992),
                patternAccent = Color(0xFFA85775),
                incomingBubble = Color(0xFFFFFFFF),
                incomingText = Color(0xFF2C131D),
                incomingMeta = Color(0xFF7D5767),
                senderNameColor = Color(0xFFAE4D6B),
                outgoingStart = Color(0xFFC46B80),
                outgoingEnd = Color(0xFF9E4765),
                outgoingText = Color.White,
                outgoingMeta = Color(0xFFFCE8EF),
                selectionBorder = Color(0xFFBE657B)
            ),
            dark = ChatThemePalette(
                wallpaperTop = Color(0xFF171015),
                wallpaperBottom = Color(0xFF100B0F),
                patternStroke = Color(0xFF6E3D56),
                patternAccent = Color(0xFF915071),
                incomingBubble = Color(0xFF30242A),
                incomingText = Color(0xFFFDF4F7),
                incomingMeta = Color(0xFFB2939F),
                senderNameColor = Color(0xFFE58CA4),
                outgoingStart = Color(0xFFBD687C),
                outgoingEnd = Color(0xFF9E4B68),
                outgoingText = Color.White,
                outgoingMeta = Color(0xFFFAE6ED),
                selectionBorder = Color(0xFFCA7288)
            )
        ),
        ChatThemeSpec(
            id = "violet_love",
            name = "Violet",
            emoji = "💜",
            doodleStyle = ChatDoodleStyle.HEARTS_KAWAII,
            light = ChatThemePalette(
                wallpaperTop = Color(0xFFF4F0FC),
                wallpaperBottom = Color(0xFFE7DFF7),
                patternStroke = Color(0xFF9174CE),
                patternAccent = Color(0xFF7253B5),
                incomingBubble = Color(0xFFFFFFFF),
                incomingText = Color(0xFF1E1533),
                incomingMeta = Color(0xFF6B5D8A),
                senderNameColor = Color(0xFF6B48B8),
                outgoingStart = Color(0xFF8B69CF),
                outgoingEnd = Color(0xFF6848AB),
                outgoingText = Color.White,
                outgoingMeta = Color(0xFFEFE8FC),
                selectionBorder = Color(0xFF8160C4)
            ),
            dark = ChatThemePalette(
                wallpaperTop = Color(0xFF13101B),
                wallpaperBottom = Color(0xFF0D0B13),
                patternStroke = Color(0xFF533E82),
                patternAccent = Color(0xFF7255B0),
                incomingBubble = Color(0xFF2B2635),
                incomingText = Color(0xFFF7F4FD),
                incomingMeta = Color(0xFFA297BA),
                senderNameColor = Color(0xFFAE8EF0),
                outgoingStart = Color(0xFF8563C9),
                outgoingEnd = Color(0xFF6747A8),
                outgoingText = Color.White,
                outgoingMeta = Color(0xFFECE4FC),
                selectionBorder = Color(0xFF9472D9)
            )
        ),
        ChatThemeSpec(
            id = "holiday_warmth",
            name = "Cozy",
            emoji = "🎄",
            doodleStyle = ChatDoodleStyle.FESTIVE_HEARTH,
            light = ChatThemePalette(
                wallpaperTop = Color(0xFFFAF3EC),
                wallpaperBottom = Color(0xFFF2E4D6),
                patternStroke = Color(0xFFBC8558),
                patternAccent = Color(0xFFA6663B),
                incomingBubble = Color(0xFFFFFFFF),
                incomingText = Color(0xFF2B1B10),
                incomingMeta = Color(0xFF7A604E),
                senderNameColor = Color(0xFFBA6236),
                outgoingStart = Color(0xFFD68D54),
                outgoingEnd = Color(0xFFB85546),
                outgoingText = Color.White,
                outgoingMeta = Color(0xFFFDF0E6),
                selectionBorder = Color(0xFFCC7B4D)
            ),
            dark = ChatThemePalette(
                wallpaperTop = Color(0xFF15120E),
                wallpaperBottom = Color(0xFF0E0C09),
                patternStroke = Color(0xFF634D30),
                patternAccent = Color(0xFF8A683F),
                incomingBubble = Color(0xFF2C2E24),
                incomingText = Color(0xFFFAF6F0),
                incomingMeta = Color(0xFFABA38E),
                senderNameColor = Color(0xFFE8A068),
                outgoingStart = Color(0xFFD18952),
                outgoingEnd = Color(0xFFB85748),
                outgoingText = Color.White,
                outgoingMeta = Color(0xFFFBECE2),
                selectionBorder = Color(0xFFDC8C5C)
            )
        ),
        ChatThemeSpec(
            id = "arcade_sunset",
            name = "Arcade",
            emoji = "🎮",
            doodleStyle = ChatDoodleStyle.RETRO_ARCADE,
            light = ChatThemePalette(
                wallpaperTop = Color(0xFFFFF2EC),
                wallpaperBottom = Color(0xFFFCE2D6),
                patternStroke = Color(0xFFC87895),
                patternAccent = Color(0xFFD96F56),
                incomingBubble = Color(0xFFFFFFFF),
                incomingText = Color(0xFF241526),
                incomingMeta = Color(0xFF745B76),
                senderNameColor = Color(0xFFD44C7E),
                outgoingStart = Color(0xFFF59E4B),
                outgoingEnd = Color(0xFFD1418A),
                outgoingText = Color.White,
                outgoingMeta = Color(0xFFFFEBF3),
                selectionBorder = Color(0xFFE8766A)
            ),
            dark = ChatThemePalette(
                wallpaperTop = Color(0xFF0E111B),
                wallpaperBottom = Color(0xFF090B12),
                patternStroke = Color(0xFF395070),
                patternAccent = Color(0xFF56769E),
                incomingBubble = Color(0xFF232833),
                incomingText = Color(0xFFF8FAFC),
                incomingMeta = Color(0xFF97A0B5),
                senderNameColor = Color(0xFFFF8E6E),
                outgoingStart = Color(0xFFF29B49),
                outgoingEnd = Color(0xFFCF428A),
                outgoingText = Color.White,
                outgoingMeta = Color(0xFFFFEAF2),
                selectionBorder = Color(0xFFEC7A6D)
            )
        ),
        ChatThemeSpec(
            id = "crimson_telefam",
            name = "Telefam Red",
            emoji = "❤️",
            doodleStyle = ChatDoodleStyle.TELEFAM_SPARKLES,
            light = ChatThemePalette(
                wallpaperTop = Color(0xFFFDF1F2),
                wallpaperBottom = Color(0xFFF9DFE2),
                patternStroke = Color(0xFFD47B84),
                patternAccent = Color(0xFFC81010),
                incomingBubble = Color(0xFFFFFFFF),
                incomingText = Color(0xFF290F12),
                incomingMeta = Color(0xFF7C5357),
                senderNameColor = Color(0xFFC81010),
                outgoingStart = Color(0xFFE62436),
                outgoingEnd = Color(0xFFB50C1C),
                outgoingText = Color.White,
                outgoingMeta = Color(0xFFFFE6E9),
                selectionBorder = Color(0xFFD81B2C)
            ),
            dark = ChatThemePalette(
                wallpaperTop = Color(0xFF190D10),
                wallpaperBottom = Color(0xFF11080A),
                patternStroke = Color(0xFF6E2B34),
                patternAccent = Color(0xFF993B47),
                incomingBubble = Color(0xFF2A1E21),
                incomingText = Color(0xFFFDF2F4),
                incomingMeta = Color(0xFFB39297),
                senderNameColor = Color(0xFFF87171),
                outgoingStart = Color(0xFFE11D38),
                outgoingEnd = Color(0xFFA80C1B),
                outgoingText = Color.White,
                outgoingMeta = Color(0xFFFFE3E7),
                selectionBorder = Color(0xFFE5394D)
            )
        )
    )

    fun byId(id: String?): ChatThemeSpec =
        all.firstOrNull { it.id == id?.trim()?.lowercase() } ?: all.first()
}

@Composable
fun ChatThemeWallpaperCanvas(
    theme: ChatThemeSpec,
    isDark: Boolean,
    modifier: Modifier = Modifier,
    compactPreview: Boolean = false
) {
    val palette = theme.palette(isDark)
    val measurer = rememberTextMeasurer()
    val strokeAlpha = if (isDark) 0.52f else 0.34f
    val accentAlpha = if (isDark) 0.44f else 0.28f

    Canvas(
        modifier = modifier
            .fillMaxSize()
            .background(Brush.verticalGradient(listOf(palette.wallpaperTop, palette.wallpaperBottom)))
    ) {
        val strokeColor = palette.patternStroke.copy(alpha = strokeAlpha)
        val accentColor = palette.patternAccent.copy(alpha = accentAlpha)
        val step = if (compactPreview) 54f else 112f
        val cols = (size.width / step).toInt() + 2
        val rows = (size.height / step).toInt() + 2
        val strokeWidth = if (compactPreview) 1.35f else 1.9f

        for (r in 0..rows) {
            for (c in 0..cols) {
                val cx = c * step + if (r % 2 == 1) step * 0.45f else 12f
                val cy = r * step + 16f
                val seed = (r * 7 + c * 13) % 5
                val color = if ((r + c) % 2 == 0) strokeColor else accentColor
                when (theme.doodleStyle) {
                    ChatDoodleStyle.CLASSIC_ICONS -> drawClassicDoodle(cx, cy, step * 0.28f, seed, color, strokeWidth)
                    ChatDoodleStyle.NATURE_MEADOW -> drawNatureDoodle(cx, cy, step * 0.28f, seed, color, strokeWidth)
                    ChatDoodleStyle.WINTER_SNOW -> drawSnowDoodle(cx, cy, step * 0.28f, seed, color, strokeWidth)
                    ChatDoodleStyle.OCEAN_CRYSTAL -> drawOceanDoodle(cx, cy, step * 0.28f, seed, color, strokeWidth)
                    ChatDoodleStyle.MATH_CHALKBOARD -> {
                        drawMathDoodle(cx, cy, step * 0.26f, seed, color, strokeWidth)
                        if (!compactPreview || (r + c) % 2 == 0) {
                            val formula = when (seed) {
                                0 -> "√2x"
                                1 -> "f(x)"
                                2 -> "a³/2"
                                3 -> "πr²"
                                else -> "Δ=1"
                            }
                            drawText(
                                textMeasurer = measurer,
                                text = formula,
                                topLeft = Offset(cx - step * 0.22f, cy - step * 0.14f),
                                style = TextStyle(
                                    color = color,
                                    fontSize = if (compactPreview) 7.sp else 11.sp,
                                    fontStyle = FontStyle.Italic,
                                    fontWeight = FontWeight.Medium
                                )
                            )
                        }
                    }
                    ChatDoodleStyle.FLORAL_CRYSTAL -> drawFloralCrystalDoodle(cx, cy, step * 0.28f, seed, color, strokeWidth)
                    ChatDoodleStyle.HEARTS_KAWAII -> drawKawaiiHeartsDoodle(cx, cy, step * 0.28f, seed, color, strokeWidth)
                    ChatDoodleStyle.FESTIVE_HEARTH -> drawFestiveDoodle(cx, cy, step * 0.28f, seed, color, strokeWidth)
                    ChatDoodleStyle.RETRO_ARCADE -> drawArcadeDoodle(cx, cy, step * 0.28f, seed, color, strokeWidth)
                    ChatDoodleStyle.TELEFAM_SPARKLES -> drawTelefamSparkleDoodle(cx, cy, step * 0.28f, seed, color, strokeWidth)
                }
            }
        }
    }
}

private fun DrawScope.drawClassicDoodle(cx: Float, cy: Float, r: Float, seed: Int, c: Color, sw: Float) {
    val st = Stroke(width = sw, cap = StrokeCap.Round, join = StrokeJoin.Round)
    when (seed) {
        0 -> {
            drawCircle(c, radius = r * 0.72f, center = Offset(cx, cy), style = st)
            drawCircle(c, radius = r * 0.22f, center = Offset(cx - r * 0.22f, cy - r * 0.15f), style = st)
            drawCircle(c, radius = r * 0.22f, center = Offset(cx + r * 0.22f, cy - r * 0.15f), style = st)
        }
        1 -> {
            val p = Path().apply {
                moveTo(cx, cy - r * 0.8f)
                lineTo(cx + r * 0.75f, cy - r * 0.1f)
                lineTo(cx + r * 0.55f, cy + r * 0.7f)
                lineTo(cx - r * 0.55f, cy + r * 0.7f)
                lineTo(cx - r * 0.75f, cy - r * 0.1f)
                close()
            }
            drawPath(p, c, style = st)
        }
        2 -> drawStarOutline(cx, cy, r * 0.75f, c, sw)
        3 -> {
            drawRoundRect(c, topLeft = Offset(cx - r * 0.7f, cy - r * 0.5f), size = Size(r * 1.4f, r), cornerRadius = CornerRadius(r * 0.35f), style = st)
        }
        else -> {
            drawLine(c, Offset(cx - r * 0.5f, cy), Offset(cx + r * 0.5f, cy - r * 0.5f), strokeWidth = sw, cap = StrokeCap.Round)
            drawCircle(c, radius = r * 0.32f, center = Offset(cx + r * 0.55f, cy - r * 0.5f), style = st)
        }
    }
}

private fun DrawScope.drawNatureDoodle(cx: Float, cy: Float, r: Float, seed: Int, c: Color, sw: Float) {
    val st = Stroke(width = sw, cap = StrokeCap.Round, join = StrokeJoin.Round)
    when (seed) {
        0 -> { // Leaf
            val p = Path().apply {
                moveTo(cx - r * 0.7f, cy + r * 0.5f)
                quadraticTo(cx - r * 0.4f, cy - r * 0.8f, cx + r * 0.7f, cy - r * 0.5f)
                quadraticTo(cx + r * 0.4f, cy + r * 0.8f, cx - r * 0.7f, cy + r * 0.5f)
            }
            drawPath(p, c, style = st)
            drawLine(c, Offset(cx - r * 0.6f, cy + r * 0.45f), Offset(cx + r * 0.45f, cy - r * 0.35f), strokeWidth = sw)
        }
        1 -> { // Ladybug outline
            drawCircle(c, radius = r * 0.62f, center = Offset(cx, cy), style = st)
            drawLine(c, Offset(cx, cy - r * 0.6f), Offset(cx, cy + r * 0.6f), strokeWidth = sw)
            drawCircle(c, radius = sw * 1.1f, center = Offset(cx - r * 0.25f, cy - r * 0.1f))
            drawCircle(c, radius = sw * 1.1f, center = Offset(cx + r * 0.25f, cy + r * 0.15f))
        }
        2 -> { // Flower
            for (i in 0 until 5) {
                val a = (i * 72.0) * PI / 180.0
                drawCircle(c, radius = r * 0.28f, center = Offset(cx + cos(a).toFloat() * r * 0.45f, cy + sin(a).toFloat() * r * 0.45f), style = st)
            }
            drawCircle(c, radius = r * 0.22f, center = Offset(cx, cy), style = st)
        }
        else -> {
            drawArc(c, startAngle = 200f, sweepAngle = 140f, useCenter = false, topLeft = Offset(cx - r * 0.7f, cy - r * 0.5f), size = Size(r * 1.4f, r * 1.2f), style = st)
        }
    }
}

private fun DrawScope.drawSnowDoodle(cx: Float, cy: Float, r: Float, seed: Int, c: Color, sw: Float) {
    val st = Stroke(width = sw, cap = StrokeCap.Round, join = StrokeJoin.Round)
    when (seed) {
        0, 1 -> { // Snowflake
            for (i in 0 until 3) {
                val a = (i * 60.0) * PI / 180.0
                val dx = cos(a).toFloat() * r * 0.85f
                val dy = sin(a).toFloat() * r * 0.85f
                drawLine(c, Offset(cx - dx, cy - dy), Offset(cx + dx, cy + dy), strokeWidth = sw, cap = StrokeCap.Round)
            }
            drawCircle(c, radius = r * 0.2f, center = Offset(cx, cy), style = st)
        }
        2 -> drawStarOutline(cx, cy, r * 0.75f, c, sw)
        else -> {
            drawCircle(c, radius = r * 0.48f, center = Offset(cx, cy + r * 0.15f), style = st)
            drawCircle(c, radius = r * 0.30f, center = Offset(cx, cy - r * 0.42f), style = st)
        }
    }
}

private fun DrawScope.drawOceanDoodle(cx: Float, cy: Float, r: Float, seed: Int, c: Color, sw: Float) {
    val st = Stroke(width = sw, cap = StrokeCap.Round, join = StrokeJoin.Round)
    when (seed) {
        0 -> { // Gem diamond
            val p = Path().apply {
                moveTo(cx - r * 0.45f, cy - r * 0.55f)
                lineTo(cx + r * 0.45f, cy - r * 0.55f)
                lineTo(cx + r * 0.8f, cy - r * 0.1f)
                lineTo(cx, cy + r * 0.75f)
                lineTo(cx - r * 0.8f, cy - r * 0.1f)
                close()
            }
            drawPath(p, c, style = st)
            drawLine(c, Offset(cx - r * 0.8f, cy - r * 0.1f), Offset(cx + r * 0.8f, cy - r * 0.1f), strokeWidth = sw)
        }
        1 -> { // Wave
            val p = Path().apply {
                moveTo(cx - r * 0.85f, cy)
                quadraticTo(cx - r * 0.42f, cy - r * 0.55f, cx, cy)
                quadraticTo(cx + r * 0.42f, cy + r * 0.55f, cx + r * 0.85f, cy)
            }
            drawPath(p, c, style = st)
        }
        2 -> { // Fish
            val p = Path().apply {
                moveTo(cx - r * 0.5f, cy)
                quadraticTo(cx + r * 0.1f, cy - r * 0.65f, cx + r * 0.65f, cy)
                quadraticTo(cx + r * 0.1f, cy + r * 0.65f, cx - r * 0.5f, cy)
                lineTo(cx - r * 0.85f, cy - r * 0.38f)
                lineTo(cx - r * 0.85f, cy + r * 0.38f)
                close()
            }
            drawPath(p, c, style = st)
        }
        else -> drawStarOutline(cx, cy, r * 0.68f, c, sw)
    }
}

private fun DrawScope.drawMathDoodle(cx: Float, cy: Float, r: Float, seed: Int, c: Color, sw: Float) {
    val st = Stroke(width = sw, cap = StrokeCap.Round, join = StrokeJoin.Round)
    when (seed) {
        0 -> { // Triangle geometry
            val p = Path().apply {
                moveTo(cx, cy - r * 0.75f)
                lineTo(cx + r * 0.75f, cy + r * 0.6f)
                lineTo(cx - r * 0.75f, cy + r * 0.6f)
                close()
            }
            drawPath(p, c, style = st)
        }
        1 -> { // Cube
            drawRect(c, topLeft = Offset(cx - r * 0.5f, cy - r * 0.5f), size = Size(r * 0.9f, r * 0.9f), style = st)
            drawLine(c, Offset(cx - r * 0.5f, cy - r * 0.5f), Offset(cx - r * 0.15f, cy - r * 0.8f), strokeWidth = sw)
        }
        else -> {
            drawCircle(c, radius = r * 0.55f, center = Offset(cx, cy), style = st)
            drawLine(c, Offset(cx - r * 0.7f, cy + r * 0.7f), Offset(cx + r * 0.7f, cy - r * 0.7f), strokeWidth = sw)
        }
    }
}

private fun DrawScope.drawFloralCrystalDoodle(cx: Float, cy: Float, r: Float, seed: Int, c: Color, sw: Float) {
    val st = Stroke(width = sw, cap = StrokeCap.Round, join = StrokeJoin.Round)
    when (seed) {
        0, 1 -> { // Crystal hexagon
            val p = Path().apply {
                moveTo(cx, cy - r * 0.85f)
                lineTo(cx + r * 0.5f, cy - r * 0.25f)
                lineTo(cx + r * 0.45f, cy + r * 0.55f)
                lineTo(cx, cy + r * 0.85f)
                lineTo(cx - r * 0.45f, cy + r * 0.55f)
                lineTo(cx - r * 0.5f, cy - r * 0.25f)
                close()
            }
            drawPath(p, c, style = st)
        }
        2 -> drawStarOutline(cx, cy, r * 0.72f, c, sw)
        else -> { // Tulip petals
            val p = Path().apply {
                moveTo(cx, cy + r * 0.65f)
                quadraticTo(cx - r * 0.65f, cy + r * 0.1f, cx - r * 0.45f, cy - r * 0.6f)
                lineTo(cx, cy - r * 0.2f)
                lineTo(cx + r * 0.45f, cy - r * 0.6f)
                quadraticTo(cx + r * 0.65f, cy + r * 0.1f, cx, cy + r * 0.65f)
            }
            drawPath(p, c, style = st)
        }
    }
}

private fun DrawScope.drawKawaiiHeartsDoodle(cx: Float, cy: Float, r: Float, seed: Int, c: Color, sw: Float) {
    val st = Stroke(width = sw, cap = StrokeCap.Round, join = StrokeJoin.Round)
    when (seed) {
        0, 1 -> drawHeartOutline(cx, cy, r * 0.78f, c, sw)
        2 -> { // Cute bunny ears head
            drawCircle(c, radius = r * 0.48f, center = Offset(cx, cy + r * 0.22f), style = st)
            drawOval(c, topLeft = Offset(cx - r * 0.36f, cy - r * 0.85f), size = Size(r * 0.25f, r * 0.65f), style = st)
            drawOval(c, topLeft = Offset(cx + r * 0.11f, cy - r * 0.85f), size = Size(r * 0.25f, r * 0.65f), style = st)
        }
        else -> drawStarOutline(cx, cy, r * 0.65f, c, sw)
    }
}

private fun DrawScope.drawFestiveDoodle(cx: Float, cy: Float, r: Float, seed: Int, c: Color, sw: Float) {
    val st = Stroke(width = sw, cap = StrokeCap.Round, join = StrokeJoin.Round)
    when (seed) {
        0 -> { // Pine tree outline
            val p = Path().apply {
                moveTo(cx, cy - r * 0.82f)
                lineTo(cx + r * 0.7f, cy + r * 0.45f)
                lineTo(cx - r * 0.7f, cy + r * 0.45f)
                close()
            }
            drawPath(p, c, style = st)
            drawLine(c, Offset(cx, cy + r * 0.45f), Offset(cx, cy + r * 0.8f), strokeWidth = sw)
        }
        1 -> { // Gift box
            drawRect(c, topLeft = Offset(cx - r * 0.55f, cy - r * 0.4f), size = Size(r * 1.1f, r * 0.95f), style = st)
            drawLine(c, Offset(cx, cy - r * 0.4f), Offset(cx, cy + r * 0.55f), strokeWidth = sw)
            drawLine(c, Offset(cx - r * 0.55f, cy), Offset(cx + r * 0.55f, cy), strokeWidth = sw)
        }
        2 -> drawSnowDoodle(cx, cy, r * 0.8f, 0, c, sw)
        else -> drawStarOutline(cx, cy, r * 0.65f, c, sw)
    }
}

private fun DrawScope.drawArcadeDoodle(cx: Float, cy: Float, r: Float, seed: Int, c: Color, sw: Float) {
    val st = Stroke(width = sw, cap = StrokeCap.Round, join = StrokeJoin.Round)
    rotate(degrees = if (seed % 2 == 0) -12f else 12f, pivot = Offset(cx, cy)) {
        when (seed) {
            0 -> { // Retro gamepad
                drawRoundRect(c, topLeft = Offset(cx - r * 0.78f, cy - r * 0.42f), size = Size(r * 1.56f, r * 0.84f), cornerRadius = CornerRadius(r * 0.35f), style = st)
                drawLine(c, Offset(cx - r * 0.48f, cy), Offset(cx - r * 0.22f, cy), strokeWidth = sw)
                drawLine(c, Offset(cx - r * 0.35f, cy - r * 0.13f), Offset(cx - r * 0.35f, cy + r * 0.13f), strokeWidth = sw)
                drawCircle(c, radius = r * 0.09f, center = Offset(cx + r * 0.32f, cy - r * 0.12f), style = st)
                drawCircle(c, radius = r * 0.09f, center = Offset(cx + r * 0.48f, cy + r * 0.1f), style = st)
            }
            1 -> { // Arcade cabinet / cassette
                drawRect(c, topLeft = Offset(cx - r * 0.55f, cy - r * 0.72f), size = Size(r * 1.1f, r * 1.44f), style = st)
                drawRect(c, topLeft = Offset(cx - r * 0.38f, cy - r * 0.48f), size = Size(r * 0.76f, r * 0.5f), style = st)
            }
            2 -> { // Tetris L block
                val s = r * 0.42f
                drawRect(c, topLeft = Offset(cx - s, cy - s), size = Size(s, s), style = st)
                drawRect(c, topLeft = Offset(cx - s, cy), size = Size(s, s), style = st)
                drawRect(c, topLeft = Offset(cx, cy), size = Size(s, s), style = st)
            }
            else -> drawStarOutline(cx, cy, r * 0.68f, c, sw)
        }
    }
}

private fun DrawScope.drawTelefamSparkleDoodle(cx: Float, cy: Float, r: Float, seed: Int, c: Color, sw: Float) {
    when (seed) {
        0, 1 -> drawHeartOutline(cx, cy, r * 0.75f, c, sw)
        2 -> drawStarOutline(cx, cy, r * 0.72f, c, sw)
        else -> {
            drawCircle(c, radius = r * 0.42f, center = Offset(cx, cy), style = Stroke(width = sw))
            drawHeartOutline(cx, cy, r * 0.3f, c, sw)
        }
    }
}

private fun DrawScope.drawStarOutline(cx: Float, cy: Float, r: Float, c: Color, sw: Float) {
    val p = Path()
    for (i in 0 until 10) {
        val rad = if (i % 2 == 0) r else r * 0.42f
        val angle = (-90.0 + i * 36.0) * PI / 180.0
        val x = cx + cos(angle).toFloat() * rad
        val y = cy + sin(angle).toFloat() * rad
        if (i == 0) p.moveTo(x, y) else p.lineTo(x, y)
    }
    p.close()
    drawPath(p, c, style = Stroke(width = sw, cap = StrokeCap.Round, join = StrokeJoin.Round))
}

private fun DrawScope.drawHeartOutline(cx: Float, cy: Float, r: Float, c: Color, sw: Float) {
    val p = Path().apply {
        moveTo(cx, cy + r * 0.68f)
        cubicTo(cx - r * 1.1f, cy + r * 0.05f, cx - r * 0.85f, cy - r * 0.85f, cx, cy - r * 0.25f)
        cubicTo(cx + r * 0.85f, cy - r * 0.85f, cx + r * 1.1f, cy + r * 0.05f, cx, cy + r * 0.68f)
    }
    drawPath(p, c, style = Stroke(width = sw, cap = StrokeCap.Round, join = StrokeJoin.Round))
}
