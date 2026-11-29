#include "TelefamDesktopController.hpp"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>

namespace {

QVariantMap makePaletteMap(
    const QString& wallpaperTop,
    const QString& wallpaperBottom,
    const QString& patternStroke,
    const QString& patternAccent,
    const QString& incomingBubble,
    const QString& incomingText,
    const QString& incomingMeta,
    const QString& senderNameColor,
    const QString& outgoingStart,
    const QString& outgoingEnd,
    const QString& outgoingText,
    const QString& outgoingMeta,
    const QString& selectionBorder
) {
    QVariantMap m;
    m.insert(QStringLiteral("wallpaperTop"), wallpaperTop);
    m.insert(QStringLiteral("wallpaperBottom"), wallpaperBottom);
    m.insert(QStringLiteral("patternStroke"), patternStroke);
    m.insert(QStringLiteral("patternAccent"), patternAccent);
    m.insert(QStringLiteral("incomingBubble"), incomingBubble);
    m.insert(QStringLiteral("incomingText"), incomingText);
    m.insert(QStringLiteral("incomingMeta"), incomingMeta);
    m.insert(QStringLiteral("senderNameColor"), senderNameColor);
    m.insert(QStringLiteral("outgoingStart"), outgoingStart);
    m.insert(QStringLiteral("outgoingEnd"), outgoingEnd);
    m.insert(QStringLiteral("outgoingText"), outgoingText);
    m.insert(QStringLiteral("outgoingMeta"), outgoingMeta);
    m.insert(QStringLiteral("selectionBorder"), selectionBorder);
    return m;
}

QVariantMap makeThemeMap(
    const QString& id,
    const QString& name,
    const QString& emoji,
    const QString& doodleStyle,
    const QVariantMap& light,
    const QVariantMap& dark
) {
    QVariantMap m;
    m.insert(QStringLiteral("id"), id);
    m.insert(QStringLiteral("name"), name);
    m.insert(QStringLiteral("emoji"), emoji);
    m.insert(QStringLiteral("doodle_style"), doodleStyle);
    m.insert(QStringLiteral("light"), light);
    m.insert(QStringLiteral("dark"), dark);
    return m;
}

QVariantList makeChoiceList(const QList<QPair<QString, QString>>& pairs) {
    QVariantList list;
    for (const auto& pair : pairs) {
        QVariantMap item;
        item.insert(QStringLiteral("value"), pair.first);
        item.insert(QStringLiteral("label"), pair.second);
        item.insert(QStringLiteral("enabled"), true);
        list.append(item);
    }
    return list;
}

} // namespace

void TelefamDesktopController::initPrivacySubsystem() {
    privacyThemes_.clear();
    privacyThemes_.append(makeThemeMap(
        QStringLiteral("classic_home"), QStringLiteral("Classic"), QStringLiteral("🏠"), QStringLiteral("classic_icons"),
        makePaletteMap(QStringLiteral("#EEF3F8"), QStringLiteral("#E1EAF4"), QStringLiteral("#88A4C2"), QStringLiteral("#5D89B8"),
                       QStringLiteral("#FFFFFF"), QStringLiteral("#111827"), QStringLiteral("#6B7280"), QStringLiteral("#1D7ED8"),
                       QStringLiteral("#2895EE"), QStringLiteral("#1A73E8"), QStringLiteral("#FFFFFF"), QStringLiteral("#E5F2FF"), QStringLiteral("#2A96F3")),
        makePaletteMap(QStringLiteral("#121C27"), QStringLiteral("#0D151F"), QStringLiteral("#2E4964"), QStringLiteral("#3E658C"),
                       QStringLiteral("#202D3A"), QStringLiteral("#F8FAFC"), QStringLiteral("#8FA1B3"), QStringLiteral("#49B6FF"),
                       QStringLiteral("#2995EE"), QStringLiteral("#1E78C8"), QStringLiteral("#FFFFFF"), QStringLiteral("#D7ECFF"), QStringLiteral("#4BA3F7"))
    ));
    privacyThemes_.append(makeThemeMap(
        QStringLiteral("spring_chick"), QStringLiteral("Meadow"), QStringLiteral("🐣"), QStringLiteral("nature_meadow"),
        makePaletteMap(QStringLiteral("#EFF6F0"), QStringLiteral("#E0EDE2"), QStringLiteral("#6E9A7A"), QStringLiteral("#4F8760"),
                       QStringLiteral("#FFFFFF"), QStringLiteral("#132419"), QStringLiteral("#5E7565"), QStringLiteral("#3D7A58"),
                       QStringLiteral("#629F7C"), QStringLiteral("#43785B"), QStringLiteral("#FFFFFF"), QStringLiteral("#E2F4EA"), QStringLiteral("#558E6F")),
        makePaletteMap(QStringLiteral("#101914"), QStringLiteral("#0B120E"), QStringLiteral("#3B6349"), QStringLiteral("#558C68"),
                       QStringLiteral("#232E27"), QStringLiteral("#F1F8F3"), QStringLiteral("#8CA695"), QStringLiteral("#79C398"),
                       QStringLiteral("#5A9474"), QStringLiteral("#417259"), QStringLiteral("#FFFFFF"), QStringLiteral("#DCF2E6"), QStringLiteral("#6BB089"))
    ));
    privacyThemes_.append(makeThemeMap(
        QStringLiteral("winter_frost"), QStringLiteral("Frost"), QStringLiteral("☃️"), QStringLiteral("winter_snow"),
        makePaletteMap(QStringLiteral("#EDF5FB"), QStringLiteral("#DCEBF6"), QStringLiteral("#6DA6CC"), QStringLiteral("#4A8BB8"),
                       QStringLiteral("#FFFFFF"), QStringLiteral("#0F2233"), QStringLiteral("#5D7991"), QStringLiteral("#2B7DB3"),
                       QStringLiteral("#64A8CE"), QStringLiteral("#3B82B8"), QStringLiteral("#FFFFFF"), QStringLiteral("#E3F2FC"), QStringLiteral("#599CC4")),
        makePaletteMap(QStringLiteral("#0B131D"), QStringLiteral("#080F17"), QStringLiteral("#386187"), QStringLiteral("#5288B8"),
                       QStringLiteral("#1F2B38"), QStringLiteral("#F0F7FC"), QStringLiteral("#8EA6BC"), QStringLiteral("#7AC0E8"),
                       QStringLiteral("#66A6C9"), QStringLiteral("#467DA8"), QStringLiteral("#FFFFFF"), QStringLiteral("#DFF0FA"), QStringLiteral("#72B6DC"))
    ));
    privacyThemes_.append(makeThemeMap(
        QStringLiteral("ocean_gem"), QStringLiteral("Aqua"), QStringLiteral("💎"), QStringLiteral("ocean_crystal"),
        makePaletteMap(QStringLiteral("#EBF8F7"), QStringLiteral("#D7F0EE"), QStringLiteral("#5BB2AE"), QStringLiteral("#2D939E"),
                       QStringLiteral("#FFFFFF"), QStringLiteral("#0F2729"), QStringLiteral("#54797B"), QStringLiteral("#188C8C"),
                       QStringLiteral("#4BB9B2"), QStringLiteral("#248899"), QStringLiteral("#FFFFFF"), QStringLiteral("#DCF7F5"), QStringLiteral("#3AA7A7")),
        makePaletteMap(QStringLiteral("#0B171B"), QStringLiteral("#081115"), QStringLiteral("#2B606B"), QStringLiteral("#3B848C"),
                       QStringLiteral("#222D32"), QStringLiteral("#F0FAFA"), QStringLiteral("#8CAAB0"), QStringLiteral("#5DD6CE"),
                       QStringLiteral("#4CB8B0"), QStringLiteral("#2B8B9C"), QStringLiteral("#FFFFFF"), QStringLiteral("#DDF8F6"), QStringLiteral("#4EC2BC"))
    ));
    privacyThemes_.append(makeThemeMap(
        QStringLiteral("scholar_slate"), QStringLiteral("Academy"), QStringLiteral("👨‍🏫"), QStringLiteral("math_chalkboard"),
        makePaletteMap(QStringLiteral("#EEF3F4"), QStringLiteral("#DFE8EA"), QStringLiteral("#6B8F98"), QStringLiteral("#4D737C"),
                       QStringLiteral("#FFFFFF"), QStringLiteral("#17262A"), QStringLiteral("#5E747A"), QStringLiteral("#3B7380"),
                       QStringLiteral("#6699A3"), QStringLiteral("#477685"), QStringLiteral("#FFFFFF"), QStringLiteral("#E4F1F4"), QStringLiteral("#588C97")),
        makePaletteMap(QStringLiteral("#10181A"), QStringLiteral("#0B1113"), QStringLiteral("#476E73"), QStringLiteral("#619299"),
                       QStringLiteral("#252E30"), QStringLiteral("#F3F7F8"), QStringLiteral("#8EA3A8"), QStringLiteral("#7EB9C4"),
                       QStringLiteral("#5F949E"), QStringLiteral("#467282"), QStringLiteral("#FFFFFF"), QStringLiteral("#DFEFF2"), QStringLiteral("#6DA6B2"))
    ));
    privacyThemes_.append(makeThemeMap(
        QStringLiteral("rose_bloom"), QStringLiteral("Blossom"), QStringLiteral("🌷"), QStringLiteral("floral_crystal"),
        makePaletteMap(QStringLiteral("#FBF0F4"), QStringLiteral("#F5E0E8"), QStringLiteral("#C47992"), QStringLiteral("#A85775"),
                       QStringLiteral("#FFFFFF"), QStringLiteral("#2C131D"), QStringLiteral("#7D5767"), QStringLiteral("#AE4D6B"),
                       QStringLiteral("#C46B80"), QStringLiteral("#9E4765"), QStringLiteral("#FFFFFF"), QStringLiteral("#FCE8EF"), QStringLiteral("#BE657B")),
        makePaletteMap(QStringLiteral("#171015"), QStringLiteral("#100B0F"), QStringLiteral("#6E3D56"), QStringLiteral("#915071"),
                       QStringLiteral("#30242A"), QStringLiteral("#FDF4F7"), QStringLiteral("#B2939F"), QStringLiteral("#E58CA4"),
                       QStringLiteral("#BD687C"), QStringLiteral("#9E4B68"), QStringLiteral("#FFFFFF"), QStringLiteral("#FAE6ED"), QStringLiteral("#CA7288"))
    ));
    privacyThemes_.append(makeThemeMap(
        QStringLiteral("violet_love"), QStringLiteral("Violet"), QStringLiteral("💜"), QStringLiteral("hearts_kawaii"),
        makePaletteMap(QStringLiteral("#F4F0FC"), QStringLiteral("#E7DFF7"), QStringLiteral("#9174CE"), QStringLiteral("#7253B5"),
                       QStringLiteral("#FFFFFF"), QStringLiteral("#1E1533"), QStringLiteral("#6B5D8A"), QStringLiteral("#6B48B8"),
                       QStringLiteral("#8B69CF"), QStringLiteral("#6848AB"), QStringLiteral("#FFFFFF"), QStringLiteral("#EFE8FC"), QStringLiteral("#8160C4")),
        makePaletteMap(QStringLiteral("#13101B"), QStringLiteral("#0D0B13"), QStringLiteral("#533E82"), QStringLiteral("#7255B0"),
                       QStringLiteral("#2B2635"), QStringLiteral("#F7F4FD"), QStringLiteral("#A297BA"), QStringLiteral("#AE8EF0"),
                       QStringLiteral("#8563C9"), QStringLiteral("#6747A8"), QStringLiteral("#FFFFFF"), QStringLiteral("#ECE4FC"), QStringLiteral("#9472D9"))
    ));
    privacyThemes_.append(makeThemeMap(
        QStringLiteral("holiday_warmth"), QStringLiteral("Cozy"), QStringLiteral("🎄"), QStringLiteral("festive_hearth"),
        makePaletteMap(QStringLiteral("#FAF3EC"), QStringLiteral("#F2E4D6"), QStringLiteral("#BC8558"), QStringLiteral("#A6663B"),
                       QStringLiteral("#FFFFFF"), QStringLiteral("#2B1B10"), QStringLiteral("#7A604E"), QStringLiteral("#BA6236"),
                       QStringLiteral("#D68D54"), QStringLiteral("#B85546"), QStringLiteral("#FFFFFF"), QStringLiteral("#FDF0E6"), QStringLiteral("#CC7B4D")),
        makePaletteMap(QStringLiteral("#15120E"), QStringLiteral("#0E0C09"), QStringLiteral("#634D30"), QStringLiteral("#8A683F"),
                       QStringLiteral("#2C2E24"), QStringLiteral("#FAF6F0"), QStringLiteral("#ABA38E"), QStringLiteral("#E8A068"),
                       QStringLiteral("#D18952"), QStringLiteral("#B85748"), QStringLiteral("#FFFFFF"), QStringLiteral("#FBECE2"), QStringLiteral("#DC8C5C"))
    ));
    privacyThemes_.append(makeThemeMap(
        QStringLiteral("arcade_sunset"), QStringLiteral("Arcade"), QStringLiteral("🎮"), QStringLiteral("retro_arcade"),
        makePaletteMap(QStringLiteral("#FFF2EC"), QStringLiteral("#FCE2D6"), QStringLiteral("#C87895"), QStringLiteral("#D96F56"),
                       QStringLiteral("#FFFFFF"), QStringLiteral("#241526"), QStringLiteral("#745B76"), QStringLiteral("#D44C7E"),
                       QStringLiteral("#F59E4B"), QStringLiteral("#D1418A"), QStringLiteral("#FFFFFF"), QStringLiteral("#FFEBF3"), QStringLiteral("#E8766A")),
        makePaletteMap(QStringLiteral("#0E111B"), QStringLiteral("#090B12"), QStringLiteral("#395070"), QStringLiteral("#56769E"),
                       QStringLiteral("#232833"), QStringLiteral("#F8FAFC"), QStringLiteral("#97A0B5"), QStringLiteral("#FF8E6E"),
                       QStringLiteral("#F29B49"), QStringLiteral("#CF428A"), QStringLiteral("#FFFFFF"), QStringLiteral("#FFEAF2"), QStringLiteral("#EC7A6D"))
    ));
    privacyThemes_.append(makeThemeMap(
        QStringLiteral("crimson_telefam"), QStringLiteral("Telefam Red"), QStringLiteral("❤️"), QStringLiteral("telefam_sparkles"),
        makePaletteMap(QStringLiteral("#FDF1F2"), QStringLiteral("#F9DFE2"), QStringLiteral("#D47B84"), QStringLiteral("#C81010"),
                       QStringLiteral("#FFFFFF"), QStringLiteral("#290F12"), QStringLiteral("#7C5357"), QStringLiteral("#C81010"),
                       QStringLiteral("#E62436"), QStringLiteral("#B50C1C"), QStringLiteral("#FFFFFF"), QStringLiteral("#FFE6E9"), QStringLiteral("#D81B2C")),
        makePaletteMap(QStringLiteral("#190D10"), QStringLiteral("#11080A"), QStringLiteral("#6E2B34"), QStringLiteral("#993B47"),
                       QStringLiteral("#2A1E21"), QStringLiteral("#FDF2F4"), QStringLiteral("#B39297"), QStringLiteral("#F87171"),
                       QStringLiteral("#E11D38"), QStringLiteral("#A80C1B"), QStringLiteral("#FFFFFF"), QStringLiteral("#FFE3E7"), QStringLiteral("#E5394D"))
    ));

    privacySettings_ = defaultPrivacySettingsMap();
}

QVariantMap TelefamDesktopController::defaultPrivacySettingsMap() const {
    QVariantMap opts;
    const auto anyoneNobody = makeChoiceList({{QStringLiteral("anyone"), QStringLiteral("Anyone")}, {QStringLiteral("nobody"), QStringLiteral("Nobody")}});
    const auto everyoneNobody = makeChoiceList({{QStringLiteral("everyone"), QStringLiteral("Everyone")}, {QStringLiteral("nobody"), QStringLiteral("Nobody")}});
    const auto themePerms = makeChoiceList({
        {QStringLiteral("default"), QStringLiteral("Default")},
        {QStringLiteral("anyone"), QStringLiteral("Anyone")},
        {QStringLiteral("nobody"), QStringLiteral("Nobody")}
    });
    opts.insert(QStringLiteral("who_can_screenshot"), anyoneNobody);
    opts.insert(QStringLiteral("online_indicators"), anyoneNobody);
    opts.insert(QStringLiteral("typing_indicators"), anyoneNobody);
    opts.insert(QStringLiteral("forward_message"), anyoneNobody);
    opts.insert(QStringLiteral("copy_messages"), everyoneNobody);
    opts.insert(QStringLiteral("save_media"), anyoneNobody);
    opts.insert(QStringLiteral("call_permission"), everyoneNobody);
    opts.insert(QStringLiteral("change_theme_permission"), themePerms);

    QVariantMap m;
    m.insert(QStringLiteral("who_can_screenshot"), QStringLiteral("anyone"));
    m.insert(QStringLiteral("online_indicators"), QStringLiteral("anyone"));
    m.insert(QStringLiteral("typing_indicators"), QStringLiteral("anyone"));
    m.insert(QStringLiteral("read_receipts"), true);
    m.insert(QStringLiteral("forward_message"), QStringLiteral("anyone"));
    m.insert(QStringLiteral("copy_messages"), QStringLiteral("everyone"));
    m.insert(QStringLiteral("save_media"), QStringLiteral("anyone"));
    m.insert(QStringLiteral("message_request"), true);
    m.insert(QStringLiteral("call_permission"), QStringLiteral("everyone"));
    m.insert(QStringLiteral("change_theme_permission"), QStringLiteral("default"));
    m.insert(QStringLiteral("selected_theme_id"), QStringLiteral("classic_home"));
    m.insert(QStringLiteral("available_options"), opts);
    return m;
}

QVariantMap TelefamDesktopController::normalizePrivacySettingsMap(const QVariantMap& raw) const {
    QVariantMap merged = defaultPrivacySettingsMap();
    const QVariantMap defaultOpts = merged.value(QStringLiteral("available_options")).toMap();
    for (auto it = raw.constBegin(); it != raw.constEnd(); ++it) {
        if (it.key() == QStringLiteral("available_options")) {
            QVariantMap incomingOpts = it.value().toMap();
            if (!incomingOpts.isEmpty()) {
                QVariantMap mergedOpts = defaultOpts;
                for (auto oit = incomingOpts.constBegin(); oit != incomingOpts.constEnd(); ++oit) {
                    if (!oit.value().toList().isEmpty()) {
                        mergedOpts.insert(oit.key(), oit.value());
                    }
                }
                merged.insert(QStringLiteral("available_options"), mergedOpts);
            }
        } else if (!it.value().isNull()) {
            merged.insert(it.key(), it.value());
        }
    }
    const QString themeId = merged.value(QStringLiteral("selected_theme_id")).toString().trimmed().toLower();
    if (chatThemeById(themeId).value(QStringLiteral("id")).toString() != themeId) {
        merged.insert(QStringLiteral("selected_theme_id"), QStringLiteral("classic_home"));
    } else {
        merged.insert(QStringLiteral("selected_theme_id"), themeId);
    }
    return merged;
}

void TelefamDesktopController::restorePrivacyCache() {
    if (!engine_) return;
    uint8_t* ptr = nullptr;
    size_t len = 0;
    if (telefam_vault_get(engine_, "privacy_settings_json", &ptr, &len) == TELEFAM_OK && ptr) {
        const auto obj = QJsonDocument::fromJson(
            QByteArray(reinterpret_cast<const char*>(ptr), static_cast<int>(len))
        ).object();
        telefam_free_bytes(ptr, len);
        if (!obj.isEmpty()) {
            privacySettings_ = normalizePrivacySettingsMap(obj.toVariantMap());
            emit privacySettingsChanged();
        }
    }
}

void TelefamDesktopController::persistPrivacyCache() {
    if (!engine_) return;
    const QByteArray bytes = QJsonDocument(QJsonObject::fromVariantMap(privacySettings_)).toJson(QJsonDocument::Compact);
    telefam_vault_put(engine_, "privacy_settings_json",
                      reinterpret_cast<const uint8_t*>(bytes.constData()),
                      static_cast<size_t>(bytes.size()));
}

void TelefamDesktopController::clearPrivacyCache() {
    if (engine_) {
        telefam_vault_delete(engine_, "privacy_settings_json");
    }
    privacySettings_ = defaultPrivacySettingsMap();
    privacySettingsOpen_ = false;
    themeSelectorOpen_ = false;
    emit privacySettingsChanged();
    emit privacyOverlayChanged();
}

QString TelefamDesktopController::activeChatThemeId() const {
    const QString id = privacySettings_.value(QStringLiteral("selected_theme_id")).toString().trimmed().toLower();
    return id.isEmpty() ? QStringLiteral("classic_home") : id;
}

QVariantMap TelefamDesktopController::chatThemeById(const QString& themeId) const {
    const QString norm = themeId.trimmed().toLower();
    for (const auto& item : privacyThemes_) {
        const auto m = item.toMap();
        if (m.value(QStringLiteral("id")).toString() == norm) {
            return m;
        }
    }
    return privacyThemes_.isEmpty() ? QVariantMap{} : privacyThemes_.first().toMap();
}

void TelefamDesktopController::openPrivacySettings() {
    privacySettingsOpen_ = true;
    emit privacyOverlayChanged();
    refreshPrivacySettings();
}

void TelefamDesktopController::closePrivacySettings() {
    if (privacySettingsOpen_) {
        privacySettingsOpen_ = false;
        emit privacyOverlayChanged();
    }
}

void TelefamDesktopController::openThemeSelector() {
    themeSelectorOpen_ = true;
    emit privacyOverlayChanged();
}

void TelefamDesktopController::closeThemeSelector() {
    if (themeSelectorOpen_) {
        themeSelectorOpen_ = false;
        emit privacyOverlayChanged();
    }
}

void TelefamDesktopController::refreshPrivacySettings() {
    if (accessToken_.isEmpty() || isOffline_) return;
    getJson(QStringLiteral("/v1/privacy/settings"), [this](int status, const QByteArray& raw) {
        if (status >= 200 && status < 300) {
            const auto obj = QJsonDocument::fromJson(raw).object();
            if (!obj.isEmpty()) {
                privacySettings_ = normalizePrivacySettingsMap(obj.toVariantMap());
                persistPrivacyCache();
                emit privacySettingsChanged();
            }
        }
    });
}

void TelefamDesktopController::updatePrivacySetting(const QString& key, const QVariant& value) {
    if (accessToken_.isEmpty()) {
        showToast(QStringLiteral("Please sign in first"));
        return;
    }
    if (isOffline_) {
        showToast(QStringLiteral("No connection — privacy changes require network"));
        return;
    }
    const QVariantMap previous = privacySettings_;
    QVariantMap optimistic = privacySettings_;
    optimistic.insert(key, value);
    privacySettings_ = normalizePrivacySettingsMap(optimistic);
    persistPrivacyCache();
    emit privacySettingsChanged();

    QJsonObject payload;
    if (value.typeId() == QMetaType::Bool) {
        payload.insert(key, value.toBool());
    } else {
        payload.insert(key, value.toString());
    }
    const QByteArray bytes = QJsonDocument(payload).toJson(QJsonDocument::Compact);

    sendCustomJson(QByteArrayLiteral("PUT"), QStringLiteral("/v1/privacy/settings"), bytes, true,
                   [this, previous, key](int status, const QByteArray& raw) {
        if (status >= 200 && status < 300) {
            const auto obj = QJsonDocument::fromJson(raw).object();
            if (!obj.isEmpty()) {
                privacySettings_ = normalizePrivacySettingsMap(obj.toVariantMap());
                persistPrivacyCache();
                emit privacySettingsChanged();
            }
            if (key == QStringLiteral("selected_theme_id")) {
                showToast(QStringLiteral("Theme updated"));
            }
        } else {
            privacySettings_ = previous;
            persistPrivacyCache();
            emit privacySettingsChanged();
            const QString err = QJsonDocument::fromJson(raw).object().value(QStringLiteral("error")).toString();
            showToast(err.isEmpty() ? QStringLiteral("Could not update privacy setting") : err);
        }
    });
}

void TelefamDesktopController::selectChatTheme(const QString& themeId) {
    const QString norm = chatThemeById(themeId).value(QStringLiteral("id")).toString();
    updatePrivacySetting(QStringLiteral("selected_theme_id"), norm);
}
