package com.telefam.company.app.smart

import com.google.i18n.phonenumbers.PhoneNumberMatch
import com.google.i18n.phonenumbers.PhoneNumberUtil
import java.net.IDN
import java.net.URI
import java.util.Locale

enum class DetectionType {
    URL,
    EMAIL,
    PHONE,
    OTP
}

enum class DetectionConfidence {
    HIGH,
    MEDIUM,
    LOW
}

enum class SmartAction {
    OPEN_IN_APP_BROWSER,
    OPEN_EXTERNAL_BROWSER,
    OPEN_EMAIL,
    CALL,
    MESSAGE,
    COPY,
    SHARE,
    SAVE_CONTACT,
    COPY_OTP
}

data class SmartDetectionResult(
    val type: DetectionType,
    val originalText: String,
    val startIndex: Int,
    val endIndex: Int,
    val normalizedValue: String,
    val confidence: DetectionConfidence,
    val availableActions: List<SmartAction>,
    val isSuspicious: Boolean = false,
    val securityWarning: String? = null
)

object SmartMessageDetector {
    private val cache = object : LinkedHashMap<String, List<SmartDetectionResult>>(128, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, List<SmartDetectionResult>>?): Boolean {
            return size > 200
        }
    }

    fun detect(text: String, regionHint: String = Locale.getDefault().country.ifBlank { "KE" }): List<SmartDetectionResult> {
        if (text.isBlank()) return emptyList()
        val normalizedRegion = regionHint.trim().uppercase(Locale.US).ifBlank { "KE" }
        val key = "$normalizedRegion|$text"
        synchronized(cache) {
            cache[key]?.let { return it }
        }

        val accepted = mutableListOf<SmartDetectionResult>()

        fun overlapsExisting(start: Int, end: Int): Boolean {
            return accepted.any { start < it.endIndex && end > it.startIndex }
        }

        // 1. Emails first so domain part isn't hijacked by URL detector
        EmailDetector.detect(text).forEach { candidate ->
            if (!overlapsExisting(candidate.startIndex, candidate.endIndex)) {
                accepted.add(candidate)
            }
        }

        // 2. URLs
        UrlDetector.detect(text).forEach { candidate ->
            if (!overlapsExisting(candidate.startIndex, candidate.endIndex)) {
                accepted.add(candidate)
            }
        }

        // 3. Phone numbers (libphonenumber)
        PhoneNumberDetector.detect(text, normalizedRegion).forEach { candidate ->
            if (!overlapsExisting(candidate.startIndex, candidate.endIndex)) {
                accepted.add(candidate)
            }
        }

        // 4. OTP / Verification codes (only where no Email/URL/Phone overlaps)
        OtpDetector.detect(text).forEach { candidate ->
            if (!overlapsExisting(candidate.startIndex, candidate.endIndex)) {
                accepted.add(candidate)
            }
        }

        val sorted = accepted.sortedBy { it.startIndex }
        synchronized(cache) {
            cache[key] = sorted
        }
        return sorted
    }
}

object EmailDetector {
    private val emailRegex = Regex(
        """(?<![\p{L}\p{N}._%+-])([A-Za-z0-9][A-Za-z0-9._%+-]{0,63}@(?:[A-Za-z0-9-]+\.)+[\p{L}A-Za-z]{2,24})(?![\p{L}\p{N}._-])"""
    )

    fun detect(text: String): List<SmartDetectionResult> {
        if (!text.contains('@')) return emptyList()
        val out = mutableListOf<SmartDetectionResult>()
        val seen = HashSet<Pair<Int, Int>>()
        emailRegex.findAll(text).forEach { match ->
            val raw = match.groupValues[1]
            val start = match.groups[1]?.range?.first ?: match.range.first
            val end = (match.groups[1]?.range?.last ?: match.range.last) + 1
            if (raw.contains("..") || raw.startsWith(".") || raw.endsWith(".")) return@forEach
            val domain = raw.substringAfter('@')
            if (domain.startsWith("-") || domain.endsWith("-") || domain.contains("..")) return@forEach
            if (!seen.add(start to end)) return@forEach
            out.add(
                SmartDetectionResult(
                    type = DetectionType.EMAIL,
                    originalText = raw,
                    startIndex = start,
                    endIndex = end,
                    normalizedValue = raw.trim().lowercase(Locale.US),
                    confidence = DetectionConfidence.HIGH,
                    availableActions = listOf(
                        SmartAction.OPEN_EMAIL,
                        SmartAction.COPY,
                        SmartAction.SHARE,
                        SmartAction.SAVE_CONTACT
                    )
                )
            )
        }
        return out
    }
}

object UrlDetector {
    private val blockedSchemeRegex = Regex(
        """(?i)\b(?:javascript|file|data|vbscript|content|about|blob)\s*:[^\s]*"""
    )

    private val urlRegex = Regex(
        """(?i)(?<![\p{L}\p{N}@_.-])((?:https?://)?(?:www\.)?(?:[\p{L}\p{N}](?:[\p{L}\p{N}-]{0,61}[\p{L}\p{N}])?\.)+(?:[\p{L}]{2,24}|xn--[A-Za-z0-9-]{2,59})(?::\d{1,5})?(?:/[^\s<>\]"']*)?(?:\?[^\s<>\]"']*)?(?:#[^\s<>\]"']*)?)"""
    )

    private val commonTlds = setOf(
        "com", "org", "net", "edu", "gov", "io", "co", "app", "dev", "ai", "me", "tv",
        "info", "biz", "xyz", "online", "site", "store", "shop", "tech", "cloud", "blog",
        "news", "live", "pro", "club", "link", "top", "cc", "gg", "fm", "ly", "to", "so",
        "ke", "uk", "us", "ca", "au", "de", "fr", "jp", "in", "ng", "za", "tz", "ug", "rw",
        "et", "ae", "br", "mx", "es", "it", "nl", "se", "no", "ch", "ru", "cn", "kr", "sg",
        "nz", "ie", "be", "at", "pl", "pt", "tr", "sa", "eg", "gh", "ma", "ph", "id", "my"
    )

    fun detect(text: String): List<SmartDetectionResult> {
        if (!text.contains('.')) return emptyList()
        val blockedRanges = blockedSchemeRegex.findAll(text).map { it.range }.toList()
        val out = mutableListOf<SmartDetectionResult>()
        val seen = HashSet<Pair<Int, Int>>()

        urlRegex.findAll(text).forEach { match ->
            val group = match.groups[1] ?: return@forEach
            val rawMatch = group.value
            val start = group.range.first
            var end = group.range.last + 1

            // Never match inside a blocked scheme such as javascript:alert('a.com') or file:///a.txt
            if (blockedRanges.any { start >= it.first && start <= it.last }) {
                return@forEach
            }

            // Never match if immediately preceded by '@' (email) or part of userinfo unless explicitly scheme-prefixed
            if (start > 0 && text[start - 1] == '@') return@forEach

            var cleaned = trimTrailingPunctuation(rawMatch)
            if (cleaned.isEmpty()) return@forEach
            end = start + cleaned.length

            if (!isValidCandidateUrl(cleaned)) return@forEach
            if (!seen.add(start to end)) return@forEach

            val hasScheme = cleaned.startsWith("http://", ignoreCase = true) ||
                cleaned.startsWith("https://", ignoreCase = true)
            val normalized = if (hasScheme) cleaned else "https://$cleaned"
            val security = assessUrlSecurity(normalized)

            out.add(
                SmartDetectionResult(
                    type = DetectionType.URL,
                    originalText = cleaned,
                    startIndex = start,
                    endIndex = end,
                    normalizedValue = normalized,
                    confidence = if (hasScheme || cleaned.startsWith("www.", ignoreCase = true)) {
                        DetectionConfidence.HIGH
                    } else {
                        DetectionConfidence.MEDIUM
                    },
                    availableActions = listOf(
                        SmartAction.OPEN_IN_APP_BROWSER,
                        SmartAction.COPY,
                        SmartAction.SHARE,
                        SmartAction.OPEN_EXTERNAL_BROWSER
                    ),
                    isSuspicious = security.first,
                    securityWarning = security.second
                )
            )
        }
        return out
    }

    private fun trimTrailingPunctuation(raw: String): String {
        var s = raw
        while (s.isNotEmpty()) {
            val last = s.last()
            val shouldTrim = when (last) {
                '.', ',', ';', ':', '!', '?', '"', '\'', '>', '»', '…' -> true
                ')' -> s.count { it == ')' } > s.count { it == '(' }
                ']' -> s.count { it == ']' } > s.count { it == '[' }
                '}' -> s.count { it == '}' } > s.count { it == '{' }
                else -> false
            }
            if (shouldTrim) s = s.dropLast(1) else break
        }
        return s
    }

    private fun isValidCandidateUrl(candidate: String): Boolean {
        val lower = candidate.lowercase(Locale.US)
        if (lower == "http://" || lower == "https://" || lower == "www.") return false
        if (lower.startsWith("javascript:") || lower.startsWith("file:") || lower.startsWith("data:")) return false

        val withScheme = if (lower.startsWith("http://") || lower.startsWith("https://")) candidate else "https://$candidate"
        val uri = runCatching { URI(withScheme) }.getOrNull() ?: return false
        val host = uri.host ?: return false
        if (host.contains("..") || host.startsWith(".") || host.endsWith(".")) return false
        if (host.all { it.isDigit() || it == '.' }) {
            // Only treat raw IPv4 as URL if explicit scheme is present and 4 octets valid
            if (!lower.startsWith("http://") && !lower.startsWith("https://")) return false
            val octets = host.split('.')
            if (octets.size != 4 || octets.any { it.toIntOrNull()?.let { n -> n in 0..255 } != true }) return false
            return true
        }
        val labels = host.split('.')
        if (labels.size < 2 || labels.any { it.isEmpty() || it.startsWith("-") || it.endsWith("-") }) return false
        val tld = labels.last().lowercase(Locale.US)
        val hasExplicitSchemeOrWww = lower.startsWith("http://") || lower.startsWith("https://") || lower.startsWith("www.")
        if (!hasExplicitSchemeOrWww) {
            val asciiTld = runCatching { IDN.toASCII(tld) }.getOrDefault(tld).lowercase(Locale.US)
            if (asciiTld !in commonTlds && !asciiTld.startsWith("xn--")) {
                return false
            }
        }
        return true
    }

    fun assessUrlSecurity(normalizedUrl: String): Pair<Boolean, String?> {
        val uri = runCatching { URI(normalizedUrl) }.getOrNull()
            ?: return true to "Malformed link"
        val scheme = uri.scheme?.lowercase(Locale.US).orEmpty()
        if (scheme != "https" && scheme != "http") {
            return true to "Unsupported URI scheme"
        }
        val host = uri.rawAuthority?.substringAfterLast('@')?.substringBefore(':') ?: uri.host.orEmpty()
        if (!uri.userInfo.isNullOrBlank()) {
            return true to "This link includes embedded login info that can disguise the real site."
        }
        if (host.contains("xn--", ignoreCase = true)) {
            return true to "Internationalized domain uses punycode characters."
        }
        if (host.all { it.isDigit() || it == '.' }) {
            return true to "Direct IP address links can be deceptive."
        }
        if (scheme == "http") {
            return true to "Unencrypted HTTP connection"
        }
        return false to null
    }
}

object PhoneNumberDetector {
    private val phoneUtil: PhoneNumberUtil by lazy { PhoneNumberUtil.getInstance() }
    private val localCandidateRegex = Regex(
        """(?<![\p{L}\p{N}._-])(\+?\d[\d\s().-]{5,18}\d)(?![\p{L}\p{N}._-])"""
    )
    private val dateLikeRegex = Regex("""^\d{1,4}[-/.]\d{1,2}[-/.]\d{1,4}$""")
    private val txPrefixRegex = Regex("""(?i)\b(?:txn|tx|ref|order|inv|invoice|receipt|id|code|otp|pin)[:#\s-]*$""")

    fun detect(text: String, regionHint: String): List<SmartDetectionResult> {
        val out = mutableListOf<SmartDetectionResult>()
        val seenRanges = HashSet<Pair<Int, Int>>()

        // 1. Primary pass with Google libphonenumber findNumbers (VALID leniency)
        runCatching {
            val matches: Iterable<PhoneNumberMatch> = phoneUtil.findNumbers(
                text,
                regionHint,
                PhoneNumberUtil.Leniency.VALID,
                Long.MAX_VALUE
            )
            for (m in matches) {
                val raw = m.rawString()
                if (isRejectedNumericContext(text, m.start(), m.end(), raw)) continue
                val e164 = phoneUtil.format(m.number(), PhoneNumberUtil.PhoneNumberFormat.E164)
                if (seenRanges.add(m.start() to m.end())) {
                    out.add(
                        SmartDetectionResult(
                            type = DetectionType.PHONE,
                            originalText = raw,
                            startIndex = m.start(),
                            endIndex = m.end(),
                            normalizedValue = e164,
                            confidence = DetectionConfidence.HIGH,
                            availableActions = listOf(
                                SmartAction.CALL,
                                SmartAction.MESSAGE,
                                SmartAction.COPY,
                                SmartAction.SAVE_CONTACT,
                                SmartAction.SHARE
                            )
                        )
                    )
                }
            }
        }

        // 2. Secondary pass for local landline / regional formats like (020) 1234567 or 020-123-4567
        localCandidateRegex.findAll(text).forEach { match ->
            val raw = match.groupValues[1]
            val start = match.groups[1]?.range?.first ?: match.range.first
            val end = (match.groups[1]?.range?.last ?: match.range.last) + 1
            if (seenRanges.any { start < it.second && end > it.first }) return@forEach
            if (isRejectedNumericContext(text, start, end, raw)) return@forEach

            val digitsOnly = raw.filter { it.isDigit() }
            if (digitsOnly.length < 7 || digitsOnly.length > 15) return@forEach

            val parsed = runCatching { phoneUtil.parseAndKeepRawInput(raw, regionHint) }.getOrNull()
                ?: return@forEach
            val isValid = phoneUtil.isValidNumber(parsed) ||
                phoneUtil.isValidNumberForRegion(parsed, regionHint) ||
                (raw.startsWith("0") && phoneUtil.isPossibleNumber(parsed) && digitsOnly.length in 9..11)
            if (!isValid) return@forEach

            val e164 = phoneUtil.format(parsed, PhoneNumberUtil.PhoneNumberFormat.E164)
            if (seenRanges.add(start to end)) {
                out.add(
                    SmartDetectionResult(
                        type = DetectionType.PHONE,
                        originalText = raw,
                        startIndex = start,
                        endIndex = end,
                        normalizedValue = e164,
                        confidence = if (phoneUtil.isValidNumber(parsed)) DetectionConfidence.HIGH else DetectionConfidence.MEDIUM,
                        availableActions = listOf(
                            SmartAction.CALL,
                            SmartAction.MESSAGE,
                            SmartAction.COPY,
                            SmartAction.SAVE_CONTACT,
                            SmartAction.SHARE
                        )
                    )
                )
            }
        }

        return out
    }

    private fun isRejectedNumericContext(fullText: String, start: Int, end: Int, raw: String): Boolean {
        val trimmed = raw.trim()
        if (dateLikeRegex.matches(trimmed)) return true
        val digits = trimmed.filter { it.isDigit() }
        if (digits.length < 7) return true
        // Reject amounts prefixed with currency symbols
        if (start > 0 && fullText[start - 1] in setOf('$', '€', '£', '¥')) return true
        // Reject explicit transaction/order/OTP labels directly preceding pure digits without '+'
        if (!trimmed.startsWith("+")) {
            val prefixWindow = fullText.substring((start - 16).coerceAtLeast(0), start)
            if (txPrefixRegex.containsMatchIn(prefixWindow)) return true
        }
        return false
    }
}

object OtpDetector {
    private val standaloneOtpRegex = Regex("""^\s*([0-9]{4,8})[.!]?\s*$""")
    private val candidateDigitsRegex = Regex("""(?<![\p{L}\p{N}.+-])(\d{4,8})(?![\p{L}\p{N}.+-])""")
    private val otpKeywordRegex = Regex(
        """(?i)\b(?:otp|code|verification|verify|passcode|pin|2fa|mfa|security|one[- ]time|auth|login|confirm|confirmation|token|telefam)\b"""
    )
    private val negativeContextRegex = Regex(
        """(?i)\b(?:txn|tx|transaction|ref|reference|order|receipt|invoice|amount|total|kes|usd|eur|gbp|year|born|price|balance|port|zip|postal)\b|[$€£¥#]"""
    )

    fun detect(text: String): List<SmartDetectionResult> {
        val trimmed = text.trim()
        // Case 1: Pure standalone 4-8 digit OTP message (e.g., "123456", "1234", "12345678")
        standaloneOtpRegex.matchEntire(text)?.let { m ->
            val code = m.groupValues[1]
            val group = m.groups[1] ?: return emptyList()
            if (isLikelyCalendarYear(code)) return emptyList()
            return listOf(
                SmartDetectionResult(
                    type = DetectionType.OTP,
                    originalText = code,
                    startIndex = group.range.first,
                    endIndex = group.range.last + 1,
                    normalizedValue = code,
                    confidence = DetectionConfidence.HIGH,
                    availableActions = listOf(SmartAction.COPY_OTP)
                )
            )
        }

        // Case 2: Contextual OTP(s) inside a sentence
        val out = mutableListOf<SmartDetectionResult>()
        candidateDigitsRegex.findAll(text).forEach { match ->
            val code = match.groupValues[1]
            val start = match.groups[1]?.range?.first ?: match.range.first
            val end = (match.groups[1]?.range?.last ?: match.range.last) + 1

            // Skip time patterns like 12:34 or 12:34:56 and dates like 2026-11-29 / 29/11/2026
            if (start > 0 && text[start - 1] in setOf(':', '-', '/', '$', '€', '£', '#')) return@forEach
            if (end < text.length && text[end] in setOf(':', '-', '/')) return@forEach

            val before = text.substring((start - 48).coerceAtLeast(0), start)
            val after = text.substring(end, (end + 48).coerceAtMost(text.length))
            val nearWindow = "$before $after"

            val hasOtpKeyword = otpKeywordRegex.containsMatchIn(nearWindow)
            if (!hasOtpKeyword) return@forEach

            // Check immediate prefix (18 chars before code) for transaction/currency exclusion
            val immediateBefore = text.substring((start - 20).coerceAtLeast(0), start)
            if (negativeContextRegex.containsMatchIn(immediateBefore)) return@forEach

            // Avoid picking a plain 4-digit year unless explicitly labeled (e.g., "PIN: 2025")
            if (isLikelyCalendarYear(code) && !Regex("""(?i)\b(?:otp|pin|code)\s*[:\-is\s]*$""").containsMatchIn(immediateBefore)) {
                return@forEach
            }

            // Avoid matching parts of longer hyphenated phone/date chunks like 1234-5678
            if ((start > 0 && text[start - 1] == '-') || (end < text.length && text[end] == '-')) {
                val immediateLabel = text.substring((start - 10).coerceAtLeast(0), start)
                if (!Regex("""(?i)(?:otp|code|pin)\s*[-:]\s*$""").containsMatchIn(immediateLabel)) {
                    return@forEach
                }
            }

            out.add(
                SmartDetectionResult(
                    type = DetectionType.OTP,
                    originalText = code,
                    startIndex = start,
                    endIndex = end,
                    normalizedValue = code,
                    confidence = DetectionConfidence.HIGH,
                    availableActions = listOf(SmartAction.COPY_OTP)
                )
            )
        }

        // Only return confident non-duplicate entries
        return out.distinctBy { it.startIndex to it.endIndex }
    }

    private fun isLikelyCalendarYear(code: String): Boolean {
        if (code.length != 4) return false
        val num = code.toIntOrNull() ?: return false
        return num in 1900..2099
    }
}
