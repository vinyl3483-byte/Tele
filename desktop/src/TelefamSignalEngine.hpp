#ifndef TELEFAM_SIGNAL_ENGINE_HPP
#define TELEFAM_SIGNAL_ENGINE_HPP

#include <QByteArray>
#include <QJsonObject>
#include <QMap>
#include <QString>
#include <array>
#include <cstdint>

class TelefamSignalEngine {
public:
    struct EncryptedEnvelope {
        bool ok = false;
        QString ciphertextBase64;
        QJsonObject header;
    };

    TelefamSignalEngine() = default;

    void loadOrInitializeFromJson(const QByteArray& stateJson);
    QByteArray serializeStateJson() const;

    QJsonObject buildUploadBundlePayload();

    bool hasSessionForPeer(const QString& peerUserId) const;
    QString safetyNumberForPeer(const QString& peerUserId, const QString& peerIdentityPubB64) const;

    bool initSessionFromClaimedBundle(const QString& peerUserId, const QJsonObject& bundle);
    EncryptedEnvelope encryptForPeer(
        const QString& peerUserId,
        const QString& convId,
        const QString& senderId,
        const QString& clientMutationId,
        const QByteArray& plaintextBytes
    );
    QByteArray decryptMessage(
        const QString& myUserId,
        const QString& senderId,
        const QString& peerUserId,
        const QString& convId,
        const QString& clientMutationId,
        const QString& ciphertextBase64,
        const QJsonObject& header
    );

    static QByteArray compressAggressive(const QByteArray& raw);
    static QByteArray decompressAggressive(const QByteArray& packed);

    static std::array<uint8_t, 32> x25519PublicKey(const std::array<uint8_t, 32>& priv);
    static std::array<uint8_t, 32> x25519SharedSecret(const std::array<uint8_t, 32>& priv, const std::array<uint8_t, 32>& pub);

private:
    struct RatchetSession {
        QString peerUserId;
        QString peerIdentityPubB64;
        QByteArray rootKey;
        QByteArray sendChainKey;
        QByteArray recvChainKey;
        std::array<uint8_t, 32> dhSendPriv{};
        std::array<uint8_t, 32> dhSendPub{};
        std::array<uint8_t, 32> dhRecvPub{};
        bool hasDhRecv = false;
        int sendCounter = 0;
        int prevSendCounter = 0;
        int recvCounter = 0;
        QString pendingEphemeralPubB64;
        int pendingPrekeyId = -1;
        QMap<QString, QByteArray> skippedKeys;
    };

    struct KeyPair {
        std::array<uint8_t, 32> priv{};
        std::array<uint8_t, 32> pub{};
    };

    static KeyPair generateX25519Pair();
    static QByteArray hmacSha256(const QByteArray& key, const QByteArray& data);
    static QByteArray hkdfSha256(const QByteArray& salt, const QByteArray& ikm, const QByteArray& info, int outLen);
    static std::pair<QByteArray, QByteArray> kdfRootKey(const QByteArray& rk, const QByteArray& dhOut);
    static std::pair<QByteArray, QByteArray> kdfChainKey(const QByteArray& ck);

    static QByteArray aes256GcmEncrypt(const QByteArray& key32, const QByteArray& nonce12, const QByteArray& aad, const QByteArray& pt);
    static QByteArray aes256GcmDecrypt(const QByteArray& key32, const QByteArray& nonce12, const QByteArray& aad, const QByteArray& ctWithTag);

    bool initialized_ = false;
    int registrationId_ = 1;
    KeyPair identityKey_;
    int signedPreKeyId_ = 1;
    KeyPair signedPreKey_;
    QByteArray signedPreKeySig_;
    QMap<int, KeyPair> oneTimePreKeys_;
    QMap<QString, RatchetSession> sessions_;
};

#endif
