#include "TelefamDesktopController.hpp"
#include "SmartMessageDetector.hpp"

#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QLocale>
#include <QNetworkCookieJar>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QTextDocument>
#include <QUrl>

namespace {
QString extractHtmlTitle(const QString& html) {
    static const QRegularExpression titleRe(QStringLiteral("(?is)<title[^>]*>(.*?)</title>"));
    const auto m = titleRe.match(html);
    if (!m.hasMatch()) return {};
    QTextDocument doc;
    doc.setHtml(m.captured(1));
    return doc.toPlainText().simplified();
}

QString extractReadablePreview(const QString& html) {
    QString cleaned = html;
    static const QRegularExpression stripScriptRe(QStringLiteral("(?is)<(?:script|style|noscript)[^>]*>.*?</(?:script|style|noscript)>"));
    cleaned.remove(stripScriptRe);
    QTextDocument doc;
    doc.setHtml(cleaned);
    QString text = doc.toPlainText();
    static const QRegularExpression multiBlankRe(QStringLiteral("\\n{3,}"));
    text.replace(multiBlankRe, QStringLiteral("\n\n"));
    return text.trimmed().left(24000);
}
} // namespace

QVariantList TelefamDesktopController::detectSmartEntities(const QString& text) const {
    const QString hint = profileCountryIso_.isEmpty() ? QLocale::territoryToCode(QLocale().territory()) : profileCountryIso_;
    return SmartMessageDetectorDesktop::detect(text, hint);
}

QString TelefamDesktopController::formatMessageRichText(const QString& text,
                                                        const QString& linkColorHex,
                                                        const QString& otpBgHex) const {
    const QVariantList list = detectSmartEntities(text);
    return SmartMessageDetectorDesktop::renderRichHtml(text, list, linkColorHex, otpBgHex);
}

QVariantMap TelefamDesktopController::smartEntityAtLink(const QString& text, const QString& href) const {
    if (!href.startsWith(QStringLiteral("telefam-smart://item/"))) return {};
    bool ok = false;
    const int idx = href.section('/', -1).toInt(&ok);
    if (!ok || idx < 0) return {};
    const QVariantList list = detectSmartEntities(text);
    if (idx >= list.size()) return {};
    return list[idx].toMap();
}

void TelefamDesktopController::openExternalBrowserUrl(const QString& rawUrl) {
    const QUrl safe = SmartMessageDetectorDesktop::validateSafeHttpUrl(rawUrl);
    if (!safe.isValid()) {
        showToast(QStringLiteral("Blocked unsafe link"));
        return;
    }
    QDesktopServices::openUrl(safe);
}

void TelefamDesktopController::openExternalEmailApp(const QString& email) {
    const QString cleaned = email.trimmed();
    if (cleaned.isEmpty()) return;
    QDesktopServices::openUrl(QUrl(QStringLiteral("mailto:") + cleaned));
}

void TelefamDesktopController::openExternalDialer(const QString& phone) {
    QString cleaned;
    for (QChar ch : phone) {
        if (ch.isDigit() || ch == '+') cleaned.append(ch);
    }
    if (cleaned.isEmpty()) return;
    QDesktopServices::openUrl(QUrl(QStringLiteral("tel:") + cleaned));
}

void TelefamDesktopController::openExternalSms(const QString& phone) {
    QString cleaned;
    for (QChar ch : phone) {
        if (ch.isDigit() || ch == '+') cleaned.append(ch);
    }
    if (cleaned.isEmpty()) return;
    QDesktopServices::openUrl(QUrl(QStringLiteral("sms:") + cleaned));
}

void TelefamDesktopController::saveContactCard(const QString& phone, const QString& email) {
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::TempLocation);
    QDir().mkpath(dir);
    const QString path = dir + QStringLiteral("/telefam_contact_%1.vcf").arg(QDateTime::currentMSecsSinceEpoch());
    QFile f(path);
    if (!f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        showToast(QStringLiteral("Could not prepare contact card"));
        return;
    }
    QString vcard = QStringLiteral("BEGIN:VCARD\r\nVERSION:3.0\r\nFN:Telefam Contact\r\n");
    if (!phone.trimmed().isEmpty()) {
        vcard += QStringLiteral("TEL;TYPE=CELL:%1\r\n").arg(phone.trimmed());
    }
    if (!email.trimmed().isEmpty()) {
        vcard += QStringLiteral("EMAIL:%1\r\n").arg(email.trimmed());
    }
    vcard += QStringLiteral("END:VCARD\r\n");
    f.write(vcard.toUtf8());
    f.close();
    QDesktopServices::openUrl(QUrl::fromLocalFile(path));
    showToast(QStringLiteral("Opening contact card"));
}

void TelefamDesktopController::openInAppBrowser(const QString& rawUrl) {
    const QUrl safe = SmartMessageDetectorDesktop::validateSafeHttpUrl(rawUrl);
    if (!safe.isValid()) {
        showToast(QStringLiteral("Blocked unsafe link"));
        return;
    }
    if (!browserNam_.cookieJar()) {
        browserNam_.setCookieJar(new QNetworkCookieJar(&browserNam_));
    }
    browserHistory_.clear();
    browserHistoryIndex_ = -1;
    browserOpen_ = true;
    emit browserStateChanged();
    browserNavigateInternal(safe.toString(), true);
}

void TelefamDesktopController::closeInAppBrowser() {
    if (browserActiveReply_) {
        browserActiveReply_->abort();
        browserActiveReply_->deleteLater();
        browserActiveReply_ = nullptr;
    }
    browserOpen_ = false;
    browserLoading_ = false;
    browserPendingDownloadUrl_.clear();
    emit browserStateChanged();
}

void TelefamDesktopController::browserNavigate(const QString& rawUrl) {
    const QUrl safe = SmartMessageDetectorDesktop::validateSafeHttpUrl(rawUrl);
    if (!safe.isValid()) {
        showToast(QStringLiteral("Unsupported URL"));
        return;
    }
    browserNavigateInternal(safe.toString(), true);
}

void TelefamDesktopController::browserBack() {
    if (browserHistoryIndex_ > 0) {
        browserHistoryIndex_ -= 1;
        browserNavigateInternal(browserHistory_.at(browserHistoryIndex_), false);
    }
}

void TelefamDesktopController::browserForward() {
    if (browserHistoryIndex_ + 1 < browserHistory_.size()) {
        browserHistoryIndex_ += 1;
        browserNavigateInternal(browserHistory_.at(browserHistoryIndex_), false);
    }
}

void TelefamDesktopController::browserReload() {
    if (!browserUrl_.isEmpty()) {
        browserNavigateInternal(browserUrl_, false);
    }
}

void TelefamDesktopController::browserConfirmDownload() {
    const QString dlUrl = browserPendingDownloadUrl_;
    browserPendingDownloadUrl_.clear();
    emit browserStateChanged();
    const QUrl safe = SmartMessageDetectorDesktop::validateSafeHttpUrl(dlUrl);
    if (!safe.isValid()) return;

    QNetworkRequest req(safe);
    req.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::NoLessSafeRedirectPolicy);
    auto* reply = browserNam_.get(req);
    connect(reply, &QNetworkReply::finished, this, [this, reply, safe]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            showToast(QStringLiteral("Download failed"));
            return;
        }
        const QString dlDir = QStandardPaths::writableLocation(QStandardPaths::DownloadLocation);
        QDir().mkpath(dlDir);
        QString fileName = QFileInfo(safe.path()).fileName();
        if (fileName.isEmpty()) fileName = QStringLiteral("telefam_download");
        fileName.replace(QRegularExpression(QStringLiteral("[^A-Za-z0-9._-]")), QStringLiteral("_"));
        QFile out(dlDir + QLatin1Char('/') + fileName);
        if (out.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
            out.write(reply->readAll());
            out.close();
            showToast(QStringLiteral("Saved to Downloads: ") + fileName);
        } else {
            showToast(QStringLiteral("Could not save file"));
        }
    });
}

void TelefamDesktopController::browserDismissDownload() {
    browserPendingDownloadUrl_.clear();
    emit browserStateChanged();
}

void TelefamDesktopController::browserNavigateInternal(const QString& urlStr, bool pushHistory) {
    const QUrl safe = SmartMessageDetectorDesktop::validateSafeHttpUrl(urlStr);
    if (!safe.isValid()) return;

    if (browserActiveReply_) {
        browserActiveReply_->abort();
        browserActiveReply_->deleteLater();
        browserActiveReply_ = nullptr;
    }

    if (pushHistory) {
        while (browserHistory_.size() > browserHistoryIndex_ + 1) {
            browserHistory_.removeLast();
        }
        browserHistory_.append(safe.toString());
        browserHistoryIndex_ = browserHistory_.size() - 1;
    }

    browserUrl_ = safe.toString();
    browserTitle_ = safe.host();
    browserPageText_.clear();
    browserLoading_ = true;
    browserHasError_ = false;
    browserErrorText_.clear();
    browserProgress_ = 0.15;
    emit browserStateChanged();

    QNetworkRequest req(safe);
    req.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::NoLessSafeRedirectPolicy);
    req.setHeader(QNetworkRequest::UserAgentHeader, QStringLiteral("TelefamDesktop/1.0"));

    QNetworkReply* reply = browserNam_.get(req);
    browserActiveReply_ = reply;

    connect(reply, &QNetworkReply::downloadProgress, this, [this](qint64 rec, qint64 tot) {
        if (tot > 0) {
            browserProgress_ = qBound(0.15, static_cast<double>(rec) / static_cast<double>(tot), 0.95);
        } else {
            browserProgress_ = qMin(0.88, browserProgress_ + 0.12);
        }
        emit browserStateChanged();
    });

    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        if (browserActiveReply_ == reply) {
            browserActiveReply_ = nullptr;
        }
        reply->deleteLater();
        browserLoading_ = false;
        browserProgress_ = 1.0;

        if (reply->error() == QNetworkReply::OperationCanceledError) {
            emit browserStateChanged();
            return;
        }
        if (reply->error() != QNetworkReply::NoError) {
            browserHasError_ = true;
            browserErrorText_ = reply->errorString();
            emit browserStateChanged();
            return;
        }

        const QUrl finalUrl = reply->url();
        if (!SmartMessageDetectorDesktop::isBlockedScheme(finalUrl.toString())) {
            browserUrl_ = finalUrl.toString();
        }
        const QString contentType = reply->header(QNetworkRequest::ContentTypeHeader).toString().toLower();
        const QString disp = reply->rawHeader("Content-Disposition").toLower();
        if (disp.contains(QStringLiteral("attachment")) ||
            (!contentType.isEmpty() && !contentType.contains(QStringLiteral("text/")) &&
             !contentType.contains(QStringLiteral("html")) &&
             !contentType.contains(QStringLiteral("json")) &&
             !contentType.contains(QStringLiteral("xml")))) {
            browserPendingDownloadUrl_ = browserUrl_;
            browserPageText_ = QStringLiteral("Download ready: ") + browserUrl_;
            emit browserStateChanged();
            return;
        }

        const QString body = QString::fromUtf8(reply->readAll());
        const QString title = extractHtmlTitle(body);
        if (!title.isEmpty()) browserTitle_ = title;
        browserPageText_ = contentType.contains(QStringLiteral("html"))
                               ? extractReadablePreview(body)
                               : body.left(24000);
        if (browserPageText_.isEmpty()) {
            browserPageText_ = QStringLiteral("Page loaded (no readable text content). Open in external browser for full interactive view.");
        }
        emit browserStateChanged();
    });
}
