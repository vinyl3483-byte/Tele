import Foundation

enum DetectionTypeIOS: String, Codable {
    case url
    case email
    case phone
    case otp
}

enum DetectionConfidenceIOS: String, Codable {
    case high
    case medium
    case low
}

enum SmartActionIOS: String, Codable {
    case openInAppBrowser
    case openExternalBrowser
    case openEmail
    case call
    case message
    case copy
    case share
    case saveContact
    case copyOtp
}

struct SmartDetectionResultIOS: Identifiable, Hashable {
    let type: DetectionTypeIOS
    let originalText: String
    let startUtf16: Int
    let endUtf16: Int
    let normalizedValue: String
    let confidence: DetectionConfidenceIOS
    let availableActions: [SmartActionIOS]
    let isSuspicious: Bool
    let securityWarning: String?

    var id: String { "\(type.rawValue)_\(startUtf16)_\(endUtf16)_\(normalizedValue)" }
}

enum SmartMessageDetectorIOS {
    private static var cache: [String: [SmartDetectionResultIOS]] = [:]
    private static var cacheKeys: [String] = []

    static func detect(
        text: String,
        regionHint: String = Locale.current.region?.identifier ?? "KE"
    ) -> [SmartDetectionResultIOS] {
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return [] }
        let region = regionHint.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let key = "\(region.isEmpty ? "KE" : region)|\(text)"
        if let cached = cache[key] { return cached }

        var accepted: [SmartDetectionResultIOS] = []
        func overlaps(_ s: Int, _ e: Int) -> Bool {
            accepted.contains { s < $0.endUtf16 && e > $0.startUtf16 }
        }

        for det in EmailDetectorIOS.detect(text) where !overlaps(det.startUtf16, det.endUtf16) {
            accepted.append(det)
        }
        for det in UrlDetectorIOS.detect(text) where !overlaps(det.startUtf16, det.endUtf16) {
            accepted.append(det)
        }
        for det in PhoneNumberDetectorIOS.detect(text, regionHint: region.isEmpty ? "KE" : region)
        where !overlaps(det.startUtf16, det.endUtf16) {
            accepted.append(det)
        }
        for det in OtpDetectorIOS.detect(text) where !overlaps(det.startUtf16, det.endUtf16) {
            accepted.append(det)
        }

        let sorted = accepted.sorted { $0.startUtf16 < $1.startUtf16 }
        if cacheKeys.count >= 200, let oldest = cacheKeys.first {
            cacheKeys.removeFirst()
            cache.removeValue(forKey: oldest)
        }
        cache[key] = sorted
        cacheKeys.append(key)
        return sorted
    }
}

enum EmailDetectorIOS {
    private static let regex = try? NSRegularExpression(
        pattern: #"(?<![\p{L}\p{N}._%+-])([A-Za-z0-9][A-Za-z0-9._%+-]{0,63}@(?:[A-Za-z0-9-]+\.)+[\p{L}A-Za-z]{2,24})(?![\p{L}\p{N}._-])"#
    )

    static func detect(_ text: String) -> [SmartDetectionResultIOS] {
        guard text.contains("@"), let regex else { return [] }
        let ns = text as NSString
        var out: [SmartDetectionResultIOS] = []
        var seen = Set<String>()

        for m in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            let r = m.range(at: 1)
            guard r.location != NSNotFound else { continue }
            let raw = ns.substring(with: r)
            if raw.contains("..") || raw.hasPrefix(".") || raw.hasSuffix(".") { continue }
            let domain = raw.split(separator: "@", maxSplits: 1).last.map(String.init) ?? ""
            if domain.hasPrefix("-") || domain.hasSuffix("-") || domain.contains("..") { continue }
            let key = "\(r.location)_\(r.location + r.length)"
            guard seen.insert(key).inserted else { continue }
            out.append(
                SmartDetectionResultIOS(
                    type: .email,
                    originalText: raw,
                    startUtf16: r.location,
                    endUtf16: r.location + r.length,
                    normalizedValue: raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
                    confidence: .high,
                    availableActions: [.openEmail, .copy, .share, .saveContact],
                    isSuspicious: false,
                    securityWarning: nil
                )
            )
        }
        return out
    }
}

enum UrlDetectorIOS {
    private static let blockedSchemes = ["javascript:", "file:", "data:", "vbscript:", "content:", "about:", "blob:"]
    private static let urlRegex = try? NSRegularExpression(
        pattern: #"(?i)(?<![\p{L}\p{N}@_.-])((?:https?://)?(?:www\.)?(?:[\p{L}\p{N}](?:[\p{L}\p{N}-]{0,61}[\p{L}\p{N}])?\.)+(?:[\p{L}]{2,24}|xn--[A-Za-z0-9-]{2,59})(?::\d{1,5})?(?:/[^\s<>\]"']*)?(?:\?[^\s<>\]"']*)?(?:#[^\s<>\]"']*)?)"#
    )
    private static let blockedRegex = try? NSRegularExpression(
        pattern: #"(?i)\b(?:javascript|file|data|vbscript|content|about|blob)\s*:[^\s]*"#
    )
    private static let commonTlds: Set<String> = [
        "com", "org", "net", "edu", "gov", "io", "co", "app", "dev", "ai", "me", "tv",
        "info", "biz", "xyz", "online", "site", "store", "shop", "tech", "cloud", "blog",
        "news", "live", "pro", "club", "link", "top", "cc", "gg", "fm", "ly", "to", "so",
        "ke", "uk", "us", "ca", "au", "de", "fr", "jp", "in", "ng", "za", "tz", "ug", "rw",
        "et", "ae", "br", "mx", "es", "it", "nl", "se", "no", "ch", "ru", "cn", "kr", "sg",
        "nz", "ie", "be", "at", "pl", "pt", "tr", "sa", "eg", "gh", "ma", "ph", "id", "my"
    ]

    static func isBlockedScheme(_ raw: String) -> Bool {
        let low = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return blockedSchemes.contains { low.hasPrefix($0) }
    }

    static func validateSafeHttpURL(_ raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isBlockedScheme(trimmed) else { return nil }
        let low = trimmed.lowercased()
        let full = (low.hasPrefix("http://") || low.hasPrefix("https://")) ? trimmed : "https://\(trimmed)"
        guard let url = URL(string: full),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http",
              let host = url.host, !host.isEmpty else {
            return nil
        }
        return url
    }

    static func detect(_ text: String) -> [SmartDetectionResultIOS] {
        guard text.contains("."), let urlRegex else { return [] }
        let ns = text as NSString
        let blockedRanges = blockedRegex?.matches(in: text, range: NSRange(location: 0, length: ns.length)).map(\.range) ?? []
        var out: [SmartDetectionResultIOS] = []
        var seen = Set<String>()

        for m in urlRegex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            let r = m.range(at: 1)
            guard r.location != NSNotFound else { continue }
            if blockedRanges.contains(where: { r.location >= $0.location && r.location < $0.location + $0.length }) {
                continue
            }
            if r.location > 0 && ns.character(at: r.location - 1) == 64 { continue } // '@'

            let cleaned = trimTrailingPunctuation(ns.substring(with: r))
            guard !cleaned.isEmpty, isValidCandidate(cleaned) else { continue }

            let endLoc = r.location + (cleaned as NSString).length
            let key = "\(r.location)_\(endLoc)"
            guard seen.insert(key).inserted else { continue }

            let low = cleaned.lowercased()
            let hasScheme = low.hasPrefix("http://") || low.hasPrefix("https://")
            let normalized = hasScheme ? cleaned : "https://\(cleaned)"
            let sec = assessSecurity(normalized)

            out.append(
                SmartDetectionResultIOS(
                    type: .url,
                    originalText: cleaned,
                    startUtf16: r.location,
                    endUtf16: endLoc,
                    normalizedValue: normalized,
                    confidence: (hasScheme || low.hasPrefix("www.")) ? .high : .medium,
                    availableActions: [.openInAppBrowser, .copy, .share, .openExternalBrowser],
                    isSuspicious: sec.0,
                    securityWarning: sec.1
                )
            )
        }
        return out
    }

    private static func trimTrailingPunctuation(_ raw: String) -> String {
        var s = raw
        let simpleTrim: Set<Character> = [".", ",", ";", ":", "!", "?", "\"", "'", ">", "»", "…"]
        while let last = s.last {
            if simpleTrim.contains(last) {
                s.removeLast()
            } else if last == ")" && s.filter({ $0 == ")" }).count > s.filter({ $0 == "(" }).count {
                s.removeLast()
            } else if last == "]" && s.filter({ $0 == "]" }).count > s.filter({ $0 == "[" }).count {
                s.removeLast()
            } else if last == "}" && s.filter({ $0 == "}" }).count > s.filter({ $0 == "{" }).count {
                s.removeLast()
            } else {
                break
            }
        }
        return s
    }

    private static func isValidCandidate(_ candidate: String) -> Bool {
        let low = candidate.lowercased()
        if low == "http://" || low == "https://" || low == "www." || isBlockedScheme(low) { return false }
        let full = (low.hasPrefix("http://") || low.hasPrefix("https://")) ? candidate : "https://\(candidate)"
        guard let comps = URLComponents(string: full), let host = comps.host, !host.isEmpty else { return false }
        if host.contains("..") || host.hasPrefix(".") || host.hasSuffix(".") { return false }
        let labels = host.split(separator: ".").map(String.init)
        if labels.count < 2 || labels.contains(where: { $0.isEmpty || $0.hasPrefix("-") || $0.hasSuffix("-") }) {
            return false
        }
        let hasSchemeOrWww = low.hasPrefix("http://") || low.hasPrefix("https://") || low.hasPrefix("www.")
        if !hasSchemeOrWww {
            let tld = labels.last?.lowercased() ?? ""
            if !commonTlds.contains(tld) && !tld.hasPrefix("xn--") { return false }
        }
        return true
    }

    private static func assessSecurity(_ urlString: String) -> (Bool, String?) {
        guard let comps = URLComponents(string: urlString),
              let scheme = comps.scheme?.lowercased() else {
            return (true, "Malformed link")
        }
        if scheme != "https" && scheme != "http" { return (true, "Unsupported scheme") }
        if let user = comps.user, !user.isEmpty {
            return (true, "This link contains embedded login details that can mask the true host.")
        }
        let host = comps.host ?? ""
        if host.lowercased().contains("xn--") {
            return (true, "Domain uses internationalized punycode characters.")
        }
        let octets = host.split(separator: ".")
        if octets.count == 4 && octets.allSatisfy({ Int($0) != nil }) {
            return (true, "Direct IP address links can be deceptive.")
        }
        if scheme == "http" {
            return (true, "Unencrypted HTTP connection")
        }
        return (false, nil)
    }
}

enum PhoneNumberDetectorIOS {
    private static let candidateRegex = try? NSRegularExpression(
        pattern: #"(?<![\p{L}\p{N}._-])(\+?\d[\d\s().-]{5,18}\d)(?![\p{L}\p{N}._-])"#
    )
    private static let dateRegex = try? NSRegularExpression(pattern: #"^\d{1,4}[-/.]\d{1,2}[-/.]\d{1,4}$"#)
    private static let txPrefixRegex = try? NSRegularExpression(
        pattern: #"(?i)\b(?:txn|tx|ref|order|inv|invoice|receipt|id|code|otp|pin)[:#\s-]*$"#
    )

    private static let regionCallingCodes: [String: String] = [
        "KE": "+254", "US": "+1", "CA": "+1", "GB": "+44", "AE": "+971",
        "NG": "+234", "ZA": "+27", "TZ": "+255", "UG": "+256", "RW": "+250",
        "ET": "+251", "IN": "+91", "DE": "+49", "FR": "+33", "AU": "+61",
        "JP": "+81", "BR": "+55"
    ]

    static func detect(_ text: String, regionHint: String) -> [SmartDetectionResultIOS] {
        let ns = text as NSString
        var out: [SmartDetectionResultIOS] = []
        var seen = Set<String>()

        if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.phoneNumber.rawValue) {
            for m in detector.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
                let raw = ns.substring(with: m.range)
                if isRejectedContext(ns: ns, range: m.range, raw: raw) { continue }
                let e164 = normalizeToE164(raw: m.phoneNumber ?? raw, regionHint: regionHint)
                let key = "\(m.range.location)_\(m.range.location + m.range.length)"
                guard seen.insert(key).inserted else { continue }
                out.append(
                    SmartDetectionResultIOS(
                        type: .phone,
                        originalText: raw,
                        startUtf16: m.range.location,
                        endUtf16: m.range.location + m.range.length,
                        normalizedValue: e164,
                        confidence: .high,
                        availableActions: [.call, .message, .copy, .saveContact, .share],
                        isSuspicious: false,
                        securityWarning: nil
                    )
                )
            }
        }

        if let candidateRegex {
            for m in candidateRegex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
                let r = m.range(at: 1)
                guard r.location != NSNotFound else { continue }
                let s = r.location
                let e = r.location + r.length
                if out.contains(where: { s < $0.endUtf16 && e > $0.startUtf16 }) { continue }
                let raw = ns.substring(with: r)
                if isRejectedContext(ns: ns, range: r, raw: raw) { continue }
                let digits = raw.filter(\.isNumber)
                guard digits.count >= 7 && digits.count <= 15 else { continue }
                // Accept explicit +international or local trunk formats like 0712345678 / (020) 1234567 / 020-123-4567
                let looksPhone = raw.hasPrefix("+") || raw.hasPrefix("0") || raw.contains("(") || raw.contains(" ") || raw.filter({ $0 == "-" }).count >= 2
                guard looksPhone else { continue }
                let e164 = normalizeToE164(raw: raw, regionHint: regionHint)
                let key = "\(s)_\(e)"
                guard seen.insert(key).inserted else { continue }
                out.append(
                    SmartDetectionResultIOS(
                        type: .phone,
                        originalText: raw,
                        startUtf16: s,
                        endUtf16: e,
                        normalizedValue: e164,
                        confidence: raw.hasPrefix("+") ? .high : .medium,
                        availableActions: [.call, .message, .copy, .saveContact, .share],
                        isSuspicious: false,
                        securityWarning: nil
                    )
                )
            }
        }

        return out
    }

    private static func isRejectedContext(ns: NSString, range: NSRange, raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let dateRegex, dateRegex.firstMatch(in: trimmed, range: NSRange(location: 0, length: (trimmed as NSString).length)) != nil {
            return true
        }
        let digits = trimmed.filter(\.isNumber)
        if digits.count < 7 || digits.count > 15 { return true }
        if range.location > 0 {
            let prevChar = UnicodeScalar(ns.character(at: range.location - 1))
            if let prevChar, ["$", "€", "£", "¥"].contains(String(prevChar)) { return true }
        }
        if !trimmed.hasPrefix("+"), let txPrefixRegex {
            let winStart = max(0, range.location - 16)
            let prefix = ns.substring(with: NSRange(location: winStart, length: range.location - winStart))
            if txPrefixRegex.firstMatch(in: prefix, range: NSRange(location: 0, length: (prefix as NSString).length)) != nil {
                return true
            }
        }
        return false
    }

    private static func normalizeToE164(raw: String, regionHint: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = trimmed.filter(\.isNumber)
        if trimmed.hasPrefix("+") {
            return "+\(digits)"
        }
        if digits.hasPrefix("00") && digits.count > 4 {
            return "+\(digits.dropFirst(2))"
        }
        let dial = regionCallingCodes[regionHint.uppercased()] ?? "+254"
        if digits.hasPrefix("0") && digits.count >= 8 {
            return "\(dial)\(digits.dropFirst())"
        }
        return "\(dial)\(digits)"
    }
}

enum OtpDetectorIOS {
    private static let standaloneRegex = try? NSRegularExpression(pattern: #"^\s*([0-9]{4,8})[.!]?\s*$"#)
    private static let digitsRegex = try? NSRegularExpression(pattern: #"(?<![\p{L}\p{N}.+-])(\d{4,8})(?![\p{L}\p{N}.+-])"#)
    private static let keywordRegex = try? NSRegularExpression(
        pattern: #"(?i)\b(?:otp|code|verification|verify|passcode|pin|2fa|mfa|security|one[- ]time|auth|login|confirm|confirmation|token|telefam)\b"#
    )
    private static let negativeRegex = try? NSRegularExpression(
        pattern: #"(?i)\b(?:txn|tx|transaction|ref|reference|order|receipt|invoice|amount|total|kes|usd|eur|gbp|year|born|price|balance|port|zip|postal)\b|[$€£¥#]"#
    )

    static func detect(_ text: String) -> [SmartDetectionResultIOS] {
        let ns = text as NSString
        if let standaloneRegex,
           let m = standaloneRegex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) {
            let r = m.range(at: 1)
            let code = ns.substring(with: r)
            if isLikelyYear(code) { return [] }
            return [
                SmartDetectionResultIOS(
                    type: .otp,
                    originalText: code,
                    startUtf16: r.location,
                    endUtf16: r.location + r.length,
                    normalizedValue: code,
                    confidence: .high,
                    availableActions: [.copyOtp],
                    isSuspicious: false,
                    securityWarning: nil
                )
            ]
        }

        guard let digitsRegex, let keywordRegex else { return [] }
        var out: [SmartDetectionResultIOS] = []
        var seen = Set<String>()

        for m in digitsRegex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            let r = m.range(at: 1)
            guard r.location != NSNotFound else { continue }
            let s = r.location
            let e = r.location + r.length
            let code = ns.substring(with: r)

            if s > 0, [58, 45, 47, 36, 35].contains(ns.character(at: s - 1)) { continue } // : - / $ #
            if e < ns.length, [58, 45, 47].contains(ns.character(at: e)) { continue }

            let winStart = max(0, s - 48)
            let winEnd = min(ns.length, e + 48)
            let near = ns.substring(with: NSRange(location: winStart, length: winEnd - winStart))
            guard keywordRegex.firstMatch(in: near, range: NSRange(location: 0, length: (near as NSString).length)) != nil else {
                continue
            }

            let immStart = max(0, s - 20)
            let immBefore = ns.substring(with: NSRange(location: immStart, length: s - immStart))
            if let negativeRegex,
               negativeRegex.firstMatch(in: immBefore, range: NSRange(location: 0, length: (immBefore as NSString).length)) != nil {
                continue
            }
            if isLikelyYear(code) {
                let explicitLabel = (try? NSRegularExpression(pattern: #"(?i)\b(?:otp|pin|code)\s*[:\-is\s]*$"#))?
                    .firstMatch(in: immBefore, range: NSRange(location: 0, length: (immBefore as NSString).length)) != nil
                if !explicitLabel { continue }
            }

            let key = "\(s)_\(e)"
            guard seen.insert(key).inserted else { continue }
            out.append(
                SmartDetectionResultIOS(
                    type: .otp,
                    originalText: code,
                    startUtf16: s,
                    endUtf16: e,
                    normalizedValue: code,
                    confidence: .high,
                    availableActions: [.copyOtp],
                    isSuspicious: false,
                    securityWarning: nil
                )
            )
        }
        return out
    }

    private static func isLikelyYear(_ code: String) -> Bool {
        guard code.count == 4, let n = Int(code) else { return false }
        return (1900...2099).contains(n)
    }
}
