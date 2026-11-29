import SwiftUI

struct PrivacySettingsView: View {
    @ObservedObject var viewModel: TelefamViewModel

    private let crimson = Color(hex: 0xD90707)

    private var isDark: Bool { viewModel.isDarkTheme }
    private var settings: PrivacySettingsPayload { viewModel.privacySettings }

    private var screenBg: Color { isDark ? Color(hex: 0x121316) : Color(hex: 0xF6F7F9) }
    private var cardBg: Color { isDark ? Color(hex: 0x1B1D22) : .white }
    private var cardBorder: Color { isDark ? Color(hex: 0x2B2E36) : Color(hex: 0xEBECEF) }
    private var titleCol: Color { isDark ? Color(hex: 0xF3F4F6) : Color(hex: 0x111827) }
    private var subCol: Color { isDark ? Color(hex: 0x9CA3AF) : Color(hex: 0x6B7280) }
    private var pillBg: Color { isDark ? Color(hex: 0x3A181B) : Color(hex: 0xFDECEC) }
    private var pillBorder: Color { isDark ? Color(hex: 0x6B2328) : Color(hex: 0xF8D0D0) }
    private var noteBg: Color { isDark ? Color(hex: 0x2B1518) : Color(hex: 0xFDECEF) }
    private var noteBorder: Color { isDark ? Color(hex: 0x5C2127) : Color(hex: 0xF8D4D8) }

    var body: some View {
        ZStack(alignment: .bottom) {
            screenBg.ignoresSafeArea()

            VStack(spacing: 0) {
                waveHeader

                ScrollView {
                    VStack(spacing: 10) {
                        // Top Shield Intro Card
                        HStack(spacing: 14) {
                            ShieldLockGraphicIOS()
                                .frame(width: 40, height: 40)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Your Privacy, Your Control")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(titleCol)
                                Text("Manage who can see your activity and interact with you.")
                                    .font(.system(size: 12.5))
                                    .foregroundColor(subCol)
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        .background(cardBg)
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(cardBorder, lineWidth: 1))
                        .cornerRadius(16)

                        // Crimson Pill Section Banner
                        HStack {
                            Text("Privacy Options")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                            Spacer()
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(
                            LinearGradient(
                                colors: [Color(hex: 0xE00808), Color(hex: 0xC20606)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .cornerRadius(20)
                        .padding(.vertical, 2)

                        // 1. Who Can Screenshot
                        dropdownRow(
                            icon: .camera,
                            title: "Who Can Screenshot",
                            subtitle: "Allow others to take screenshots of your chats.",
                            key: "who_can_screenshot",
                            value: settings.who_can_screenshot,
                            fallbackOptions: [("anyone", "Anyone"), ("nobody", "Nobody")]
                        ) { newVal in
                            var p = UpdatePrivacySettingsPayload()
                            p.who_can_screenshot = newVal
                            Task { await viewModel.updatePrivacySetting(p) }
                        }

                        // 2. Online Indicators
                        dropdownRow(
                            icon: .onlineDot,
                            title: "Online Indicators",
                            subtitle: "Show when you are online.",
                            key: "online_indicators",
                            value: settings.online_indicators,
                            fallbackOptions: [("anyone", "Anyone"), ("nobody", "Nobody")]
                        ) { newVal in
                            var p = UpdatePrivacySettingsPayload()
                            p.online_indicators = newVal
                            Task { await viewModel.updatePrivacySetting(p) }
                        }

                        // 3. Typing Indicators
                        dropdownRow(
                            icon: .typingBubble,
                            title: "Typing Indicators",
                            subtitle: "Let others see when you are typing.",
                            key: "typing_indicators",
                            value: settings.typing_indicators,
                            fallbackOptions: [("anyone", "Anyone"), ("nobody", "Nobody")]
                        ) { newVal in
                            var p = UpdatePrivacySettingsPayload()
                            p.typing_indicators = newVal
                            Task { await viewModel.updatePrivacySetting(p) }
                        }

                        // 4. Read Receipt
                        toggleRow(
                            icon: .readReceipt,
                            title: "Read Receipt",
                            subtitle: "Let others know when you have read their messages.",
                            isOn: Binding(
                                get: { settings.read_receipts },
                                set: { v in
                                    var p = UpdatePrivacySettingsPayload()
                                    p.read_receipts = v
                                    Task { await viewModel.updatePrivacySetting(p) }
                                }
                            )
                        )

                        // 5. Forward Message
                        dropdownRow(
                            icon: .forwardArrow,
                            title: "Forward Message",
                            subtitle: "Allow others to forward your messages.",
                            key: "forward_message",
                            value: settings.forward_message,
                            fallbackOptions: [("anyone", "Anyone"), ("nobody", "Nobody")]
                        ) { newVal in
                            var p = UpdatePrivacySettingsPayload()
                            p.forward_message = newVal
                            Task { await viewModel.updatePrivacySetting(p) }
                        }

                        // 6. Copy
                        dropdownRow(
                            icon: .copySheets,
                            title: "Copy",
                            subtitle: "Allow others to copy your messages.",
                            key: "copy_messages",
                            value: settings.copy_messages,
                            fallbackOptions: [("everyone", "Everyone"), ("nobody", "Nobody")]
                        ) { newVal in
                            var p = UpdatePrivacySettingsPayload()
                            p.copy_messages = newVal
                            Task { await viewModel.updatePrivacySetting(p) }
                        }

                        // 7. Save Media
                        dropdownRow(
                            icon: .saveMedia,
                            title: "Save Media",
                            subtitle: "Allow others to save your photos and videos.",
                            key: "save_media",
                            value: settings.save_media,
                            fallbackOptions: [("anyone", "Anyone"), ("nobody", "Nobody")]
                        ) { newVal in
                            var p = UpdatePrivacySettingsPayload()
                            p.save_media = newVal
                            Task { await viewModel.updatePrivacySetting(p) }
                        }

                        // 8. Message Request
                        toggleRow(
                            icon: .messageRequest,
                            title: "Message Request",
                            subtitle: "Receive messages from non-contacts.",
                            isOn: Binding(
                                get: { settings.message_request },
                                set: { v in
                                    var p = UpdatePrivacySettingsPayload()
                                    p.message_request = v
                                    Task { await viewModel.updatePrivacySetting(p) }
                                }
                            )
                        )

                        // 9. Call
                        dropdownRow(
                            icon: .callPhone,
                            title: "Call",
                            subtitle: "Allow others to call you.",
                            key: "call_permission",
                            value: settings.call_permission,
                            fallbackOptions: [("everyone", "Everyone"), ("nobody", "Nobody")]
                        ) { newVal in
                            var p = UpdatePrivacySettingsPayload()
                            p.call_permission = newVal
                            Task { await viewModel.updatePrivacySetting(p) }
                        }

                        // 10. Change Theme + Theme Selector Launcher
                        let activeTheme = TelefamChatThemesIOS.byId(settings.selected_theme_id)
                        VStack(spacing: 0) {
                            dropdownRowInner(
                                icon: .themePalette,
                                title: "Change Theme",
                                subtitle: "Allow others to set a theme for your profile.",
                                key: "change_theme_permission",
                                value: settings.change_theme_permission,
                                fallbackOptions: [("default", "Default"), ("anyone", "Anyone"), ("nobody", "Nobody")],
                                onTapTextArea: { viewModel.openThemeSelector() }
                            ) { newVal in
                                var p = UpdatePrivacySettingsPayload()
                                p.change_theme_permission = newVal
                                Task { await viewModel.updatePrivacySetting(p) }
                            }

                            Button {
                                viewModel.openThemeSelector()
                            } label: {
                                HStack {
                                    HStack(spacing: 8) {
                                        Text(activeTheme.emoji)
                                            .font(.system(size: 16))
                                        Text("Active: \(activeTheme.name)")
                                            .font(.system(size: 12.5, weight: .medium))
                                            .foregroundColor(subCol)
                                    }
                                    Spacer()
                                    Text("Select theme  ›")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(isDark ? Color(hex: 0xFF8C8C) : crimson)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(pillBg)
                                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(pillBorder, lineWidth: 1))
                                        .cornerRadius(14)
                                }
                                .padding(.leading, 60)
                                .padding(.trailing, 14)
                                .padding(.bottom, 12)
                            }
                        }
                        .background(cardBg)
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(cardBorder, lineWidth: 1))
                        .cornerRadius(16)

                        // Bottom Pink Note Card
                        HStack(spacing: 14) {
                            Circle()
                                .fill(Color(hex: 0xE00808))
                                .frame(width: 28, height: 28)
                                .overlay(
                                    Text("i")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundColor(.white)
                                )
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Note:")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(isDark ? Color(hex: 0xFF8A8A) : crimson)
                                Text("These settings help you control your privacy and how others interact with you on Telefam.")
                                    .font(.system(size: 12.5))
                                    .foregroundColor(isDark ? Color(hex: 0xE5CDD0) : Color(hex: 0x3F2B30))
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        .background(noteBg)
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(noteBorder, lineWidth: 1))
                        .cornerRadius(16)
                        .padding(.bottom, 22)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .frame(maxWidth: 680)
                    .frame(maxWidth: .infinity)
                }
            }

            if let toast = viewModel.privacyToastMessage, !toast.isEmpty {
                Text(toast)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Color.black.opacity(0.88))
                    .cornerRadius(20)
                    .padding(.bottom, 26)
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                            if viewModel.privacyToastMessage == toast {
                                viewModel.privacyToastMessage = nil
                            }
                        }
                    }
            }
        }
    }

    private var waveHeader: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(
                colors: [Color(hex: 0xE50909), Color(hex: 0xC20606)],
                startPoint: .top,
                endPoint: .bottom
            )
            .overlay(
                GeometryReader { geo in
                    Path { p in
                        let w = geo.size.width
                        let h = geo.size.height
                        p.move(to: CGPoint(x: 0, y: h * 0.35))
                        p.addCurve(
                            to: CGPoint(x: w, y: h * 0.58),
                            control1: CGPoint(x: w * 0.28, y: h * 0.90),
                            control2: CGPoint(x: w * 0.68, y: h * 0.02)
                        )
                        p.addLine(to: CGPoint(x: w, y: h))
                        p.addLine(to: CGPoint(x: 0, y: h))
                        p.closeSubpath()
                    }
                    .fill(Color.black.opacity(0.16))
                }
            )
            .ignoresSafeArea(edges: .top)

            HStack {
                Button {
                    viewModel.closePrivacySettings()
                } label: {
                    Circle()
                        .fill(Color.black.opacity(0.42))
                        .frame(width: 38, height: 38)
                        .overlay(
                            ArrowLeftVectorIcon()
                                .stroke(Color.white, style: StrokeStyle(lineWidth: 2.3, lineCap: .round, lineJoin: .round))
                                .frame(width: 16, height: 16)
                        )
                        .frame(width: 48, height: 48)
                }

                Spacer()

                Text("Privacy Settings")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.white)

                Spacer()

                Button {
                    viewModel.openThemeSelector()
                } label: {
                    Circle()
                        .fill(Color.black.opacity(0.42))
                        .frame(width: 38, height: 38)
                        .overlay(
                            PadlockHeaderIconIOS()
                                .frame(width: 16, height: 16)
                        )
                        .frame(width: 48, height: 48)
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
        .frame(height: 76)
    }

    private func resolvedOptions(for key: String, fallback: [(String, String)]) -> [(String, String)] {
        let fromApi = (settings.available_options?[key] ?? [])
            .filter { $0.enabled }
            .map { ($0.value, $0.label) }
        return fromApi.isEmpty ? fallback : fromApi
    }

    private func dropdownRow(
        icon: PrivacyIconKindIOS,
        title: String,
        subtitle: String,
        key: String,
        value: String,
        fallbackOptions: [(String, String)],
        onSelect: @escaping (String) -> Void
    ) -> some View {
        dropdownRowInner(
            icon: icon,
            title: title,
            subtitle: subtitle,
            key: key,
            value: value,
            fallbackOptions: fallbackOptions,
            onTapTextArea: nil,
            onSelect: onSelect
        )
        .background(cardBg)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(cardBorder, lineWidth: 1))
        .cornerRadius(16)
    }

    private func dropdownRowInner(
        icon: PrivacyIconKindIOS,
        title: String,
        subtitle: String,
        key: String,
        value: String,
        fallbackOptions: [(String, String)],
        onTapTextArea: (() -> Void)?,
        onSelect: @escaping (String) -> Void
    ) -> some View {
        let opts = resolvedOptions(for: key, fallback: fallbackOptions)
        let label = opts.first(where: { $0.0.lowercased() == value.lowercased() })?.1 ?? value.capitalized

        return HStack(spacing: 12) {
            PrivacyOptionIconIOS(kind: icon)
                .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(titleCol)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundColor(subCol)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                onTapTextArea?()
            }

            Spacer(minLength: 8)

            Menu {
                ForEach(opts, id: \.0) { optVal, optLabel in
                    Button {
                        if optVal.lowercased() != value.lowercased() {
                            onSelect(optVal)
                        }
                    } label: {
                        HStack {
                            Text(optLabel)
                            if optVal.lowercased() == value.lowercased() {
                                Text("✓")
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(label)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(crimson)
                    ChevronDownMiniIOS()
                        .stroke(crimson, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        .frame(width: 9, height: 5)
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 8)
                .background(pillBg)
                .overlay(RoundedRectangle(cornerRadius: 20).stroke(pillBorder, lineWidth: 1))
                .cornerRadius(20)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private func toggleRow(
        icon: PrivacyIconKindIOS,
        title: String,
        subtitle: String,
        isOn: Binding<Bool>
    ) -> some View {
        HStack(spacing: 12) {
            PrivacyOptionIconIOS(kind: icon)
                .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(titleCol)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundColor(subCol)
            }

            Spacer(minLength: 8)

            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(crimson)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(cardBg)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(cardBorder, lineWidth: 1))
        .cornerRadius(16)
    }
}

private enum PrivacyIconKindIOS {
    case camera, onlineDot, typingBubble, readReceipt, forwardArrow
    case copySheets, saveMedia, messageRequest, callPhone, themePalette
}

private struct ShieldLockGraphicIOS: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            var shield = Path()
            shield.move(to: CGPoint(x: w * 0.5, y: h * 0.06))
            shield.addLine(to: CGPoint(x: w * 0.9, y: h * 0.22))
            shield.addQuadCurve(to: CGPoint(x: w * 0.5, y: h * 0.94), control: CGPoint(x: w * 0.9, y: h * 0.68))
            shield.addQuadCurve(to: CGPoint(x: w * 0.1, y: h * 0.22), control: CGPoint(x: w * 0.1, y: h * 0.68))
            shield.closeSubpath()
            ctx.fill(shield, with: .color(Color(hex: 0xD90707)))

            let lockRect = CGRect(x: w * 0.34, y: h * 0.45, width: w * 0.32, height: h * 0.26)
            ctx.fill(Path(roundedRect: lockRect, cornerRadius: 3), with: .color(.white))

            var shackle = Path()
            shackle.addArc(center: CGPoint(x: w * 0.5, y: h * 0.42), radius: w * 0.11, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            ctx.stroke(shackle, with: .color(.white), lineWidth: 2.8)
        }
    }
}

private struct PadlockHeaderIconIOS: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let rect = CGRect(x: w * 0.18, y: h * 0.44, width: w * 0.64, height: h * 0.46)
            ctx.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(.white))
            var shackle = Path()
            shackle.addArc(center: CGPoint(x: w * 0.5, y: h * 0.40), radius: w * 0.21, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            ctx.stroke(shackle, with: .color(.white), lineWidth: 2.2)
        }
    }
}

private struct ChevronDownMiniIOS: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        return p
    }
}

private struct PrivacyOptionIconIOS: View {
    let kind: PrivacyIconKindIOS

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            switch kind {
            case .camera:
                var p = Path()
                p.move(to: CGPoint(x: w * 0.12, y: h * 0.34))
                p.addLine(to: CGPoint(x: w * 0.31, y: h * 0.34))
                p.addLine(to: CGPoint(x: w * 0.38, y: h * 0.22))
                p.addLine(to: CGPoint(x: w * 0.62, y: h * 0.22))
                p.addLine(to: CGPoint(x: w * 0.69, y: h * 0.34))
                p.addLine(to: CGPoint(x: w * 0.88, y: h * 0.34))
                p.addLine(to: CGPoint(x: w * 0.88, y: h * 0.80))
                p.addLine(to: CGPoint(x: w * 0.12, y: h * 0.80))
                p.closeSubpath()
                ctx.fill(p, with: .color(Color(hex: 0xF40B0B)))
                ctx.fill(Path(ellipseIn: CGRect(x: w * 0.36, y: h * 0.43, width: w * 0.28, height: w * 0.28)), with: .color(.white))
                ctx.fill(Path(ellipseIn: CGRect(x: w * 0.415, y: h * 0.485, width: w * 0.17, height: w * 0.17)), with: .color(Color(hex: 0xF40B0B)))
            case .onlineDot:
                ctx.fill(Path(ellipseIn: CGRect(x: w * 0.16, y: h * 0.16, width: w * 0.68, height: w * 0.68)), with: .color(Color(hex: 0x00C805)))
            case .typingBubble:
                let blue = Color(hex: 0x0D74FF)
                ctx.fill(Path(roundedRect: CGRect(x: w * 0.12, y: h * 0.20, width: w * 0.76, height: h * 0.52), cornerRadius: 8), with: .color(blue))
                for dx in [0.32, 0.50, 0.68] {
                    ctx.fill(Path(ellipseIn: CGRect(x: w * dx - 2, y: h * 0.44, width: 4, height: 4)), with: .color(.white))
                }
            case .readReceipt:
                let blue = Color(hex: 0x0D74FF)
                var p1 = Path()
                p1.move(to: CGPoint(x: w * 0.10, y: h * 0.54))
                p1.addLine(to: CGPoint(x: w * 0.28, y: h * 0.72))
                p1.addLine(to: CGPoint(x: w * 0.62, y: h * 0.32))
                ctx.stroke(p1, with: .color(blue), style: StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))
                var p2 = Path()
                p2.move(to: CGPoint(x: w * 0.36, y: h * 0.56))
                p2.addLine(to: CGPoint(x: w * 0.52, y: h * 0.72))
                p2.addLine(to: CGPoint(x: w * 0.88, y: h * 0.30))
                ctx.stroke(p2, with: .color(blue), style: StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))
            case .forwardArrow:
                var p = Path()
                p.move(to: CGPoint(x: w * 0.14, y: h * 0.78))
                p.addQuadCurve(to: CGPoint(x: w * 0.58, y: h * 0.40), control: CGPoint(x: w * 0.18, y: h * 0.40))
                p.addLine(to: CGPoint(x: w * 0.58, y: h * 0.22))
                p.addLine(to: CGPoint(x: w * 0.90, y: h * 0.50))
                p.addLine(to: CGPoint(x: w * 0.58, y: h * 0.78))
                p.addLine(to: CGPoint(x: w * 0.58, y: h * 0.58))
                p.addQuadCurve(to: CGPoint(x: w * 0.14, y: h * 0.78), control: CGPoint(x: w * 0.32, y: h * 0.58))
                ctx.fill(p, with: .color(Color(hex: 0xF40B0B)))
            case .copySheets:
                let purple = Color(hex: 0x8E17E8)
                ctx.stroke(Path(roundedRect: CGRect(x: w * 0.20, y: h * 0.14, width: w * 0.46, height: h * 0.56), cornerRadius: 4), with: .color(purple), lineWidth: 2.4)
                ctx.fill(Path(roundedRect: CGRect(x: w * 0.36, y: h * 0.30, width: w * 0.46, height: h * 0.56), cornerRadius: 4), with: .color(purple))
                ctx.fill(Path(roundedRect: CGRect(x: w * 0.42, y: h * 0.36, width: w * 0.34, height: h * 0.44), cornerRadius: 3), with: .color(.white))
            case .saveMedia:
                let green = Color(hex: 0x00B836)
                var p = Path()
                p.move(to: CGPoint(x: w * 0.5, y: h * 0.16))
                p.addLine(to: CGPoint(x: w * 0.5, y: h * 0.62))
                p.move(to: CGPoint(x: w * 0.32, y: h * 0.44))
                p.addLine(to: CGPoint(x: w * 0.5, y: h * 0.64))
                p.addLine(to: CGPoint(x: w * 0.68, y: h * 0.44))
                p.move(to: CGPoint(x: w * 0.16, y: h * 0.62))
                p.addLine(to: CGPoint(x: w * 0.16, y: h * 0.82))
                p.addLine(to: CGPoint(x: w * 0.84, y: h * 0.82))
                p.addLine(to: CGPoint(x: w * 0.84, y: h * 0.62))
                ctx.stroke(p, with: .color(green), style: StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))
            case .messageRequest:
                ctx.fill(Path(roundedRect: CGRect(x: w * 0.14, y: h * 0.25, width: w * 0.72, height: h * 0.50), cornerRadius: 5), with: .color(Color(hex: 0xFF9100)))
                var flap = Path()
                flap.move(to: CGPoint(x: w * 0.18, y: h * 0.31))
                flap.addLine(to: CGPoint(x: w * 0.50, y: h * 0.55))
                flap.addLine(to: CGPoint(x: w * 0.82, y: h * 0.31))
                ctx.stroke(flap, with: .color(.white), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
            case .callPhone:
                var p = Path()
                p.move(to: CGPoint(x: w * 0.28, y: h * 0.18))
                p.addQuadCurve(to: CGPoint(x: w * 0.24, y: h * 0.50), control: CGPoint(x: w * 0.14, y: h * 0.32))
                p.addQuadCurve(to: CGPoint(x: w * 0.68, y: h * 0.84), control: CGPoint(x: w * 0.40, y: h * 0.76))
                p.addQuadCurve(to: CGPoint(x: w * 0.84, y: h * 0.66), control: CGPoint(x: w * 0.84, y: h * 0.82))
                p.addLine(to: CGPoint(x: w * 0.66, y: h * 0.58))
                p.addLine(to: CGPoint(x: w * 0.56, y: h * 0.66))
                p.addQuadCurve(to: CGPoint(x: w * 0.36, y: h * 0.44), control: CGPoint(x: w * 0.42, y: h * 0.58))
                p.addLine(to: CGPoint(x: w * 0.44, y: h * 0.34))
                p.closeSubpath()
                ctx.fill(p, with: .color(Color(hex: 0x00B836)))
            case .themePalette:
                ctx.fill(Path(ellipseIn: CGRect(x: w * 0.14, y: h * 0.14, width: w * 0.72, height: w * 0.72)), with: .color(Color(hex: 0x9317EA)))
                ctx.fill(Path(ellipseIn: CGRect(x: w * 0.53, y: h * 0.55, width: w * 0.18, height: w * 0.18)), with: .color(.white))
                for (dx, dy) in [(0.31, 0.37), (0.47, 0.27), (0.63, 0.39), (0.29, 0.55)] {
                    ctx.fill(Path(ellipseIn: CGRect(x: w * dx, y: h * dy, width: w * 0.11, height: w * 0.11)), with: .color(.white))
                }
            }
        }
    }
}
