#include "SmartMessageDetector.hpp"

#include <QMap>
#include <QRegularExpression>
#include <QSet>
#include <QUrl>
#include <algorithm>

namespace {

bool overlapsAny(const QVariantList& accepted, int start, int end) {
    for (const auto& item : accepted) {
        const auto m = item.toMap();
        const int s = m.value(QStringLiteral("startIndex")).toInt();
        const int e = m.value(QStringLiteral("endIndex")).toInt();
        if (start < e && end > s) return true;
    }
    return false;
}

QString trimTrailingPunctuation(QString s) {
    auto countChar = [](const QString& str, QChar ch) {
        int c = 0;
        for (QChar cur : str) {
            if (cur == ch) ++c;
        }
        return c;
    };
    while (!s.isEmpty()) {
        const QChar last = s.at(s.size() - 1);
        bool trim = (last == '.' || last == ',' || last == ';' || last == ':' ||
                     last == '!' || last == '?' || last == '"' || last == '\'' ||
                     last == '>' || last == QChar(0x00BB) || last == QChar(0x2026));
        if (!trim && last == ')') trim = countChar(s, ')') > countChar(s, '(');
        if (!trim && last == ']') trim = countChar(s, ']') > countChar(s, '[');
        if (!trim && last == '}') trim = countChar(s, '}') > countChar(s, '{');
        if (trim) s.chop(1);
        else break;
    }
    return s;
}

const QSet<QString>& commonTlds() {
    static const QSet<QString> tlds{
        QStringLiteral("com"), QStringLiteral("org"), QStringLiteral("net"), QStringLiteral("edu"),
        QStringLiteral("gov"), QStringLiteral("io"), QStringLiteral("co"), QStringLiteral("app"),
        QStringLiteral("dev"), QStringLiteral("ai"), QStringLiteral("me"), QStringLiteral("tv"),
        QStringLiteral("info"), QStringLiteral("biz"), QStringLiteral("xyz"), QStringLiteral("online"),
        QStringLiteral("site"), QStringLiteral("store"), QStringLiteral("shop"), QStringLiteral("tech"),
        QStringLiteral("cloud"), QStringLiteral("blog"), QStringLiteral("news"), QStringLiteral("live"),
        QStringLiteral("pro"), QStringLiteral("club"), QStringLiteral("link"), QStringLiteral("top"),
        QStringLiteral("cc"), QStringLiteral("gg"), QStringLiteral("fm"), QStringLiteral("ly"),
        QStringLiteral("to"), QStringLiteral("so"), QStringLiteral("ke"), QStringLiteral("uk"),
        QStringLiteral("us"), QStringLiteral("ca"), QStringLiteral("au"), QStringLiteral("de"),
        QStringLiteral("fr"), QStringLiteral("jp"), QStringLiteral("in"), QStringLiteral("ng"),
        QStringLiteral("za"), QStringLiteral("tz"), QStringLiteral("ug"), QStringLiteral("rw"),
        QStringLiteral("et"), QStringLiteral("ae"), QStringLiteral("br"), QStringLiteral("mx"),
        QStringLiteral("es"), QStringLiteral("it"), QStringLiteral("nl"), QStringLiteral("se"),
        QStringLiteral("no"), QStringLiteral("ch"), QStringLiteral("ru"), QStringLiteral("cn"),
        QStringLiteral("kr"), QStringLiteral("sg"), QStringLiteral("nz"), QStringLiteral("ie")
    };
    return tlds;
}

QPair<bool, QString> assessUrlSecurity(const QString& normalizedUrl) {
    const QUrl u(normalizedUrl);
    if (!u.isValid() || u.host().isEmpty()) {
        return {true, QStringLiteral("Malformed link")};
    }
    const QString scheme = u.scheme().toLower();
    if (scheme != QStringLiteral("https") && scheme != QStringLiteral("http")) {
        return {true, QStringLiteral("Unsupported URI scheme")};
    }
    if (!u.userInfo().isEmpty()) {
        return {true, QStringLiteral("This link includes embedded login details that can disguise the real host.")};
    }
    const QString host = u.host().toLower();
    if (host.contains(QStringLiteral("xn--"))) {
        return {true, QStringLiteral("Domain uses internationalized punycode characters.")};
    }
    const auto octets = host.split('.');
    if (octets.size() == 4) {
        bool allNumeric = true;
        for (const auto& o : octets) {
            bool ok = false;
            const int val = o.toInt(&ok);
            if (!ok || val < 0 || val > 255) {
                allNumeric = false;
                break;
            }
        }
        if (allNumeric) {
            return {true, QStringLiteral("Direct IP address links can be deceptive.")};
        }
    }
    if (scheme == QStringLiteral("http")) {
        return {true, QStringLiteral("Unencrypted HTTP connection")};
    }
    return {false, QString()};
}

QString normalizePhoneToE164(const QString& raw, const QString& regionHint) {
    static const QMap<QString, QString> dialCodes{
        {QStringLiteral("KE"), QStringLiteral("+254")},
        {QStringLiteral("US"), QStringLiteral("+1")},
        {QStringLiteral("CA"), QStringLiteral("+1")},
        {QStringLiteral("GB"), QStringLiteral("+44")},
        {QStringLiteral("AE"), QStringLiteral("+971")},
        {QStringLiteral("NG"), QStringLiteral("+234")},
        {QStringLiteral("ZA"), QStringLiteral("+27")},
        {QStringLiteral("TZ"), QStringLiteral("+255")},
        {QStringLiteral("UG"), QStringLiteral("+256")},
        {QStringLiteral("RW"), QStringLiteral("+250")},
        {QStringLiteral("ET"), QStringLiteral("+251")},
        {QStringLiteral("IN"), QStringLiteral("+91")},
        {QStringLiteral("DE"), QStringLiteral("+49")},
        {QStringLiteral("FR"), QStringLiteral("+33")},
        {QStringLiteral("AU"), QStringLiteral("+61")},
        {QStringLiteral("JP"), QStringLiteral("+81")},
        {QStringLiteral("BR"), QStringLiteral("+55")}
    };
    const QString trimmed = raw.trimmed();
    QString digits;
    for (QChar ch : trimmed) {
        if (ch.isDigit()) digits.append(ch);
    }
    if (trimmed.startsWith('+')) return QStringLiteral("+") + digits;
    if (digits.startsWith(QStringLiteral("00")) && digits.size() > 4) {
        return QStringLiteral("+") + digits.mid(2);
    }
    const QString dial = dialCodes.value(regionHint.trimmed().toUpper(), QStringLiteral("+254"));
    if (digits.startsWith('0') && digits.size() >= 8) {
        return dial + digits.mid(1);
    }
    return dial + digits;
}

bool isLikelyYear(const QString& code) {
    if (code.size() != 4) return false;
    bool ok = false;
    const int n = code.toInt(&ok);
    return ok && n >= 1900 && n <= 2099;
}

} // namespace

bool SmartMessageDetectorDesktop::isBlockedScheme(const QString& rawUrl) {
    const QString low = rawUrl.trimmed().toLower();
    static const QStringList blocked{
        QStringLiteral("javascript:"), QStringLiteral("file:"), QStringLiteral("data:"),
        QStringLiteral("vbscript:"), QStringLiteral("content:"), QStringLiteral("about:"),
        QStringLiteral("blob:")
    };
    for (const auto& s : blocked) {
        if (low.startsWith(s)) return true;
    }
    return false;
}

QUrl SmartMessageDetectorDesktop::validateSafeHttpUrl(const QString& rawUrl) {
    const QString trimmed = rawUrl.trimmed();
    if (trimmed.isEmpty() || isBlockedScheme(trimmed)) return QUrl();
    const QString low = trimmed.toLower();
    const QString full = (low.startsWith(QStringLiteral("http://")) || low.startsWith(QStringLiteral("https://")))
                             ? trimmed
                             : (QStringLiteral("https://") + trimmed);
    const QUrl u = QUrl::fromUserInput(full);
    if (!u.isValid()) return QUrl();
    const QString scheme = u.scheme().toLower();
    if (scheme != QStringLiteral("https") && scheme != QStringLiteral("http")) return QUrl();
    if (u.host().isEmpty()) return QUrl();
    return u;
}

QVariantList SmartMessageDetectorDesktop::detect(const QString& text, const QString& regionHint) {
    if (text.trimmed().isEmpty()) return {};
    const QString region = regionHint.trimmed().isEmpty() ? QStringLiteral("KE") : regionHint.trimmed().toUpper();

    QVariantList accepted;

    // 1. Emails
    if (text.contains('@')) {
        static const QRegularExpression emailRe(
            QStringLiteral("(?<![\\p{L}\\p{N}._%+-])([A-Za-z0-9][A-Za-z0-9._%+-]{0,63}@(?:[A-Za-z0-9-]+\\.)+[\\p{L}A-Za-z]{2,24})(?![\\p{L}\\p{N}._-])")
        );
        auto it = emailRe.globalMatch(text);
        while (it.hasNext()) {
            const auto m = it.next();
            const QString raw = m.captured(1);
            const int s = m.capturedStart(1);
            const int e = m.capturedEnd(1);
            if (raw.contains(QStringLiteral("..")) || raw.startsWith('.') || raw.endsWith('.')) continue;
            if (overlapsAny(accepted, s, e)) continue;
            accepted.append(QVariantMap{
                {QStringLiteral("type"), QStringLiteral("email")},
                {QStringLiteral("originalText"), raw},
                {QStringLiteral("startIndex"), s},
                {QStringLiteral("endIndex"), e},
                {QStringLiteral("normalizedValue"), raw.trimmed().toLower()},
                {QStringLiteral("confidence"), QStringLiteral("high")},
                {QStringLiteral("availableActions"), QStringList{QStringLiteral("open_email"), QStringLiteral("copy"), QStringLiteral("share"), QStringLiteral("save_contact")}},
                {QStringLiteral("isSuspicious"), false},
                {QStringLiteral("securityWarning"), QString()}
            });
        }
    }

    // 2. URLs
    if (text.contains('.')) {
        static const QRegularExpression blockedRe(
            QStringLiteral("(?i)\\b(?:javascript|file|data|vbscript|content|about|blob)\\s*:[^\\s]*")
        );
        static const QRegularExpression urlRe(
            QStringLiteral("(?i)(?<![\\p{L}\\p{N}@_.-])((?:https?://)?(?:www\\.)?(?:[\\p{L}\\p{N}](?:[\\p{L}\\p{N}-]{0,61}[\\p{L}\\p{N}])?\\.)+(?:[\\p{L}]{2,24}|xn--[A-Za-z0-9-]{2,59})(?::\\d{1,5})?(?:/[^\\s<>\\]\"']*)?(?:\\?[^\\s<>\\]\"']*)?(?:#[^\\s<>\\]\"']*)?)")
        );
        QList<QPair<int, int>> blockedRanges;
        auto bit = blockedRe.globalMatch(text);
        while (bit.hasNext()) {
            const auto bm = bit.next();
            blockedRanges.append({bm.capturedStart(), bm.capturedEnd()});
        }

        auto uit = urlRe.globalMatch(text);
        while (uit.hasNext()) {
            const auto m = uit.next();
            const int s = m.capturedStart(1);
            bool inBlocked = false;
            for (const auto& br : blockedRanges) {
                if (s >= br.first && s < br.second) { inBlocked = true; break; }
            }
            if (inBlocked) continue;
            if (s > 0 && text.at(s - 1) == '@') continue;

            const QString cleaned = trimTrailingPunctuation(m.captured(1));
            if (cleaned.isEmpty()) continue;
            const int e = s + cleaned.size();
            if (overlapsAny(accepted, s, e)) continue;

            const QString low = cleaned.toLower();
            if (low == QStringLiteral("http://") || low == QStringLiteral("https://") || low == QStringLiteral("www.") || isBlockedScheme(low)) {
                continue;
            }
            const bool hasScheme = low.startsWith(QStringLiteral("http://")) || low.startsWith(QStringLiteral("https://"));
            const QString normalized = hasScheme ? cleaned : (QStringLiteral("https://") + cleaned);
            const QUrl parsed(normalized);
            const QString host = parsed.host().toLower();
            if (!parsed.isValid() || host.isEmpty() || host.contains(QStringLiteral(".."))) continue;
            const auto labels = host.split('.');
            if (labels.size() < 2) continue;
            if (!hasScheme && !low.startsWith(QStringLiteral("www."))) {
                const QString tld = labels.last().toLower();
                if (!commonTlds().contains(tld) && !tld.startsWith(QStringLiteral("xn--"))) continue;
            }

            const auto sec = assessUrlSecurity(normalized);
            accepted.append(QVariantMap{
                {QStringLiteral("type"), QStringLiteral("url")},
                {QStringLiteral("originalText"), cleaned},
                {QStringLiteral("startIndex"), s},
                {QStringLiteral("endIndex"), e},
                {QStringLiteral("normalizedValue"), normalized},
                {QStringLiteral("confidence"), (hasScheme || low.startsWith(QStringLiteral("www."))) ? QStringLiteral("high") : QStringLiteral("medium")},
                {QStringLiteral("availableActions"), QStringList{QStringLiteral("open_in_app_browser"), QStringLiteral("copy"), QStringLiteral("share"), QStringLiteral("open_external_browser")}},
                {QStringLiteral("isSuspicious"), sec.first},
                {QStringLiteral("securityWarning"), sec.second}
            });
        }
    }

    // 3. Phone Numbers
    {
        static const QRegularExpression phoneRe(
            QStringLiteral("(?<![\\p{L}\\p{N}._-])(\\+?\\d[\\d\\s().-]{5,18}\\d)(?![\\p{L}\\p{N}._-])")
        );
        static const QRegularExpression dateRe(QStringLiteral("^\\d{1,4}[-/.]\\d{1,2}[-/.]\\d{1,4}$"));
        static const QRegularExpression txRe(QStringLiteral("(?i)\\b(?:txn|tx|ref|order|inv|invoice|receipt|id|code|otp|pin)[:#\\s-]*$"));

        auto pit = phoneRe.globalMatch(text);
        while (pit.hasNext()) {
            const auto m = pit.next();
            const QString raw = m.captured(1);
            const int s = m.capturedStart(1);
            const int e = m.capturedEnd(1);
            if (overlapsAny(accepted, s, e)) continue;
            const QString trimmed = raw.trimmed();
            if (dateRe.match(trimmed).hasMatch()) continue;

            int digitCount = 0;
            int dashCount = 0;
            for (QChar ch : trimmed) {
                if (ch.isDigit()) ++digitCount;
                if (ch == '-') ++dashCount;
            }
            if (digitCount < 7 || digitCount > 15) continue;
            if (s > 0 && QStringLiteral("$€£¥").contains(text.at(s - 1))) continue;
            if (!trimmed.startsWith('+')) {
                const QString prefix = text.mid(qMax(0, s - 16), s - qMax(0, s - 16));
                if (txRe.match(prefix).hasMatch()) continue;
                const bool looksPhone = trimmed.startsWith('0') || trimmed.contains('(') || trimmed.contains(' ') || dashCount >= 2;
                if (!looksPhone) continue;
            }

            const QString e164 = normalizePhoneToE164(trimmed, region);
            accepted.append(QVariantMap{
                {QStringLiteral("type"), QStringLiteral("phone")},
                {QStringLiteral("originalText"), raw},
                {QStringLiteral("startIndex"), s},
                {QStringLiteral("endIndex"), e},
                {QStringLiteral("normalizedValue"), e164},
                {QStringLiteral("confidence"), trimmed.startsWith('+') ? QStringLiteral("high") : QStringLiteral("medium")},
                {QStringLiteral("availableActions"), QStringList{QStringLiteral("call"), QStringLiteral("message"), QStringLiteral("copy"), QStringLiteral("save_contact"), QStringLiteral("share")}},
                {QStringLiteral("isSuspicious"), false},
                {QStringLiteral("securityWarning"), QString()}
            });
        }
    }

    // 4. OTP Verification Codes
    {
        static const QRegularExpression standaloneOtpRe(QStringLiteral("^\\s*([0-9]{4,8})[.!]?\\s*$"));
        const auto sm = standaloneOtpRe.match(text);
        if (sm.hasMatch()) {
            const QString code = sm.captured(1);
            const int s = sm.capturedStart(1);
            const int e = sm.capturedEnd(1);
            if (!isLikelyYear(code) && !overlapsAny(accepted, s, e)) {
                accepted.append(QVariantMap{
                    {QStringLiteral("type"), QStringLiteral("otp")},
                    {QStringLiteral("originalText"), code},
                    {QStringLiteral("startIndex"), s},
                    {QStringLiteral("endIndex"), e},
                    {QStringLiteral("normalizedValue"), code},
                    {QStringLiteral("confidence"), QStringLiteral("high")},
                    {QStringLiteral("availableActions"), QStringList{QStringLiteral("copy_otp")}},
                    {QStringLiteral("isSuspicious"), false},
                    {QStringLiteral("securityWarning"), QString()}
                });
            }
        } else {
            static const QRegularExpression digitsRe(QStringLiteral("(?<![\\p{L}\\p{N}.+-])(\\d{4,8})(?![\\p{L}\\p{N}.+-])"));
            static const QRegularExpression keywordRe(QStringLiteral("(?i)\\b(?:otp|code|verification|verify|passcode|pin|2fa|mfa|security|one[- ]time|auth|login|confirm|confirmation|token|telefam)\\b"));
            static const QRegularExpression negRe(QStringLiteral("(?i)\\b(?:txn|tx|transaction|ref|reference|order|receipt|invoice|amount|total|kes|usd|eur|gbp|year|born|price|balance|port|zip|postal)\\b|[$€£¥#]"));
            static const QRegularExpression explicitLblRe(QStringLiteral("(?i)\\b(?:otp|pin|code)\\s*[:\\-is\\s]*$"));

            auto oit = digitsRe.globalMatch(text);
            while (oit.hasNext()) {
                const auto m = oit.next();
                const QString code = m.captured(1);
                const int s = m.capturedStart(1);
                const int e = m.capturedEnd(1);
                if (overlapsAny(accepted, s, e)) continue;
                if (s > 0 && QStringLiteral(":-/$#").contains(text.at(s - 1))) continue;
                if (e < text.size() && QStringLiteral(":-/").contains(text.at(e))) continue;

                const int wStart = qMax(0, s - 48);
                const int wEnd = qMin(text.size(), e + 48);
                const QString near = text.mid(wStart, wEnd - wStart);
                if (!keywordRe.match(near).hasMatch()) continue;

                const int immStart = qMax(0, s - 20);
                const QString immBefore = text.mid(immStart, s - immStart);
                if (negRe.match(immBefore).hasMatch()) continue;
                if (isLikelyYear(code) && !explicitLblRe.match(immBefore).hasMatch()) continue;

                accepted.append(QVariantMap{
                    {QStringLiteral("type"), QStringLiteral("otp")},
                    {QStringLiteral("originalText"), code},
                    {QStringLiteral("startIndex"), s},
                    {QStringLiteral("endIndex"), e},
                    {QStringLiteral("normalizedValue"), code},
                    {QStringLiteral("confidence"), QStringLiteral("high")},
                    {QStringLiteral("availableActions"), QStringList{QStringLiteral("copy_otp")}},
                    {QStringLiteral("isSuspicious"), false},
                    {QStringLiteral("securityWarning"), QString()}
                });
            }
        }
    }

    std::sort(accepted.begin(), accepted.end(), [](const QVariant& a, const QVariant& b) {
        return a.toMap().value(QStringLiteral("startIndex")).toInt() <
               b.toMap().value(QStringLiteral("startIndex")).toInt();
    });

    return accepted;
}

QString SmartMessageDetectorDesktop::renderRichHtml(
    const QString& text,
    const QVariantList& detections,
    const QString& linkColorHex,
    const QString& otpBgHex
) {
    QString html;
    html.reserve(text.size() + detections.size() * 64);
    int cursor = 0;

    for (int idx = 0; idx < detections.size(); ++idx) {
        const auto m = detections[idx].toMap();
        const int s = qBound(0, m.value(QStringLiteral("startIndex")).toInt(), text.size());
        const int e = qBound(s, m.value(QStringLiteral("endIndex")).toInt(), text.size());
        if (s < cursor || s >= e) continue;

        if (s > cursor) {
            QString plain = text.mid(cursor, s - cursor).toHtmlEscaped();
            plain.replace(QLatin1Char('\n'), QStringLiteral("<br/>"));
            html.append(plain);
        }

        const QString type = m.value(QStringLiteral("type")).toString();
        const QString seg = text.mid(s, e - s).toHtmlEscaped();
        if (type == QStringLiteral("otp")) {
            html.append(QStringLiteral("<a href=\"telefam-smart://item/%1\" style=\"color:%2;background-color:%3;font-weight:700;text-decoration:none;\">&nbsp;%4&nbsp;</a>")
                            .arg(idx)
                            .arg(linkColorHex.toHtmlEscaped(), otpBgHex.toHtmlEscaped(), seg));
        } else {
            html.append(QStringLiteral("<a href=\"telefam-smart://item/%1\" style=\"color:%2;text-decoration:underline;font-weight:500;\">%3</a>")
                            .arg(idx)
                            .arg(linkColorHex.toHtmlEscaped(), seg));
        }
        cursor = e;
    }

    if (cursor < text.size()) {
        QString tail = text.mid(cursor).toHtmlEscaped();
        tail.replace(QLatin1Char('\n'), QStringLiteral("<br/>"));
        html.append(tail);
    }

    return html;
}
