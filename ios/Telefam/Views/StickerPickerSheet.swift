import SwiftUI

struct StickerPickerSheet: View {
    @ObservedObject var viewModel: TelefamViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var previewSticker: StickerItemIOS? = nil

    private var isDark: Bool { viewModel.isDarkTheme }
    private let tabs: [(id: String, label: String)] = [
        ("sticker", "Stickers"),
        ("gif", "GIFs"),
        ("clip", "Clips")
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                VStack(spacing: 12) {
                    // Search bar for subtitles, titles, tags
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                        TextField(
                            "Search subtitles, stickers, GIFs, clips",
                            text: Binding(
                                get: { viewModel.stickerSearchQuery },
                                set: { viewModel.updateStickerSearch($0) }
                            )
                        )
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        if !viewModel.stickerSearchQuery.isEmpty {
                            Button {
                                viewModel.updateStickerSearch("")
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                            }
                            .frame(minWidth: 44, minHeight: 44)
                        }
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 46)
                    .background(TelefamColors.surface(isDark: isDark))
                    .cornerRadius(14)
                    .padding(.horizontal, 16)

                    // Category tabs
                    HStack(spacing: 8) {
                        ForEach(tabs, id: \.id) { tab in
                            let selected = viewModel.stickerTab == tab.id
                            Button {
                                viewModel.selectStickerTab(tab.id)
                            } label: {
                                Text(tab.label)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(selected ? .white : TelefamColors.inkPrimary(isDark: isDark))
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background(selected ? TelefamColors.crimson : TelefamColors.surface(isDark: isDark))
                                    .clipShape(Capsule())
                            }
                        }
                    }
                    .padding(.horizontal, 16)

                    // Transparent autoplay grid with infinite scroll
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 98), spacing: 12)], spacing: 14) {
                            if viewModel.isLoadingStickers && viewModel.stickerItems.isEmpty {
                                ForEach(0..<9, id: \.self) { _ in
                                    RoundedRectangle(cornerRadius: 16)
                                        .fill(TelefamColors.surface(isDark: isDark).opacity(0.65))
                                        .frame(height: 112)
                                }
                            } else {
                                ForEach(viewModel.stickerItems) { item in
                                    Button {
                                        withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                                            previewSticker = item
                                        }
                                    } label: {
                                        VStack(spacing: 4) {
                                            AnimatedStickerCanvas(
                                                preset: item.anim_preset,
                                                emoji: item.emoji,
                                                primaryHex: item.primary_color,
                                                secondaryHex: item.secondary_color,
                                                accentHex: item.accent_color,
                                                size: 76
                                            )
                                            Text(item.title)
                                                .font(.caption.weight(.semibold))
                                                .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                                                .lineLimit(1)
                                            if !item.subtitle.isEmpty {
                                                Text(item.subtitle)
                                                    .font(.caption2)
                                                    .foregroundColor(TelefamColors.inkSecondary(isDark: isDark))
                                                    .lineLimit(1)
                                            }
                                        }
                                        .padding(6)
                                        .frame(maxWidth: .infinity, minHeight: 112)
                                        .background(Color.clear)
                                    }
                                    .onAppear {
                                        if item.id == viewModel.stickerItems.last?.id,
                                           viewModel.stickerHasMore,
                                           !viewModel.isLoadingStickers {
                                            Task { await viewModel.loadStickers(reset: false) }
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 24)
                    }
                }
                .padding(.top, 8)
                .background(TelefamColors.background(isDark: isDark))

                // Enlarged preview modal before sending
                if let preview = previewSticker {
                    Color.black.opacity(0.55)
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation(.easeOut(duration: 0.18)) { previewSticker = nil }
                        }

                    VStack(spacing: 14) {
                        AnimatedStickerCanvas(
                            preset: preview.anim_preset,
                            emoji: preview.emoji,
                            primaryHex: preview.primary_color,
                            secondaryHex: preview.secondary_color,
                            accentHex: preview.accent_color,
                            size: 168
                        )
                        Text(preview.title)
                            .font(.headline)
                            .foregroundColor(.white)
                        if !preview.subtitle.isEmpty {
                            Text(preview.subtitle)
                                .font(.caption)
                                .foregroundColor(.white.opacity(0.78))
                        }
                        HStack(spacing: 12) {
                            Button("Cancel") {
                                withAnimation { previewSticker = nil }
                            }
                            .frame(minWidth: 100, minHeight: 48)
                            .foregroundColor(.white)
                            .background(Color.white.opacity(0.16))
                            .clipShape(Capsule())

                            Button("Send") {
                                let chosen = preview
                                previewSticker = nil
                                dismiss()
                                Task { await viewModel.sendStickerMessage(chosen) }
                            }
                            .frame(minWidth: 120, minHeight: 48)
                            .foregroundColor(.white)
                            .background(TelefamColors.crimson)
                            .clipShape(Capsule())
                        }
                    }
                    .padding(24)
                    .background(.ultraThinMaterial)
                    .cornerRadius(24)
                    .transition(.scale(scale: 0.72).combined(with: .opacity))
                }
            }
            .navigationTitle("Stickers & Clips")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .onAppear {
                if viewModel.stickerItems.isEmpty {
                    Task { await viewModel.loadStickers(reset: true) }
                }
            }
        }
    }
}
