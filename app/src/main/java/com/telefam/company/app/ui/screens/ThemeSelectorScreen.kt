package com.telefam.company.app.ui.screens

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.aspectRatio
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
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.telefam.company.app.R
import com.telefam.company.app.ui.theme.ChatThemeSpec
import com.telefam.company.app.ui.theme.ChatThemeWallpaperCanvas
import com.telefam.company.app.ui.theme.TelefamChatThemes

@Composable
fun ThemeSelectorScreen(
    isDarkTheme: Boolean,
    selectedThemeId: String,
    ownerDisplayName: String,
    onToggleAppThemeMode: () -> Unit,
    onSelectTheme: (String) -> Unit,
    onClose: () -> Unit
) {
    BackHandler { onClose() }

    var pendingThemeId by remember(selectedThemeId) { mutableStateOf(selectedThemeId) }
    var previewDark by remember(isDarkTheme) { mutableStateOf(isDarkTheme) }

    val activeTheme = TelefamChatThemes.byId(pendingThemeId)
    val palette = activeTheme.palette(previewDark)
    val sheetBg = if (previewDark) Color(0xFF1A222C) else Color(0xFFF3F5F8)
    val topBarText = if (previewDark) Color.White else Color(0xFF111827)
    val resolvedOwnerName = ownerDisplayName.trim().ifBlank { "Telefam User" }

    Scaffold(
        containerColor = sheetBg,
        contentWindowInsets = WindowInsets(0, 0, 0, 0)
    ) { innerPadding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding)
                .windowInsetsPadding(WindowInsets.statusBars)
                .windowInsetsPadding(WindowInsets.navigationBars)
                .widthIn(max = 680.dp)
                .fillMaxWidth()
        ) {
            // Top bar matching Image 2 ("Select theme" + quick Dark/Light preview toggle + Back)
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    Box(
                        modifier = Modifier
                            .size(40.dp)
                            .clip(CircleShape)
                            .background(if (previewDark) Color(0xFF283342) else Color(0xFFE5E7EB))
                            .clickable(onClick = onClose)
                            .testTag("theme_selector_back"),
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
                                color = topBarText,
                                style = Stroke(width = 3.0f, cap = StrokeCap.Round, join = StrokeJoin.Round)
                            )
                        }
                    }
                    Text(
                        text = stringResource(id = R.string.theme_selector_title),
                        color = topBarText,
                        fontWeight = FontWeight.SemiBold,
                        fontSize = 18.sp
                    )
                }

                // Light / Dark Mode switch pill for previewing all 10 dual-mode themes
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Surface(
                        shape = RoundedCornerShape(18.dp),
                        color = if (previewDark) Color(0xFF283342) else Color.White,
                        border = BorderStroke(1.dp, if (previewDark) Color(0xFF394657) else Color(0xFFD1D5DB)),
                        modifier = Modifier
                            .clip(RoundedCornerShape(18.dp))
                            .clickable {
                                previewDark = !previewDark
                                onToggleAppThemeMode()
                            }
                            .testTag("theme_selector_mode_toggle")
                    ) {
                        Text(
                            text = if (previewDark) "🌙 Dark" else "☀️ Light",
                            color = topBarText,
                            fontSize = 12.sp,
                            fontWeight = FontWeight.SemiBold,
                            modifier = Modifier.padding(horizontal = 12.dp, vertical = 7.dp)
                        )
                    }

                    Button(
                        onClick = {
                            onSelectTheme(pendingThemeId)
                            onClose()
                        },
                        shape = RoundedCornerShape(18.dp),
                        colors = ButtonDefaults.buttonColors(containerColor = Color(0xFFD90707)),
                        contentPadding = PaddingValues(horizontal = 14.dp, vertical = 6.dp),
                        modifier = Modifier.height(34.dp).testTag("theme_selector_apply")
                    ) {
                        Text("Apply", color = Color.White, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                    }
                }
            }

            // 10 Themes Grid matching Image 2's 3-column layout with Canvas doodles, 2 bubbles, and emoji badge
            LazyVerticalGrid(
                columns = GridCells.Fixed(3),
                modifier = Modifier
                    .weight(1f)
                    .fillMaxWidth(),
                contentPadding = PaddingValues(horizontal = 16.dp, vertical = 4.dp),
                horizontalArrangement = Arrangement.spacedBy(10.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                items(TelefamChatThemes.all, key = { it.id }) { theme ->
                    ThemeTileCard(
                        theme = theme,
                        isDark = previewDark,
                        isSelected = theme.id == pendingThemeId,
                        onClick = {
                            pendingThemeId = theme.id
                            onSelectTheme(theme.id)
                        }
                    )
                }
            }

            // Bottom Live Chat Preview card matching Image 2 (displaying logged-in owner's display name)
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(214.dp)
                    .padding(horizontal = 12.dp, vertical = 10.dp)
                    .clip(RoundedCornerShape(18.dp))
                    .border(
                        1.dp,
                        if (previewDark) Color(0xFF2F3A47) else Color(0xFFD7DEE6),
                        RoundedCornerShape(18.dp)
                    )
            ) {
                ChatThemeWallpaperCanvas(
                    theme = activeTheme,
                    isDark = previewDark,
                    compactPreview = false,
                    modifier = Modifier.fillMaxSize()
                )

                Column(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(horizontal = 14.dp, vertical = 14.dp),
                    verticalArrangement = Arrangement.SpaceBetween
                ) {
                    // Incoming bubble with Owner's Display Name at top
                    Surface(
                        shape = RoundedCornerShape(
                            topStart = 14.dp,
                            topEnd = 14.dp,
                            bottomEnd = 14.dp,
                            bottomStart = 4.dp
                        ),
                        color = palette.incomingBubble,
                        shadowElevation = if (previewDark) 0.dp else 2.dp,
                        modifier = Modifier.widthIn(max = 310.dp)
                    ) {
                        Column(
                            modifier = Modifier.padding(horizontal = 12.dp, vertical = 9.dp)
                        ) {
                            Text(
                                text = resolvedOwnerName,
                                color = palette.senderNameColor,
                                fontWeight = FontWeight.SemiBold,
                                fontSize = 13.5.sp,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                            Spacer(modifier = Modifier.height(2.dp))
                            Text(
                                text = stringResource(id = R.string.theme_preview_greeting),
                                color = palette.incomingText,
                                fontSize = 14.5.sp
                            )
                            Spacer(modifier = Modifier.height(2.dp))
                            Row(
                                verticalAlignment = Alignment.Bottom,
                                horizontalArrangement = Arrangement.spacedBy(10.dp)
                            ) {
                                Text(
                                    text = stringResource(id = R.string.theme_preview_question),
                                    color = palette.incomingText,
                                    fontSize = 14.5.sp,
                                    modifier = Modifier.weight(1f, fill = false)
                                )
                                Text(
                                    text = "12:14 PM",
                                    color = palette.incomingMeta,
                                    fontSize = 11.sp
                                )
                            }
                        }
                    }

                    // Outgoing themed gradient bubble
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.End
                    ) {
                        Box(
                            modifier = Modifier
                                .clip(
                                    RoundedCornerShape(
                                        topStart = 16.dp,
                                        topEnd = 16.dp,
                                        bottomStart = 16.dp,
                                        bottomEnd = 4.dp
                                    )
                                )
                                .background(
                                    Brush.horizontalGradient(
                                        listOf(palette.outgoingStart, palette.outgoingEnd)
                                    )
                                )
                                .padding(horizontal = 14.dp, vertical = 10.dp)
                        ) {
                            Row(
                                verticalAlignment = Alignment.Bottom,
                                horizontalArrangement = Arrangement.spacedBy(8.dp)
                            ) {
                                Text(
                                    text = stringResource(id = R.string.theme_preview_reply),
                                    color = palette.outgoingText,
                                    fontSize = 14.5.sp
                                )
                                Text(
                                    text = "12:29 PM ✓✓",
                                    color = palette.outgoingMeta,
                                    fontSize = 11.sp,
                                    fontWeight = FontWeight.Medium
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun ThemeTileCard(
    theme: ChatThemeSpec,
    isDark: Boolean,
    isSelected: Boolean,
    onClick: () -> Unit
) {
    val palette = theme.palette(isDark)
    val borderColor = if (isSelected) palette.selectionBorder else Color.Transparent
    Box(
        modifier = Modifier
            .fillMaxWidth()
            .aspectRatio(0.76f)
            .clip(RoundedCornerShape(14.dp))
            .border(
                width = if (isSelected) 2.5.dp else 1.dp,
                color = if (isSelected) borderColor else (if (isDark) Color(0xFF283340) else Color(0xFFD6DCE4)),
                shape = RoundedCornerShape(14.dp)
            )
            .clickable(onClick = onClick)
            .testTag("theme_tile_${theme.id}")
    ) {
        ChatThemeWallpaperCanvas(
            theme = theme,
            isDark = isDark,
            compactPreview = true,
            modifier = Modifier.fillMaxSize()
        )

        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(horizontal = 9.dp, vertical = 10.dp),
            verticalArrangement = Arrangement.SpaceBetween,
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Column(
                modifier = Modifier.fillMaxWidth(),
                verticalArrangement = Arrangement.spacedBy(7.dp)
            ) {
                // Top right outgoing mini speech bubble
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.End
                ) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth(0.68f)
                            .height(26.dp)
                            .clip(
                                RoundedCornerShape(
                                    topStart = 12.dp,
                                    topEnd = 12.dp,
                                    bottomStart = 12.dp,
                                    bottomEnd = 3.dp
                                )
                            )
                            .background(
                                Brush.horizontalGradient(
                                    listOf(palette.outgoingStart, palette.outgoingEnd)
                                )
                            )
                    )
                }

                // Mid left incoming mini speech bubble
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.Start
                ) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth(0.68f)
                            .height(26.dp)
                            .clip(
                                RoundedCornerShape(
                                    topStart = 12.dp,
                                    topEnd = 12.dp,
                                    bottomEnd = 12.dp,
                                    bottomStart = 3.dp
                                )
                            )
                            .background(palette.incomingBubble.copy(alpha = 0.94f))
                    )
                }
            }

            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Text(
                    text = theme.emoji,
                    fontSize = 24.sp
                )
                Spacer(modifier = Modifier.height(2.dp))
                Text(
                    text = theme.name,
                    color = if (isDark) Color.White.copy(alpha = 0.85f) else Color(0xFF1F2937),
                    fontSize = 10.5.sp,
                    fontWeight = FontWeight.Medium,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
        }
    }
}
