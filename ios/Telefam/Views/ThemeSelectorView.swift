import SwiftUI

struct ThemeSelectorView: View {
    @ObservedObject var viewModel: TelefamViewModel
    @State private var pendingThemeId: String = "classic_home"
    @State private var previewDark: Bool = true

    private var ownerDisplayName: String {
        let name = (viewModel.myProfile?.full_name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty { return name }
        let sessName = (viewModel.session?.display_name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return sessName.isEmpty ? "Telefam User" : sessName
    }

    private var activeTheme: ChatThemeSpecIOS {
        TelefamChatThemesIOS.byId(pendingThemeId)
    }

    var body: some View {
        let pal = activeTheme.palette(isDark: previewDark)
        let sheetBg = previewDark ? Color(hex: 0x1A222C) : Color(hex: 0xF3F5F8)
        let topBarText = previewDark ? Color.white : Color(hex: 0x111827)

        ZStack {
            sheetBg.ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    HStack(spacing: 10) {
                        Button {
                            viewModel.closeThemeSelector()
                        } label: {
                            Circle()
                                .fill(previewDark ? Color(hex: 0x283342) : Color(hex: 0xE5E7EB))
                                .frame(width: 38, height: 38)
                                .overlay(
                                    ArrowLeftVectorIcon()
                                        .stroke(topBarText, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                                        .frame(width: 16, height: 16)
                                )
                        }
                        Text("Select theme")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(topBarText)
                    }

                    Spacer()

                    HStack(spacing: 8) {
                        Button {
                            previewDark.toggle()
                            viewModel.toggleTheme()
                        } label: {
                            Text(previewDark ? "🌙 Dark" : "☀️ Light")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(topBarText)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(previewDark ? Color(hex: 0x283342) : .white)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 18)
                                        .stroke(previewDark ? Color(hex: 0x394657) : Color(hex: 0xD1D5DB), lineWidth: 1)
                                )
                                .cornerRadius(18)
                        }

                        Button {
                            Task {
                                await viewModel.selectChatTheme(pendingThemeId)
                                viewModel.closeThemeSelector()
                            }
                        } label: {
                            Text("Apply")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(Color(hex: 0xD90707))
                                .cornerRadius(18)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                ScrollView {
                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: 10),
                            GridItem(.flexible(), spacing: 10),
                            GridItem(.flexible(), spacing: 10)
                        ],
                        spacing: 10
                    ) {
                        ForEach(TelefamChatThemesIOS.all) { theme in
                            themeTile(theme)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 4)
                }

                // Bottom Live Chat Preview matching Image 2 (Owner's display name)
                ZStack {
                    ChatThemeDoodleBackground(theme: activeTheme, isDark: previewDark, compactPreview: false)

                    VStack(spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(ownerDisplayName)
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundColor(pal.senderNameColor)
                                    .lineLimit(1)
                                Text("Good morning! 👋")
                                    .font(.system(size: 14.5))
                                    .foregroundColor(pal.incomingText)
                                HStack(alignment: .bottom, spacing: 10) {
                                    Text("Do you know what time it is?")
                                        .font(.system(size: 14.5))
                                        .foregroundColor(pal.incomingText)
                                    Text("12:14 PM")
                                        .font(.system(size: 11))
                                        .foregroundColor(pal.incomingMeta)
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(pal.incomingBubble)
                            .cornerRadius(14)
                            Spacer()
                        }

                        HStack {
                            Spacer()
                            HStack(alignment: .bottom, spacing: 8) {
                                Text("It's morning in Tokyo 😎")
                                    .font(.system(size: 14.5))
                                    .foregroundColor(pal.outgoingText)
                                Text("12:29 PM ✓✓")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(pal.outgoingMeta)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(
                                LinearGradient(
                                    colors: [pal.outgoingStart, pal.outgoingEnd],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .cornerRadius(16)
                        }
                    }
                    .padding(14)
                }
                .frame(height: 200)
                .cornerRadius(18)
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(previewDark ? Color(hex: 0x2F3A47) : Color(hex: 0xD7DEE6), lineWidth: 1)
                )
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            }
            .frame(maxWidth: 680)
        }
        .onAppear {
            pendingThemeId = viewModel.privacySettings.selected_theme_id
            previewDark = viewModel.isDarkTheme
        }
    }

    private func themeTile(_ theme: ChatThemeSpecIOS) -> some View {
        let pal = theme.palette(isDark: previewDark)
        let isSelected = theme.id == pendingThemeId

        return Button {
            pendingThemeId = theme.id
            Task { await viewModel.selectChatTheme(theme.id) }
        } label: {
            ZStack {
                ChatThemeDoodleBackground(theme: theme, isDark: previewDark, compactPreview: true)

                VStack {
                    VStack(spacing: 7) {
                        HStack {
                            Spacer()
                            RoundedRectangle(cornerRadius: 10)
                                .fill(
                                    LinearGradient(
                                        colors: [pal.outgoingStart, pal.outgoingEnd],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(height: 24)
                                .frame(maxWidth: .infinity)
                                .padding(.leading, 22)
                        }
                        HStack {
                            RoundedRectangle(cornerRadius: 10)
                                .fill(pal.incomingBubble.opacity(0.94))
                                .frame(height: 24)
                                .frame(maxWidth: .infinity)
                                .padding(.trailing, 22)
                            Spacer()
                        }
                    }

                    Spacer()

                    VStack(spacing: 2) {
                        Text(theme.emoji)
                            .font(.system(size: 24))
                        Text(theme.name)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(previewDark ? Color.white.opacity(0.85) : Color(hex: 0x1F2937))
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 10)
            }
            .aspectRatio(0.76, contentMode: .fit)
            .cornerRadius(14)
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(
                        isSelected ? pal.selectionBorder : (previewDark ? Color(hex: 0x283340) : Color(hex: 0xD6DCE4)),
                        lineWidth: isSelected ? 2.5 : 1
                    )
            )
        }
    }
}
