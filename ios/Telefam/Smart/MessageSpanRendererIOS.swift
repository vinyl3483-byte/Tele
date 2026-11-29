import SwiftUI
import UIKit
import Contacts
import ContactsUI

enum ExternalIntentHandlerIOS {
    static func openEmail(_ email: String) {
        let encoded = email.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? email
        if let url = URL(string: "mailto:\(encoded)") {
            UIApplication.shared.open(url)
        }
    }

    static func openDialer(_ phone: String) {
        let cleaned = phone.filter { $0.isNumber || $0 == "+" }
        if let url = URL(string: "tel:\(cleaned)") {
            UIApplication.shared.open(url)
        }
    }

    static func openSMS(_ phone: String) {
        let cleaned = phone.filter { $0.isNumber || $0 == "+" }
        if let url = URL(string: "sms:\(cleaned)") {
            UIApplication.shared.open(url)
        }
    }

    static func openExternalBrowser(_ rawUrl: String) {
        guard let url = UrlDetectorIOS.validateSafeHttpURL(rawUrl) else { return }
        UIApplication.shared.open(url)
    }

    static func shareText(_ text: String) {
        let av = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = scene.windows.first(where: \.isKeyWindow)?.rootViewController else {
            return
        }
        var top = root
        while let presented = top.presentedViewController {
            top = presented
        }
        av.popoverPresentationController?.sourceView = top.view
        top.present(av, animated: true)
    }
}

struct ContactCreatorSheetIOS: UIViewControllerRepresentable {
    let phone: String?
    let email: String?
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UINavigationController {
        let contact = CNMutableContact()
        if let phone, !phone.isEmpty {
            contact.phoneNumbers = [CNLabeledValue(label: CNLabelPhoneNumberMobile, value: CNPhoneNumber(stringValue: phone))]
        }
        if let email, !email.isEmpty {
            contact.emailAddresses = [CNLabeledValue(label: CNLabelWork, value: email as NSString)]
        }
        let vc = CNContactViewController(forNewContact: contact)
        vc.delegate = context.coordinator
        return UINavigationController(rootViewController: vc)
    }

    func updateUIViewController(_ uiViewController: UINavigationController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(dismiss: dismiss) }

    final class Coordinator: NSObject, CNContactViewControllerDelegate {
        let dismiss: DismissAction
        init(dismiss: DismissAction) { self.dismiss = dismiss }
        func contactViewController(_ viewController: CNContactViewController, didCompleteWith contact: CNContact?) {
            dismiss()
        }
    }
}

struct MessageSpanRendererIOS: View {
    let text: String
    let isMine: Bool
    let textColor: Color
    let linkColor: Color
    let otpHighlightBg: Color
    let regionHint: String
    let onDetectionTapped: (SmartDetectionResultIOS) -> Void
    let onOtpCopied: (String) -> Void

    @State private var copiedOtpCode: String? = nil

    private var detections: [SmartDetectionResultIOS] {
        SmartMessageDetectorIOS.detect(text: text, regionHint: regionHint)
    }

    private var attributedContent: AttributedString {
        var attr = AttributedString(text)
        let ns = text as NSString
        for (idx, det) in detections.enumerated() {
            let nsRange = NSRange(location: det.startUtf16, length: max(0, det.endUtf16 - det.startUtf16))
            guard nsRange.location != NSNotFound,
                  nsRange.location + nsRange.length <= ns.length,
                  let swiftRange = Range(nsRange, in: text),
                  let lower = AttributedString.Index(swiftRange.lowerBound, within: attr),
                  let upper = AttributedString.Index(swiftRange.upperBound, within: attr) else {
                continue
            }
            let attrRange = lower..<upper
            attr[attrRange].link = URL(string: "telefam-smart://item/\(idx)")
            if det.type == .otp {
                attr[attrRange].foregroundColor = linkColor
                attr[attrRange].backgroundColor = otpHighlightBg
                attr[attrRange].font = .body.monospaced().bold()
            } else {
                attr[attrRange].foregroundColor = linkColor
                attr[attrRange].underlineStyle = .single
            }
        }
        return attr
    }

    var body: some View {
        let list = detections
        let otps = Array(
            Dictionary(grouping: list.filter { $0.type == .otp }, by: \.normalizedValue)
                .compactMap { $0.value.first }
                .sorted { $0.startUtf16 < $1.startUtf16 }
        )

        VStack(alignment: .leading, spacing: 6) {
            Text(attributedContent)
                .font(.body)
                .foregroundColor(textColor)
                .multilineTextAlignment(.leading)
                .environment(\.openURL, OpenURLAction { url in
                    if url.scheme == "telefam-smart",
                       let idxStr = url.pathComponents.last,
                       let idx = Int(idxStr),
                       idx >= 0, idx < list.count {
                        let det = list[idx]
                        if det.type == .otp {
                            copyOtp(det.normalizedValue)
                        } else {
                            onDetectionTapped(det)
                        }
                        return .handled
                    }
                    return .systemAction
                })

            if !otps.isEmpty {
                HStack(spacing: 6) {
                    ForEach(otps) { otp in
                        let isCopied = copiedOtpCode == otp.normalizedValue
                        Button {
                            copyOtp(otp.normalizedValue)
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                                    .font(.system(size: 11, weight: .bold))
                                Text(isCopied ? "Code copied" : "\(otp.normalizedValue) • Copy")
                                    .font(.caption.weight(.semibold))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(isCopied ? Color(hex: 0x16A34A) : (isMine ? Color.white.opacity(0.22) : Color(hex: 0x38A3F1)))
                            .clipShape(Capsule())
                            .scaleEffect(isCopied ? 1.06 : 1.0)
                            .animation(.spring(response: 0.28, dampingFraction: 0.65), value: isCopied)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func copyOtp(_ code: String) {
        UIPasteboard.general.string = code
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation(.spring(response: 0.26, dampingFraction: 0.7)) {
            copiedOtpCode = code
        }
        onOtpCopied(code)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            if copiedOtpCode == code {
                withAnimation(.easeOut(duration: 0.2)) {
                    copiedOtpCode = nil
                }
            }
        }
    }
}

struct SmartActionBottomSheetIOS: View {
    let detection: SmartDetectionResultIOS
    let isDark: Bool
    let onOpenInAppBrowser: (String) -> Void
    let onSaveContact: (String?, String?) -> Void
    let onToast: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(headerTint.opacity(0.16))
                            .frame(width: 44, height: 44)
                            .overlay(
                                Image(systemName: headerIcon)
                                    .foregroundColor(headerTint)
                                    .font(.system(size: 19, weight: .semibold))
                            )
                        VStack(alignment: .leading, spacing: 2) {
                            Text(detection.type == .url ? detection.normalizedValue : detection.originalText)
                                .font(.headline)
                                .lineLimit(2)
                            if detection.type == .phone && detection.normalizedValue != detection.originalText {
                                Text(detection.normalizedValue)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            } else if let warn = detection.securityWarning {
                                Text(warn)
                                    .font(.caption)
                                    .foregroundColor(.orange)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section {
                    switch detection.type {
                    case .email:
                        actionRow(title: "Open email", icon: "envelope.fill") {
                            dismiss()
                            ExternalIntentHandlerIOS.openEmail(detection.normalizedValue)
                        }
                        actionRow(title: "Copy email", icon: "doc.on.doc") {
                            UIPasteboard.general.string = detection.originalText
                            dismiss()
                            onToast("Copied to clipboard")
                        }
                        actionRow(title: "Share email", icon: "square.and.arrow.up") {
                            dismiss()
                            ExternalIntentHandlerIOS.shareText(detection.originalText)
                        }
                        actionRow(title: "Save contact", icon: "person.crop.circle.badge.plus") {
                            dismiss()
                            onSaveContact(nil, detection.normalizedValue)
                        }

                    case .phone:
                        actionRow(title: "Call", icon: "phone.fill") {
                            dismiss()
                            ExternalIntentHandlerIOS.openDialer(detection.normalizedValue)
                        }
                        actionRow(title: "Message", icon: "message.fill") {
                            dismiss()
                            ExternalIntentHandlerIOS.openSMS(detection.normalizedValue)
                        }
                        actionRow(title: "Copy number", icon: "doc.on.doc") {
                            UIPasteboard.general.string = detection.normalizedValue
                            dismiss()
                            onToast("Copied to clipboard")
                        }
                        actionRow(title: "Save contact", icon: "person.crop.circle.badge.plus") {
                            dismiss()
                            onSaveContact(detection.normalizedValue, nil)
                        }
                        actionRow(title: "Share number", icon: "square.and.arrow.up") {
                            dismiss()
                            ExternalIntentHandlerIOS.shareText(detection.normalizedValue)
                        }

                    case .url:
                        actionRow(title: "Open anyway", icon: "safari.fill") {
                            let target = detection.normalizedValue
                            dismiss()
                            onOpenInAppBrowser(target)
                        }
                        actionRow(title: "Copy link", icon: "doc.on.doc") {
                            UIPasteboard.general.string = detection.normalizedValue
                            dismiss()
                            onToast("Link copied")
                        }
                        actionRow(title: "Open in external browser", icon: "arrow.up.right.square") {
                            dismiss()
                            ExternalIntentHandlerIOS.openExternalBrowser(detection.normalizedValue)
                        }

                    case .otp:
                        EmptyView()
                    }
                }
            }
            .listStyle(.insetGrouped)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private var headerIcon: String {
        switch detection.type {
        case .email: return "envelope.fill"
        case .phone: return "phone.fill"
        case .url: return detection.isSuspicious ? "exclamationmark.triangle.fill" : "globe"
        case .otp: return "key.fill"
        }
    }

    private var headerTint: Color {
        switch detection.type {
        case .email: return Color(hex: 0x38A3F1)
        case .phone: return Color(hex: 0x16A34A)
        case .url: return detection.isSuspicious ? .orange : Color(hex: 0x38A3F1)
        case .otp: return Color(hex: 0x38A3F1)
        }
    }

    private func actionRow(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .foregroundColor(TelefamColors.inkPrimary(isDark: isDark))
                .frame(minHeight: 40)
        }
    }
}
