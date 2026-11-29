#include "TelefamDesktopController.hpp"

#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QStandardPaths>
#include <QUrlQuery>
#include <algorithm>

void TelefamDesktopController::initOtherProfileSubsystem() {
    const QString appDir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    otherCacheRootDir_ = appDir + QStringLiteral("/other_profile_cache");
    QDir().mkpath(otherCacheRootDir_);
}

void TelefamDesktopController::restoreOtherProfileCache() {
    if (!engine_) return;
    uint8_t* ptr = nullptr;
    size_t len = 0;
    if (telefam_vault_get(engine_, "viewer_nicknames_json", &ptr, &len) == TELEFAM_OK && ptr) {
        const auto obj = QJsonDocument::fromJson(
            QByteArray(reinterpret_cast<const char*>(ptr), static_cast<int>(len))
        ).object();
        telefam_free_bytes(ptr, len);
        viewerNicknames_ = obj.toVariantMap();
        emit viewerNicknamesChanged();
        rebuildFilteredContacts();
    }
}

void TelefamDesktopController::clearOtherProfileCache() {
    if (engine_) {
        telefam_vault_delete(engine_, "viewer_nicknames_json");
    }
    if (!otherCacheRootDir_.isEmpty()) {
        QDir(otherCacheRootDir_).removeRecursively();
        QDir().mkpath(otherCacheRootDir_);
    }
    viewerNicknames_.clear();
    otherProfileStack_.clear();
    otherReportOpen_ = false;
    otherReportTargetUserId_.clear();
    otherReportTargetLabel_.clear();
    otherReportStep_ = 1;
    otherReportCategory_.clear();
    otherReportSubReason_.clear();
    otherReportDetails_.clear();
    otherReportSubmitting_ = false;
    otherReportError_.clear();
    emit viewerNicknamesChanged();
    emit otherProfileChanged();
    emit otherConnectionsChanged();
    emit otherReportChanged();
}

void TelefamDesktopController::persistViewerNicknames() {
    if (!engine_) return;
    const QByteArray bytes = QJsonDocument(QJsonObject::fromVariantMap(viewerNicknames_)).toJson(QJsonDocument::Compact);
    telefam_vault_put(engine_, "viewer_nicknames_json",
                      reinterpret_cast<const uint8_t*>(bytes.constData()),
                      static_cast<size_t>(bytes.size()));
}

void TelefamDesktopController::refreshViewerNicknames() {
    if (accessToken_.isEmpty() || isOffline_) return;
    getJson(QStringLiteral("/v1/profile/nicknames"), [this](int status, const QByteArray& raw) {
        if (status >= 200 && status < 300) {
            const auto obj = QJsonDocument::fromJson(raw).object().value("nicknames").toObject();
            viewerNicknames_ = obj.toVariantMap();
            persistViewerNicknames();
            emit viewerNicknamesChanged();
            rebuildFilteredContacts();
            emit otherProfileChanged();
        }
    });
}

QString TelefamDesktopController::displayNameForUser(const QString& userId, const QString& fallback) const {
    const QString nick = viewerNicknames_.value(userId).toString().trimmed();
    return nick.isEmpty() ? fallback : nick;
}

QVariantMap TelefamDesktopController::otherProfile() const {
    return otherProfileStack_.isEmpty() ? QVariantMap{} : otherProfileStack_.last().profile;
}

QString TelefamDesktopController::otherActiveCategory() const {
    return otherProfileStack_.isEmpty() ? QStringLiteral("posts") : otherProfileStack_.last().activeCategory;
}

QVariantList TelefamDesktopController::otherActiveItems() const {
    if (otherProfileStack_.isEmpty()) return {};
    const auto& top = otherProfileStack_.last();
    return top.itemsByCategory.value(top.activeCategory);
}

bool TelefamDesktopController::otherProfileLoading() const {
    return !otherProfileStack_.isEmpty() && otherProfileStack_.last().profileLoading;
}

bool TelefamDesktopController::otherItemsLoading() const {
    return !otherProfileStack_.isEmpty() && otherProfileStack_.last().itemsLoading;
}

bool TelefamDesktopController::otherRefreshing() const {
    return !otherProfileStack_.isEmpty() && otherProfileStack_.last().refreshing;
}

bool TelefamDesktopController::otherUpdatingFollow() const {
    return !otherProfileStack_.isEmpty() && otherProfileStack_.last().updatingFollow;
}

bool TelefamDesktopController::otherUpdatingSafety() const {
    return !otherProfileStack_.isEmpty() && otherProfileStack_.last().updatingSafety;
}

QString TelefamDesktopController::otherLocalAvatarUrl() const {
    if (otherProfileStack_.isEmpty()) return QString();
    const auto& top = otherProfileStack_.last();
    if (top.profile.value("is_blocked").toBool() || top.profile.value("is_blocked_by").toBool()) {
        return QString();
    }
    if (!top.localAvatarUrl.isEmpty()) return top.localAvatarUrl;
    return resolveMediaUrl(top.profile.value("avatar_url").toString());
}

QVariantList TelefamDesktopController::otherBackgroundSlides() const {
    QVariantList out;
    if (otherProfileStack_.isEmpty()) return out;
    const auto& top = otherProfileStack_.last();
    if (top.profile.value("is_blocked").toBool() || top.profile.value("is_blocked_by").toBool()) {
        return out;
    }
    QString safeId = top.userId;
    safeId.replace(QLatin1Char('/'), QLatin1Char('_')).replace(QStringLiteral(".."), QStringLiteral("_"));
    const QString userDir = otherCacheRootDir_ + QStringLiteral("/u_") + safeId;

    const auto bgs = top.profile.value("background_photos").toList();
    const int n = std::max(static_cast<int>(top.localBackgroundUrls.size()), static_cast<int>(bgs.size()));
    for (int i = 0; i < n && i < 5; ++i) {
        QVariantMap slide;
        const QVariantMap remoteMap = i < bgs.size() ? bgs[i].toMap() : QVariantMap{};
        const QString bgId = remoteMap.value("id").toString();
        const QString remoteUrl = resolveMediaUrl(remoteMap.value("url").toString());
        const QString localFile = userDir + QStringLiteral("/bg_%1.jpg").arg(bgId);
        QString urlToUse;
        if (!bgId.isEmpty() && QFile::exists(localFile)) {
            urlToUse = QUrl::fromLocalFile(localFile).toString();
        } else if (i < top.localBackgroundUrls.size()) {
            urlToUse = top.localBackgroundUrls[i];
        } else {
            urlToUse = remoteUrl;
        }
        if (!urlToUse.isEmpty()) {
            slide.insert("id", bgId);
            slide.insert("url", urlToUse);
            out.append(slide);
        }
    }
    return out;
}

QString TelefamDesktopController::otherErrorMessage() const {
    return otherProfileStack_.isEmpty() ? QString() : otherProfileStack_.last().errorMessage;
}

QVariantMap TelefamDesktopController::otherActiveViewerItem() const {
    return otherProfileStack_.isEmpty() ? QVariantMap{} : otherProfileStack_.last().activeViewerItem;
}

QString TelefamDesktopController::otherConnectionsMode() const {
    return otherProfileStack_.isEmpty() ? QString() : otherProfileStack_.last().connectionsMode;
}

QVariantList TelefamDesktopController::otherConnectionsUsers() const {
    return otherProfileStack_.isEmpty() ? QVariantList{} : otherProfileStack_.last().connectionsUsers;
}

bool TelefamDesktopController::otherConnectionsLoading() const {
    return !otherProfileStack_.isEmpty() && otherProfileStack_.last().connectionsLoading;
}

static QString safeOtherDir(const QString& root, const QString& userId) {
    QString safe = userId;
    safe.replace(QLatin1Char('/'), QLatin1Char('_')).replace(QStringLiteral(".."), QStringLiteral("_"));
    const QString dir = root + QStringLiteral("/u_") + safe;
    QDir().mkpath(dir);
    return dir;
}

void TelefamDesktopController::openUserProfile(const QString& userId) {
    const QString trimmed = userId.trimmed();
    if (trimmed.isEmpty()) return;

    // Self-profile routing -> Owner Profile tab
    if (trimmed == userId_ || trimmed == myProfile_.value("user_id").toString()) {
        closeModalFeedPlayer();
        closeHashtagDiscovery();
        closeAudioDiscovery();
        closeFeedSearch();
        closeOwnerConnections();
        otherProfileStack_.clear();
        emit otherProfileChanged();
        emit otherConnectionsChanged();
        selectTab(3);
        return;
    }

    // Dismiss overlapping modals while keeping Feed Search intact if opened from Search
    closeModalFeedPlayer();
    closeHashtagDiscovery();
    closeAudioDiscovery();
    closeOwnerConnections();

    if (!otherProfileStack_.isEmpty()) {
        otherProfileStack_.last().connectionsMode.clear();
        emit otherConnectionsChanged();
    }

    if (!otherProfileStack_.isEmpty() && otherProfileStack_.last().userId == trimmed) {
        refreshOtherProfile(false);
        return;
    }

    OtherProfileStackEntry entry;
    entry.userId = trimmed;
    const QString userDir = safeOtherDir(otherCacheRootDir_, trimmed);

    // Load locally cached profile JSON if present
    {
        QFile pf(userDir + QStringLiteral("/profile.json"));
        if (pf.open(QIODevice::ReadOnly)) {
            const auto obj = QJsonDocument::fromJson(pf.readAll()).object();
            if (!obj.isEmpty()) {
                entry.profile = obj.toVariantMap();
                entry.profileLoading = false;
            }
            pf.close();
        }
    }
    if (entry.profile.isEmpty()) {
        for (const auto& c : cachedContacts_) {
            const auto cm = c.toMap();
            if (cm.value("user_id").toString() == trimmed) {
                QVariantMap seed;
                seed.insert("user_id", trimmed);
                seed.insert("full_name", cm.value("full_name").toString());
                seed.insert("nickname", viewerNicknames_.value(trimmed).toString());
                seed.insert("username", cm.value("username").toString());
                seed.insert("location", cm.value("location").toString());
                seed.insert("avatar_fingerprint_hash", cm.value("avatar_fingerprint_hash").toString());
                seed.insert("avatar_url", cm.value("avatar_url").toString());
                seed.insert("is_following", cm.value("is_following").toBool());
                seed.insert("follows_me", cm.value("follows_me").toBool());
                seed.insert("relationship", cm.value("relationship").toString());
                entry.profile = seed;
                break;
            }
        }
    }

    const QString avPath = userDir + QStringLiteral("/avatar.jpg");
    if (QFile::exists(avPath)) {
        entry.localAvatarUrl = QUrl::fromLocalFile(avPath).toString();
    }

    const QStringList tabs = {QStringLiteral("posts"), QStringLiteral("reposts")};
    for (const auto& t : tabs) {
        QFile tf(userDir + QStringLiteral("/items_%1.json").arg(t));
        if (tf.open(QIODevice::ReadOnly)) {
            const auto arr = QJsonDocument::fromJson(tf.readAll()).array();
            QVariantList items;
            for (const auto& v : arr) items.append(v.toObject().toVariantMap());
            entry.itemsByCategory.insert(t, items);
            tf.close();
        }
    }

    otherProfileStack_.append(entry);
    emit otherProfileChanged();
    emit otherConnectionsChanged();

    loadOtherProfileRemote(trimmed, false);
}

void TelefamDesktopController::closeTopOtherProfile() {
    if (otherProfileStack_.isEmpty()) return;
    otherProfileStack_.removeLast();
    emit otherProfileChanged();
    emit otherConnectionsChanged();
}

void TelefamDesktopController::closeAllOtherProfiles() {
    if (otherProfileStack_.isEmpty()) return;
    otherProfileStack_.clear();
    emit otherProfileChanged();
    emit otherConnectionsChanged();
}

void TelefamDesktopController::refreshOtherProfile(bool isPullGesture) {
    if (otherProfileStack_.isEmpty()) return;
    loadOtherProfileRemote(otherProfileStack_.last().userId, isPullGesture);
}

void TelefamDesktopController::loadOtherProfileRemote(const QString& userId, bool isPullGesture) {
    if (accessToken_.isEmpty() || isOffline_) {
        for (int i = otherProfileStack_.size() - 1; i >= 0; --i) {
            if (otherProfileStack_[i].userId == userId) {
                otherProfileStack_[i].profileLoading = false;
                otherProfileStack_[i].refreshing = false;
                break;
            }
        }
        emit otherProfileChanged();
        return;
    }

    if (isPullGesture) {
        for (int i = otherProfileStack_.size() - 1; i >= 0; --i) {
            if (otherProfileStack_[i].userId == userId) {
                otherProfileStack_[i].refreshing = true;
                break;
            }
        }
        emit otherProfileChanged();
    }

    const QString path = QStringLiteral("/v1/users/") + QString::fromLatin1(QUrl::toPercentEncoding(userId)) + QStringLiteral("/profile");
    getJson(path, [this, userId, isPullGesture](int status, const QByteArray& raw) {
        int idx = -1;
        for (int i = otherProfileStack_.size() - 1; i >= 0; --i) {
            if (otherProfileStack_[i].userId == userId) {
                idx = i;
                break;
            }
        }
        if (idx < 0) return;

        otherProfileStack_[idx].profileLoading = false;
        if (isPullGesture) otherProfileStack_[idx].refreshing = false;

        if (status >= 200 && status < 300) {
            const auto obj = QJsonDocument::fromJson(raw).object();
            otherProfileStack_[idx].profile = obj.toVariantMap();
            otherProfileStack_[idx].errorMessage.clear();

            const QString nick = obj.value("nickname").toString().trimmed();
            if (nick.isEmpty()) viewerNicknames_.remove(userId);
            else viewerNicknames_.insert(userId, nick);
            persistViewerNicknames();
            emit viewerNicknamesChanged();
            rebuildFilteredContacts();

            const QString userDir = safeOtherDir(otherCacheRootDir_, userId);
            QFile pf(userDir + QStringLiteral("/profile.json"));
            if (pf.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
                pf.write(QJsonDocument(obj).toJson(QJsonDocument::Compact));
                pf.close();
            }

            cacheOtherUserMedia(userId, obj);
            loadOtherProfileItemsInternal(userId, otherProfileStack_[idx].activeCategory);
        } else {
            if (otherProfileStack_[idx].profile.isEmpty()) {
                char safeBuf[160]{};
                telefam_sanitize_error(status, nullptr, safeBuf, sizeof(safeBuf));
                otherProfileStack_[idx].errorMessage = QString::fromUtf8(safeBuf);
            }
        }
        emit otherProfileChanged();
    });
}

void TelefamDesktopController::cacheOtherUserMedia(const QString& userId, const QJsonObject& profileObj) {
    if (accessToken_.isEmpty() || isOffline_) return;
    const QString userDir = safeOtherDir(otherCacheRootDir_, userId);

    const QString avHash = profileObj.value("avatar_fingerprint_hash").toString();
    const QString avUrl = profileObj.value("avatar_url").toString();
    const QString avFile = userDir + QStringLiteral("/avatar.jpg");
    const QString avHashFile = userDir + QStringLiteral("/avatar.hash");
    QString existingHash;
    {
        QFile hf(avHashFile);
        if (hf.open(QIODevice::ReadOnly)) {
            existingHash = QString::fromUtf8(hf.readAll());
            hf.close();
        }
    }
    if (!avUrl.isEmpty() && (!QFile::exists(avFile) || existingHash != avHash)) {
        QNetworkRequest req(QUrl(resolveMediaUrl(avUrl)));
        req.setTransferTimeout(15000);
        req.setRawHeader("Authorization", QByteArray("Bearer ") + accessToken_.toUtf8());
        auto* reply = nam_.get(req);
        connect(reply, &QNetworkReply::finished, this, [this, reply, userId, avFile, avHashFile, avHash]() {
            const int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
            const QByteArray data = reply->readAll();
            reply->deleteLater();
            if (status >= 200 && status < 300 && !data.isEmpty()) {
                QFile f(avFile);
                if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
                    f.write(data);
                    f.close();
                }
                QFile hf(avHashFile);
                if (hf.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
                    hf.write(avHash.toUtf8());
                    hf.close();
                }
                for (int i = otherProfileStack_.size() - 1; i >= 0; --i) {
                    if (otherProfileStack_[i].userId == userId) {
                        otherProfileStack_[i].localAvatarUrl = QUrl::fromLocalFile(avFile).toString();
                        break;
                    }
                }
                emit otherProfileChanged();
            }
        });
    }

    const auto bgs = profileObj.value("background_photos").toArray();
    QStringList urls;
    const int limit = std::min<int>(5, static_cast<int>(bgs.size()));
    for (int i = 0; i < limit; ++i) {
        const auto obj = bgs[i].toObject();
        const QString bgId = obj.value("id").toString();
        if (bgId.isEmpty()) continue;
        const QString dest = userDir + QStringLiteral("/bg_%1.jpg").arg(bgId);
        if (QFile::exists(dest)) {
            urls.append(QUrl::fromLocalFile(dest).toString());
        } else {
            const QString remote = obj.value("url").toString();
            if (remote.isEmpty()) continue;
            QNetworkRequest req(QUrl(resolveMediaUrl(remote)));
            req.setTransferTimeout(15000);
            req.setRawHeader("Authorization", QByteArray("Bearer ") + accessToken_.toUtf8());
            auto* reply = nam_.get(req);
            connect(reply, &QNetworkReply::finished, this, [this, reply, userId, dest]() {
                const int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
                const QByteArray data = reply->readAll();
                reply->deleteLater();
                if (status >= 200 && status < 300 && !data.isEmpty()) {
                    QFile f(dest);
                    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
                        f.write(data);
                        f.close();
                    }
                    for (int i = otherProfileStack_.size() - 1; i >= 0; --i) {
                        if (otherProfileStack_[i].userId == userId) {
                            const QString url = QUrl::fromLocalFile(dest).toString();
                            if (!otherProfileStack_[i].localBackgroundUrls.contains(url)) {
                                otherProfileStack_[i].localBackgroundUrls.append(url);
                            }
                            break;
                        }
                    }
                    emit otherProfileChanged();
                }
            });
        }
    }
    for (int i = otherProfileStack_.size() - 1; i >= 0; --i) {
        if (otherProfileStack_[i].userId == userId) {
            otherProfileStack_[i].localBackgroundUrls = urls;
            break;
        }
    }
    emit otherProfileChanged();
}

void TelefamDesktopController::selectOtherCategory(const QString& category) {
    if (otherProfileStack_.isEmpty()) return;
    const QString norm = category.trimmed().toLower();
    if (norm.isEmpty()) return;
    auto& top = otherProfileStack_.last();
    if (top.activeCategory != norm) {
        top.activeCategory = norm;
        emit otherProfileChanged();
    }
    loadOtherProfileItemsInternal(top.userId, norm);
}

void TelefamDesktopController::loadOtherProfileItemsInternal(const QString& userId, const QString& tab) {
    if (accessToken_.isEmpty() || isOffline_) return;
    for (int i = otherProfileStack_.size() - 1; i >= 0; --i) {
        if (otherProfileStack_[i].userId == userId) {
            otherProfileStack_[i].itemsLoading = true;
            break;
        }
    }
    emit otherProfileChanged();

    QUrlQuery q;
    q.addQueryItem(QStringLiteral("tab"), tab);
    q.addQueryItem(QStringLiteral("cursor"), QString());
    q.addQueryItem(QStringLiteral("limit"), QStringLiteral("24"));
    const QString path = QStringLiteral("/v1/users/") + QString::fromLatin1(QUrl::toPercentEncoding(userId)) +
                         QStringLiteral("/items?") + q.toString(QUrl::FullyEncoded);
    getJson(path, [this, userId, tab](int status, const QByteArray& raw) {
        int idx = -1;
        for (int i = otherProfileStack_.size() - 1; i >= 0; --i) {
            if (otherProfileStack_[i].userId == userId) {
                idx = i;
                break;
            }
        }
        if (idx < 0) return;

        otherProfileStack_[idx].itemsLoading = false;
        if (status >= 200 && status < 300) {
            const auto arr = QJsonDocument::fromJson(raw).object().value("items").toArray();
            QVariantList items;
            QJsonArray normalizedArr;
            for (const auto& v : arr) {
                QVariantMap m = v.toObject().toVariantMap();
                if (m.value("post_type").toString().isEmpty() && !m.value("media_type").toString().isEmpty()) {
                    m.insert("post_type", m.value("media_type").toString());
                }
                const QString thumb = resolveMediaUrl(m.value("thumbnail_url").toString());
                m.insert("resolved_thumbnail_url", thumb);
                QStringList resolvedUrls;
                QStringList rawUrls = m.value("photo_urls").toStringList();
                if (rawUrls.isEmpty()) rawUrls = m.value("media_urls").toStringList();
                for (const auto& mu : rawUrls) {
                    resolvedUrls.append(resolveMediaUrl(mu));
                }
                m.insert("resolved_media_urls", resolvedUrls);
                items.append(m);
                normalizedArr.append(QJsonObject::fromVariantMap(m));
            }
            otherProfileStack_[idx].itemsByCategory.insert(tab, items);

            const QString userDir = safeOtherDir(otherCacheRootDir_, userId);
            QFile tf(userDir + QStringLiteral("/items_%1.json").arg(tab));
            if (tf.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
                tf.write(QJsonDocument(normalizedArr).toJson(QJsonDocument::Compact));
                tf.close();
            }
        }
        emit otherProfileChanged();
    });
}

void TelefamDesktopController::toggleOtherFollow() {
    if (otherProfileStack_.isEmpty()) return;
    auto& top = otherProfileStack_.last();
    if (top.profile.value("is_blocked").toBool()) {
        toggleOtherBlock();
        return;
    }
    if (isOffline_ || accessToken_.isEmpty()) {
        showToast(QStringLiteral("No internet"));
        return;
    }

    const QString uid = top.userId;
    const QVariantMap prevProfile = top.profile;
    const bool prevFollowing = prevProfile.value("is_following").toBool();
    const bool followsMe = prevProfile.value("follows_me").toBool();
    const bool nextFollowing = !prevFollowing;
    QString rel = QStringLiteral("follow");
    if (nextFollowing && followsMe) rel = QStringLiteral("friends");
    else if (nextFollowing) rel = QStringLiteral("following");
    else if (followsMe) rel = QStringLiteral("follow_back");

    top.profile.insert("is_following", nextFollowing);
    top.profile.insert("relationship", rel);
    const qint64 curFollowers = prevProfile.value("followers_count").toLongLong();
    top.profile.insert("followers_count", std::max<qint64>(0, curFollowers + (nextFollowing ? 1 : -1)));
    top.updatingFollow = true;
    emit otherProfileChanged();

    mutateCreatorFollowingEverywhere(uid, nextFollowing);

    const QByteArray verb = nextFollowing ? QByteArray("POST") : QByteArray("DELETE");
    sendCustomJson(verb, QStringLiteral("/v1/contacts/") + uid + QStringLiteral("/follow"), QByteArray(), true,
                   [this, uid, prevProfile, prevFollowing](int status, const QByteArray& raw) {
        int idx = -1;
        for (int i = otherProfileStack_.size() - 1; i >= 0; --i) {
            if (otherProfileStack_[i].userId == uid) {
                idx = i;
                break;
            }
        }
        if (idx >= 0) otherProfileStack_[idx].updatingFollow = false;

        if (status >= 200 && status < 300) {
            const auto obj = QJsonDocument::fromJson(raw).object();
            if (idx >= 0) {
                otherProfileStack_[idx].profile.insert("is_following", obj.value("is_following").toBool());
                otherProfileStack_[idx].profile.insert("relationship", obj.value("relationship").toString());
            }
            refreshMyProfile();
            refreshContacts(true);
        } else {
            if (idx >= 0) otherProfileStack_[idx].profile = prevProfile;
            mutateCreatorFollowingEverywhere(uid, prevFollowing);
            showToast(QStringLiteral("Could not update follow status"));
        }
        emit otherProfileChanged();
    });
}

void TelefamDesktopController::openOtherConnections(const QString& mode) {
    if (otherProfileStack_.isEmpty()) return;
    auto& top = otherProfileStack_.last();
    const QString uid = top.userId;
    top.connectionsMode = mode;
    top.connectionsUsers.clear();
    top.connectionsLoading = true;
    emit otherConnectionsChanged();

    if (isOffline_ || accessToken_.isEmpty()) {
        top.connectionsLoading = false;
        emit otherConnectionsChanged();
        return;
    }

    QUrlQuery q;
    q.addQueryItem(QStringLiteral("kind"), mode);
    const QString path = QStringLiteral("/v1/users/") + QString::fromLatin1(QUrl::toPercentEncoding(uid)) +
                         QStringLiteral("/connections?") + q.toString(QUrl::FullyEncoded);
    getJson(path, [this, uid](int status, const QByteArray& raw) {
        int idx = -1;
        for (int i = otherProfileStack_.size() - 1; i >= 0; --i) {
            if (otherProfileStack_[i].userId == uid) {
                idx = i;
                break;
            }
        }
        if (idx < 0) return;
        otherProfileStack_[idx].connectionsLoading = false;
        if (status >= 200 && status < 300) {
            const auto arr = QJsonDocument::fromJson(raw).object().value("contacts").toArray();
            QVariantList list;
            for (const auto& v : arr) list.append(v.toObject().toVariantMap());
            otherProfileStack_[idx].connectionsUsers = list;
        }
        emit otherConnectionsChanged();
    });
}

void TelefamDesktopController::closeOtherConnections() {
    if (otherProfileStack_.isEmpty()) return;
    otherProfileStack_.last().connectionsMode.clear();
    emit otherConnectionsChanged();
}

void TelefamDesktopController::toggleOtherConnectionFollow(const QString& targetUserId) {
    if (otherProfileStack_.isEmpty()) return;
    toggleFollow(targetUserId);
    auto& users = otherProfileStack_.last().connectionsUsers;
    for (int i = 0; i < users.size(); ++i) {
        QVariantMap m = users[i].toMap();
        if (m.value("user_id").toString() == targetUserId) {
            const bool next = !m.value("is_following").toBool();
            const bool followsMe = m.value("follows_me").toBool();
            m.insert("is_following", next);
            QString rel = QStringLiteral("follow");
            if (next && followsMe) rel = QStringLiteral("friends");
            else if (next) rel = QStringLiteral("following");
            else if (followsMe) rel = QStringLiteral("follow_back");
            m.insert("relationship", rel);
            users[i] = m;
            break;
        }
    }
    emit otherConnectionsChanged();
}

void TelefamDesktopController::setOtherUserNickname(const QString& nickname) {
    if (otherProfileStack_.isEmpty()) return;
    if (isOffline_ || accessToken_.isEmpty()) {
        showToast(QStringLiteral("No internet"));
        return;
    }
    const QString uid = otherProfileStack_.last().userId;
    const QString cleaned = nickname.trimmed().left(50);
    const QString path = QStringLiteral("/v1/users/") + QString::fromLatin1(QUrl::toPercentEncoding(uid)) + QStringLiteral("/nickname");

    if (cleaned.isEmpty()) {
        sendCustomJson("DELETE", path, QByteArray(), true, [this, uid](int status, const QByteArray&) {
            if (status >= 200 && status < 300) {
                viewerNicknames_.remove(uid);
                persistViewerNicknames();
                emit viewerNicknamesChanged();
                rebuildFilteredContacts();
                for (int i = otherProfileStack_.size() - 1; i >= 0; --i) {
                    if (otherProfileStack_[i].userId == uid) {
                        otherProfileStack_[i].profile.insert("nickname", QString());
                        break;
                    }
                }
                emit otherProfileChanged();
                showToast(QStringLiteral("Nickname removed"));
            } else {
                showToast(QStringLiteral("Could not update nickname"));
            }
        });
    } else {
        const QByteArray payload = QJsonDocument(QJsonObject{{"nickname", cleaned}}).toJson(QJsonDocument::Compact);
        sendCustomJson("PUT", path, payload, true, [this, uid, cleaned](int status, const QByteArray& raw) {
            if (status >= 200 && status < 300) {
                const QString saved = QJsonDocument::fromJson(raw).object().value("nickname").toString(cleaned);
                viewerNicknames_.insert(uid, saved);
                persistViewerNicknames();
                emit viewerNicknamesChanged();
                rebuildFilteredContacts();
                for (int i = otherProfileStack_.size() - 1; i >= 0; --i) {
                    if (otherProfileStack_[i].userId == uid) {
                        otherProfileStack_[i].profile.insert("nickname", saved);
                        break;
                    }
                }
                emit otherProfileChanged();
                showToast(QStringLiteral("Nickname saved"));
            } else {
                showToast(QStringLiteral("Could not save nickname"));
            }
        });
    }
}

void TelefamDesktopController::toggleOtherBlock() {
    if (otherProfileStack_.isEmpty()) return;
    if (isOffline_ || accessToken_.isEmpty()) {
        showToast(QStringLiteral("No internet"));
        return;
    }
    auto& top = otherProfileStack_.last();
    const QString uid = top.userId;
    const bool nextBlocked = !top.profile.value("is_blocked").toBool();
    top.updatingSafety = true;
    emit otherProfileChanged();

    const QByteArray verb = nextBlocked ? QByteArray("POST") : QByteArray("DELETE");
    const QString path = QStringLiteral("/v1/users/") + QString::fromLatin1(QUrl::toPercentEncoding(uid)) + QStringLiteral("/block");
    sendCustomJson(verb, path, QByteArray(), true, [this, uid, nextBlocked](int status, const QByteArray&) {
        for (int i = otherProfileStack_.size() - 1; i >= 0; --i) {
            if (otherProfileStack_[i].userId == uid) {
                otherProfileStack_[i].updatingSafety = false;
                break;
            }
        }
        if (status >= 200 && status < 300) {
            if (nextBlocked) removeCreatorVideosEverywhere(uid);
            showToast(nextBlocked ? QStringLiteral("User blocked") : QStringLiteral("User unblocked"));
            loadOtherProfileRemote(uid, false);
        } else {
            showToast(QStringLiteral("Could not update block status"));
        }
        emit otherProfileChanged();
    });
}

void TelefamDesktopController::toggleOtherMute() {
    if (otherProfileStack_.isEmpty()) return;
    if (isOffline_ || accessToken_.isEmpty()) {
        showToast(QStringLiteral("No internet"));
        return;
    }
    auto& top = otherProfileStack_.last();
    const QString uid = top.userId;
    const bool nextMuted = !top.profile.value("is_muted").toBool();
    top.updatingSafety = true;
    emit otherProfileChanged();

    const QByteArray verb = nextMuted ? QByteArray("POST") : QByteArray("DELETE");
    const QString path = QStringLiteral("/v1/users/") + QString::fromLatin1(QUrl::toPercentEncoding(uid)) + QStringLiteral("/mute");
    sendCustomJson(verb, path, QByteArray(), true, [this, uid, nextMuted](int status, const QByteArray&) {
        for (int i = otherProfileStack_.size() - 1; i >= 0; --i) {
            if (otherProfileStack_[i].userId == uid) {
                otherProfileStack_[i].updatingSafety = false;
                if (status >= 200 && status < 300) {
                    otherProfileStack_[i].profile.insert("is_muted", nextMuted);
                }
                break;
            }
        }
        if (status >= 200 && status < 300) {
            showToast(nextMuted ? QStringLiteral("User muted") : QStringLiteral("User unmuted"));
        } else {
            showToast(QStringLiteral("Could not update mute status"));
        }
        emit otherProfileChanged();
    });
}

void TelefamDesktopController::openOtherReport() {
    if (otherProfileStack_.isEmpty()) return;
    const auto& top = otherProfileStack_.last();
    const QString uid = top.userId;
    const QString fullName = top.profile.value("full_name").toString();
    const QString username = top.profile.value("username").toString();
    const QString shown = displayNameForUser(uid, fullName.isEmpty() ? QStringLiteral("@") + username : fullName);

    otherReportOpen_ = true;
    otherReportTargetUserId_ = uid;
    otherReportTargetLabel_ = shown;
    otherReportStep_ = 1;
    otherReportCategory_.clear();
    otherReportSubReason_.clear();
    otherReportDetails_.clear();
    otherReportSubmitting_ = false;
    otherReportError_.clear();
    emit otherReportChanged();
}

void TelefamDesktopController::selectOtherReportCategory(const QString& category) {
    otherReportCategory_ = category;
    otherReportError_.clear();
    otherReportStep_ = 2;
    emit otherReportChanged();
}

void TelefamDesktopController::selectOtherReportSubReason(const QString& subReason) {
    otherReportSubReason_ = subReason;
    emit otherReportChanged();
}

void TelefamDesktopController::setOtherReportDetails(const QString& details) {
    otherReportDetails_ = details;
    emit otherReportChanged();
}

void TelefamDesktopController::backOtherReportStep() {
    if (otherReportStep_ == 2) {
        otherReportStep_ = 1;
        otherReportError_.clear();
        emit otherReportChanged();
    } else {
        closeOtherReport();
    }
}

void TelefamDesktopController::submitOtherReport() {
    if (otherReportTargetUserId_.isEmpty() || otherReportCategory_.isEmpty()) return;
    if (isOffline_ || accessToken_.isEmpty()) {
        otherReportError_ = QStringLiteral("Internet connection required to submit a report.");
        emit otherReportChanged();
        return;
    }
    otherReportSubmitting_ = true;
    otherReportError_.clear();
    emit otherReportChanged();

    const QString path = QStringLiteral("/v1/users/") + QString::fromLatin1(QUrl::toPercentEncoding(otherReportTargetUserId_)) + QStringLiteral("/report");
    const QJsonObject body{
        {"category", otherReportCategory_},
        {"sub_reason", otherReportSubReason_},
        {"details", otherReportDetails_.trimmed().left(500)}
    };
    postJson(path, body, true, [this](int status, const QByteArray&) {
        otherReportSubmitting_ = false;
        if (status >= 200 && status < 300) {
            otherReportStep_ = 3;
        } else {
            char safeBuf[160]{};
            telefam_sanitize_error(status, nullptr, safeBuf, sizeof(safeBuf));
            otherReportError_ = QString::fromUtf8(safeBuf);
        }
        emit otherReportChanged();
    });
}

void TelefamDesktopController::closeOtherReport() {
    otherReportOpen_ = false;
    emit otherReportChanged();
}

void TelefamDesktopController::openOtherGridItem(const QVariantMap& item) {
    if (otherProfileStack_.isEmpty()) return;
    auto& top = otherProfileStack_.last();
    const QVariantMap vid = item.value("video").toMap();
    if (!vid.isEmpty() && !vid.value("video_id").toString().isEmpty()) {
        const auto all = otherActiveItems();
        QVariantList vids;
        int targetIdx = 0;
        for (const auto& entry : all) {
            const QVariantMap em = entry.toMap();
            const QVariantMap ev = em.value("video").toMap();
            if (!ev.isEmpty() && !ev.value("video_id").toString().isEmpty()) {
                if (ev.value("video_id").toString() == vid.value("video_id").toString()) {
                    targetIdx = static_cast<int>(vids.size());
                }
                vids.append(ev);
            }
        }
        const QString title = top.activeCategory.left(1).toUpper() + top.activeCategory.mid(1);
        openModalFeedPlayer(vids, targetIdx, title);
        return;
    }

    top.activeViewerItem = item;
    emit otherProfileChanged();

    const QString uid = top.userId;
    const QString postId = item.value("post_id").toString();
    if (!postId.isEmpty() && !isOffline_ && !accessToken_.isEmpty()) {
        const QByteArray payload = QJsonDocument(QJsonObject{{"action", "view"}, {"active", true}}).toJson(QJsonDocument::Compact);
        sendCustomJson("POST", QStringLiteral("/v1/profile/posts/") + postId + QStringLiteral("/engage"), payload, true, [this, uid, postId](int status, const QByteArray& raw) {
            if (status >= 200 && status < 300) {
                const auto obj = QJsonDocument::fromJson(raw).object();
                patchOtherPostEverywhere(uid, postId, [&](QVariantMap& cur) {
                    cur.insert("likes_count", obj.value("likes_count").toVariant());
                    cur.insert("views_count", obj.value("views_count").toVariant());
                });
            }
        });
    }
}

void TelefamDesktopController::closeOtherGridViewer() {
    if (otherProfileStack_.isEmpty()) return;
    otherProfileStack_.last().activeViewerItem.clear();
    emit otherProfileChanged();
}

void TelefamDesktopController::toggleOtherPostLike(const QString& postId) {
    if (otherProfileStack_.isEmpty() || postId.isEmpty()) return;
    const QString uid = otherProfileStack_.last().userId;
    bool next = true;
    for (const auto& it : otherActiveItems()) {
        const auto m = it.toMap();
        if (m.value("post_id").toString() == postId) {
            next = !m.value("is_liked").toBool();
            break;
        }
    }
    patchOtherPostEverywhere(uid, postId, [&](QVariantMap& cur) {
        cur.insert("is_liked", next);
        cur.insert("likes_count", std::max<qint64>(0, cur.value("likes_count").toLongLong() + (next ? 1 : -1)));
    });
    if (!isOffline_ && !accessToken_.isEmpty()) {
        const QByteArray payload = QJsonDocument(QJsonObject{{"action", "like"}, {"active", next}}).toJson(QJsonDocument::Compact);
        sendCustomJson("POST", QStringLiteral("/v1/profile/posts/") + postId + QStringLiteral("/engage"), payload, true, [this, uid, postId](int status, const QByteArray& raw) {
            if (status >= 200 && status < 300) {
                const auto obj = QJsonDocument::fromJson(raw).object();
                patchOtherPostEverywhere(uid, postId, [&](QVariantMap& cur) {
                    cur.insert("likes_count", obj.value("likes_count").toVariant());
                    cur.insert("views_count", obj.value("views_count").toVariant());
                });
            }
        });
    }
}

void TelefamDesktopController::toggleOtherPostSave(const QString& postId) {
    if (otherProfileStack_.isEmpty() || postId.isEmpty()) return;
    const QString uid = otherProfileStack_.last().userId;
    bool next = true;
    for (const auto& it : otherActiveItems()) {
        const auto m = it.toMap();
        if (m.value("post_id").toString() == postId) {
            next = !m.value("is_saved").toBool();
            break;
        }
    }
    patchOtherPostEverywhere(uid, postId, [&](QVariantMap& cur) {
        cur.insert("is_saved", next);
    });
    if (!isOffline_ && !accessToken_.isEmpty()) {
        const QByteArray payload = QJsonDocument(QJsonObject{{"action", "save"}, {"active", next}}).toJson(QJsonDocument::Compact);
        sendCustomJson("POST", QStringLiteral("/v1/profile/posts/") + postId + QStringLiteral("/engage"), payload, true, [this](int status, const QByteArray&) {
            if (status >= 200 && status < 300) {
                loadOwnerProfileItemsInternal(QStringLiteral("saved"));
            }
        });
    }
}

void TelefamDesktopController::patchOtherPostEverywhere(const QString& userId, const QString& postId, const std::function<void(QVariantMap&)>& mutator) {
    for (int s = otherProfileStack_.size() - 1; s >= 0; --s) {
        if (otherProfileStack_[s].userId != userId) continue;
        for (auto it = otherProfileStack_[s].itemsByCategory.begin(); it != otherProfileStack_[s].itemsByCategory.end(); ++it) {
            QVariantList& list = it.value();
            for (int i = 0; i < list.size(); ++i) {
                QVariantMap m = list[i].toMap();
                if (m.value("post_id").toString() == postId) {
                    mutator(m);
                    list[i] = m;
                }
            }
        }
        if (!otherProfileStack_[s].activeViewerItem.isEmpty() &&
            otherProfileStack_[s].activeViewerItem.value("post_id").toString() == postId) {
            mutator(otherProfileStack_[s].activeViewerItem);
        }
    }
    emit otherProfileChanged();
}
