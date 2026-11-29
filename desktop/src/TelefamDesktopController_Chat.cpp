#include "TelefamDesktopController.hpp"

#include <QBuffer>
#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QRandomGenerator>
#include <QSslSocket>
#include <QStandardPaths>
#include <QTcpSocket>
#include <QUrlQuery>
#include <QUuid>
#include <algorithm>
#include <cmath>
#include <cstring>
#include <vector>

#ifdef TELEFAM_HAS_QT_MULTIMEDIA
#include <QAudioDevice>
#include <QAudioFormat>
#include <QAudioInput>
#include <QAudioOutput>
#include <QAudioSink>
#include <QMediaCaptureSession>
#include <QMediaDevices>
#include <QMediaFormat>
#include <QMediaPlayer>
#include <QMediaRecorder>
#endif

namespace {

QByteArray buildWsFrame(quint8 opcode, const QByteArray& payload) {
    QByteArray out;
    out.append(static_cast<char>(0x80 | (opcode & 0x0F)));
    const quint64 len = static_cast<quint64>(payload.size());
    if (len < 126) {
        out.append(static_cast<char>(0x80 | static_cast<quint8>(len)));
    } else if (len <= 0xFFFF) {
        out.append(static_cast<char>(0x80 | 126));
        out.append(static_cast<char>((len >> 8) & 0xFF));
        out.append(static_cast<char>(len & 0xFF));
    } else {
        out.append(static_cast<char>(0x80 | 127));
        for (int s = 56; s >= 0; s -= 8) {
            out.append(static_cast<char>((len >> s) & 0xFF));
        }
    }
    quint8 mask[4]{};
    const quint32 r = QRandomGenerator::global()->generate();
    mask[0] = static_cast<quint8>((r >> 24) & 0xFF);
    mask[1] = static_cast<quint8>((r >> 16) & 0xFF);
    mask[2] = static_cast<quint8>((r >> 8) & 0xFF);
    mask[3] = static_cast<quint8>(r & 0xFF);
    out.append(reinterpret_cast<const char*>(mask), 4);
    for (int i = 0; i < payload.size(); ++i) {
        out.append(static_cast<char>(static_cast<quint8>(payload[i]) ^ mask[i % 4]));
    }
    return out;
}

} // namespace

void TelefamDesktopController::initChatSubsystem() {
    wsReconnectTimer_.setSingleShot(true);
    wsReconnectTimer_.setInterval(3500);
    connect(&wsReconnectTimer_, &QTimer::timeout, this, [this]() {
        if (!accessToken_.isEmpty() && profileCompleted_ && !isOffline_) {
            connectRealtimeWebSocket();
        }
    });

    wsPingTimer_.setInterval(25000);
    connect(&wsPingTimer_, &QTimer::timeout, this, [this]() {
        if (wsSocket_ && wsConnected_ && wsHandshakeDone_) {
            wsSocket_->write(buildWsFrame(0x9, QByteArrayLiteral("tf")));
        }
    });

    typingExpiryTimer_.setInterval(1200);
    connect(&typingExpiryTimer_, &QTimer::timeout, this, [this]() {
        const qint64 nowMs = QDateTime::currentMSecsSinceEpoch();
        bool changed = false;
        for (auto it = typingPeersMs_.begin(); it != typingPeersMs_.end();) {
            if (nowMs - it.value() > 5000) {
                it = typingPeersMs_.erase(it);
                changed = true;
            } else {
                ++it;
            }
        }
        if (typingPeersMs_.isEmpty()) typingExpiryTimer_.stop();
        if (changed) emit chatRealtimeChanged();
    });

    stickerSearchTimer_.setSingleShot(true);
    stickerSearchTimer_.setInterval(260);
    connect(&stickerSearchTimer_, &QTimer::timeout, this, [this]() {
        loadStickers(true);
    });

    voiceRecTimer_.setInterval(100);
    connect(&voiceRecTimer_, &QTimer::timeout, this, [this]() {
        if (isRecordingVoice_ && !isPausedVoicePreview_) {
            voiceRecordingMs_ += 100;
            emit voiceChatChanged();
        }
    });

    viewOnceCountdownTimer_.setInterval(1000);
    connect(&viewOnceCountdownTimer_, &QTimer::timeout, this, [this]() {
        if (activeViewOnceRemainingSec_ > 0) {
            --activeViewOnceRemainingSec_;
            emit voiceChatChanged();
            if (activeViewOnceRemainingSec_ == 0) {
                viewOnceCountdownTimer_.stop();
                const QString finishedId = playingVoiceMessageId_;
                playingVoiceMessageId_.clear();
#ifdef TELEFAM_HAS_QT_MULTIMEDIA
                if (auto* vp = qobject_cast<QMediaPlayer*>(voicePlayerObj_)) {
                    vp->stop();
                }
#endif
                if (!finishedId.isEmpty()) {
                    postJson(QStringLiteral("/v1/messages/") + finishedId + QStringLiteral("/consume-view-once"),
                             QJsonObject{}, true, [this, finishedId](int, const QByteArray&) {
                        for (int i = 0; i < messages_.size(); ++i) {
                            auto m = messages_[i].toMap();
                            if (m.value("id").toString() == finishedId) {
                                m.insert("is_consumed", true);
                                m.insert("view_once_consumed", true);
                                m.insert("body", QStringLiteral("Voice note listened & removed"));
                                messages_[i] = m;
                                emit messagesChanged();
                                break;
                            }
                        }
                    });
                }
                emit voiceChatChanged();
            }
        }
    });

    restoreStickersCache(QStringLiteral("sticker"));
}

void TelefamDesktopController::persistSignalStateToVault() {
    if (!engine_) return;
    const QByteArray raw = signalEngine_.serializeStateJson();
    if (raw.isEmpty()) return;
    telefam_vault_put(engine_, "signal_state_json",
                      reinterpret_cast<const uint8_t*>(raw.constData()),
                      static_cast<size_t>(raw.size()));
}

void TelefamDesktopController::restoreSignalStateFromVault() {
    if (!engine_) {
        signalEngine_.loadOrInitializeFromJson(QByteArray());
        return;
    }
    size_t len = 0;
    std::vector<uint8_t> buf(65536, 0);
    auto st = telefam_vault_get(engine_, "signal_state_json", buf.data(), buf.size(), &len);
    if (st == TELEFAM_ERR_STORAGE && len > buf.size()) {
        buf.resize(len);
        st = telefam_vault_get(engine_, "signal_state_json", buf.data(), buf.size(), &len);
    }
    if (st == TELEFAM_OK && len > 0) {
        signalEngine_.loadOrInitializeFromJson(QByteArray(reinterpret_cast<const char*>(buf.data()), static_cast<int>(len)));
    } else {
        signalEngine_.loadOrInitializeFromJson(QByteArray());
        persistSignalStateToVault();
    }
}

void TelefamDesktopController::uploadLocalE2EEBundle() {
    if (accessToken_.isEmpty() || isOffline_) return;
    const QJsonObject payload = signalEngine_.buildUploadBundlePayload();
    persistSignalStateToVault();
    sendCustomJson(QByteArrayLiteral("PUT"), QStringLiteral("/v1/e2ee/keys/bundle"),
                   QJsonDocument(payload).toJson(QJsonDocument::Compact), true,
                   [this](int status, const QByteArray&) {
        if (status >= 200 && status < 300) {
            e2eeBundleUploaded_ = true;
        }
    });
}

void TelefamDesktopController::connectRealtimeWebSocket() {
    if (accessToken_.isEmpty() || isOffline_) return;
    if (wsSocket_ && (wsConnected_ || wsSocket_->state() == QAbstractSocket::ConnectingState)) return;
    disconnectRealtimeWebSocket();

    const QUrl baseUrl(apiBase_);
    if (!baseUrl.isValid() || baseUrl.host().isEmpty()) return;
    const bool useTls = baseUrl.scheme().toLower() == QStringLiteral("https");
    const int port = baseUrl.port(useTls ? 443 : 80);

    QTcpSocket* sock = useTls ? new QSslSocket(this) : new QTcpSocket(this);
    wsSocket_ = sock;
    wsHandshakeDone_ = false;
    wsReadBuffer_.clear();

    auto sendUpgrade = [this, sock, baseUrl]() {
        QByteArray keyRand(16, 0);
        for (int i = 0; i < 16; ++i) {
            keyRand[i] = static_cast<char>(QRandomGenerator::global()->bounded(256));
        }
        const QByteArray secKey = keyRand.toBase64();
        const QString hostHeader = baseUrl.port() > 0
            ? (baseUrl.host() + QStringLiteral(":") + QString::number(baseUrl.port()))
            : baseUrl.host();
        const QByteArray req =
            "GET /v1/ws?token=" + QUrl::toPercentEncoding(accessToken_) + " HTTP/1.1\r\n" +
            "Host: " + hostHeader.toUtf8() + "\r\n" +
            "Upgrade: websocket\r\n" +
            "Connection: Upgrade\r\n" +
            "Sec-WebSocket-Key: " + secKey + "\r\n" +
            "Sec-WebSocket-Version: 13\r\n\r\n";
        sock->write(req);
    };

    if (useTls) {
        auto* ssl = qobject_cast<QSslSocket*>(sock);
        connect(ssl, &QSslSocket::encrypted, this, sendUpgrade);
    } else {
        connect(sock, &QTcpSocket::connected, this, sendUpgrade);
    }

    connect(sock, &QTcpSocket::readyRead, this, [this, sock]() {
        wsReadBuffer_.append(sock->readAll());
        if (!wsHandshakeDone_) {
            const int headerEnd = wsReadBuffer_.indexOf("\r\n\r\n");
            if (headerEnd < 0) return;
            const QByteArray headers = wsReadBuffer_.left(headerEnd);
            wsReadBuffer_.remove(0, headerEnd + 4);
            if (!headers.contains("101")) {
                disconnectRealtimeWebSocket();
                wsReconnectTimer_.start();
                return;
            }
            wsHandshakeDone_ = true;
            wsConnected_ = true;
            wsPingTimer_.start();
            emit chatRealtimeChanged();
        }

        while (wsReadBuffer_.size() >= 2) {
            const quint8 b0 = static_cast<quint8>(wsReadBuffer_[0]);
            const quint8 b1 = static_cast<quint8>(wsReadBuffer_[1]);
            const quint8 opcode = b0 & 0x0F;
            const bool masked = (b1 & 0x80) != 0;
            quint64 payloadLen = b1 & 0x7F;
            int offset = 2;
            if (payloadLen == 126) {
                if (wsReadBuffer_.size() < 4) return;
                payloadLen = (static_cast<quint8>(wsReadBuffer_[2]) << 8) | static_cast<quint8>(wsReadBuffer_[3]);
                offset = 4;
            } else if (payloadLen == 127) {
                if (wsReadBuffer_.size() < 10) return;
                payloadLen = 0;
                for (int i = 0; i < 8; ++i) {
                    payloadLen = (payloadLen << 8) | static_cast<quint8>(wsReadBuffer_[2 + i]);
                }
                offset = 10;
            }
            const int maskBytes = masked ? 4 : 0;
            if (static_cast<quint64>(wsReadBuffer_.size()) < static_cast<quint64>(offset + maskBytes) + payloadLen) {
                return;
            }
            QByteArray payload = wsReadBuffer_.mid(offset + maskBytes, static_cast<int>(payloadLen));
            if (masked) {
                const QByteArray m = wsReadBuffer_.mid(offset, 4);
                for (int i = 0; i < payload.size(); ++i) {
                    payload[i] = static_cast<char>(static_cast<quint8>(payload[i]) ^ static_cast<quint8>(m[i % 4]));
                }
            }
            wsReadBuffer_.remove(0, offset + maskBytes + static_cast<int>(payloadLen));

            if (opcode == 0x8) {
                disconnectRealtimeWebSocket();
                wsReconnectTimer_.start();
                return;
            } else if (opcode == 0x9) {
                sock->write(buildWsFrame(0xA, payload));
            } else if (opcode == 0x1 || opcode == 0x2) {
                const QJsonObject ev = QJsonDocument::fromJson(payload).object();
                const QString evType = ev.value("type").toString();
                QJsonObject data = ev.value("data").toObject();
                if (data.isEmpty()) data = ev.value("payload").toObject();
                if (data.isEmpty()) data = ev;

                if (evType == QStringLiteral("message.new")) {
                    const QString cid = data.value("conversation_id").toString();
                    QString peerId = data.value("sender_id").toString();
                    if (peerId == userId_) {
                        for (const auto& c : conversations_) {
                            const auto cm = c.toMap();
                            if (cm.value("id").toString() == cid) {
                                peerId = cm.value("peer_user_id").toString();
                                break;
                            }
                        }
                    }
                    const QVariantMap decoded = decodeMessageObject(data, peerId);
                    const QString msgId = decoded.value("id").toString();
                    const QString mutId = decoded.value("client_mutation_id").toString();

                    if (cid == selectedConversationId_) {
                        bool replaced = false;
                        for (int i = 0; i < messages_.size(); ++i) {
                            const auto existing = messages_[i].toMap();
                            if (existing.value("id").toString() == msgId ||
                                (!mutId.isEmpty() && existing.value("client_mutation_id").toString() == mutId)) {
                                messages_[i] = decoded;
                                replaced = true;
                                break;
                            }
                        }
                        if (!replaced) {
                            messages_.append(decoded);
                            if (decoded.value("sender_id").toString() != userId_) {
                                ackConversationSeen(cid);
                                playUiChime(QStringLiteral("receive"));
                            }
                        }
                        emit messagesChanged();
                    }

                    for (int i = 0; i < conversations_.size(); ++i) {
                        auto cm = conversations_[i].toMap();
                        if (cm.value("id").toString() == cid) {
                            cm.insert("last_message_preview", decoded.value("preview_text").toString());
                            cm.insert("last_message_status", decoded.value("delivery_status").toString());
                            cm.insert("last_message_sender_id", decoded.value("sender_id").toString());
                            cm.insert("last_message_at", decoded.value("created_at_ms"));
                            if (cid != selectedConversationId_ && decoded.value("sender_id").toString() != userId_) {
                                cm.insert("unread_count", cm.value("unread_count").toInt() + 1);
                            }
                            conversations_[i] = cm;
                            emit conversationsChanged();
                            break;
                        }
                    }
                } else if (evType == QStringLiteral("message.delivered") || evType == QStringLiteral("message.seen") || evType == QStringLiteral("message.status")) {
                    const QString cid = data.value("conversation_id").toString();
                    const QString newStatus = evType == QStringLiteral("message.seen")
                        ? QStringLiteral("seen")
                        : (evType == QStringLiteral("message.delivered") ? QStringLiteral("delivered") : data.value("status").toString());
                    if (cid == selectedConversationId_) {
                        bool updated = false;
                        for (int i = 0; i < messages_.size(); ++i) {
                            auto m = messages_[i].toMap();
                            if (m.value("sender_id").toString() == userId_) {
                                const QString cur = m.value("delivery_status").toString();
                                if (cur != QStringLiteral("seen")) {
                                    m.insert("delivery_status", newStatus);
                                    messages_[i] = m;
                                    updated = true;
                                }
                            }
                        }
                        if (updated) emit messagesChanged();
                    }
                    for (int i = 0; i < conversations_.size(); ++i) {
                        auto cm = conversations_[i].toMap();
                        if (cm.value("id").toString() == cid && cm.value("last_message_sender_id").toString() == userId_) {
                            cm.insert("last_message_status", newStatus);
                            conversations_[i] = cm;
                            emit conversationsChanged();
                            break;
                        }
                    }
                } else if (evType == QStringLiteral("typing")) {
                    const QString cid = data.value("conversation_id").toString();
                    const QString uid = data.value("user_id").toString();
                    if (uid != userId_) {
                        if (data.value("is_typing").toBool()) {
                            typingPeersMs_.insert(cid, QDateTime::currentMSecsSinceEpoch());
                            if (!typingExpiryTimer_.isActive()) typingExpiryTimer_.start();
                        } else {
                            typingPeersMs_.remove(cid);
                        }
                        emit chatRealtimeChanged();
                    }
                } else if (evType == QStringLiteral("presence")) {
                    const QString uid = data.value("user_id").toString();
                    const bool online = data.value("online").toBool();
                    const qint64 lastSeenMs = data.value("last_seen_ms").toVariant().toLongLong();
                    bool updated = false;
                    for (int i = 0; i < conversations_.size(); ++i) {
                        auto cm = conversations_[i].toMap();
                        if (cm.value("peer_user_id").toString() == uid) {
                            cm.insert("peer_online", online);
                            if (lastSeenMs > 0) cm.insert("peer_last_seen_ms", lastSeenMs);
                            conversations_[i] = cm;
                            updated = true;
                        }
                    }
                    if (updated) {
                        emit conversationsChanged();
                        emit selectedConversationChanged();
                    }
                } else if (evType == QStringLiteral("privacy.updated")) {
                    refreshPrivacySettings();
                    const QString targetCid = selectedConversationId_;
                    syncNow();
                    if (!targetCid.isEmpty()) selectConversation(targetCid);
                } else if (evType == QStringLiteral("conversation.theme")) {
                    const QString cid = data.value("conversation_id").toString();
                    const QString th = data.value("theme_id").toString();
                    const QString bcol = data.value("bubble_color_hex").toString();
                    for (int i = 0; i < conversations_.size(); ++i) {
                        auto cm = conversations_[i].toMap();
                        if (cm.value("id").toString() == cid) {
                            cm.insert("theme_id", th);
                            cm.insert("bubble_color_hex", bcol);
                            conversations_[i] = cm;
                            emit conversationsChanged();
                            if (cid == selectedConversationId_) emit selectedConversationChanged();
                            break;
                        }
                    }
                } else if (evType == QStringLiteral("message.view_once_consumed")) {
                    const QString mid = data.value("message_id").toString();
                    for (int i = 0; i < messages_.size(); ++i) {
                        auto m = messages_[i].toMap();
                        if (m.value("id").toString() == mid) {
                            m.insert("is_consumed", true);
                            m.insert("view_once_consumed", true);
                            m.insert("body", QStringLiteral("Voice note listened & removed"));
                            messages_[i] = m;
                            emit messagesChanged();
                            break;
                        }
                    }
                } else if (evType == QStringLiteral("screenshot.flagged")) {
                    const QString cid = data.value("conversation_id").toString();
                    if (cid == selectedConversationId_) {
                        screenshotFlaggedNotice_ = QStringLiteral("Screenshot flagged");
                        emit chatRealtimeChanged();
                    }
                } else if (evType == QStringLiteral("message.reaction")) {
                    const QString cid = data.value("conversation_id").toString();
                    const QString mid = data.value("message_id").toString();
                    const QVariantList rList = data.value("reactions").toArray().toVariantList();
                    if (cid == selectedConversationId_) {
                        for (int i = 0; i < messages_.size(); ++i) {
                            auto m = messages_[i].toMap();
                            if (m.value("id").toString() == mid) {
                                m.insert("reactions", rList);
                                messages_[i] = m;
                                emit messagesChanged();
                                break;
                            }
                        }
                    }
                } else if (evType == QStringLiteral("message.edited")) {
                    const QJsonObject msgObj = data.contains("message") ? data.value("message").toObject() : data;
                    const QString cid = msgObj.value("conversation_id").toString();
                    QString peerId = msgObj.value("sender_id").toString();
                    if (peerId == userId_) {
                        for (const auto& c : conversations_) {
                            const auto cm = c.toMap();
                            if (cm.value("id").toString() == cid) {
                                peerId = cm.value("peer_user_id").toString();
                                break;
                            }
                        }
                    }
                    const QVariantMap decoded = decodeMessageObject(msgObj, peerId);
                    const QString mid = decoded.value("id").toString();
                    if (cid == selectedConversationId_) {
                        for (int i = 0; i < messages_.size(); ++i) {
                            if (messages_[i].toMap().value("id").toString() == mid) {
                                messages_[i] = decoded;
                                emit messagesChanged();
                                break;
                            }
                        }
                    }
                    for (int i = 0; i < conversations_.size(); ++i) {
                        auto cm = conversations_[i].toMap();
                        if (cm.value("id").toString() == cid && cm.value("pinned_message_id").toString() == mid) {
                            cm.insert("pinned_message_preview", decoded.value("preview_text").toString());
                            conversations_[i] = cm;
                            emit conversationsChanged();
                            emit selectedConversationChanged();
                            break;
                        }
                    }
                } else if (evType == QStringLiteral("message.unsent") || evType == QStringLiteral("message.deleted_for_me")) {
                    const QString cid = data.value("conversation_id").toString();
                    const QString mid = data.value("message_id").toString();
                    purgeUnsentMessageLocally(cid, mid, data);
                } else if (evType == QStringLiteral("conversation.pinned")) {
                    const QString cid = data.value("conversation_id").toString();
                    const QString pId = data.value("pinned_message_id").toString();
                    const QString pPreview = data.value("pinned_message_preview").toString();
                    for (int i = 0; i < conversations_.size(); ++i) {
                        auto cm = conversations_[i].toMap();
                        if (cm.value("id").toString() == cid) {
                            cm.insert("pinned_message_id", pId);
                            cm.insert("pinned_message_preview", pPreview);
                            conversations_[i] = cm;
                            emit conversationsChanged();
                            if (cid == selectedConversationId_) emit selectedConversationChanged();
                            break;
                        }
                    }
                }
            }
        }
    });

    connect(sock, &QTcpSocket::disconnected, this, [this]() {
        wsConnected_ = false;
        wsHandshakeDone_ = false;
        wsPingTimer_.stop();
        emit chatRealtimeChanged();
        if (!accessToken_.isEmpty() && !isOffline_) {
            wsReconnectTimer_.start();
        }
    });

    if (useTls) {
        qobject_cast<QSslSocket*>(sock)->connectToHostEncrypted(baseUrl.host(), static_cast<quint16>(port));
    } else {
        sock->connectToHost(baseUrl.host(), static_cast<quint16>(port));
    }
}

void TelefamDesktopController::disconnectRealtimeWebSocket() {
    wsPingTimer_.stop();
    wsReconnectTimer_.stop();
    wsConnected_ = false;
    wsHandshakeDone_ = false;
    if (wsSocket_) {
        wsSocket_->disconnect(this);
        wsSocket_->close();
        wsSocket_->deleteLater();
        wsSocket_ = nullptr;
    }
    emit chatRealtimeChanged();
}

void TelefamDesktopController::sendWsJson(const QJsonObject& obj) {
    if (!wsSocket_ || !wsConnected_ || !wsHandshakeDone_) return;
    wsSocket_->write(buildWsFrame(0x1, QJsonDocument(obj).toJson(QJsonDocument::Compact)));
}

QVariantList TelefamDesktopController::filteredConversations() const {
    const QString q = homeSearchQuery_.trimmed().toLower();
    QVariantList pinnedList;
    QVariantList regularList;
    for (const auto& item : conversations_) {
        const auto m = item.toMap();
        if (m.value("is_deleted").toBool() || m.value("is_archived").toBool()) continue;
        if (!q.isEmpty()) {
            const QString title = displayNameForUser(m.value("peer_user_id").toString(), m.value("title").toString()).toLower();
            const QString preview = m.value("last_message_preview").toString().toLower();
            if (!title.contains(q) && !preview.contains(q)) continue;
        }
        if (m.value("is_pinned").toBool()) pinnedList.append(m);
        else regularList.append(m);
    }
    pinnedList.append(regularList);
    return pinnedList;
}

QVariantMap TelefamDesktopController::selectedConversation() const {
    for (const auto& item : conversations_) {
        const auto m = item.toMap();
        if (m.value("id").toString() == selectedConversationId_) return m;
    }
    return QVariantMap{};
}

bool TelefamDesktopController::selectedPeerTyping() const {
    if (selectedConversationId_.isEmpty()) return false;
    const auto cm = selectedConversation();
    if (!cm.value("allow_typing_indicators", true).toBool()) return false;
    const QString myTyping = privacySettings_.value("typing_indicators", QStringLiteral("anyone")).toString().toLower();
    if (myTyping == QStringLiteral("nobody")) return false;
    return typingPeersMs_.contains(selectedConversationId_);
}

bool TelefamDesktopController::chatScreenshotBlocked() const {
    const QString mySc = privacySettings_.value("who_can_screenshot", QStringLiteral("anyone")).toString().toLower();
    if (mySc == QStringLiteral("nobody")) return true;
    const auto cm = selectedConversation();
    if (cm.isEmpty()) return false;
    return !cm.value("allow_screenshot", true).toBool();
}

QString TelefamDesktopController::currentChatSafetyNumber() const {
    const auto cm = selectedConversation();
    const QString peerId = cm.value("peer_user_id").toString();
    const QString peerIk = cm.value("peer_identity_pub").toString();
    if (peerId.isEmpty()) return QString();
    return signalEngine_.safetyNumberForPeer(peerId, peerIk);
}

QVariantMap TelefamDesktopController::decodeMessageObject(const QJsonObject& obj, const QString& peerId) {
    QVariantMap m = obj.toVariantMap();
    m.insert("pending", false);
    const QString senderId = obj.value("sender_id").toString();
    const QString convId = obj.value("conversation_id").toString();
    const QString mutId = obj.value("client_mutation_id").toString();
    const int e2eeVer = obj.value("e2ee_version").toInt(0);
    const QString cipherB64 = obj.value("ciphertext").toString();
    const QJsonObject headerObj = obj.value("e2ee_header").toObject();

    if (obj.value("is_consumed").toBool() || obj.value("view_once_consumed").toBool()) {
        m.insert("kind", QStringLiteral("voice"));
        m.insert("body", QStringLiteral("Voice note listened & removed"));
        m.insert("preview_text", QStringLiteral("Voice note removed"));
        m.insert("is_consumed", true);
        return m;
    }

    if (e2eeVer >= 3 && !cipherB64.isEmpty()) {
        const QByteArray pt = signalEngine_.decryptMessage(
            userId_, senderId, peerId, convId, mutId, cipherB64, headerObj
        );
        if (!pt.isEmpty()) {
            persistSignalStateToVault();
            const QJsonObject inner = QJsonDocument::fromJson(pt).object();
            if (!inner.isEmpty()) {
                const QString kind = inner.value("kind").toString(obj.value("kind").toString(QStringLiteral("text")));
                m.insert("kind", kind);
                const QString txt = inner.value("text").toString();
                if (!txt.isEmpty()) m.insert("body", txt);
                if (!inner.value("sticker_id").toString().isEmpty()) {
                    m.insert("sticker_id", inner.value("sticker_id").toString());
                    m.insert("sticker_title", inner.value("title").toString());
                    m.insert("sticker_emoji", inner.value("emoji").toString());
                    m.insert("anim_preset", inner.value("anim_preset").toString());
                    m.insert("primary_color", inner.value("primary_color").toString());
                    m.insert("secondary_color", inner.value("secondary_color").toString());
                    m.insert("accent_color", inner.value("accent_color").toString());
                }
                if (inner.contains("vo_timer")) m.insert("view_once_timer_sec", inner.value("vo_timer").toInt());
                if (m.value("reply_to_message_id").toString().isEmpty() && !inner.value("reply_to_id").toString().isEmpty()) {
                    m.insert("reply_to_message_id", inner.value("reply_to_id").toString());
                    m.insert("reply_to_sender_name", inner.value("reply_to_sender").toString());
                    m.insert("reply_to_preview", inner.value("reply_to_preview").toString());
                }
                if (!m.value("is_forwarded").toBool() && inner.value("is_forwarded").toBool()) {
                    m.insert("is_forwarded", true);
                }
                if (kind == QStringLiteral("sticker") || kind == QStringLiteral("gif") || kind == QStringLiteral("clip")) {
                    m.insert("preview_text", inner.value("title").toString(QStringLiteral("Sticker")));
                } else if (kind == QStringLiteral("voice")) {
                    m.insert("preview_text", m.value("is_view_once").toBool() ? QStringLiteral("View-once voice note") : QStringLiteral("Voice message"));
                } else {
                    m.insert("preview_text", txt);
                }
            } else {
                const QString plainStr = QString::fromUtf8(pt);
                m.insert("body", plainStr);
                m.insert("preview_text", plainStr);
            }
        } else if (m.value("body").toString().isEmpty()) {
            m.insert("body", QStringLiteral("Encrypted message"));
            m.insert("preview_text", QStringLiteral("Encrypted message"));
        }
    } else if (m.value("preview_text").toString().isEmpty()) {
        m.insert("preview_text", m.value("body").toString());
    }

    if (m.value("delivery_status").toString().isEmpty()) {
        m.insert("delivery_status", QStringLiteral("sent"));
    }
    return m;
}

void TelefamDesktopController::openDirectChat(const QString& targetUserId) {
    if (targetUserId.isEmpty()) return;
    closeAllOtherProfiles();
    selectTab(0);
    if (isOffline_) {
        showToast(QStringLiteral("Connect to internet to open chat"));
        return;
    }
    postJson(QStringLiteral("/v1/conversations/direct"),
             QJsonObject{{"target_user_id", targetUserId}}, true,
             [this](int status, const QByteArray& raw) {
        if (status >= 200 && status < 300) {
            const QJsonObject convObj = QJsonDocument::fromJson(raw).object().value("conversation").toObject();
            const QString cid = convObj.value("id").toString();
            if (!cid.isEmpty()) {
                bool found = false;
                for (int i = 0; i < conversations_.size(); ++i) {
                    if (conversations_[i].toMap().value("id").toString() == cid) {
                        conversations_[i] = convObj.toVariantMap();
                        found = true;
                        break;
                    }
                }
                if (!found) conversations_.prepend(convObj.toVariantMap());
                emit conversationsChanged();
                selectConversation(cid);
            }
        } else {
            char safeBuf[160]{};
            telefam_sanitize_error(status, nullptr, safeBuf, sizeof(safeBuf));
            showToast(QString::fromUtf8(safeBuf));
        }
    });
}

void TelefamDesktopController::selectConversation(const QString& id) {
    const bool changed = (selectedConversationId_ != id);
    selectedConversationId_ = id;
    screenshotFlaggedNotice_.clear();
    mediaFilterItems_.clear();
    replyingToMessage_.clear();
    replyingToSenderName_.clear();
    editingMessage_.clear();
    emit messageActionsChanged();
    if (changed) {
        messages_.clear();
        hasMoreMessages_ = false;
        emit messagesChanged();
        emit selectedConversationChanged();
    }
    if (id.isEmpty() || isOffline_) return;

    const auto cm = selectedConversation();
    const QString peerId = cm.value("peer_user_id").toString();

    getJson(QStringLiteral("/v1/conversations/") + id + QStringLiteral("/messages?limit=30"),
            [this, id, peerId](int status, const QByteArray& raw) {
        if (id != selectedConversationId_) return;
        if (status >= 200 && status < 300) {
            const auto root = QJsonDocument::fromJson(raw).object();
            const auto arr = root.value("messages").toArray();
            QVariantList list;
            for (const auto& v : arr) {
                list.append(decodeMessageObject(v.toObject(), peerId));
            }
            messages_ = list;
            hasMoreMessages_ = root.value("has_more").toBool(false);
            emit messagesChanged();
            ackConversationSeen(id);
        }
    });
}

void TelefamDesktopController::loadOlderMessages() {
    if (selectedConversationId_.isEmpty() || loadingOlderMessages_ || !hasMoreMessages_ || isOffline_ || messages_.isEmpty()) return;
    const qint64 oldestMs = messages_.first().toMap().value("created_at_ms", messages_.first().toMap().value("created_at")).toLongLong();
    if (oldestMs <= 0) return;

    loadingOlderMessages_ = true;
    emit messagesChanged();
    const QString cid = selectedConversationId_;
    const QString peerId = selectedConversation().value("peer_user_id").toString();

    getJson(QStringLiteral("/v1/conversations/") + cid + QStringLiteral("/messages?limit=30&before_ms=") + QString::number(oldestMs),
            [this, cid, peerId](int status, const QByteArray& raw) {
        loadingOlderMessages_ = false;
        if (cid == selectedConversationId_ && status >= 200 && status < 300) {
            const auto root = QJsonDocument::fromJson(raw).object();
            const auto arr = root.value("messages").toArray();
            QVariantList older;
            for (const auto& v : arr) older.append(decodeMessageObject(v.toObject(), peerId));
            for (int i = older.size() - 1; i >= 0; --i) {
                messages_.prepend(older[i]);
            }
            hasMoreMessages_ = root.value("has_more").toBool(false);
        }
        emit messagesChanged();
    });
}

void TelefamDesktopController::sendMessageOfflineFirst(const QString& body) {
    sendE2EEMessage(body, QStringLiteral("text"));
}

void TelefamDesktopController::ensurePeerSessionAndSend(
    const QString& convId,
    const QString& peerId,
    const QString& mutId,
    const QString& kind,
    const QByteArray& plaintextJson,
    const QVariantMap& optimisticFields
) {
    auto transmit = [this, convId, peerId, mutId, kind, plaintextJson, optimisticFields]() {
        const auto env = signalEngine_.encryptForPeer(peerId, convId, userId_, mutId, plaintextJson);
        persistSignalStateToVault();
        if (!env.ok) return;

        QJsonObject body{
            {"client_mutation_id", mutId},
            {"kind", kind},
            {"e2ee_version", 3},
            {"ciphertext", env.ciphertextBase64},
            {"e2ee_header", env.header},
            {"is_view_once", optimisticFields.value("is_view_once", false).toBool()},
            {"view_once_timer_sec", optimisticFields.value("view_once_timer_sec", 0).toInt()}
        };
        const QString replyId = optimisticFields.value("reply_to_message_id").toString();
        if (!replyId.isEmpty()) {
            body.insert("reply_to_message_id", replyId);
            body.insert("reply_to_sender_name", optimisticFields.value("reply_to_sender_name").toString());
            body.insert("reply_to_preview", optimisticFields.value("reply_to_preview").toString());
        }
        const QString prevHint = optimisticFields.value("preview_text").toString().left(90);
        if (!prevHint.isEmpty()) {
            body.insert("preview_hint", prevHint);
        }

        postJson(QStringLiteral("/v1/conversations/") + convId + QStringLiteral("/messages"), body, true,
                 [this, convId, mutId](int status, const QByteArray& raw) {
            if (status >= 200 && status < 300) {
                const auto msgObj = QJsonDocument::fromJson(raw).object().value("message").toObject();
                const QString serverId = msgObj.value("id").toString();
                const QString deliv = msgObj.value("delivery_status").toString(QStringLiteral("sent"));
                if (convId == selectedConversationId_) {
                    for (int i = 0; i < messages_.size(); ++i) {
                        auto m = messages_[i].toMap();
                        if (m.value("client_mutation_id").toString() == mutId || m.value("id").toString() == mutId) {
                            if (!serverId.isEmpty()) m.insert("id", serverId);
                            m.insert("pending", false);
                            m.insert("delivery_status", deliv);
                            messages_[i] = m;
                            emit messagesChanged();
                            break;
                        }
                    }
                }
                for (int i = 0; i < conversations_.size(); ++i) {
                    auto cm = conversations_[i].toMap();
                    if (cm.value("id").toString() == convId) {
                        cm.insert("last_message_status", deliv);
                        conversations_[i] = cm;
                        emit conversationsChanged();
                        break;
                    }
                }
            }
        });
    };

    if (!peerId.isEmpty() && !signalEngine_.hasSessionForPeer(peerId)) {
        getJson(QStringLiteral("/v1/e2ee/keys/bundle/") + peerId, [this, peerId, transmit](int status, const QByteArray& raw) {
            if (status >= 200 && status < 300) {
                const QJsonObject bundle = QJsonDocument::fromJson(raw).object();
                signalEngine_.initSessionFromClaimedBundle(peerId, bundle);
                persistSignalStateToVault();
                emit selectedConversationChanged();
            }
            transmit();
        });
    } else {
        transmit();
    }
}

void TelefamDesktopController::sendE2EEMessage(const QString& body, const QString& kind) {
    const QString trimmed = body.trimmed();
    if (trimmed.isEmpty() || selectedConversationId_.isEmpty()) return;

    if (kind == QStringLiteral("text") && !editingMessage_.isEmpty()) {
        const QString editId = editingMessage_.value("id").toString();
        editingMessage_.clear();
        emit messageActionsChanged();
        submitEditMessage(editId, trimmed);
        return;
    }

    const QString convId = selectedConversationId_;
    const QString peerId = selectedConversation().value("peer_user_id").toString();
    const QString mutId = QUuid::createUuid().toString(QUuid::WithoutBraces);
    const qint64 nowMs = QDateTime::currentMSecsSinceEpoch();
    const QString replyId = replyingToMessage_.value("id").toString();
    const QString replySender = replyingToSenderName_;
    const QString replyPreview = replyingToMessage_.value("preview_text", replyingToMessage_.value("body")).toString().trimmed().left(90);
    if (!replyId.isEmpty()) {
        replyingToMessage_.clear();
        replyingToSenderName_.clear();
        emit messageActionsChanged();
    }

    QVariantMap optimistic{
        {"id", mutId},
        {"client_mutation_id", mutId},
        {"conversation_id", convId},
        {"sender_id", userId_},
        {"kind", kind},
        {"body", trimmed},
        {"preview_text", trimmed},
        {"created_at_ms", nowMs},
        {"delivery_status", QStringLiteral("sending")},
        {"pending", true}
    };
    if (!replyId.isEmpty()) {
        optimistic.insert("reply_to_message_id", replyId);
        optimistic.insert("reply_to_sender_name", replySender);
        optimistic.insert("reply_to_preview", replyPreview);
    }
    messages_.append(optimistic);
    emit messagesChanged();
    playUiChime(QStringLiteral("send"));

    for (int i = 0; i < conversations_.size(); ++i) {
        auto cm = conversations_[i].toMap();
        if (cm.value("id").toString() == convId) {
            cm.insert("last_message_preview", trimmed);
            cm.insert("last_message_status", QStringLiteral("sending"));
            cm.insert("last_message_sender_id", userId_);
            cm.insert("last_message_at", nowMs);
            conversations_[i] = cm;
            emit conversationsChanged();
            break;
        }
    }

    QJsonObject inner{
        {"v", 3},
        {"kind", kind},
        {"text", trimmed}
    };
    if (!replyId.isEmpty()) {
        inner.insert("reply_to_id", replyId);
        inner.insert("reply_to_sender", replySender);
        inner.insert("reply_to_preview", replyPreview);
    }
    const QByteArray ptJson = QJsonDocument(inner).toJson(QJsonDocument::Compact);

    if (isOffline_) {
        const QByteArray outboxPayload = QJsonDocument(QJsonObject{
            {"conversation_id", convId},
            {"body", trimmed},
            {"kind", kind}
        }).toJson(QJsonDocument::Compact);
        telefam_outbox_enqueue(engine_, mutId.toUtf8().constData(), "send_message", outboxPayload.constData(), nowMs);
        emit outboxChanged();
        return;
    }

    ensurePeerSessionAndSend(convId, peerId, mutId, kind, ptJson, optimistic);
}

void TelefamDesktopController::startReplyToMessage(const QVariantMap& msg) {
    const QString senderId = msg.value("sender_id").toString();
    QString senderLabel;
    if (senderId == userId_) {
        senderLabel = myProfile_.value("full_name").toString();
        if (senderLabel.isEmpty()) senderLabel = QStringLiteral("You");
    } else {
        const auto cm = selectedConversation();
        senderLabel = displayNameForUser(senderId, cm.value("peer_full_name", cm.value("title", QStringLiteral("Peer"))).toString());
    }
    replyingToMessage_ = msg;
    replyingToSenderName_ = senderLabel;
    editingMessage_.clear();
    emit messageActionsChanged();
}

void TelefamDesktopController::cancelReplyMessage() {
    replyingToMessage_.clear();
    replyingToSenderName_.clear();
    emit messageActionsChanged();
}

void TelefamDesktopController::startEditMessage(const QVariantMap& msg) {
    editingMessage_ = msg;
    replyingToMessage_.clear();
    replyingToSenderName_.clear();
    emit messageActionsChanged();
}

void TelefamDesktopController::cancelEditMessage() {
    editingMessage_.clear();
    emit messageActionsChanged();
}

void TelefamDesktopController::toggleMessageReaction(const QString& messageId, const QString& emoji) {
    const QString cleanEmoji = emoji.trimmed();
    if (messageId.isEmpty() || cleanEmoji.isEmpty() || isOffline_) return;

    for (int i = 0; i < messages_.size(); ++i) {
        auto m = messages_[i].toMap();
        if (m.value("id").toString() == messageId) {
            QVariantList list = m.value("reactions").toList();
            bool hadSame = false;
            QVariantList next;
            for (const auto& rv : list) {
                const auto rm = rv.toMap();
                if (rm.value("user_id").toString() == userId_) {
                    if (rm.value("emoji").toString() == cleanEmoji) hadSame = true;
                } else {
                    next.append(rm);
                }
            }
            if (!hadSame) {
                next.append(QVariantMap{{"user_id", userId_}, {"emoji", cleanEmoji}});
            }
            m.insert("reactions", next);
            messages_[i] = m;
            emit messagesChanged();
            break;
        }
    }

    const QJsonObject body{{"emoji", cleanEmoji}};
    sendCustomJson(QByteArrayLiteral("PUT"),
                   QStringLiteral("/v1/messages/") + messageId + QStringLiteral("/reaction"),
                   QJsonDocument(body).toJson(QJsonDocument::Compact), true,
                   [this, messageId](int status, const QByteArray& raw) {
        if (status >= 200 && status < 300) {
            const auto obj = QJsonDocument::fromJson(raw).object();
            const QVariantList serverReactions = obj.value("reactions").toArray().toVariantList();
            for (int i = 0; i < messages_.size(); ++i) {
                auto m = messages_[i].toMap();
                if (m.value("id").toString() == messageId) {
                    m.insert("reactions", serverReactions);
                    messages_[i] = m;
                    emit messagesChanged();
                    break;
                }
            }
        }
    });
}

void TelefamDesktopController::submitEditMessage(const QString& messageId, const QString& newBody) {
    const QString trimmed = newBody.trimmed();
    if (messageId.isEmpty() || trimmed.isEmpty() || isOffline_) return;

    QVariantMap target;
    for (const auto& v : messages_) {
        if (v.toMap().value("id").toString() == messageId) {
            target = v.toMap();
            break;
        }
    }
    if (target.isEmpty()) return;

    const QString cid = target.value("conversation_id").toString();
    const QString mutId = target.value("client_mutation_id").toString();
    const QString peerId = selectedConversation().value("peer_user_id").toString();
    const qint64 nowMs = QDateTime::currentMSecsSinceEpoch();

    for (int i = 0; i < messages_.size(); ++i) {
        auto m = messages_[i].toMap();
        if (m.value("id").toString() == messageId) {
            m.insert("body", trimmed);
            m.insert("preview_text", trimmed);
            m.insert("is_edited", true);
            m.insert("edited_at", nowMs);
            messages_[i] = m;
            emit messagesChanged();
            break;
        }
    }

    QJsonObject inner{
        {"v", 3},
        {"kind", target.value("kind", QStringLiteral("text")).toString()},
        {"text", trimmed}
    };
    if (!target.value("reply_to_message_id").toString().isEmpty()) {
        inner.insert("reply_to_id", target.value("reply_to_message_id").toString());
        inner.insert("reply_to_sender", target.value("reply_to_sender_name").toString());
        inner.insert("reply_to_preview", target.value("reply_to_preview").toString());
    }
    const auto env = signalEngine_.encryptForPeer(peerId, cid, userId_, mutId,
                                                  QJsonDocument(inner).toJson(QJsonDocument::Compact));
    persistSignalStateToVault();
    if (!env.ok) return;

    const QJsonObject reqObj{
        {"body", QString()},
        {"ciphertext", env.ciphertextBase64},
        {"is_e2ee", true},
        {"e2ee_version", 3},
        {"e2ee_header", env.header},
        {"preview_hint", trimmed.left(90)}
    };
    sendCustomJson(QByteArrayLiteral("PATCH"),
                   QStringLiteral("/v1/messages/") + messageId,
                   QJsonDocument(reqObj).toJson(QJsonDocument::Compact), true,
                   [this, messageId, peerId, trimmed](int status, const QByteArray& raw) {
        if (status >= 200 && status < 300) {
            const auto msgObj = QJsonDocument::fromJson(raw).object().value("message").toObject();
            QVariantMap decoded = decodeMessageObject(msgObj, peerId);
            decoded.insert("body", trimmed);
            decoded.insert("preview_text", trimmed);
            for (int i = 0; i < messages_.size(); ++i) {
                if (messages_[i].toMap().value("id").toString() == messageId) {
                    messages_[i] = decoded;
                    emit messagesChanged();
                    break;
                }
            }
            showToast(QStringLiteral("Message updated"));
        } else {
            showToast(QStringLiteral("Could not update message"));
        }
    });
}

void TelefamDesktopController::deleteMessageScoped(const QString& messageId, const QString& scope) {
    if (messageId.isEmpty() || isOffline_) return;
    if (replyingToMessage_.value("id").toString() == messageId) cancelReplyMessage();
    if (editingMessage_.value("id").toString() == messageId) cancelEditMessage();

    const QString cleanScope = (scope.toLower() == QStringLiteral("everyone")) ? QStringLiteral("everyone") : QStringLiteral("me");
    sendCustomJson(QByteArrayLiteral("DELETE"),
                   QStringLiteral("/v1/messages/") + messageId + QStringLiteral("?scope=") + cleanScope,
                   QByteArrayLiteral("{}"), true,
                   [this, messageId, cleanScope](int status, const QByteArray& raw) {
        if (status >= 200 && status < 300) {
            const auto resObj = QJsonDocument::fromJson(raw).object();
            const QString cid = resObj.value("conversation_id").toString(selectedConversationId_);
            purgeUnsentMessageLocally(cid, messageId, resObj);
            if (cleanScope == QStringLiteral("everyone")) {
                showToast(QStringLiteral("Message unsent for everyone"));
            }
        } else {
            showToast(QStringLiteral("Could not delete message"));
        }
    });
}

void TelefamDesktopController::pinOrUnpinMessage(const QString& conversationId, const QVariantMap& msg) {
    if (conversationId.isEmpty() || isOffline_) return;
    QString curPinned;
    for (const auto& c : conversations_) {
        const auto cm = c.toMap();
        if (cm.value("id").toString() == conversationId) {
            curPinned = cm.value("pinned_message_id").toString();
            break;
        }
    }
    const QString msgId = msg.value("id").toString();
    const bool unpinning = msgId.isEmpty() || (curPinned == msgId);
    const QString nextId = unpinning ? QString() : msgId;

    postJson(QStringLiteral("/v1/conversations/") + conversationId + QStringLiteral("/pin"),
             QJsonObject{{"message_id", nextId}}, true,
             [this, conversationId, unpinning](int status, const QByteArray& raw) {
        if (status >= 200 && status < 300) {
            const auto obj = QJsonDocument::fromJson(raw).object();
            const QString pId = obj.value("pinned_message_id").toString();
            const QString pPrev = obj.value("pinned_message_preview").toString();
            for (int i = 0; i < conversations_.size(); ++i) {
                auto cm = conversations_[i].toMap();
                if (cm.value("id").toString() == conversationId) {
                    cm.insert("pinned_message_id", pId);
                    cm.insert("pinned_message_preview", pPrev);
                    conversations_[i] = cm;
                    emit conversationsChanged();
                    if (conversationId == selectedConversationId_) emit selectedConversationChanged();
                    break;
                }
            }
            showToast(unpinning ? QStringLiteral("Message unpinned") : QStringLiteral("Message pinned"));
        } else {
            showToast(QStringLiteral("Could not update pin"));
        }
    });
}

void TelefamDesktopController::forwardMessageToConversations(const QString& sourceMsgId, const QVariantList& targetConvIds) {
    if (sourceMsgId.isEmpty() || targetConvIds.isEmpty() || isOffline_) return;
    QVariantMap source;
    for (const auto& v : messages_) {
        if (v.toMap().value("id").toString() == sourceMsgId) {
            source = v.toMap();
            break;
        }
    }
    if (source.isEmpty()) return;

    const QString kind = source.value("kind", QStringLiteral("text")).toString();
    const QString bodyText = source.value("body").toString();
    const QString previewHint = source.value("preview_text", bodyText).toString().left(90);

    QJsonArray targetsArr;
    for (const auto& idVar : targetConvIds) {
        const QString targetCid = idVar.toString();
        if (targetCid.isEmpty()) continue;
        QString peerId;
        for (const auto& c : conversations_) {
            const auto cm = c.toMap();
            if (cm.value("id").toString() == targetCid) {
                peerId = cm.value("peer_user_id").toString();
                break;
            }
        }
        const QString mutId = QUuid::createUuid().toString(QUuid::WithoutBraces);
        QJsonObject inner{
            {"v", 3},
            {"kind", kind},
            {"text", bodyText},
            {"is_forwarded", true}
        };
        if (!source.value("sticker_id").toString().isEmpty()) {
            inner.insert("sticker_id", source.value("sticker_id").toString());
            inner.insert("title", source.value("sticker_title", bodyText).toString());
            inner.insert("emoji", source.value("sticker_emoji", QStringLiteral("✨")).toString());
            inner.insert("anim_preset", source.value("anim_preset", QStringLiteral("bounce")).toString());
            inner.insert("primary_color", source.value("primary_color", QStringLiteral("#4C9EEB")).toString());
            inner.insert("secondary_color", source.value("secondary_color", QStringLiteral("#7C3AED")).toString());
            inner.insert("accent_color", source.value("accent_color", QStringLiteral("#22C55E")).toString());
        }
        const auto env = signalEngine_.encryptForPeer(peerId, targetCid, userId_, mutId,
                                                      QJsonDocument(inner).toJson(QJsonDocument::Compact));
        if (env.ok) {
            targetsArr.append(QJsonObject{
                {"conversation_id", targetCid},
                {"client_mutation_id", mutId},
                {"kind", kind},
                {"e2ee_version", 3},
                {"ciphertext", env.ciphertextBase64},
                {"e2ee_header", env.header},
                {"preview_hint", previewHint}
            });
        }
    }
    persistSignalStateToVault();
    if (targetsArr.isEmpty()) return;

    postJson(QStringLiteral("/v1/messages/") + sourceMsgId + QStringLiteral("/forward"),
             QJsonObject{{"targets", targetsArr}}, true,
             [this, previewHint](int status, const QByteArray& raw) {
        if (status >= 200 && status < 300) {
            const auto arr = QJsonDocument::fromJson(raw).object().value("messages").toArray();
            for (const auto& mv : arr) {
                const auto msgObj = mv.toObject();
                const QString cid = msgObj.value("conversation_id").toString();
                if (cid == selectedConversationId_) {
                    const QString peerId = selectedConversation().value("peer_user_id").toString();
                    messages_.append(decodeMessageObject(msgObj, peerId));
                    emit messagesChanged();
                }
                for (int i = 0; i < conversations_.size(); ++i) {
                    auto cm = conversations_[i].toMap();
                    if (cm.value("id").toString() == cid) {
                        cm.insert("last_message_preview", previewHint);
                        cm.insert("last_message_sender_id", userId_);
                        cm.insert("last_message_status", QStringLiteral("sent"));
                        cm.insert("last_message_at", QDateTime::currentMSecsSinceEpoch());
                        conversations_[i] = cm;
                    }
                }
            }
            emit conversationsChanged();
            showToast(QStringLiteral("Forwarded to %1 chat(s)").arg(arr.size()));
        } else {
            showToast(QStringLiteral("Forwarding restricted by privacy settings"));
        }
    });
}

void TelefamDesktopController::purgeUnsentMessageLocally(const QString& conversationId, const QString& messageId, const QJsonObject& payload) {
    if (replyingToMessage_.value("id").toString() == messageId) cancelReplyMessage();
    if (editingMessage_.value("id").toString() == messageId) cancelEditMessage();

    if (conversationId.isEmpty() || conversationId == selectedConversationId_) {
        bool changed = false;
        QVariantList kept;
        for (const auto& v : messages_) {
            auto m = v.toMap();
            if (m.value("id").toString() == messageId) {
                changed = true;
                continue;
            }
            if (m.value("reply_to_message_id").toString() == messageId) {
                m.remove("reply_to_message_id");
                m.remove("reply_to_sender_name");
                m.remove("reply_to_preview");
                changed = true;
            }
            kept.append(m);
        }
        if (changed) {
            messages_ = kept;
            emit messagesChanged();
        }
    }

    for (int i = 0; i < conversations_.size(); ++i) {
        auto cm = conversations_[i].toMap();
        if (cm.value("id").toString() == conversationId) {
            if (cm.value("pinned_message_id").toString() == messageId) {
                cm.insert("pinned_message_id", QString());
                cm.insert("pinned_message_preview", QString());
            }
            if (payload.contains("last_message_preview")) {
                cm.insert("last_message_preview", payload.value("last_message_preview").toString());
                cm.insert("last_message_sender_id", payload.value("last_message_sender_id").toString());
                cm.insert("last_message_status", payload.value("last_message_status").toString());
                if (payload.contains("last_message_at")) {
                    cm.insert("last_message_at", payload.value("last_message_at").toVariant());
                }
            }
            conversations_[i] = cm;
            emit conversationsChanged();
            if (conversationId == selectedConversationId_) emit selectedConversationChanged();
            break;
        }
    }
}

void TelefamDesktopController::sendTypingIndicator(bool isTyping) {
    if (selectedConversationId_.isEmpty() || !wsConnected_) return;
    const QString myTyping = privacySettings_.value("typing_indicators", QStringLiteral("anyone")).toString().toLower();
    if (myTyping == QStringLiteral("nobody")) return;
    sendWsJson(QJsonObject{
        {"type", QStringLiteral("typing")},
        {"conversation_id", selectedConversationId_},
        {"is_typing", isTyping}
    });
}

void TelefamDesktopController::ackConversationSeen(const QString& convId) {
    if (convId.isEmpty() || isOffline_) return;
    postJson(QStringLiteral("/v1/conversations/") + convId + QStringLiteral("/ack"),
             QJsonObject{{"seen", true}}, true, [this, convId](int status, const QByteArray&) {
        if (status >= 200 && status < 300) {
            for (int i = 0; i < conversations_.size(); ++i) {
                auto cm = conversations_[i].toMap();
                if (cm.value("id").toString() == convId) {
                    cm.insert("unread_count", 0);
                    cm.insert("manual_unread", false);
                    conversations_[i] = cm;
                    emit conversationsChanged();
                    break;
                }
            }
        }
    });
}

void TelefamDesktopController::setStickerTab(const QString& tab) {
    if (stickerTab_ != tab) {
        stickerTab_ = tab;
        emit stickersChanged();
        restoreStickersCache(tab);
        loadStickers(true);
    }
}

void TelefamDesktopController::setStickerSearchQuery(const QString& q) {
    if (stickerSearchQuery_ != q) {
        stickerSearchQuery_ = q;
        emit stickersChanged();
        stickerSearchTimer_.start();
    }
}

void TelefamDesktopController::persistStickersCache(const QString& kind, const QVariantList& items) {
    if (!engine_) return;
    QJsonArray arr;
    for (const auto& v : items) arr.append(QJsonObject::fromVariantMap(v.toMap()));
    const QByteArray raw = QJsonDocument(arr).toJson(QJsonDocument::Compact);
    const QByteArray key = QByteArray("stickers_cache_") + kind.toUtf8();
    telefam_vault_put(engine_, key.constData(),
                      reinterpret_cast<const uint8_t*>(raw.constData()),
                      static_cast<size_t>(raw.size()));
}

void TelefamDesktopController::restoreStickersCache(const QString& kind) {
    if (!engine_) return;
    size_t len = 0;
    std::vector<uint8_t> buf(65536, 0);
    const QByteArray key = QByteArray("stickers_cache_") + kind.toUtf8();
    auto st = telefam_vault_get(engine_, key.constData(), buf.data(), buf.size(), &len);
    if (st == TELEFAM_ERR_STORAGE && len > buf.size()) {
        buf.resize(len);
        st = telefam_vault_get(engine_, key.constData(), buf.data(), buf.size(), &len);
    }
    if (st == TELEFAM_OK && len > 0) {
        const auto arr = QJsonDocument::fromJson(QByteArray(reinterpret_cast<const char*>(buf.data()), static_cast<int>(len))).array();
        QVariantList list;
        for (const auto& v : arr) list.append(v.toObject().toVariantMap());
        stickerItems_ = list;
        emit stickersChanged();
    }
}

void TelefamDesktopController::loadStickers(bool reset) {
    if (isOffline_) {
        restoreStickersCache(stickerTab_);
        return;
    }
    if (reset) {
        stickerCursor_.clear();
    }
    stickersLoading_ = true;
    emit stickersChanged();

    QUrlQuery q;
    q.addQueryItem(QStringLiteral("kind"), stickerTab_);
    q.addQueryItem(QStringLiteral("limit"), QStringLiteral("24"));
    if (!stickerSearchQuery_.trimmed().isEmpty()) {
        q.addQueryItem(QStringLiteral("q"), stickerSearchQuery_.trimmed());
    }
    if (!reset && !stickerCursor_.isEmpty()) {
        q.addQueryItem(QStringLiteral("cursor"), stickerCursor_);
    }

    const QString tabSnapshot = stickerTab_;
    getJson(QStringLiteral("/v1/stickers?") + q.toString(QUrl::FullyEncoded),
            [this, reset, tabSnapshot](int status, const QByteArray& raw) {
        stickersLoading_ = false;
        if (tabSnapshot != stickerTab_) return;
        if (status >= 200 && status < 300) {
            const auto obj = QJsonDocument::fromJson(raw).object();
            const auto arr = obj.value("stickers").toArray();
            QVariantList incoming;
            for (const auto& v : arr) incoming.append(v.toObject().toVariantMap());
            if (reset) stickerItems_ = incoming;
            else stickerItems_.append(incoming);
            stickerCursor_ = obj.value("next_cursor").toString();
            stickerHasMore_ = obj.value("has_more").toBool(false);
            if (stickerSearchQuery_.trimmed().isEmpty()) {
                persistStickersCache(tabSnapshot, stickerItems_);
            }
        }
        emit stickersChanged();
    });
}

void TelefamDesktopController::loadMoreStickers() {
    if (!stickersLoading_ && stickerHasMore_) {
        loadStickers(false);
    }
}

void TelefamDesktopController::sendStickerMessage(const QVariantMap& stickerObj) {
    if (selectedConversationId_.isEmpty()) return;
    const QString convId = selectedConversationId_;
    const QString peerId = selectedConversation().value("peer_user_id").toString();
    const QString mutId = QUuid::createUuid().toString(QUuid::WithoutBraces);
    const qint64 nowMs = QDateTime::currentMSecsSinceEpoch();
    const QString kind = stickerObj.value("kind", QStringLiteral("sticker")).toString();
    const QString title = stickerObj.value("title", QStringLiteral("Sticker")).toString();

    QVariantMap optimistic{
        {"id", mutId},
        {"client_mutation_id", mutId},
        {"conversation_id", convId},
        {"sender_id", userId_},
        {"kind", kind},
        {"body", title},
        {"preview_text", title},
        {"sticker_id", stickerObj.value("id")},
        {"sticker_title", title},
        {"sticker_emoji", stickerObj.value("emoji")},
        {"anim_preset", stickerObj.value("anim_preset", QStringLiteral("pigeon_wave"))},
        {"primary_color", stickerObj.value("primary_color", QStringLiteral("#4C9EEB"))},
        {"secondary_color", stickerObj.value("secondary_color", QStringLiteral("#7C3AED"))},
        {"accent_color", stickerObj.value("accent_color", QStringLiteral("#22C55E"))},
        {"created_at_ms", nowMs},
        {"delivery_status", QStringLiteral("sending")},
        {"pending", true}
    };
    messages_.append(optimistic);
    emit messagesChanged();
    playUiChime(QStringLiteral("send"));

    const QJsonObject payload{
        {"v", 3},
        {"kind", kind},
        {"text", title},
        {"sticker_id", stickerObj.value("id").toString()},
        {"title", title},
        {"subtitle", stickerObj.value("subtitle").toString()},
        {"emoji", stickerObj.value("emoji").toString()},
        {"anim_preset", stickerObj.value("anim_preset", QStringLiteral("pigeon_wave")).toString()},
        {"primary_color", stickerObj.value("primary_color", QStringLiteral("#4C9EEB")).toString()},
        {"secondary_color", stickerObj.value("secondary_color", QStringLiteral("#7C3AED")).toString()},
        {"accent_color", stickerObj.value("accent_color", QStringLiteral("#22C55E")).toString()}
    };
    ensurePeerSessionAndSend(convId, peerId, mutId, kind,
                             QJsonDocument(payload).toJson(QJsonDocument::Compact), optimistic);
}

void TelefamDesktopController::setVoiceViewOnce(bool v) {
    if (voiceViewOnce_ != v) {
        voiceViewOnce_ = v;
        emit voiceChatChanged();
    }
}

void TelefamDesktopController::setVoiceViewOnceTimerSec(int sec) {
    const int clamped = std::clamp(sec, 3, 60);
    if (voiceViewOnceTimerSec_ != clamped) {
        voiceViewOnceTimerSec_ = clamped;
        emit voiceChatChanged();
    }
}

void TelefamDesktopController::toggleVoiceRecording() {
    if (!isRecordingVoice_) {
        const QString dir = QStandardPaths::writableLocation(QStandardPaths::TempLocation);
        recordedVoicePath_ = dir + QStringLiteral("/telefam_voice_") + QUuid::createUuid().toString(QUuid::WithoutBraces) + QStringLiteral(".m4a");
        voiceRecordingMs_ = 0;
        isRecordingVoice_ = true;
        isPausedVoicePreview_ = false;
        voiceRecTimer_.start();
        playUiChime(QStringLiteral("record_start"));
#ifdef TELEFAM_HAS_QT_MULTIMEDIA
        auto* cap = new QMediaCaptureSession(this);
        auto* mic = new QAudioInput(QMediaDevices::defaultAudioInput(), cap);
        cap->setAudioInput(mic);
        auto* rec = new QMediaRecorder(cap);
        QMediaFormat fmt(QMediaFormat::MPEG4Audio);
        fmt.setAudioCodec(QMediaFormat::AudioCodec::AAC);
        rec->setMediaFormat(fmt);
        rec->setOutputLocation(QUrl::fromLocalFile(recordedVoicePath_));
        cap->setRecorder(rec);
        voiceRecorderObj_ = rec;
        rec->record();
#endif
        emit voiceChatChanged();
    } else if (!isPausedVoicePreview_) {
        isPausedVoicePreview_ = true;
        voiceRecTimer_.stop();
#ifdef TELEFAM_HAS_QT_MULTIMEDIA
        if (auto* rec = qobject_cast<QMediaRecorder*>(voiceRecorderObj_)) {
            rec->stop();
        }
#endif
        emit voiceChatChanged();
    } else {
        toggleVoicePreviewPlay();
    }
}

void TelefamDesktopController::cancelVoiceRecording() {
    voiceRecTimer_.stop();
#ifdef TELEFAM_HAS_QT_MULTIMEDIA
    if (auto* rec = qobject_cast<QMediaRecorder*>(voiceRecorderObj_)) {
        rec->stop();
        if (rec->parent()) rec->parent()->deleteLater();
        else rec->deleteLater();
    }
    if (auto* vp = qobject_cast<QMediaPlayer*>(voicePlayerObj_)) {
        vp->stop();
    }
#endif
    voiceRecorderObj_ = nullptr;
    if (!recordedVoicePath_.isEmpty()) {
        QFile::remove(recordedVoicePath_);
        recordedVoicePath_.clear();
    }
    isRecordingVoice_ = false;
    isPausedVoicePreview_ = false;
    voiceRecordingMs_ = 0;
    voiceViewOnce_ = false;
    emit voiceChatChanged();
}

void TelefamDesktopController::toggleVoicePreviewPlay() {
#ifdef TELEFAM_HAS_QT_MULTIMEDIA
    if (recordedVoicePath_.isEmpty() || !QFile::exists(recordedVoicePath_)) {
        showToast(QStringLiteral("Preview ready (") + QString::number(qMax(1, voiceRecordingMs_ / 1000)) + QStringLiteral("s)"));
        return;
    }
    auto* vp = qobject_cast<QMediaPlayer*>(voicePlayerObj_);
    if (!vp) {
        vp = new QMediaPlayer(this);
        vp->setAudioOutput(new QAudioOutput(vp));
        voicePlayerObj_ = vp;
    }
    if (vp->playbackState() == QMediaPlayer::PlayingState) {
        vp->pause();
    } else {
        vp->setSource(QUrl::fromLocalFile(recordedVoicePath_));
        vp->play();
    }
#else
    showToast(QStringLiteral("Voice preview ready"));
#endif
}

void TelefamDesktopController::sendRecordedVoiceNote() {
    if (selectedConversationId_.isEmpty()) return;
    const QString convId = selectedConversationId_;
    const QString peerId = selectedConversation().value("peer_user_id").toString();
    const QString mutId = QUuid::createUuid().toString(QUuid::WithoutBraces);
    const qint64 nowMs = QDateTime::currentMSecsSinceEpoch();
    const int durationMs = qMax(1000, voiceRecordingMs_);
    const bool vo = voiceViewOnce_;
    const int voTimer = vo ? voiceViewOnceTimerSec_ : 0;

    QByteArray audioBytes;
    if (!recordedVoicePath_.isEmpty() && QFile::exists(recordedVoicePath_)) {
        QFile f(recordedVoicePath_);
        if (f.open(QIODevice::ReadOnly)) {
            audioBytes = f.readAll();
            f.close();
        }
    }
    if (audioBytes.isEmpty()) {
        // Minimal silent WAV fallback when no mic hardware is present in test env
        audioBytes = QByteArrayLiteral("RIFF$\0\0\0WAVEfmt \x10\0\0\0\x01\0\x01\0\x80>\0\0\x00}\0\0\x02\0\x10\0data\0\0\0\0");
    }
    const QByteArray compressedAudio = TelefamSignalEngine::compressAggressive(audioBytes);
    cancelVoiceRecording();

    QVariantMap optimistic{
        {"id", mutId},
        {"client_mutation_id", mutId},
        {"conversation_id", convId},
        {"sender_id", userId_},
        {"kind", QStringLiteral("voice")},
        {"body", vo ? QStringLiteral("View-once voice note") : QStringLiteral("Voice message")},
        {"preview_text", vo ? QStringLiteral("View-once voice note") : QStringLiteral("Voice message")},
        {"duration_ms", durationMs},
        {"is_view_once", vo},
        {"view_once_timer_sec", voTimer},
        {"created_at_ms", nowMs},
        {"delivery_status", QStringLiteral("sending")},
        {"pending", true}
    };
    messages_.append(optimistic);
    emit messagesChanged();
    playUiChime(QStringLiteral("send"));

    const QJsonObject metaPayload{
        {"v", 3},
        {"kind", QStringLiteral("voice")},
        {"text", vo ? QStringLiteral("View-once voice note") : QStringLiteral("Voice message")},
        {"vo_timer", voTimer}
    };
    const auto env = signalEngine_.encryptForPeer(peerId, convId, userId_, mutId,
                                                  QJsonDocument(metaPayload).toJson(QJsonDocument::Compact));
    persistSignalStateToVault();

    const QJsonObject reqObj{
        {"client_mutation_id", mutId},
        {"audio_base64", QString::fromLatin1(compressedAudio.toBase64())},
        {"duration_ms", durationMs},
        {"is_view_once", vo},
        {"view_once_timer_sec", voTimer},
        {"e2ee_version", 3},
        {"ciphertext", env.ciphertextBase64},
        {"e2ee_header", env.header}
    };

    postJson(QStringLiteral("/v1/conversations/") + convId + QStringLiteral("/voice"), reqObj, true,
             [this, convId, mutId](int status, const QByteArray& raw) {
        if (status >= 200 && status < 300) {
            const auto msgObj = QJsonDocument::fromJson(raw).object().value("message").toObject();
            const QString serverId = msgObj.value("id").toString();
            const QString deliv = msgObj.value("delivery_status").toString(QStringLiteral("sent"));
            for (int i = 0; i < messages_.size(); ++i) {
                auto m = messages_[i].toMap();
                if (m.value("client_mutation_id").toString() == mutId || m.value("id").toString() == mutId) {
                    if (!serverId.isEmpty()) m.insert("id", serverId);
                    m.insert("pending", false);
                    m.insert("delivery_status", deliv);
                    messages_[i] = m;
                    emit messagesChanged();
                    break;
                }
            }
        }
    });
}

void TelefamDesktopController::playMessageVoice(const QString& messageId, bool isOutgoing, bool isViewOnce, int timerSec) {
    if (isViewOnce && isOutgoing) {
        showToast(QStringLiteral("Only the receiver can open view-once voice notes"));
        return;
    }
    if (playingVoiceMessageId_ == messageId) {
        playingVoiceMessageId_.clear();
        activeViewOnceRemainingSec_ = 0;
        viewOnceCountdownTimer_.stop();
#ifdef TELEFAM_HAS_QT_MULTIMEDIA
        if (auto* vp = qobject_cast<QMediaPlayer*>(voicePlayerObj_)) vp->stop();
#endif
        emit voiceChatChanged();
        return;
    }

    getJson(QStringLiteral("/v1/messages/") + messageId + QStringLiteral("/voice"),
            [this, messageId, isViewOnce, timerSec](int status, const QByteArray& raw) {
        if (status < 200 || status >= 300) {
            showToast(QStringLiteral("Voice note unavailable or already removed"));
            return;
        }
        const auto obj = QJsonDocument::fromJson(raw).object();
        const QByteArray packed = QByteArray::fromBase64(obj.value("audio_base64").toString().toLatin1());
        const QByteArray audioBytes = TelefamSignalEngine::decompressAggressive(packed);
        const QString tmpPath = QStandardPaths::writableLocation(QStandardPaths::TempLocation) +
                                QStringLiteral("/telefam_play_") + messageId + QStringLiteral(".m4a");
        QFile f(tmpPath);
        if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
            f.write(audioBytes);
            f.close();
        }
        playingVoiceMessageId_ = messageId;
        if (isViewOnce) {
            activeViewOnceRemainingSec_ = timerSec > 0 ? timerSec : 10;
            viewOnceCountdownTimer_.start();
        }
        emit voiceChatChanged();
#ifdef TELEFAM_HAS_QT_MULTIMEDIA
        auto* vp = qobject_cast<QMediaPlayer*>(voicePlayerObj_);
        if (!vp) {
            vp = new QMediaPlayer(this);
            vp->setAudioOutput(new QAudioOutput(vp));
            voicePlayerObj_ = vp;
        }
        vp->setSource(QUrl::fromLocalFile(tmpPath));
        vp->play();
#endif
    });
}

void TelefamDesktopController::performConversationMemberAction(const QString& convId, const QString& action, bool value) {
    QJsonObject body;
    if (action == QStringLiteral("pin")) body.insert("pinned", value);
    else if (action == QStringLiteral("mute")) body.insert("muted", value);
    else if (action == QStringLiteral("archive")) body.insert("archived", value);
    else if (action == QStringLiteral("delete")) body.insert("deleted", value);
    else if (action == QStringLiteral("unread")) body.insert("manual_unread", value);

    sendCustomJson(QByteArrayLiteral("PATCH"),
                   QStringLiteral("/v1/conversations/") + convId + QStringLiteral("/member"),
                   QJsonDocument(body).toJson(QJsonDocument::Compact), true,
                   [this, convId, action, value](int status, const QByteArray&) {
        if (status >= 200 && status < 300) {
            for (int i = 0; i < conversations_.size(); ++i) {
                auto cm = conversations_[i].toMap();
                if (cm.value("id").toString() == convId) {
                    if (action == QStringLiteral("pin")) cm.insert("is_pinned", value);
                    else if (action == QStringLiteral("mute")) cm.insert("is_muted", value);
                    else if (action == QStringLiteral("archive")) cm.insert("is_archived", value);
                    else if (action == QStringLiteral("delete")) cm.insert("is_deleted", value);
                    else if (action == QStringLiteral("unread")) {
                        cm.insert("manual_unread", value);
                        cm.insert("unread_count", value ? qMax(1, cm.value("unread_count").toInt()) : 0);
                    }
                    conversations_[i] = cm;
                    break;
                }
            }
            if ((action == QStringLiteral("delete") || action == QStringLiteral("archive")) && value && convId == selectedConversationId_) {
                selectConversation(QString());
            }
            emit conversationsChanged();
        }
    });
}

void TelefamDesktopController::toggleConversationSelection(const QString& convId) {
    if (selectedConversationIds_.contains(convId)) selectedConversationIds_.removeAll(convId);
    else selectedConversationIds_.append(convId);
    emit chatSelectionChanged();
}

void TelefamDesktopController::clearConversationSelection() {
    if (!selectedConversationIds_.isEmpty()) {
        selectedConversationIds_.clear();
        emit chatSelectionChanged();
    }
}

void TelefamDesktopController::performBulkConversationAction(const QString& action) {
    if (selectedConversationIds_.isEmpty()) return;
    QJsonArray ids;
    for (const auto& id : selectedConversationIds_) ids.append(id);
    const QStringList affected = selectedConversationIds_;

    postJson(QStringLiteral("/v1/conversations/bulk"),
             QJsonObject{{"conversation_ids", ids}, {"action", action}}, true,
             [this, affected, action](int status, const QByteArray&) {
        if (status >= 200 && status < 300) {
            for (int i = 0; i < conversations_.size(); ++i) {
                auto cm = conversations_[i].toMap();
                if (affected.contains(cm.value("id").toString())) {
                    if (action == QStringLiteral("delete")) cm.insert("is_deleted", true);
                    else if (action == QStringLiteral("archive")) cm.insert("is_archived", true);
                    conversations_[i] = cm;
                }
            }
            if (affected.contains(selectedConversationId_)) selectConversation(QString());
            clearConversationSelection();
            emit conversationsChanged();
        }
    });
}

void TelefamDesktopController::updateActiveConversationTheme(const QString& themeId, const QString& bubbleColorHex) {
    if (selectedConversationId_.isEmpty()) return;
    const QString cid = selectedConversationId_;
    sendCustomJson(QByteArrayLiteral("PATCH"),
                   QStringLiteral("/v1/conversations/") + cid + QStringLiteral("/theme"),
                   QJsonDocument(QJsonObject{
                       {"theme_id", themeId},
                       {"bubble_color_hex", bubbleColorHex}
                   }).toJson(QJsonDocument::Compact),
                   true,
                   [this, cid, themeId, bubbleColorHex](int status, const QByteArray&) {
        if (status >= 200 && status < 300) {
            for (int i = 0; i < conversations_.size(); ++i) {
                auto cm = conversations_[i].toMap();
                if (cm.value("id").toString() == cid) {
                    cm.insert("theme_id", themeId);
                    cm.insert("bubble_color_hex", bubbleColorHex);
                    conversations_[i] = cm;
                    emit conversationsChanged();
                    emit selectedConversationChanged();
                    break;
                }
            }
            showToast(QStringLiteral("Chat theme updated"));
        } else {
            showToast(QStringLiteral("Theme change restricted by privacy settings"));
        }
    });
}

void TelefamDesktopController::loadMediaLinksDocs(const QString& kind) {
    if (selectedConversationId_.isEmpty() || isOffline_) return;
    mediaFilterLoading_ = true;
    emit mediaFilterChanged();
    const QString peerId = selectedConversation().value("peer_user_id").toString();

    getJson(QStringLiteral("/v1/conversations/") + selectedConversationId_ + QStringLiteral("/messages?limit=40&kind=") + kind,
            [this, peerId](int status, const QByteArray& raw) {
        mediaFilterLoading_ = false;
        if (status >= 200 && status < 300) {
            const auto arr = QJsonDocument::fromJson(raw).object().value("messages").toArray();
            QVariantList items;
            for (const auto& v : arr) items.append(decodeMessageObject(v.toObject(), peerId));
            mediaFilterItems_ = items;
        }
        emit mediaFilterChanged();
    });
}

void TelefamDesktopController::flagScreenshotAttempt() {
    if (selectedConversationId_.isEmpty()) return;
    screenshotFlaggedNotice_ = QStringLiteral("Screenshot flagged");
    emit chatRealtimeChanged();
    if (!isOffline_) {
        postJson(QStringLiteral("/v1/conversations/") + selectedConversationId_ + QStringLiteral("/screenshot-flagged"),
                 QJsonObject{}, true, [](int, const QByteArray&) {});
    }
}

void TelefamDesktopController::toggleBlockSelectedChatPeer() {
    const auto cm = selectedConversation();
    const QString peerId = cm.value("peer_user_id").toString();
    if (peerId.isEmpty() || isOffline_) return;
    const bool nextBlock = !cm.value("is_blocked").toBool();
    const QByteArray verb = nextBlock ? QByteArrayLiteral("POST") : QByteArrayLiteral("DELETE");
    sendCustomJson(verb, QStringLiteral("/v1/users/") + peerId + QStringLiteral("/block"),
                   QByteArrayLiteral("{}"), true, [this, peerId, nextBlock](int status, const QByteArray&) {
        if (status >= 200 && status < 300) {
            for (int i = 0; i < conversations_.size(); ++i) {
                auto c = conversations_[i].toMap();
                if (c.value("peer_user_id").toString() == peerId) {
                    c.insert("is_blocked", nextBlock);
                    conversations_[i] = c;
                }
            }
            emit conversationsChanged();
            emit selectedConversationChanged();
            showToast(nextBlock ? QStringLiteral("User blocked") : QStringLiteral("User unblocked"));
        }
    });
}

void TelefamDesktopController::playUiChime(const QString& kind) {
#ifdef TELEFAM_HAS_QT_MULTIMEDIA
    const double freq = (kind == QStringLiteral("send")) ? 740.0 : (kind == QStringLiteral("receive") ? 587.33 : 480.0);
    const int sampleRate = 22050;
    const int totalSamples = sampleRate / 18; // ~55ms subtle tap/send chime
    QByteArray pcm(totalSamples * 2, 0);
    qint16* samples = reinterpret_cast<qint16*>(pcm.data());
    for (int i = 0; i < totalSamples; ++i) {
        const double t = static_cast<double>(i) / sampleRate;
        const double env = (1.0 - static_cast<double>(i) / totalSamples);
        const double val = std::sin(2.0 * 3.14159265 * freq * t) * env * 2200.0;
        samples[i] = static_cast<qint16>(val);
    }
    QAudioFormat fmt;
    fmt.setSampleRate(sampleRate);
    fmt.setChannelCount(1);
    fmt.setSampleFormat(QAudioFormat::Int16);
    auto* sink = new QAudioSink(QMediaDevices::defaultAudioOutput(), fmt, this);
    auto* buf = new QBuffer(sink);
    buf->setData(pcm);
    buf->open(QIODevice::ReadOnly);
    connect(sink, &QAudioSink::stateChanged, sink, [sink](QAudio::State st) {
        if (st == QAudio::IdleState || st == QAudio::StoppedState) {
            sink->deleteLater();
        }
    });
    sink->start(buf);
#else
    Q_UNUSED(kind);
#endif
}
