#ifndef TELEFAM_SMART_MESSAGE_DETECTOR_HPP
#define TELEFAM_SMART_MESSAGE_DETECTOR_HPP

#include <QString>
#include <QUrl>
#include <QVariantList>
#include <QVariantMap>

class SmartMessageDetectorDesktop {
public:
    static QVariantList detect(const QString& text, const QString& regionHint = QStringLiteral("KE"));
    static QString renderRichHtml(const QString& text,
                                  const QVariantList& detections,
                                  const QString& linkColorHex,
                                  const QString& otpBgHex);
    static QUrl validateSafeHttpUrl(const QString& rawUrl);
    static bool isBlockedScheme(const QString& rawUrl);
};

#endif
