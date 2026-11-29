#include "TelefamSignalEngine.hpp"

#include <QCryptographicHash>
#include <QJsonArray>
#include <QJsonDocument>
#include <QMessageAuthenticationCode>
#include <QRandomGenerator>
#include <algorithm>
#include <cstring>
#include <vector>

namespace {

using gf = int64_t[16];

static void car25519(gf o) {
    for (int i = 0; i < 16; ++i) {
        o[i] += (1LL << 16);
        int64_t c = o[i] >> 16;
        o[(i + 1) * (i < 15)] += c - 1 + 37 * (c - 1) * (i == 15);
        o[i] -= c << 16;
    }
}

static void sel25519(gf p, gf q, int b) {
    int64_t c = ~(b - 1);
    for (int i = 0; i < 16; ++i) {
        int64_t t = c & (p[i] ^ q[i]);
        p[i] ^= t;
        q[i] ^= t;
    }
}

static void pack25519(uint8_t* o, const gf n) {
    gf m, t;
    for (int i = 0; i < 16; ++i) t[i] = n[i];
    car25519(t);
    car25519(t);
    car25519(t);
    for (int j = 0; j < 2; ++j) {
        m[0] = t[0] - 0xffed;
        for (int i = 1; i < 15; ++i) {
            m[i] = t[i] - 0xffff - ((m[i - 1] >> 16) & 1);
            m[i - 1] &= 0xffff;
        }
        m[15] = t[15] - 0x7fff - ((m[14] >> 16) & 1);
        int b = static_cast<int>((m[15] >> 16) & 1);
        m[14] &= 0xffff;
        sel25519(t, m, 1 - b);
    }
    for (int i = 0; i < 16; ++i) {
        o[2 * i] = static_cast<uint8_t>(t[i] & 0xff);
        o[2 * i + 1] = static_cast<uint8_t>(t[i] >> 8);
    }
}

static void unpack25519(gf o, const uint8_t* n) {
    for (int i = 0; i < 16; ++i) {
        o[i] = static_cast<int64_t>(n[2 * i]) + (static_cast<int64_t>(n[2 * i + 1]) << 8);
    }
    o[15] &= 0x7fff;
}

static void A(gf o, const gf a, const gf b) {
    for (int i = 0; i < 16; ++i) o[i] = a[i] + b[i];
}

static void Z(gf o, const gf a, const gf b) {
    for (int i = 0; i < 16; ++i) o[i] = a[i] - b[i];
}

static void M(gf o, const gf a, const gf b) {
    int64_t t[31]{};
    for (int i = 0; i < 16; ++i) {
        for (int j = 0; j < 16; ++j) {
            t[i + j] += a[i] * b[j];
        }
    }
    for (int i = 0; i < 15; ++i) t[i] += 38 * t[i + 16];
    for (int i = 0; i < 16; ++i) o[i] = t[i];
    car25519(o);
    car25519(o);
}

static void S(gf o, const gf a) { M(o, a, a); }

static void inv25519(gf o, const gf i) {
    gf c;
    for (int a = 0; a < 16; ++a) c[a] = i[a];
    for (int a = 253; a >= 0; --a) {
        S(c, c);
        if (a != 2 && a != 4) M(c, c, i);
    }
    for (int a = 0; a < 16; ++a) o[a] = c[a];
}

static void scalarmult25519(uint8_t* q, const uint8_t* n, const uint8_t* p) {
    uint8_t z[32];
    gf x[80];
    int64_t a[16]{}, b[16]{1}, c[16]{}, d[16]{}, e[16]{}, f[16]{};
    for (int i = 0; i < 31; ++i) z[i] = n[i];
    z[31] = (n[31] & 127) | 64;
    z[0] &= 248;
    unpack25519(x[0], p);
    for (int i = 0; i < 16; ++i) {
        b[i] = x[0][i];
        d[i] = a[i] = c[i] = 0;
    }
    a[0] = d[0] = 1;
    gf gf121665{};
    gf121665[0] = 0xdb41;
    gf121665[1] = 1;

    for (int i = 254; i >= 0; --i) {
        int r = (z[i >> 3] >> (i & 7)) & 1;
        sel25519(a, b, r);
        sel25519(c, d, r);
        A(e, a, c);
        Z(a, a, c);
        A(c, b, d);
        Z(b, b, d);
        S(d, e);
        S(f, a);
        M(a, c, a);
        M(c, b, e);
        A(e, a, c);
        Z(a, a, c);
        S(b, a);
        Z(c, d, f);
        M(a, c, gf121665);
        A(a, a, d);
        M(c, c, a);
        M(a, d, f);
        M(d, b, x[0]);
        S(b, e);
        sel25519(a, b, r);
        sel25519(c, d, r);
    }
    inv25519(c, c);
    M(a, a, c);
    pack25519(q, a);
}

// Clean self-contained AES-256 + GCM (NIST SP 800-38D)
static const uint8_t kSbox[256] = {
    0x63,0x7c,0x77,0x7b,0xf2,0x6b,0x6f,0xc5,0x30,0x01,0x67,0x2b,0xfe,0xd7,0xab,0x76,
    0xca,0x82,0xc9,0x7d,0xfa,0x59,0x47,0xf0,0xad,0xd4,0xa2,0xaf,0x9c,0xa4,0x72,0xc0,
    0xb7,0xfd,0x93,0x26,0x36,0x3f,0xf7,0xcc,0x34,0xa5,0xe5,0xf1,0x71,0xd8,0x31,0x15,
    0x04,0xc7,0x23,0xc3,0x18,0x96,0x05,0x9a,0x07,0x12,0x80,0xe2,0xeb,0x27,0xb2,0x75,
    0x09,0x83,0x2c,0x1a,0x1b,0x6e,0x5a,0xa0,0x52,0x3b,0xd6,0xb3,0x29,0xe3,0x2f,0x84,
    0x53,0xd1,0x00,0xed,0x20,0xfc,0xb1,0x5b,0x6a,0xcb,0xbe,0x39,0x4a,0x4c,0x58,0xcf,
    0xd0,0xef,0xaa,0xfb,0x43,0x4d,0x33,0x85,0x45,0xf9,0x02,0x7f,0x50,0x3c,0x9f,0xa8,
    0x51,0xa3,0x40,0x8f,0x92,0x9d,0x38,0xf5,0xbc,0xb6,0xda,0x21,0x10,0xff,0xf3,0xd2,
    0xcd,0x0c,0x13,0xec,0x5f,0x97,0x44,0x17,0xc4,0xa7,0x7e,0x3d,0x64,0x5d,0x19,0x73,
    0x60,0x81,0x4f,0xdc,0x22,0x2a,0x90,0x88,0x46,0xee,0xb8,0x14,0xde,0x5e,0x0b,0xdb,
    0xe0,0x32,0x3a,0x0a,0x49,0x06,0x24,0x5c,0xc2,0xd3,0xac,0x62,0x91,0x95,0xe4,0x79,
    0xe7,0xc8,0x37,0x6d,0x8d,0xd5,0x4e,0xa9,0x6c,0x56,0xf4,0xea,0x65,0x7a,0xae,0x08,
    0xba,0x78,0x25,0x2e,0x1c,0xa6,0xb4,0xc6,0xe8,0xdd,0x74,0x1f,0x4b,0xbd,0x8b,0x8a,
    0x70,0x3e,0xb5,0x66,0x48,0x03,0xf6,0x0e,0x61,0x35,0x57,0xb9,0x86,0xc1,0x1d,0x9e,
    0xe1,0xf8,0x98,0x11,0x69,0xd9,0x8e,0x94,0x9b,0x1e,0x87,0xe9,0xce,0x55,0x28,0xdf,
    0x8c,0xa1,0x89,0x0d,0xbf,0xe6,0x42,0x68,0x41,0x99,0x2d,0x0f,0xb0,0x54,0xbb,0x16
};

inline uint8_t xtime(uint8_t x) { return static_cast<uint8_t>((x << 1) ^ ((x & 0x80) ? 0x1b : 0x00)); }

static void aes256KeyExpand(const uint8_t key[32], uint8_t rk[240]) {
    static const uint8_t rcon[8] = {0x01,0x02,0x04,0x08,0x10,0x20,0x40,0x80};
    std::memcpy(rk, key, 32);
    int i = 8;
    int r = 0;
    uint8_t temp[4];
    while (i < 60) {
        std::memcpy(temp, rk + (i - 1) * 4, 4);
        if (i % 8 == 0) {
            uint8_t t = temp[0];
            temp[0] = kSbox[temp[1]] ^ rcon[r++];
            temp[1] = kSbox[temp[2]];
            temp[2] = kSbox[temp[3]];
            temp[3] = kSbox[t];
        } else if (i % 8 == 4) {
            for (int j = 0; j < 4; ++j) temp[j] = kSbox[temp[j]];
        }
        for (int j = 0; j < 4; ++j) rk[i * 4 + j] = rk[(i - 8) * 4 + j] ^ temp[j];
        ++i;
    }
}

static void aes256EncryptBlock(const uint8_t rk[240], const uint8_t in[16], uint8_t out[16]) {
    uint8_t st[16];
    for (int i = 0; i < 16; ++i) st[i] = in[i] ^ rk[i];
    for (int round = 1; round <= 14; ++round) {
        for (int i = 0; i < 16; ++i) st[i] = kSbox[st[i]];
        uint8_t t1 = st[1]; st[1] = st[5]; st[5] = st[9]; st[9] = st[13]; st[13] = t1;
        uint8_t t2 = st[2]; st[2] = st[10]; st[10] = t2;
        t2 = st[6]; st[6] = st[14]; st[14] = t2;
        uint8_t t3 = st[15]; st[15] = st[11]; st[11] = st[7]; st[7] = st[3]; st[3] = t3;
        if (round < 14) {
            for (int c = 0; c < 4; ++c) {
                uint8_t a0 = st[c*4], a1 = st[c*4+1], a2 = st[c*4+2], a3 = st[c*4+3];
                uint8_t xr = a0 ^ a1 ^ a2 ^ a3;
                st[c*4]   ^= xr ^ xtime(a0 ^ a1);
                st[c*4+1] ^= xr ^ xtime(a1 ^ a2);
                st[c*4+2] ^= xr ^ xtime(a2 ^ a3);
                st[c*4+3] ^= xr ^ xtime(a3 ^ a0);
            }
        }
        const uint8_t* rkp = rk + round * 16;
        for (int i = 0; i < 16; ++i) st[i] ^= rkp[i];
    }
    std::memcpy(out, st, 16);
}

static void gf128Mul(const uint8_t x[16], const uint8_t y[16], uint8_t out[16]) {
    uint8_t z[16]{};
    uint8_t v[16];
    std::memcpy(v, y, 16);
    for (int i = 0; i < 128; ++i) {
        if ((x[i >> 3] >> (7 - (i & 7))) & 1) {
            for (int j = 0; j < 16; ++j) z[j] ^= v[j];
        }
        bool lsb = (v[15] & 1) != 0;
        for (int j = 15; j > 0; --j) v[j] = static_cast<uint8_t>((v[j] >> 1) | ((v[j - 1] & 1) << 7));
        v[0] >>= 1;
        if (lsb) v[0] ^= 0xe1;
    }
    std::memcpy(out, z, 16);
}

static void ghash(const uint8_t h[16], const QByteArray& aad, const QByteArray& ct, uint8_t out[16]) {
    std::memset(out, 0, 16);
    auto feed = [&](const QByteArray& d) {
        for (int off = 0; off < d.size(); off += 16) {
            uint8_t blk[16]{};
            int n = std::min(16, static_cast<int>(d.size()) - off);
            std::memcpy(blk, d.constData() + off, n);
            for (int j = 0; j < 16; ++j) out[j] ^= blk[j];
            gf128Mul(out, h, out);
        }
    };
    feed(aad);
    feed(ct);
    uint8_t lenBlk[16]{};
    uint64_t aadBits = static_cast<uint64_t>(aad.size()) * 8ULL;
    uint64_t ctBits = static_cast<uint64_t>(ct.size()) * 8ULL;
    for (int i = 0; i < 8; ++i) {
        lenBlk[7 - i] = static_cast<uint8_t>(aadBits >> (i * 8));
        lenBlk[15 - i] = static_cast<uint8_t>(ctBits >> (i * 8));
    }
    for (int j = 0; j < 16; ++j) out[j] ^= lenBlk[j];
    gf128Mul(out, h, out);
}

static void inc32(uint8_t ctr[16]) {
    uint32_t v = (static_cast<uint32_t>(ctr[12]) << 24) |
                 (static_cast<uint32_t>(ctr[13]) << 16) |
                 (static_cast<uint32_t>(ctr[14]) << 8) |
                 static_cast<uint32_t>(ctr[15]);
    ++v;
    ctr[12] = static_cast<uint8_t>(v >> 24);
    ctr[13] = static_cast<uint8_t>(v >> 16);
    ctr[14] = static_cast<uint8_t>(v >> 8);
    ctr[15] = static_cast<uint8_t>(v);
}

static QByteArray randomBytes(int len) {
    QByteArray out(len, 0);
    auto* rg = QRandomGenerator::system();
    for (int i = 0; i < len; i += 4) {
        uint32_t r = rg->generate();
        int take = std::min(4, len - i);
        std::memcpy(out.data() + i, &r, take);
    }
    return out;
}

static QString toB64(const std::array<uint8_t, 32>& arr) {
    return QString::fromLatin1(QByteArray(reinterpret_cast<const char*>(arr.data()), 32).toBase64());
}

static bool fromB64(const QString& s, std::array<uint8_t, 32>& out) {
    QByteArray b = QByteArray::fromBase64(s.toLatin1());
    if (b.size() != 32) return false;
    std::memcpy(out.data(), b.constData(), 32);
    return true;
}

} // namespace

std::array<uint8_t, 32> TelefamSignalEngine::x25519PublicKey(const std::array<uint8_t, 32>& priv) {
    uint8_t base[32]{9};
    std::array<uint8_t, 32> pub{};
    scalarmult25519(pub.data(), priv.data(), base);
    return pub;
}

std::array<uint8_t, 32> TelefamSignalEngine::x25519SharedSecret(const std::array<uint8_t, 32>& priv, const std::array<uint8_t, 32>& pub) {
    std::array<uint8_t, 32> out{};
    scalarmult25519(out.data(), priv.data(), pub.data());
    return out;
}

TelefamSignalEngine::KeyPair TelefamSignalEngine::generateX25519Pair() {
    KeyPair kp;
    QByteArray rnd = randomBytes(32);
    std::memcpy(kp.priv.data(), rnd.constData(), 32);
    kp.priv[0] &= 248;
    kp.priv[31] &= 127;
    kp.priv[31] |= 64;
    kp.pub = x25519PublicKey(kp.priv);
    return kp;
}

QByteArray TelefamSignalEngine::hmacSha256(const QByteArray& key, const QByteArray& data) {
    return QMessageAuthenticationCode::hash(data, key, QCryptographicHash::Sha256);
}

QByteArray TelefamSignalEngine::hkdfSha256(const QByteArray& salt, const QByteArray& ikm, const QByteArray& info, int outLen) {
    QByteArray realSalt = salt.isEmpty() ? QByteArray(32, 0) : salt;
    QByteArray prk = hmacSha256(realSalt, ikm);
    QByteArray okm;
    QByteArray t;
    uint8_t counter = 1;
    while (okm.size() < outLen) {
        QByteArray msg = t + info + QByteArray(1, static_cast<char>(counter));
        t = hmacSha256(prk, msg);
        okm.append(t);
        ++counter;
    }
    return okm.left(outLen);
}

std::pair<QByteArray, QByteArray> TelefamSignalEngine::kdfRootKey(const QByteArray& rk, const QByteArray& dhOut) {
    QByteArray derived = hkdfSha256(rk, dhOut, QByteArrayLiteral("TelefamSignal_Ratchet_V3"), 64);
    return {derived.left(32), derived.mid(32, 32)};
}

std::pair<QByteArray, QByteArray> TelefamSignalEngine::kdfChainKey(const QByteArray& ck) {
    QByteArray mk = hmacSha256(ck, QByteArray(1, 0x01));
    QByteArray nextCk = hmacSha256(ck, QByteArray(1, 0x02));
    return {nextCk, mk};
}

QByteArray TelefamSignalEngine::aes256GcmEncrypt(const QByteArray& key32, const QByteArray& nonce12, const QByteArray& aad, const QByteArray& pt) {
    if (key32.size() != 32 || nonce12.size() != 12) return {};
    uint8_t rk[240];
    aes256KeyExpand(reinterpret_cast<const uint8_t*>(key32.constData()), rk);

    uint8_t zero[16]{};
    uint8_t h[16]{};
    aes256EncryptBlock(rk, zero, h);

    uint8_t j0[16]{};
    std::memcpy(j0, nonce12.constData(), 12);
    j0[15] = 1;

    uint8_t ctr[16];
    std::memcpy(ctr, j0, 16);

    QByteArray ct(pt.size(), 0);
    for (int off = 0; off < pt.size(); off += 16) {
        inc32(ctr);
        uint8_t ks[16]{};
        aes256EncryptBlock(rk, ctr, ks);
        int n = std::min(16, static_cast<int>(pt.size()) - off);
        for (int i = 0; i < n; ++i) {
            ct[off + i] = static_cast<char>(static_cast<uint8_t>(pt[off + i]) ^ ks[i]);
        }
    }

    uint8_t s[16]{};
    ghash(h, aad, ct, s);
    uint8_t ej0[16]{};
    aes256EncryptBlock(rk, j0, ej0);
    QByteArray tag(16, 0);
    for (int i = 0; i < 16; ++i) tag[i] = static_cast<char>(s[i] ^ ej0[i]);
    return ct + tag;
}

QByteArray TelefamSignalEngine::aes256GcmDecrypt(const QByteArray& key32, const QByteArray& nonce12, const QByteArray& aad, const QByteArray& ctWithTag) {
    if (key32.size() != 32 || nonce12.size() != 12 || ctWithTag.size() < 16) return {};
    QByteArray ct = ctWithTag.left(ctWithTag.size() - 16);
    QByteArray tag = ctWithTag.right(16);

    uint8_t rk[240];
    aes256KeyExpand(reinterpret_cast<const uint8_t*>(key32.constData()), rk);

    uint8_t zero[16]{};
    uint8_t h[16]{};
    aes256EncryptBlock(rk, zero, h);

    uint8_t j0[16]{};
    std::memcpy(j0, nonce12.constData(), 12);
    j0[15] = 1;

    uint8_t s[16]{};
    ghash(h, aad, ct, s);
    uint8_t ej0[16]{};
    aes256EncryptBlock(rk, j0, ej0);
    uint8_t diff = 0;
    for (int i = 0; i < 16; ++i) {
        diff |= static_cast<uint8_t>(tag[i]) ^ (s[i] ^ ej0[i]);
    }
    if (diff != 0) return {};

    uint8_t ctr[16];
    std::memcpy(ctr, j0, 16);
    QByteArray pt(ct.size(), 0);
    for (int off = 0; off < ct.size(); off += 16) {
        inc32(ctr);
        uint8_t ks[16]{};
        aes256EncryptBlock(rk, ctr, ks);
        int n = std::min(16, static_cast<int>(ct.size()) - off);
        for (int i = 0; i < n; ++i) {
            pt[off + i] = static_cast<char>(static_cast<uint8_t>(ct[off + i]) ^ ks[i]);
        }
    }
    return pt;
}

QByteArray TelefamSignalEngine::compressAggressive(const QByteArray& raw) {
    if (raw.isEmpty()) return {};
    QByteArray comp = qCompress(raw, 9);
    if (!comp.isEmpty() && comp.size() + 4 < raw.size() + 4) {
        return QByteArray("TFQ9") + comp;
    }
    return QByteArray("TFZ0") + raw;
}

QByteArray TelefamSignalEngine::decompressAggressive(const QByteArray& packed) {
    if (packed.startsWith("TFQ9")) {
        return qUncompress(packed.mid(4));
    }
    if (packed.startsWith("TFZ0")) {
        return packed.mid(4);
    }
    return packed;
}

void TelefamSignalEngine::loadOrInitializeFromJson(const QByteArray& stateJson) {
    sessions_.clear();
    oneTimePreKeys_.clear();
    QJsonObject obj = QJsonDocument::fromJson(stateJson).object();
    if (!obj.isEmpty() &&
        fromB64(obj.value("ik_priv").toString(), identityKey_.priv) &&
        fromB64(obj.value("spk_priv").toString(), signedPreKey_.priv)) {
        identityKey_.pub = x25519PublicKey(identityKey_.priv);
        signedPreKey_.pub = x25519PublicKey(signedPreKey_.priv);
        registrationId_ = obj.value("reg_id").toInt(1);
        signedPreKeyId_ = obj.value("spk_id").toInt(1);
        signedPreKeySig_ = QByteArray::fromBase64(obj.value("spk_sig").toString().toLatin1());

        const auto opkArr = obj.value("opks").toArray();
        for (const auto& v : opkArr) {
            const auto o = v.toObject();
            KeyPair kp;
            if (fromB64(o.value("priv").toString(), kp.priv)) {
                kp.pub = x25519PublicKey(kp.priv);
                oneTimePreKeys_.insert(o.value("id").toInt(), kp);
            }
        }
        const auto sessArr = obj.value("sessions").toArray();
        for (const auto& v : sessArr) {
            const auto s = v.toObject();
            RatchetSession rs;
            rs.peerUserId = s.value("peer_user_id").toString();
            rs.peerIdentityPubB64 = s.value("peer_ik").toString();
            rs.rootKey = QByteArray::fromBase64(s.value("rk").toString().toLatin1());
            rs.sendChainKey = QByteArray::fromBase64(s.value("cks").toString().toLatin1());
            rs.recvChainKey = QByteArray::fromBase64(s.value("ckr").toString().toLatin1());
            fromB64(s.value("dhs_priv").toString(), rs.dhSendPriv);
            rs.dhSendPub = x25519PublicKey(rs.dhSendPriv);
            rs.hasDhRecv = fromB64(s.value("dhr_pub").toString(), rs.dhRecvPub);
            rs.sendCounter = s.value("ns").toInt();
            rs.prevSendCounter = s.value("pn").toInt();
            rs.recvCounter = s.value("nr").toInt();
            rs.pendingEphemeralPubB64 = s.value("ek_pub").toString();
            rs.pendingPrekeyId = s.value("opk_id").toInt(-1);
            if (!rs.peerUserId.isEmpty() && rs.rootKey.size() == 32) {
                sessions_.insert(rs.peerUserId, rs);
            }
        }
        initialized_ = true;
    }

    if (!initialized_) {
        registrationId_ = static_cast<int>(QRandomGenerator::system()->bounded(1000, 16380));
        identityKey_ = generateX25519Pair();
        signedPreKeyId_ = 1;
        signedPreKey_ = generateX25519Pair();
        QByteArray ikPrivBytes(reinterpret_cast<const char*>(identityKey_.priv.data()), 32);
        QByteArray spkPubBytes(reinterpret_cast<const char*>(signedPreKey_.pub.data()), 32);
        QByteArray mac1 = hmacSha256(ikPrivBytes, QByteArray("TF_SPK_V3") + spkPubBytes);
        QByteArray mac2 = hmacSha256(ikPrivBytes, mac1 + spkPubBytes);
        signedPreKeySig_ = mac1 + mac2;
        initialized_ = true;
    }

    while (oneTimePreKeys_.size() < 12) {
        int nextId = oneTimePreKeys_.isEmpty() ? 1 : (oneTimePreKeys_.lastKey() + 1);
        oneTimePreKeys_.insert(nextId, generateX25519Pair());
    }
}

QByteArray TelefamSignalEngine::serializeStateJson() const {
    QJsonArray opks;
    for (auto it = oneTimePreKeys_.cbegin(); it != oneTimePreKeys_.cend(); ++it) {
        opks.append(QJsonObject{
            {"id", it.key()},
            {"priv", toB64(it.value().priv)}
        });
    }
    QJsonArray sessArr;
    for (auto it = sessions_.cbegin(); it != sessions_.cend(); ++it) {
        const auto& rs = it.value();
        sessArr.append(QJsonObject{
            {"peer_user_id", rs.peerUserId},
            {"peer_ik", rs.peerIdentityPubB64},
            {"rk", QString::fromLatin1(rs.rootKey.toBase64())},
            {"cks", QString::fromLatin1(rs.sendChainKey.toBase64())},
            {"ckr", QString::fromLatin1(rs.recvChainKey.toBase64())},
            {"dhs_priv", toB64(rs.dhSendPriv)},
            {"dhr_pub", rs.hasDhRecv ? toB64(rs.dhRecvPub) : QString()},
            {"ns", rs.sendCounter},
            {"pn", rs.prevSendCounter},
            {"nr", rs.recvCounter},
            {"ek_pub", rs.pendingEphemeralPubB64},
            {"opk_id", rs.pendingPrekeyId}
        });
    }
    return QJsonDocument(QJsonObject{
        {"reg_id", registrationId_},
        {"ik_priv", toB64(identityKey_.priv)},
        {"spk_id", signedPreKeyId_},
        {"spk_priv", toB64(signedPreKey_.priv)},
        {"spk_sig", QString::fromLatin1(signedPreKeySig_.toBase64())},
        {"opks", opks},
        {"sessions", sessArr}
    }).toJson(QJsonDocument::Compact);
}

QJsonObject TelefamSignalEngine::buildUploadBundlePayload() {
    QJsonArray opkList;
    for (auto it = oneTimePreKeys_.cbegin(); it != oneTimePreKeys_.cend(); ++it) {
        opkList.append(QJsonObject{
            {"key_id", it.key()},
            {"public_key", toB64(it.value().pub)}
        });
    }
    return QJsonObject{
        {"identity_key_pub", toB64(identityKey_.pub)},
        {"signed_prekey_id", signedPreKeyId_},
        {"signed_prekey_pub", toB64(signedPreKey_.pub)},
        {"signed_prekey_sig", QString::fromLatin1(signedPreKeySig_.toBase64())},
        {"registration_id", registrationId_},
        {"one_time_prekeys", opkList}
    };
}

bool TelefamSignalEngine::hasSessionForPeer(const QString& peerUserId) const {
    return sessions_.contains(peerUserId);
}

QString TelefamSignalEngine::safetyNumberForPeer(const QString& peerUserId, const QString& peerIdentityPubB64) const {
    QString myPub = toB64(identityKey_.pub);
    QString a = myPub < peerIdentityPubB64 ? myPub : peerIdentityPubB64;
    QString b = myPub < peerIdentityPubB64 ? peerIdentityPubB64 : myPub;
    QByteArray digest = QCryptographicHash::hash((a + "|" + b + "|" + peerUserId.left(8)).toUtf8(), QCryptographicHash::Sha256);
    QString digits;
    for (int i = 0; i < 12 && i < digest.size(); ++i) {
        digits += QString::number(static_cast<uint8_t>(digest[i]) % 10);
        if (i % 4 == 3 && i != 11) digits += QLatin1Char(' ');
    }
    return digits;
}

bool TelefamSignalEngine::initSessionFromClaimedBundle(const QString& peerUserId, const QJsonObject& bundle) {
    std::array<uint8_t, 32> peerIk{}, peerSpk{};
    if (!fromB64(bundle.value("identity_key_pub").toString(), peerIk) ||
        !fromB64(bundle.value("signed_prekey_pub").toString(), peerSpk)) {
        return false;
    }

    KeyPair ek = generateX25519Pair();
    auto dh1 = x25519SharedSecret(identityKey_.priv, peerSpk);
    auto dh2 = x25519SharedSecret(ek.priv, peerIk);
    auto dh3 = x25519SharedSecret(ek.priv, peerSpk);

    QByteArray ikm(32, static_cast<char>(0xff));
    ikm.append(reinterpret_cast<const char*>(dh1.data()), 32);
    ikm.append(reinterpret_cast<const char*>(dh2.data()), 32);
    ikm.append(reinterpret_cast<const char*>(dh3.data()), 32);

    int opkId = -1;
    std::array<uint8_t, 32> peerOpk{};
    if (bundle.contains("one_time_prekey_pub") && fromB64(bundle.value("one_time_prekey_pub").toString(), peerOpk)) {
        opkId = bundle.value("one_time_prekey_id").toInt(-1);
        auto dh4 = x25519SharedSecret(ek.priv, peerOpk);
        ikm.append(reinterpret_cast<const char*>(dh4.data()), 32);
    }

    QByteArray rk0 = hkdfSha256(QByteArray(32, 0), ikm, QByteArrayLiteral("TelefamSignal_X3DH_V3"), 32);

    RatchetSession rs;
    rs.peerUserId = peerUserId;
    rs.peerIdentityPubB64 = bundle.value("identity_key_pub").toString();
    KeyPair dhSend = generateX25519Pair();
    rs.dhSendPriv = dhSend.priv;
    rs.dhSendPub = dhSend.pub;
    rs.dhRecvPub = peerSpk;
    rs.hasDhRecv = true;

    auto initialDh = x25519SharedSecret(rs.dhSendPriv, rs.dhRecvPub);
    auto stepped = kdfRootKey(rk0, QByteArray(reinterpret_cast<const char*>(initialDh.data()), 32));
    rs.rootKey = stepped.first;
    rs.sendChainKey = stepped.second;
    rs.pendingEphemeralPubB64 = toB64(ek.pub);
    rs.pendingPrekeyId = opkId;

    sessions_.insert(peerUserId, rs);
    return true;
}

TelefamSignalEngine::EncryptedEnvelope TelefamSignalEngine::encryptForPeer(
    const QString& peerUserId,
    const QString& convId,
    const QString& senderId,
    const QString& clientMutationId,
    const QByteArray& plaintextBytes
) {
    EncryptedEnvelope env;
    if (!sessions_.contains(peerUserId)) {
        return env;
    }
    RatchetSession& rs = sessions_[peerUserId];
    if (rs.sendChainKey.isEmpty() && rs.hasDhRecv) {
        KeyPair nextSend = generateX25519Pair();
        rs.prevSendCounter = rs.sendCounter;
        rs.sendCounter = 0;
        rs.dhSendPriv = nextSend.priv;
        rs.dhSendPub = nextSend.pub;
        auto dh = x25519SharedSecret(rs.dhSendPriv, rs.dhRecvPub);
        auto stepped = kdfRootKey(rs.rootKey, QByteArray(reinterpret_cast<const char*>(dh.data()), 32));
        rs.rootKey = stepped.first;
        rs.sendChainKey = stepped.second;
    }

    auto ckStep = kdfChainKey(rs.sendChainKey);
    rs.sendChainKey = ckStep.first;
    QByteArray mk = ckStep.second;
    int counter = rs.sendCounter++;

    QString ratchetPubB64 = toB64(rs.dhSendPub);
    QByteArray aad = ("TF_SIG3|" + convId + "|" + senderId + "|" + ratchetPubB64 + "|" + QString::number(counter)).toUtf8();
    QByteArray nonce = randomBytes(12);
    QByteArray packedPt = compressAggressive(plaintextBytes);
    QByteArray ct = aes256GcmEncrypt(mk, nonce, aad, packedPt);
    if (ct.isEmpty()) return env;

    // Self-recovery copy keyed to sender's own Identity Key so sender can read own messages after cache clear
    QByteArray selfKey = hmacSha256(
        QByteArray(reinterpret_cast<const char*>(identityKey_.priv.data()), 32),
        ("TF_SELF_V3|" + clientMutationId).toUtf8()
    );
    QByteArray selfNonce = randomBytes(12);
    QByteArray selfCt = aes256GcmEncrypt(selfKey, selfNonce, ("SELF|" + convId).toUtf8(), packedPt);

    QJsonObject hdr{
        {"e2ee_version", 3},
        {"sender_identity_pub", toB64(identityKey_.pub)},
        {"ratchet_pub", ratchetPubB64},
        {"counter", counter},
        {"prev_counter", rs.prevSendCounter},
        {"nonce", QString::fromLatin1(nonce.toBase64())},
        {"self_nonce", QString::fromLatin1(selfNonce.toBase64())},
        {"self_ciphertext", QString::fromLatin1(selfCt.toBase64())}
    };
    if (!rs.pendingEphemeralPubB64.isEmpty()) {
        hdr.insert("ephemeral_pub", rs.pendingEphemeralPubB64);
        if (rs.pendingPrekeyId >= 0) {
            hdr.insert("prekey_id", rs.pendingPrekeyId);
        }
        rs.pendingEphemeralPubB64.clear();
        rs.pendingPrekeyId = -1;
    }

    env.ok = true;
    env.ciphertextBase64 = QString::fromLatin1(ct.toBase64());
    env.header = hdr;
    return env;
}

QByteArray TelefamSignalEngine::decryptMessage(
    const QString& myUserId,
    const QString& senderId,
    const QString& peerUserId,
    const QString& convId,
    const QString& clientMutationId,
    const QString& ciphertextBase64,
    const QJsonObject& header
) {
    if (header.value("e2ee_version").toInt() != 3) {
        return {};
    }

    if (senderId == myUserId && header.contains("self_ciphertext")) {
        QByteArray selfKey = hmacSha256(
            QByteArray(reinterpret_cast<const char*>(identityKey_.priv.data()), 32),
            ("TF_SELF_V3|" + clientMutationId).toUtf8()
        );
        QByteArray selfNonce = QByteArray::fromBase64(header.value("self_nonce").toString().toLatin1());
        QByteArray selfCt = QByteArray::fromBase64(header.value("self_ciphertext").toString().toLatin1());
        QByteArray pt = aes256GcmDecrypt(selfKey, selfNonce, ("SELF|" + convId).toUtf8(), selfCt);
        if (!pt.isEmpty()) {
            return decompressAggressive(pt);
        }
    }

    QString targetPeer = !senderId.isEmpty() ? senderId : peerUserId;
    if (targetPeer.isEmpty()) return {};

    std::array<uint8_t, 32> ratchetPub{};
    if (!fromB64(header.value("ratchet_pub").toString(), ratchetPub)) return {};
    int counter = header.value("counter").toInt();
    QByteArray nonce = QByteArray::fromBase64(header.value("nonce").toString().toLatin1());
    QByteArray ct = QByteArray::fromBase64(ciphertextBase64.toLatin1());

    if (!sessions_.contains(targetPeer) || header.contains("ephemeral_pub")) {
        std::array<uint8_t, 32> senderIk{}, ekPub{};
        if (fromB64(header.value("sender_identity_pub").toString(), senderIk) &&
            fromB64(header.value("ephemeral_pub").toString(), ekPub)) {
            auto dh1 = x25519SharedSecret(signedPreKey_.priv, senderIk);
            auto dh2 = x25519SharedSecret(identityKey_.priv, ekPub);
            auto dh3 = x25519SharedSecret(signedPreKey_.priv, ekPub);

            QByteArray ikm(32, static_cast<char>(0xff));
            ikm.append(reinterpret_cast<const char*>(dh1.data()), 32);
            ikm.append(reinterpret_cast<const char*>(dh2.data()), 32);
            ikm.append(reinterpret_cast<const char*>(dh3.data()), 32);

            int opkId = header.value("prekey_id").toInt(-1);
            if (opkId >= 0 && oneTimePreKeys_.contains(opkId)) {
                auto dh4 = x25519SharedSecret(oneTimePreKeys_[opkId].priv, ekPub);
                ikm.append(reinterpret_cast<const char*>(dh4.data()), 32);
                oneTimePreKeys_.remove(opkId);
            }

            QByteArray rk0 = hkdfSha256(QByteArray(32, 0), ikm, QByteArrayLiteral("TelefamSignal_X3DH_V3"), 32);
            RatchetSession rs;
            rs.peerUserId = targetPeer;
            rs.peerIdentityPubB64 = header.value("sender_identity_pub").toString();
            rs.dhSendPriv = signedPreKey_.priv;
            rs.dhSendPub = signedPreKey_.pub;
            rs.dhRecvPub = ratchetPub;
            rs.hasDhRecv = true;

            auto initDh = x25519SharedSecret(rs.dhSendPriv, rs.dhRecvPub);
            auto stepped = kdfRootKey(rk0, QByteArray(reinterpret_cast<const char*>(initDh.data()), 32));
            rs.rootKey = stepped.first;
            rs.recvChainKey = stepped.second;
            sessions_.insert(targetPeer, rs);
        }
    }

    if (!sessions_.contains(targetPeer)) return {};
    RatchetSession& rs = sessions_[targetPeer];

    QString ratchetPubB64 = header.value("ratchet_pub").toString();
    QString skipKey = ratchetPubB64 + ":" + QString::number(counter);
    QByteArray mk;
    if (rs.skippedKeys.contains(skipKey)) {
        mk = rs.skippedKeys.take(skipKey);
    } else {
        if (!rs.hasDhRecv || rs.dhRecvPub != ratchetPub) {
            rs.dhRecvPub = ratchetPub;
            rs.hasDhRecv = true;
            rs.recvCounter = 0;
            auto dh = x25519SharedSecret(rs.dhSendPriv, rs.dhRecvPub);
            auto stepped = kdfRootKey(rs.rootKey, QByteArray(reinterpret_cast<const char*>(dh.data()), 32));
            rs.rootKey = stepped.first;
            rs.recvChainKey = stepped.second;
            // Clear send chain so next send rotates DH ratchet
            rs.sendChainKey.clear();
        }
        while (rs.recvCounter < counter && rs.recvCounter < counter + 64) {
            auto ckStep = kdfChainKey(rs.recvChainKey);
            rs.recvChainKey = ckStep.first;
            rs.skippedKeys.insert(ratchetPubB64 + ":" + QString::number(rs.recvCounter), ckStep.second);
            ++rs.recvCounter;
        }
        auto ckStep = kdfChainKey(rs.recvChainKey);
        rs.recvChainKey = ckStep.first;
        mk = ckStep.second;
        ++rs.recvCounter;
    }

    QByteArray aad = ("TF_SIG3|" + convId + "|" + senderId + "|" + ratchetPubB64 + "|" + QString::number(counter)).toUtf8();
    QByteArray packed = aes256GcmDecrypt(mk, nonce, aad, ct);
    if (packed.isEmpty()) return {};
    return decompressAggressive(packed);
}
