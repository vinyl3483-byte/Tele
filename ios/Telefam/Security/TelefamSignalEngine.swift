import Foundation
import CryptoKit
import Compression

final class TelefamSignalEngineIOS {
    struct E2EEHeaderIOS: Codable, Equatable {
        var e2ee_version: Int = 3
        var sender_identity_pub: String = ""
        var ratchet_pub: String = ""
        var counter: Int = 0
        var prev_counter: Int = 0
        var nonce: String = ""
        var ephemeral_pub: String? = nil
        var prekey_id: Int? = nil
        var self_nonce: String? = nil
        var self_ciphertext: String? = nil
    }

    struct EncryptedEnvelopeIOS {
        let ok: Bool
        let ciphertextBase64: String
        let header: E2EEHeaderIOS
    }

    private struct KeyPairStored: Codable {
        var privB64: String
        var pubB64: String
    }

    private struct RatchetSessionStored: Codable {
        var peerUserId: String
        var peerIdentityPubB64: String
        var rootKeyB64: String
        var sendChainKeyB64: String
        var recvChainKeyB64: String
        var dhSendPrivB64: String
        var dhSendPubB64: String
        var dhRecvPubB64: String
        var hasDhRecv: Bool
        var sendCounter: Int
        var prevSendCounter: Int
        var recvCounter: Int
        var pendingEphemeralPubB64: String?
        var pendingPrekeyId: Int?
        var skippedKeys: [String: String]
    }

    private struct EngineStateStored: Codable {
        var registrationId: Int
        var identity: KeyPairStored
        var signedPreKeyId: Int
        var signedPreKey: KeyPairStored
        var signedPreKeySigB64: String
        var oneTimePreKeys: [String: KeyPairStored]
        var sessions: [String: RatchetSessionStored]
    }

    private var state: EngineStateStored?

    func loadOrInitialize(from data: Data?) {
        if let data, let decoded = try? JSONDecoder().decode(EngineStateStored.self, from: data) {
            self.state = decoded
            return
        }
        let ik = Self.generatePair()
        let spk = Self.generatePair()
        let sigData = Self.hmacSha256(key: Data(base64Encoded: ik.privB64) ?? Data(), data: Data(base64Encoded: spk.pubB64) ?? Data())
        var otps: [String: KeyPairStored] = [:]
        for idx in 1...12 {
            otps[String(idx)] = Self.generatePair()
        }
        let reg = Int.random(in: 1000...16380)
        self.state = EngineStateStored(
            registrationId: reg,
            identity: ik,
            signedPreKeyId: 1,
            signedPreKey: spk,
            signedPreKeySigB64: sigData.base64EncodedString(),
            oneTimePreKeys: otps,
            sessions: [:]
        )
    }

    func serializeState() -> Data? {
        guard let state else { return nil }
        return try? JSONEncoder().encode(state)
    }

    func buildUploadBundlePayload() -> E2EEBundleUploadPayloadIOS? {
        if state == nil { loadOrInitialize(from: nil) }
        guard var st = state else { return nil }
        while st.oneTimePreKeys.count < 8 {
            let nextId = (st.oneTimePreKeys.keys.compactMap { Int($0) }.max() ?? 0) + 1
            st.oneTimePreKeys[String(nextId)] = Self.generatePair()
        }
        self.state = st
        let otps = st.oneTimePreKeys.compactMap { key, pair -> OneTimePreKeyUploadIOS? in
            guard let kid = Int(key) else { return nil }
            return OneTimePreKeyUploadIOS(key_id: kid, public_key: pair.pubB64)
        }
        return E2EEBundleUploadPayloadIOS(
            identity_key: st.identity.pubB64,
            signed_prekey_id: st.signedPreKeyId,
            signed_prekey: st.signedPreKey.pubB64,
            signed_prekey_sig: st.signedPreKeySigB64,
            registration_id: st.registrationId,
            one_time_prekeys: otps
        )
    }

    func hasSession(peerUserId: String) -> Bool {
        state?.sessions[peerUserId] != nil
    }

    func safetyNumber(peerUserId: String, peerIdentityPubB64: String) -> String {
        if state == nil { loadOrInitialize(from: nil) }
        guard let st = state else { return "00000 00000" }
        let a = Data(base64Encoded: st.identity.pubB64) ?? Data()
        let b = Data(base64Encoded: peerIdentityPubB64) ?? Data()
        var ordered = a.lexicographicallyPrecedes(b) ? (a + b) : (b + a)
        ordered.append(contentsOf: peerUserId.utf8)
        let digest = Data(SHA256.hash(data: ordered))
        var groups: [String] = []
        for idx in stride(from: 0, to: 20, by: 4) {
            let v = (UInt32(digest[idx]) << 24)
                | (UInt32(digest[idx + 1]) << 16)
                | (UInt32(digest[idx + 2]) << 8)
                | UInt32(digest[idx + 3])
            groups.append(String(format: "%05d", v % 100000))
        }
        return groups.joined(separator: " ")
    }

    @discardableResult
    func initSessionFromClaimedBundle(peerUserId: String, bundle: E2EEBundleClaimedPayloadIOS) -> Bool {
        if state == nil { loadOrInitialize(from: nil) }
        guard var st = state,
              let ikPub = Data(base64Encoded: bundle.identity_key), ikPub.count == 32,
              let spkPub = Data(base64Encoded: bundle.signed_prekey), spkPub.count == 32,
              let myIkPriv = Data(base64Encoded: st.identity.privB64) else {
            return false
        }
        let ek = Self.generatePair()
        guard let ekPriv = Data(base64Encoded: ek.privB64) else { return false }

        var ikm = Data(repeating: 0xFF, count: 32)
        ikm.append(Self.dh(priv: myIkPriv, pub: spkPub))
        ikm.append(Self.dh(priv: ekPriv, pub: ikPub))
        ikm.append(Self.dh(priv: ekPriv, pub: spkPub))
        var usedPrekeyId: Int? = nil
        if let otpB64 = bundle.one_time_prekey, !otpB64.isEmpty,
           let otpData = Data(base64Encoded: otpB64), otpData.count == 32 {
            ikm.append(Self.dh(priv: ekPriv, pub: otpData))
            usedPrekeyId = bundle.one_time_prekey_id
        }

        let rk0 = Self.hkdfSha256(
            salt: Data(repeating: 0, count: 32),
            ikm: ikm,
            info: Data("TelefamSignal_X3DH_V3".utf8),
            outLen: 32
        )
        let dhSend = Self.generatePair()
        let dhOut = Self.dh(priv: Data(base64Encoded: dhSend.privB64) ?? Data(), pub: spkPub)
        let (rk1, ckSend) = Self.kdfRootKey(rk: rk0, dhOut: dhOut)

        st.sessions[peerUserId] = RatchetSessionStored(
            peerUserId: peerUserId,
            peerIdentityPubB64: bundle.identity_key,
            rootKeyB64: rk1.base64EncodedString(),
            sendChainKeyB64: ckSend.base64EncodedString(),
            recvChainKeyB64: "",
            dhSendPrivB64: dhSend.privB64,
            dhSendPubB64: dhSend.pubB64,
            dhRecvPubB64: bundle.signed_prekey,
            hasDhRecv: true,
            sendCounter: 0,
            prevSendCounter: 0,
            recvCounter: 0,
            pendingEphemeralPubB64: ek.pubB64,
            pendingPrekeyId: usedPrekeyId,
            skippedKeys: [:]
        )
        self.state = st
        return true
    }

    func encrypt(
        peerUserId: String,
        convId: String,
        senderId: String,
        clientMutationId: String,
        plaintext: Data
    ) -> EncryptedEnvelopeIOS {
        if state == nil { loadOrInitialize(from: nil) }
        guard var st = state else {
            return EncryptedEnvelopeIOS(ok: false, ciphertextBase64: "", header: E2EEHeaderIOS())
        }
        let compressed = Self.compressAggressive(plaintext)
        let selfNonce = Self.randomBytes(12)
        let myIkPriv = Data(base64Encoded: st.identity.privB64) ?? Data()
        let selfKey = Self.hmacSha256(key: myIkPriv, data: Data("TF_SELF_V3|\(clientMutationId)".utf8))
        let selfCt = Self.aesGcmEncrypt(key32: selfKey, nonce12: selfNonce, aad: Data("SELF|\(convId)".utf8), plaintext: compressed)

        guard var sess = st.sessions[peerUserId] else {
            return EncryptedEnvelopeIOS(
                ok: true,
                ciphertextBase64: selfCt.base64EncodedString(),
                header: E2EEHeaderIOS(
                    e2ee_version: 3,
                    sender_identity_pub: st.identity.pubB64,
                    ratchet_pub: st.signedPreKey.pubB64,
                    counter: 0,
                    prev_counter: 0,
                    nonce: selfNonce.base64EncodedString(),
                    ephemeral_pub: nil,
                    prekey_id: nil,
                    self_nonce: selfNonce.base64EncodedString(),
                    self_ciphertext: selfCt.base64EncodedString()
                )
            )
        }

        let ckCur = Data(base64Encoded: sess.sendChainKeyB64) ?? Data()
        let (mk, ckNext) = Self.kdfChainKey(ck: ckCur)
        sess.sendChainKeyB64 = ckNext.base64EncodedString()
        let counter = sess.sendCounter
        sess.sendCounter += 1

        let nonce = Self.randomBytes(12)
        let aad = Data("TF_SIG3|\(convId)|\(senderId)|\(sess.dhSendPubB64)|\(counter)".utf8)
        let ct = Self.aesGcmEncrypt(key32: mk, nonce12: nonce, aad: aad, plaintext: compressed)

        let hdr = E2EEHeaderIOS(
            e2ee_version: 3,
            sender_identity_pub: st.identity.pubB64,
            ratchet_pub: sess.dhSendPubB64,
            counter: counter,
            prev_counter: sess.prevSendCounter,
            nonce: nonce.base64EncodedString(),
            ephemeral_pub: sess.pendingEphemeralPubB64,
            prekey_id: sess.pendingPrekeyId,
            self_nonce: selfNonce.base64EncodedString(),
            self_ciphertext: selfCt.base64EncodedString()
        )
        sess.pendingEphemeralPubB64 = nil
        sess.pendingPrekeyId = nil
        st.sessions[peerUserId] = sess
        self.state = st
        return EncryptedEnvelopeIOS(ok: true, ciphertextBase64: ct.base64EncodedString(), header: hdr)
    }

    func decrypt(
        myUserId: String,
        senderId: String,
        peerUserId: String,
        convId: String,
        clientMutationId: String,
        ciphertextBase64: String,
        header: E2EEHeaderIOS?
    ) -> Data? {
        if state == nil { loadOrInitialize(from: nil) }
        guard var st = state, let hdr = header else { return nil }

        // Outgoing recovery via self_ciphertext
        if senderId == myUserId,
           let sNonceB64 = hdr.self_nonce, let sCtB64 = hdr.self_ciphertext,
           let sNonce = Data(base64Encoded: sNonceB64),
           let sCt = Data(base64Encoded: sCtB64) {
            let myIkPriv = Data(base64Encoded: st.identity.privB64) ?? Data()
            let selfKey = Self.hmacSha256(key: myIkPriv, data: Data("TF_SELF_V3|\(clientMutationId)".utf8))
            if let packed = Self.aesGcmDecrypt(key32: selfKey, nonce12: sNonce, aad: Data("SELF|\(convId)".utf8), ctWithTag: sCt) {
                return Self.decompressAggressive(packed)
            }
        }

        var sess = st.sessions[peerUserId]
        if sess == nil, let ekB64 = hdr.ephemeral_pub, !ekB64.isEmpty,
           let senderIk = Data(base64Encoded: hdr.sender_identity_pub), senderIk.count == 32,
           let ekPub = Data(base64Encoded: ekB64), ekPub.count == 32,
           let myIkPriv = Data(base64Encoded: st.identity.privB64),
           let mySpkPriv = Data(base64Encoded: st.signedPreKey.privB64) {
            var ikm = Data(repeating: 0xFF, count: 32)
            ikm.append(Self.dh(priv: mySpkPriv, pub: senderIk))
            ikm.append(Self.dh(priv: myIkPriv, pub: ekPub))
            ikm.append(Self.dh(priv: mySpkPriv, pub: ekPub))
            if let pid = hdr.prekey_id, let opk = st.oneTimePreKeys.removeValue(forKey: String(pid)),
               let opkPriv = Data(base64Encoded: opk.privB64) {
                ikm.append(Self.dh(priv: opkPriv, pub: ekPub))
            }
            let rk0 = Self.hkdfSha256(
                salt: Data(repeating: 0, count: 32),
                ikm: ikm,
                info: Data("TelefamSignal_X3DH_V3".utf8),
                outLen: 32
            )
            sess = RatchetSessionStored(
                peerUserId: peerUserId,
                peerIdentityPubB64: hdr.sender_identity_pub,
                rootKeyB64: rk0.base64EncodedString(),
                sendChainKeyB64: "",
                recvChainKeyB64: "",
                dhSendPrivB64: st.signedPreKey.privB64,
                dhSendPubB64: st.signedPreKey.pubB64,
                dhRecvPubB64: "",
                hasDhRecv: false,
                sendCounter: 0,
                prevSendCounter: 0,
                recvCounter: 0,
                pendingEphemeralPubB64: nil,
                pendingPrekeyId: nil,
                skippedKeys: [:]
            )
        }

        guard var active = sess else { return nil }
        let ct = Data(base64Encoded: ciphertextBase64) ?? Data()
        let nonce = Data(base64Encoded: hdr.nonce) ?? Data()
        let aad = Data("TF_SIG3|\(convId)|\(senderId)|\(hdr.ratchet_pub)|\(hdr.counter)".utf8)

        let skipKey = "\(hdr.ratchet_pub):\(hdr.counter)"
        if let mkB64 = active.skippedKeys.removeValue(forKey: skipKey),
           let mk = Data(base64Encoded: mkB64),
           let packed = Self.aesGcmDecrypt(key32: mk, nonce12: nonce, aad: aad, ctWithTag: ct) {
            st.sessions[peerUserId] = active
            self.state = st
            return Self.decompressAggressive(packed)
        }

        if !active.hasDhRecv || active.dhRecvPubB64 != hdr.ratchet_pub {
            if let curCk = Data(base64Encoded: active.recvChainKeyB64), !curCk.isEmpty {
                var ckTmp = curCk
                var n = active.recvCounter
                while n < hdr.prev_counter && active.skippedKeys.count < 120 {
                    let (mk, nxt) = Self.kdfChainKey(ck: ckTmp)
                    active.skippedKeys["\(active.dhRecvPubB64):\(n)"] = mk.base64EncodedString()
                    ckTmp = nxt
                    n += 1
                }
            }
            guard let remotePub = Data(base64Encoded: hdr.ratchet_pub), remotePub.count == 32 else { return nil }
            let rk = Data(base64Encoded: active.rootKeyB64) ?? Data()
            let dhPriv = Data(base64Encoded: active.dhSendPrivB64) ?? Data()
            let (rk1, ckRecv) = Self.kdfRootKey(rk: rk, dhOut: Self.dh(priv: dhPriv, pub: remotePub))
            let newDh = Self.generatePair()
            let newDhPriv = Data(base64Encoded: newDh.privB64) ?? Data()
            let (rk2, ckSend) = Self.kdfRootKey(rk: rk1, dhOut: Self.dh(priv: newDhPriv, pub: remotePub))
            active.prevSendCounter = active.sendCounter
            active.sendCounter = 0
            active.recvCounter = 0
            active.dhRecvPubB64 = hdr.ratchet_pub
            active.hasDhRecv = true
            active.dhSendPrivB64 = newDh.privB64
            active.dhSendPubB64 = newDh.pubB64
            active.rootKeyB64 = rk2.base64EncodedString()
            active.recvChainKeyB64 = ckRecv.base64EncodedString()
            active.sendChainKeyB64 = ckSend.base64EncodedString()
        }

        var ck = Data(base64Encoded: active.recvChainKeyB64) ?? Data()
        while active.recvCounter < hdr.counter && active.skippedKeys.count < 120 {
            let (mk, nxt) = Self.kdfChainKey(ck: ck)
            active.skippedKeys["\(hdr.ratchet_pub):\(active.recvCounter)"] = mk.base64EncodedString()
            ck = nxt
            active.recvCounter += 1
        }
        let (mk, nextCk) = Self.kdfChainKey(ck: ck)
        active.recvChainKeyB64 = nextCk.base64EncodedString()
        active.recvCounter += 1
        st.sessions[peerUserId] = active
        self.state = st

        if let packed = Self.aesGcmDecrypt(key32: mk, nonce12: nonce, aad: aad, ctWithTag: ct) {
            return Self.decompressAggressive(packed)
        }
        return nil
    }

    // MARK: - Cross-Platform Framing ("TFQ9" + BE rawLen + zlib header + deflate + Adler32, or "TFZ0")

    static func compressAggressive(_ raw: Data) -> Data {
        guard raw.count > 24,
              let compressedBody = try? (raw as NSData).compressed(using: .zlib) as Data,
              compressedBody.count + 14 < raw.count else {
            return Data("TFZ0".utf8) + raw
        }
        var out = Data("TFQ9".utf8)
        var lenBE = UInt32(raw.count).bigEndian
        out.append(Data(bytes: &lenBE, count: 4))
        out.append(contentsOf: [0x78, 0xDA])
        out.append(compressedBody)
        var adlerBE = adler32(raw).bigEndian
        out.append(Data(bytes: &adlerBE, count: 4))
        return out
    }

    static func decompressAggressive(_ packed: Data) -> Data {
        guard packed.count >= 4 else { return packed }
        let magic = String(data: packed.prefix(4), encoding: .utf8) ?? ""
        if magic == "TFZ0" {
            return packed.dropFirst(4)
        }
        if magic == "TFQ9", packed.count > 14 {
            // Strip "TFQ9"(4) + BE rawLen(4) + zlibHdr(2) ... adler32(4)
            let deflateSlice = packed.subdata(in: 10..<(packed.count - 4))
            if let res = try? (deflateSlice as NSData).decompressed(using: .zlib) as Data {
                return res
            }
        }
        if magic == "TFZ1", packed.count > 4 {
            let deflateSlice = packed.dropFirst(4)
            if let res = try? (deflateSlice as NSData).decompressed(using: .zlib) as Data {
                return res
            }
        }
        return packed
    }

    private static func adler32(_ data: Data) -> UInt32 {
        var a: UInt32 = 1
        var b: UInt32 = 0
        for byte in data {
            a = (a + UInt32(byte)) % 65521
            b = (b + a) % 65521
        }
        return (b << 16) | a
    }

    private static func generatePair() -> KeyPairStored {
        let priv = Curve25519.KeyAgreement.PrivateKey()
        return KeyPairStored(
            privB64: priv.rawRepresentation.base64EncodedString(),
            pubB64: priv.publicKey.rawRepresentation.base64EncodedString()
        )
    }

    private static func dh(priv: Data, pub: Data) -> Data {
        guard let p = try? Curve25519.KeyAgreement.PrivateKey(rawRepresentation: priv),
              let u = try? Curve25519.KeyAgreement.PublicKey(rawRepresentation: pub),
              let shared = try? p.sharedSecretFromKeyAgreement(with: u) else {
            return Data(repeating: 0, count: 32)
        }
        return shared.withUnsafeBytes { Data($0) }
    }

    private static func hmacSha256(key: Data, data: Data) -> Data {
        let sym = SymmetricKey(data: key)
        return Data(HMAC<SHA256>.authenticationCode(for: data, using: sym))
    }

    private static func hkdfSha256(salt: Data, ikm: Data, info: Data, outLen: Int) -> Data {
        let sym = SymmetricKey(data: ikm)
        let out = HKDF<SHA256>.deriveKey(inputKeyMaterial: sym, salt: salt, info: info, outputByteCount: outLen)
        return out.withUnsafeBytes { Data($0) }
    }

    private static func kdfRootKey(rk: Data, dhOut: Data) -> (Data, Data) {
        let okm = hkdfSha256(salt: rk, ikm: dhOut, info: Data("TelefamSignal_Ratchet_V3".utf8), outLen: 64)
        return (okm.prefix(32), okm.dropFirst(32))
    }

    private static func kdfChainKey(ck: Data) -> (Data, Data) {
        let mk = hmacSha256(key: ck, data: Data([0x01]))
        let nxt = hmacSha256(key: ck, data: Data([0x02]))
        return (mk, nxt)
    }

    private static func aesGcmEncrypt(key32: Data, nonce12: Data, aad: Data, plaintext: Data) -> Data {
        guard let nonce = try? AES.GCM.Nonce(data: nonce12),
              let sealed = try? AES.GCM.seal(plaintext, using: SymmetricKey(data: key32), nonce: nonce, authenticating: aad) else {
            return Data()
        }
        return sealed.ciphertext + sealed.tag
    }

    private static func aesGcmDecrypt(key32: Data, nonce12: Data, aad: Data, ctWithTag: Data) -> Data? {
        guard ctWithTag.count >= 16,
              let nonce = try? AES.GCM.Nonce(data: nonce12) else { return nil }
        let ct = ctWithTag.prefix(ctWithTag.count - 16)
        let tag = ctWithTag.suffix(16)
        guard let box = try? AES.GCM.SealedBox(nonce: nonce, ciphertext: ct, tag: tag),
              let out = try? AES.GCM.open(box, using: SymmetricKey(data: key32), authenticating: aad) else {
            return nil
        }
        return out
    }

    private static func randomBytes(_ count: Int) -> Data {
        Data((0..<count).map { _ in UInt8.random(in: 0...255) })
    }
}
