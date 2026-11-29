import SwiftUI

struct ChatThemePaletteIOS {
    let wallpaperTop: Color
    let wallpaperBottom: Color
    let patternStroke: Color
    let patternAccent: Color
    let incomingBubble: Color
    let incomingText: Color
    let incomingMeta: Color
    let senderNameColor: Color
    let outgoingStart: Color
    let outgoingEnd: Color
    let outgoingText: Color
    let outgoingMeta: Color
    let selectionBorder: Color
}

enum ChatDoodleStyleIOS {
    case classicIcons
    case natureMeadow
    case winterSnow
    case oceanCrystal
    case mathChalkboard
    case floralCrystal
    case heartsKawaii
    case festiveHearth
    case retroArcade
    case telefamSparkles
}

struct ChatThemeSpecIOS: Identifiable {
    let id: String
    let name: String
    let emoji: String
    let doodleStyle: ChatDoodleStyleIOS
    let light: ChatThemePaletteIOS
    let dark: ChatThemePaletteIOS

    func palette(isDark: Bool) -> ChatThemePaletteIOS {
        isDark ? dark : light
    }
}

enum TelefamChatThemesIOS {
    static let all: [ChatThemeSpecIOS] = [
        ChatThemeSpecIOS(
            id: "classic_home", name: "Classic", emoji: "🏠", doodleStyle: .classicIcons,
            light: ChatThemePaletteIOS(
                wallpaperTop: Color(hex: 0xEEF3F8), wallpaperBottom: Color(hex: 0xE1EAF4),
                patternStroke: Color(hex: 0x88A4C2), patternAccent: Color(hex: 0x5D89B8),
                incomingBubble: .white, incomingText: Color(hex: 0x111827), incomingMeta: Color(hex: 0x6B7280),
                senderNameColor: Color(hex: 0x1D7ED8),
                outgoingStart: Color(hex: 0x2895EE), outgoingEnd: Color(hex: 0x1A73E8),
                outgoingText: .white, outgoingMeta: Color(hex: 0xE5F2FF), selectionBorder: Color(hex: 0x2A96F3)
            ),
            dark: ChatThemePaletteIOS(
                wallpaperTop: Color(hex: 0x121C27), wallpaperBottom: Color(hex: 0x0D151F),
                patternStroke: Color(hex: 0x2E4964), patternAccent: Color(hex: 0x3E658C),
                incomingBubble: Color(hex: 0x202D3A), incomingText: Color(hex: 0xF8FAFC), incomingMeta: Color(hex: 0x8FA1B3),
                senderNameColor: Color(hex: 0x49B6FF),
                outgoingStart: Color(hex: 0x2995EE), outgoingEnd: Color(hex: 0x1E78C8),
                outgoingText: .white, outgoingMeta: Color(hex: 0xD7ECFF), selectionBorder: Color(hex: 0x4BA3F7)
            )
        ),
        ChatThemeSpecIOS(
            id: "spring_chick", name: "Meadow", emoji: "🐣", doodleStyle: .natureMeadow,
            light: ChatThemePaletteIOS(
                wallpaperTop: Color(hex: 0xEFF6F0), wallpaperBottom: Color(hex: 0xE0EDE2),
                patternStroke: Color(hex: 0x6E9A7A), patternAccent: Color(hex: 0x4F8760),
                incomingBubble: .white, incomingText: Color(hex: 0x132419), incomingMeta: Color(hex: 0x5E7565),
                senderNameColor: Color(hex: 0x3D7A58),
                outgoingStart: Color(hex: 0x629F7C), outgoingEnd: Color(hex: 0x43785B),
                outgoingText: .white, outgoingMeta: Color(hex: 0xE2F4EA), selectionBorder: Color(hex: 0x558E6F)
            ),
            dark: ChatThemePaletteIOS(
                wallpaperTop: Color(hex: 0x101914), wallpaperBottom: Color(hex: 0x0B120E),
                patternStroke: Color(hex: 0x3B6349), patternAccent: Color(hex: 0x558C68),
                incomingBubble: Color(hex: 0x232E27), incomingText: Color(hex: 0xF1F8F3), incomingMeta: Color(hex: 0x8CA695),
                senderNameColor: Color(hex: 0x79C398),
                outgoingStart: Color(hex: 0x5A9474), outgoingEnd: Color(hex: 0x417259),
                outgoingText: .white, outgoingMeta: Color(hex: 0xDCF2E6), selectionBorder: Color(hex: 0x6BB089)
            )
        ),
        ChatThemeSpecIOS(
            id: "winter_frost", name: "Frost", emoji: "☃️", doodleStyle: .winterSnow,
            light: ChatThemePaletteIOS(
                wallpaperTop: Color(hex: 0xEDF5FB), wallpaperBottom: Color(hex: 0xDCEBF6),
                patternStroke: Color(hex: 0x6DA6CC), patternAccent: Color(hex: 0x4A8BB8),
                incomingBubble: .white, incomingText: Color(hex: 0x0F2233), incomingMeta: Color(hex: 0x5D7991),
                senderNameColor: Color(hex: 0x2B7DB3),
                outgoingStart: Color(hex: 0x64A8CE), outgoingEnd: Color(hex: 0x3B82B8),
                outgoingText: .white, outgoingMeta: Color(hex: 0xE3F2FC), selectionBorder: Color(hex: 0x599CC4)
            ),
            dark: ChatThemePaletteIOS(
                wallpaperTop: Color(hex: 0x0B131D), wallpaperBottom: Color(hex: 0x080F17),
                patternStroke: Color(hex: 0x386187), patternAccent: Color(hex: 0x5288B8),
                incomingBubble: Color(hex: 0x1F2B38), incomingText: Color(hex: 0xF0F7FC), incomingMeta: Color(hex: 0x8EA6BC),
                senderNameColor: Color(hex: 0x7AC0E8),
                outgoingStart: Color(hex: 0x66A6C9), outgoingEnd: Color(hex: 0x467DA8),
                outgoingText: .white, outgoingMeta: Color(hex: 0xDFF0FA), selectionBorder: Color(hex: 0x72B6DC)
            )
        ),
        ChatThemeSpecIOS(
            id: "ocean_gem", name: "Aqua", emoji: "💎", doodleStyle: .oceanCrystal,
            light: ChatThemePaletteIOS(
                wallpaperTop: Color(hex: 0xEBF8F7), wallpaperBottom: Color(hex: 0xD7F0EE),
                patternStroke: Color(hex: 0x5BB2AE), patternAccent: Color(hex: 0x2D939E),
                incomingBubble: .white, incomingText: Color(hex: 0x0F2729), incomingMeta: Color(hex: 0x54797B),
                senderNameColor: Color(hex: 0x188C8C),
                outgoingStart: Color(hex: 0x4BB9B2), outgoingEnd: Color(hex: 0x248899),
                outgoingText: .white, outgoingMeta: Color(hex: 0xDCF7F5), selectionBorder: Color(hex: 0x3AA7A7)
            ),
            dark: ChatThemePaletteIOS(
                wallpaperTop: Color(hex: 0x0B171B), wallpaperBottom: Color(hex: 0x081115),
                patternStroke: Color(hex: 0x2B606B), patternAccent: Color(hex: 0x3B848C),
                incomingBubble: Color(hex: 0x222D32), incomingText: Color(hex: 0xF0FAFA), incomingMeta: Color(hex: 0x8CAAB0),
                senderNameColor: Color(hex: 0x5DD6CE),
                outgoingStart: Color(hex: 0x4CB8B0), outgoingEnd: Color(hex: 0x2B8B9C),
                outgoingText: .white, outgoingMeta: Color(hex: 0xDDF8F6), selectionBorder: Color(hex: 0x4EC2BC)
            )
        ),
        ChatThemeSpecIOS(
            id: "scholar_slate", name: "Academy", emoji: "👨‍🏫", doodleStyle: .mathChalkboard,
            light: ChatThemePaletteIOS(
                wallpaperTop: Color(hex: 0xEEF3F4), wallpaperBottom: Color(hex: 0xDFE8EA),
                patternStroke: Color(hex: 0x6B8F98), patternAccent: Color(hex: 0x4D737C),
                incomingBubble: .white, incomingText: Color(hex: 0x17262A), incomingMeta: Color(hex: 0x5E747A),
                senderNameColor: Color(hex: 0x3B7380),
                outgoingStart: Color(hex: 0x6699A3), outgoingEnd: Color(hex: 0x477685),
                outgoingText: .white, outgoingMeta: Color(hex: 0xE4F1F4), selectionBorder: Color(hex: 0x588C97)
            ),
            dark: ChatThemePaletteIOS(
                wallpaperTop: Color(hex: 0x10181A), wallpaperBottom: Color(hex: 0x0B1113),
                patternStroke: Color(hex: 0x476E73), patternAccent: Color(hex: 0x619299),
                incomingBubble: Color(hex: 0x252E30), incomingText: Color(hex: 0xF3F7F8), incomingMeta: Color(hex: 0x8EA3A8),
                senderNameColor: Color(hex: 0x7EB9C4),
                outgoingStart: Color(hex: 0x5F949E), outgoingEnd: Color(hex: 0x467282),
                outgoingText: .white, outgoingMeta: Color(hex: 0xDFEFF2), selectionBorder: Color(hex: 0x6DA6B2)
            )
        ),
        ChatThemeSpecIOS(
            id: "rose_bloom", name: "Blossom", emoji: "🌷", doodleStyle: .floralCrystal,
            light: ChatThemePaletteIOS(
                wallpaperTop: Color(hex: 0xFBF0F4), wallpaperBottom: Color(hex: 0xF5E0E8),
                patternStroke: Color(hex: 0xC47992), patternAccent: Color(hex: 0xA85775),
                incomingBubble: .white, incomingText: Color(hex: 0x2C131D), incomingMeta: Color(hex: 0x7D5767),
                senderNameColor: Color(hex: 0xAE4D6B),
                outgoingStart: Color(hex: 0xC46B80), outgoingEnd: Color(hex: 0x9E4765),
                outgoingText: .white, outgoingMeta: Color(hex: 0xFCE8EF), selectionBorder: Color(hex: 0xBE657B)
            ),
            dark: ChatThemePaletteIOS(
                wallpaperTop: Color(hex: 0x171015), wallpaperBottom: Color(hex: 0x100B0F),
                patternStroke: Color(hex: 0x6E3D56), patternAccent: Color(hex: 0x915071),
                incomingBubble: Color(hex: 0x30242A), incomingText: Color(hex: 0xFDF4F7), incomingMeta: Color(hex: 0xB2939F),
                senderNameColor: Color(hex: 0xE58CA4),
                outgoingStart: Color(hex: 0xBD687C), outgoingEnd: Color(hex: 0x9E4B68),
                outgoingText: .white, outgoingMeta: Color(hex: 0xFAE6ED), selectionBorder: Color(hex: 0xCA7288)
            )
        ),
        ChatThemeSpecIOS(
            id: "violet_love", name: "Violet", emoji: "💜", doodleStyle: .heartsKawaii,
            light: ChatThemePaletteIOS(
                wallpaperTop: Color(hex: 0xF4F0FC), wallpaperBottom: Color(hex: 0xE7DFF7),
                patternStroke: Color(hex: 0x9174CE), patternAccent: Color(hex: 0x7253B5),
                incomingBubble: .white, incomingText: Color(hex: 0x1E1533), incomingMeta: Color(hex: 0x6B5D8A),
                senderNameColor: Color(hex: 0x6B48B8),
                outgoingStart: Color(hex: 0x8B69CF), outgoingEnd: Color(hex: 0x6848AB),
                outgoingText: .white, outgoingMeta: Color(hex: 0xEFE8FC), selectionBorder: Color(hex: 0x8160C4)
            ),
            dark: ChatThemePaletteIOS(
                wallpaperTop: Color(hex: 0x13101B), wallpaperBottom: Color(hex: 0x0D0B13),
                patternStroke: Color(hex: 0x533E82), patternAccent: Color(hex: 0x7255B0),
                incomingBubble: Color(hex: 0x2B2635), incomingText: Color(hex: 0xF7F4FD), incomingMeta: Color(hex: 0xA297BA),
                senderNameColor: Color(hex: 0xAE8EF0),
                outgoingStart: Color(hex: 0x8563C9), outgoingEnd: Color(hex: 0x6747A8),
                outgoingText: .white, outgoingMeta: Color(hex: 0xECE4FC), selectionBorder: Color(hex: 0x9472D9)
            )
        ),
        ChatThemeSpecIOS(
            id: "holiday_warmth", name: "Cozy", emoji: "🎄", doodleStyle: .festiveHearth,
            light: ChatThemePaletteIOS(
                wallpaperTop: Color(hex: 0xFAF3EC), wallpaperBottom: Color(hex: 0xF2E4D6),
                patternStroke: Color(hex: 0xBC8558), patternAccent: Color(hex: 0xA6663B),
                incomingBubble: .white, incomingText: Color(hex: 0x2B1B10), incomingMeta: Color(hex: 0x7A604E),
                senderNameColor: Color(hex: 0xBA6236),
                outgoingStart: Color(hex: 0xD68D54), outgoingEnd: Color(hex: 0xB85546),
                outgoingText: .white, outgoingMeta: Color(hex: 0xFDF0E6), selectionBorder: Color(hex: 0xCC7B4D)
            ),
            dark: ChatThemePaletteIOS(
                wallpaperTop: Color(hex: 0x15120E), wallpaperBottom: Color(hex: 0x0E0C09),
                patternStroke: Color(hex: 0x634D30), patternAccent: Color(hex: 0x8A683F),
                incomingBubble: Color(hex: 0x2C2E24), incomingText: Color(hex: 0xFAF6F0), incomingMeta: Color(hex: 0xABA38E),
                senderNameColor: Color(hex: 0xE8A068),
                outgoingStart: Color(hex: 0xD18952), outgoingEnd: Color(hex: 0xB85748),
                outgoingText: .white, outgoingMeta: Color(hex: 0xFBECE2), selectionBorder: Color(hex: 0xDC8C5C)
            )
        ),
        ChatThemeSpecIOS(
            id: "arcade_sunset", name: "Arcade", emoji: "🎮", doodleStyle: .retroArcade,
            light: ChatThemePaletteIOS(
                wallpaperTop: Color(hex: 0xFFF2EC), wallpaperBottom: Color(hex: 0xFCE2D6),
                patternStroke: Color(hex: 0xC87895), patternAccent: Color(hex: 0xD96F56),
                incomingBubble: .white, incomingText: Color(hex: 0x241526), incomingMeta: Color(hex: 0x745B76),
                senderNameColor: Color(hex: 0xD44C7E),
                outgoingStart: Color(hex: 0xF59E4B), outgoingEnd: Color(hex: 0xD1418A),
                outgoingText: .white, outgoingMeta: Color(hex: 0xFFEBF3), selectionBorder: Color(hex: 0xE8766A)
            ),
            dark: ChatThemePaletteIOS(
                wallpaperTop: Color(hex: 0x0E111B), wallpaperBottom: Color(hex: 0x090B12),
                patternStroke: Color(hex: 0x395070), patternAccent: Color(hex: 0x56769E),
                incomingBubble: Color(hex: 0x232833), incomingText: Color(hex: 0xF8FAFC), incomingMeta: Color(hex: 0x97A0B5),
                senderNameColor: Color(hex: 0xFF8E6E),
                outgoingStart: Color(hex: 0xF29B49), outgoingEnd: Color(hex: 0xCF428A),
                outgoingText: .white, outgoingMeta: Color(hex: 0xFFEAF2), selectionBorder: Color(hex: 0xEC7A6D)
            )
        ),
        ChatThemeSpecIOS(
            id: "crimson_telefam", name: "Telefam Red", emoji: "❤️", doodleStyle: .telefamSparkles,
            light: ChatThemePaletteIOS(
                wallpaperTop: Color(hex: 0xFDF1F2), wallpaperBottom: Color(hex: 0xF9DFE2),
                patternStroke: Color(hex: 0xD47B84), patternAccent: Color(hex: 0xC81010),
                incomingBubble: .white, incomingText: Color(hex: 0x290F12), incomingMeta: Color(hex: 0x7C5357),
                senderNameColor: Color(hex: 0xC81010),
                outgoingStart: Color(hex: 0xE62436), outgoingEnd: Color(hex: 0xB50C1C),
                outgoingText: .white, outgoingMeta: Color(hex: 0xFFE6E9), selectionBorder: Color(hex: 0xD81B2C)
            ),
            dark: ChatThemePaletteIOS(
                wallpaperTop: Color(hex: 0x190D10), wallpaperBottom: Color(hex: 0x11080A),
                patternStroke: Color(hex: 0x6E2B34), patternAccent: Color(hex: 0x993B47),
                incomingBubble: Color(hex: 0x2A1E21), incomingText: Color(hex: 0xFDF2F4), incomingMeta: Color(hex: 0xB39297),
                senderNameColor: Color(hex: 0xF87171),
                outgoingStart: Color(hex: 0xE11D38), outgoingEnd: Color(hex: 0xA80C1B),
                outgoingText: .white, outgoingMeta: Color(hex: 0xFFE3E7), selectionBorder: Color(hex: 0xE5394D)
            )
        )
    ]

    static func byId(_ id: String?) -> ChatThemeSpecIOS {
        let key = (id ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return all.first(where: { $0.id == key }) ?? all[0]
    }
}

struct ChatThemeDoodleBackground: View {
    let theme: ChatThemeSpecIOS
    let isDark: Bool
    var compactPreview: Bool = false

    var body: some View {
        let pal = theme.palette(isDark: isDark)
        let strokeAlpha = isDark ? 0.52 : 0.34
        let accentAlpha = isDark ? 0.44 : 0.28

        ZStack {
            LinearGradient(
                colors: [pal.wallpaperTop, pal.wallpaperBottom],
                startPoint: .top,
                endPoint: .bottom
            )

            Canvas { ctx, size in
                let step: CGFloat = compactPreview ? 28 : 56
                let cols = Int(size.width / step) + 2
                let rows = Int(size.height / step) + 2
                let lineW: CGFloat = compactPreview ? 1.1 : 1.6
                let strokeCol = pal.patternStroke.opacity(strokeAlpha)
                let accentCol = pal.patternAccent.opacity(accentAlpha)

                for r in 0...rows {
                    for c in 0...cols {
                        let cx = CGFloat(c) * step + (r % 2 == 1 ? step * 0.45 : 8)
                        let cy = CGFloat(r) * step + 10
                        let rad = step * 0.28
                        let seed = (r * 7 + c * 13) % 5
                        let col = (r + c) % 2 == 0 ? strokeCol : accentCol

                        switch theme.doodleStyle {
                        case .classicIcons:
                            drawStarOrCircle(&ctx, cx: cx, cy: cy, r: rad, seed: seed, color: col, lw: lineW)
                        case .natureMeadow:
                            drawLeafOrFlower(&ctx, cx: cx, cy: cy, r: rad, seed: seed, color: col, lw: lineW)
                        case .winterSnow:
                            drawSnowflake(&ctx, cx: cx, cy: cy, r: rad, seed: seed, color: col, lw: lineW)
                        case .oceanCrystal:
                            drawDiamondOrWave(&ctx, cx: cx, cy: cy, r: rad, seed: seed, color: col, lw: lineW)
                        case .mathChalkboard:
                            drawMathChalk(&ctx, cx: cx, cy: cy, r: rad, seed: seed, color: col, lw: lineW, compact: compactPreview)
                        case .floralCrystal:
                            drawCrystalOrPetal(&ctx, cx: cx, cy: cy, r: rad, seed: seed, color: col, lw: lineW)
                        case .heartsKawaii:
                            drawHeartOutline(&ctx, cx: cx, cy: cy, r: rad, color: col, lw: lineW)
                        case .festiveHearth:
                            drawPineOrGift(&ctx, cx: cx, cy: cy, r: rad, seed: seed, color: col, lw: lineW)
                        case .retroArcade:
                            drawGamepadOrBlock(&ctx, cx: cx, cy: cy, r: rad, seed: seed, color: col, lw: lineW)
                        case .telefamSparkles:
                            if seed % 2 == 0 {
                                drawHeartOutline(&ctx, cx: cx, cy: cy, r: rad, color: col, lw: lineW)
                            } else {
                                drawStar(&ctx, cx: cx, cy: cy, r: rad * 0.85, color: col, lw: lineW)
                            }
                        }
                    }
                }
            }
        }
    }

    private func drawStarOrCircle(_ ctx: inout GraphicsContext, cx: CGFloat, cy: CGFloat, r: CGFloat, seed: Int, color: Color, lw: CGFloat) {
        if seed == 0 || seed == 2 {
            drawStar(&ctx, cx: cx, cy: cy, r: r, color: color, lw: lw)
        } else {
            let rect = CGRect(x: cx - r * 0.65, y: cy - r * 0.65, width: r * 1.3, height: r * 1.3)
            ctx.stroke(Path(roundedRect: rect, cornerRadius: r * 0.35), with: .color(color), lineWidth: lw)
        }
    }

    private func drawLeafOrFlower(_ ctx: inout GraphicsContext, cx: CGFloat, cy: CGFloat, r: CGFloat, seed: Int, color: Color, lw: CGFloat) {
        if seed == 0 || seed == 3 {
            var p = Path()
            p.move(to: CGPoint(x: cx - r * 0.7, y: cy + r * 0.5))
            p.addQuadCurve(to: CGPoint(x: cx + r * 0.7, y: cy - r * 0.5), control: CGPoint(x: cx - r * 0.3, y: cy - r * 0.8))
            p.addQuadCurve(to: CGPoint(x: cx - r * 0.7, y: cy + r * 0.5), control: CGPoint(x: cx + r * 0.3, y: cy + r * 0.8))
            ctx.stroke(p, with: .color(color), lineWidth: lw)
        } else {
            let rect = CGRect(x: cx - r * 0.6, y: cy - r * 0.6, width: r * 1.2, height: r * 1.2)
            ctx.stroke(Path(ellipseIn: rect), with: .color(color), lineWidth: lw)
        }
    }

    private func drawSnowflake(_ ctx: inout GraphicsContext, cx: CGFloat, cy: CGFloat, r: CGFloat, seed: Int, color: Color, lw: CGFloat) {
        if seed == 2 {
            drawStar(&ctx, cx: cx, cy: cy, r: r * 0.85, color: color, lw: lw)
            return
        }
        for i in 0..<3 {
            let angle = Double(i) * .pi / 3.0
            let dx = cos(angle) * r * 0.85
            let dy = sin(angle) * r * 0.85
            var p = Path()
            p.move(to: CGPoint(x: cx - dx, y: cy - dy))
            p.addLine(to: CGPoint(x: cx + dx, y: cy + dy))
            ctx.stroke(p, with: .color(color), lineWidth: lw)
        }
    }

    private func drawDiamondOrWave(_ ctx: inout GraphicsContext, cx: CGFloat, cy: CGFloat, r: CGFloat, seed: Int, color: Color, lw: CGFloat) {
        if seed % 2 == 0 {
            var p = Path()
            p.move(to: CGPoint(x: cx - r * 0.45, y: cy - r * 0.5))
            p.addLine(to: CGPoint(x: cx + r * 0.45, y: cy - r * 0.5))
            p.addLine(to: CGPoint(x: cx + r * 0.8, y: cy - r * 0.1))
            p.addLine(to: CGPoint(x: cx, y: cy + r * 0.75))
            p.addLine(to: CGPoint(x: cx - r * 0.8, y: cy - r * 0.1))
            p.closeSubpath()
            ctx.stroke(p, with: .color(color), lineWidth: lw)
        } else {
            var p = Path()
            p.move(to: CGPoint(x: cx - r * 0.8, y: cy))
            p.addQuadCurve(to: CGPoint(x: cx, y: cy), control: CGPoint(x: cx - r * 0.4, y: cy - r * 0.5))
            p.addQuadCurve(to: CGPoint(x: cx + r * 0.8, y: cy), control: CGPoint(x: cx + r * 0.4, y: cy + r * 0.5))
            ctx.stroke(p, with: .color(color), lineWidth: lw)
        }
    }

    private func drawMathChalk(_ ctx: inout GraphicsContext, cx: CGFloat, cy: CGFloat, r: CGFloat, seed: Int, color: Color, lw: CGFloat, compact: Bool) {
        if seed == 0 {
            var p = Path()
            p.move(to: CGPoint(x: cx, y: cy - r * 0.75))
            p.addLine(to: CGPoint(x: cx + r * 0.72, y: cy + r * 0.6))
            p.addLine(to: CGPoint(x: cx - r * 0.72, y: cy + r * 0.6))
            p.closeSubpath()
            ctx.stroke(p, with: .color(color), lineWidth: lw)
        } else {
            let label = seed == 1 ? "√2x" : (seed == 2 ? "f(x)" : "a³/2")
            let text = Text(label).font(.system(size: compact ? 7 : 11, weight: .medium, design: .serif)).italic().foregroundColor(color)
            ctx.draw(text, at: CGPoint(x: cx, y: cy))
        }
    }

    private func drawCrystalOrPetal(_ ctx: inout GraphicsContext, cx: CGFloat, cy: CGFloat, r: CGFloat, seed: Int, color: Color, lw: CGFloat) {
        if seed == 0 || seed == 1 {
            var p = Path()
            p.move(to: CGPoint(x: cx, y: cy - r * 0.85))
            p.addLine(to: CGPoint(x: cx + r * 0.48, y: cy - r * 0.25))
            p.addLine(to: CGPoint(x: cx + r * 0.42, y: cy + r * 0.55))
            p.addLine(to: CGPoint(x: cx, y: cy + r * 0.85))
            p.addLine(to: CGPoint(x: cx - r * 0.42, y: cy + r * 0.55))
            p.addLine(to: CGPoint(x: cx - r * 0.48, y: cy - r * 0.25))
            p.closeSubpath()
            ctx.stroke(p, with: .color(color), lineWidth: lw)
        } else {
            drawStar(&ctx, cx: cx, cy: cy, r: r * 0.75, color: color, lw: lw)
        }
    }

    private func drawHeartOutline(_ ctx: inout GraphicsContext, cx: CGFloat, cy: CGFloat, r: CGFloat, color: Color, lw: CGFloat) {
        var p = Path()
        p.move(to: CGPoint(x: cx, y: cy + r * 0.68))
        p.addCurve(to: CGPoint(x: cx, y: cy - r * 0.25),
                   control1: CGPoint(x: cx - r * 1.1, y: cy + r * 0.05),
                   control2: CGPoint(x: cx - r * 0.85, y: cy - r * 0.85))
        p.addCurve(to: CGPoint(x: cx, y: cy + r * 0.68),
                   control1: CGPoint(x: cx + r * 0.85, y: cy - r * 0.85),
                   control2: CGPoint(x: cx + r * 1.1, y: cy + r * 0.05))
        ctx.stroke(p, with: .color(color), lineWidth: lw)
    }

    private func drawPineOrGift(_ ctx: inout GraphicsContext, cx: CGFloat, cy: CGFloat, r: CGFloat, seed: Int, color: Color, lw: CGFloat) {
        if seed == 0 {
            var p = Path()
            p.move(to: CGPoint(x: cx, y: cy - r * 0.82))
            p.addLine(to: CGPoint(x: cx + r * 0.68, y: cy + r * 0.45))
            p.addLine(to: CGPoint(x: cx - r * 0.68, y: cy + r * 0.45))
            p.closeSubpath()
            ctx.stroke(p, with: .color(color), lineWidth: lw)
        } else {
            let rect = CGRect(x: cx - r * 0.52, y: cy - r * 0.45, width: r * 1.04, height: r * 0.9)
            ctx.stroke(Path(rect), with: .color(color), lineWidth: lw)
        }
    }

    private func drawGamepadOrBlock(_ ctx: inout GraphicsContext, cx: CGFloat, cy: CGFloat, r: CGFloat, seed: Int, color: Color, lw: CGFloat) {
        if seed % 2 == 0 {
            let rect = CGRect(x: cx - r * 0.76, y: cy - r * 0.42, width: r * 1.52, height: r * 0.84)
            ctx.stroke(Path(roundedRect: rect, cornerRadius: r * 0.35), with: .color(color), lineWidth: lw)
        } else {
            let rect = CGRect(x: cx - r * 0.5, y: cy - r * 0.65, width: r, height: r * 1.3)
            ctx.stroke(Path(rect), with: .color(color), lineWidth: lw)
        }
    }

    private func drawStar(_ ctx: inout GraphicsContext, cx: CGFloat, cy: CGFloat, r: CGFloat, color: Color, lw: CGFloat) {
        var p = Path()
        for i in 0..<10 {
            let rad = i % 2 == 0 ? r : r * 0.42
            let angle = (-90.0 + Double(i) * 36.0) * .pi / 180.0
            let pt = CGPoint(x: cx + cos(angle) * rad, y: cy + sin(angle) * rad)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        ctx.stroke(p, with: .color(color), lineWidth: lw)
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}
