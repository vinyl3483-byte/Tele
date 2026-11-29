package com.telefam.company.app.security

import android.util.Base64
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.math.BigInteger
import java.nio.ByteBuffer
import java.security.MessageDigest
import java.security.SecureRandom
import java.util.zip.Deflater
import java.util.zip.Inflater
import javax.crypto.Cipher
import javax.crypto.Mac
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec

data class E2EEHeaderWire(
    val e2eeVersion: Int = 3,
    val senderIdentityPub: String = "",
    val ratchetPub: String = "",
    val counter: Int = 0,
    val prevCounter: Int = 0,
    val nonce: String = "",
    val ephemeralPub: String? = null,
    val prekeyId: Int? = null,
    val selfNonce: String? = null,
    val selfCiphertext: String? = null
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("e2ee_version", e2eeVersion)
        put("sender_identity_pub", senderIdentityPub)
        put("ratchet_pub", ratchetPub)
        put("counter", counter)
        put("prev_counter", prevCounter)
        put("nonce", nonce)
        if (!ephemeralPub.isNullOrEmpty()) put("ephemeral_pub", ephemeralPub)
        if (prekeyId != null) put("prekey_id", prekeyId)
        if (!selfNonce.isNullOrEmpty()) put("self_nonce", selfNonce)
        if (!selfCiphertext.isNullOrEmpty()) put("self_ciphertext", selfCiphertext)
    }

    companion object {
        fun fromJson(obj: JSONObject?): E2EEHeaderWire? {
            if (obj == null) return null
            return E2EEHeaderWire(
                e2eeVersion = obj.optInt("e2ee_version", 3),
                senderIdentityPub = obj.optString("sender_identity_pub", ""),
                ratchetPub = obj.optString("ratchet_pub", ""),
                counter = obj.optInt("counter", 0),
                prevCounter = obj.optInt("prev_counter", 0),
                nonce = obj.optString("nonce", ""),
                ephemeralPub = obj.optString("ephemeral_pub", "").takeIf { it.isNotEmpty() },
                prekeyId = if (obj.has("prekey_id") && !obj.isNull("prekey_id")) obj.optInt("prekey_id") else null,
                selfNonce = obj.optString("self_nonce", "").takeIf { it.isNotEmpty() },
                selfCiphertext = obj.optString("self_ciphertext", "").takeIf { it.isNotEmpty() }
            )
        }
    }
}

data class EncryptedEnvelope(
    val ok: Boolean,
    val ciphertextBase64: String,
    val header: E2EEHeaderWire
)

data class E2EEOneTimePreKeyWire(val keyId: Int, val publicKey: String)

data class E2EEBundleUpload(
    val identityKey: String,
    val signedPrekeyId: Int,
    val signedPrekey: String,
    val signedPrekeySig: String,
    val registrationId: Int,
    val oneTimePrekeys: List<E2EEOneTimePreKeyWire>
)

data class E2EEBundleClaimed(
    val userId: String,
    val identityKey: String,
    val signedPrekeyId: Int,
    val signedPrekey: String,
    val signedPrekeySig: String,
    val registrationId: Int,
    val oneTimePrekeyId: Int? = null,
    val oneTimePrekey: String? = null
)

/**
 * Pure-Kotlin Signal Protocol X25519 + X3DH + Double Ratchet + AES-256-GCM + TFQ9 Level-9 compression.
 * Wire-compatible with Backend, Desktop (C++/Qt OpenSSL), and iOS (CryptoKit).
 */
class TelefamSignalEngine {
    private data class KeyPairStored(val privB64: String, val pubB64: String)

    private data class RatchetSessionStored(
        val peerUserId: String,
        val peerIdentityPubB64: String,
        var rootKeyB64: String,
        var sendChainKeyB64: String,
        var recvChainKeyB64: String,
        var dhSendPrivB64: String,
        var dhSendPubB64: String,
        var dhRecvPubB64: String,
        var hasDhRecv: Boolean,
        var sendCounter: Int,
        var prevSendCounter: Int,
        var recvCounter: Int,
        var pendingEphemeralPubB64: String?,
        var pendingPrekeyId: Int?,
        val skippedKeys: MutableMap<String, String> = mutableMapOf()
    )

    private data class EngineState(
        val registrationId: Int,
        val identity: KeyPairStored,
        val signedPreKeyId: Int,
        val signedPreKey: KeyPairStored,
        val signedPreKeySigB64: String,
        val oneTimePreKeys: MutableMap<String, KeyPairStored> = mutableMapOf(),
        val sessions: MutableMap<String, RatchetSessionStored> = mutableMapOf()
    )

    private var state: EngineState? = null
    private val rng = SecureRandom()

    @Synchronized
    fun loadOrInitialize(rawJson: String?) {
        if (!rawJson.isNullOrBlank()) {
            runCatching {
                val root = JSONObject(rawJson)
                val ik = KeyPairStored(root.getJSONObject("identity").getString("privB64"), root.getJSONObject("identity").getString("pubB64"))
                val spk = KeyPairStored(root.getJSONObject("signedPreKey").getString("privB64"), root.getJSONObject("signedPreKey").getString("pubB64"))
                val otpObj = root.optJSONObject("oneTimePreKeys") ?: JSONObject()
                val otps = mutableMapOf<String, KeyPairStored>()
                for (k in otpObj.keys()) {
                    val p = otpObj.getJSONObject(k)
                    otps[k] = KeyPairStored(p.getString("privB64"), p.getString("pubB64"))
                }
                val sessObj = root.optJSONObject("sessions") ?: JSONObject()
                val sessions = mutableMapOf<String, RatchetSessionStored>()
                for (k in sessObj.keys()) {
                    val s = sessObj.getJSONObject(k)
                    val skips = mutableMapOf<String, String>()
                    val skipObj = s.optJSONObject("skippedKeys")
                    if (skipObj != null) {
                        for (sk in skipObj.keys()) skips[sk] = skipObj.getString(sk)
                    }
                    sessions[k] = RatchetSessionStored(
                        peerUserId = s.getString("peerUserId"),
                        peerIdentityPubB64 = s.getString("peerIdentityPubB64"),
                        rootKeyB64 = s.getString("rootKeyB64"),
                        sendChainKeyB64 = s.optString("sendChainKeyB64", ""),
                        recvChainKeyB64 = s.optString("recvChainKeyB64", ""),
                        dhSendPrivB64 = s.getString("dhSendPrivB64"),
                        dhSendPubB64 = s.getString("dhSendPubB64"),
                        dhRecvPubB64 = s.optString("dhRecvPubB64", ""),
                        hasDhRecv = s.optBoolean("hasDhRecv", false),
                        sendCounter = s.optInt("sendCounter", 0),
                        prevSendCounter = s.optInt("prevSendCounter", 0),
                        recvCounter = s.optInt("recvCounter", 0),
                        pendingEphemeralPubB64 = s.optString("pendingEphemeralPubB64", "").takeIf { it.isNotEmpty() },
                        pendingPrekeyId = if (s.has("pendingPrekeyId") && !s.isNull("pendingPrekeyId")) s.optInt("pendingPrekeyId") else null,
                        skippedKeys = skips
                    )
                }
                state = EngineState(
                    registrationId = root.getInt("registrationId"),
                    identity = ik,
                    signedPreKeyId = root.getInt("signedPreKeyId"),
                    signedPreKey = spk,
                    signedPreKeySigB64 = root.getString("signedPreKeySigB64"),
                    oneTimePreKeys = otps,
                    sessions = sessions
                )
                return
            }
        }

        val ik = generatePair()
        val spk = generatePair()
        val sig = hmacSha256(b64Decode(ik.privB64), b64Decode(spk.pubB64))
        val otps = mutableMapOf<String, KeyPairStored>()
        for (i in 1..12) {
            otps[i.toString()] = generatePair()
        }
        state = EngineState(
            registrationId = 1000 + rng.nextInt(15000),
            identity = ik,
            signedPreKeyId = 1,
            signedPreKey = spk,
            signedPreKeySigB64 = b64Encode(sig),
            oneTimePreKeys = otps,
            sessions = mutableMapOf()
        )
    }

    @Synchronized
    fun serializeState(): String {
        val st = state ?: run { loadOrInitialize(null); state!! }
        return JSONObject().apply {
            put("registrationId", st.registrationId)
            put("identity", JSONObject().apply { put("privB64", st.identity.privB64); put("pubB64", st.identity.pubB64) })
            put("signedPreKeyId", st.signedPreKeyId)
            put("signedPreKey", JSONObject().apply { put("privB64", st.signedPreKey.privB64); put("pubB64", st.signedPreKey.pubB64) })
            put("signedPreKeySigB64", st.signedPreKeySigB64)
            put("oneTimePreKeys", JSONObject().apply {
                for ((k, v) in st.oneTimePreKeys) {
                    put(k, JSONObject().apply { put("privB64", v.privB64); put("pubB64", v.pubB64) })
                }
            })
            put("sessions", JSONObject().apply {
                for ((k, s) in st.sessions) {
                    put(k, JSONObject().apply {
                        put("peerUserId", s.peerUserId)
                        put("peerIdentityPubB64", s.peerIdentityPubB64)
                        put("rootKeyB64", s.rootKeyB64)
                        put("sendChainKeyB64", s.sendChainKeyB64)
                        put("recvChainKeyB64", s.recvChainKeyB64)
                        put("dhSendPrivB64", s.dhSendPrivB64)
                        put("dhSendPubB64", s.dhSendPubB64)
                        put("dhRecvPubB64", s.dhRecvPubB64)
                        put("hasDhRecv", s.hasDhRecv)
                        put("sendCounter", s.sendCounter)
                        put("prevSendCounter", s.prevSendCounter)
                        put("recvCounter", s.recvCounter)
                        if (!s.pendingEphemeralPubB64.isNullOrEmpty()) put("pendingEphemeralPubB64", s.pendingEphemeralPubB64)
                        if (s.pendingPrekeyId != null) put("pendingPrekeyId", s.pendingPrekeyId)
                        put("skippedKeys", JSONObject().apply {
                            for ((sk, sv) in s.skippedKeys) put(sk, sv)
                        })
                    })
                }
            })
        }.toString()
    }

    @Synchronized
    fun buildUploadBundlePayload(): E2EEBundleUpload {
        if (state == null) loadOrInitialize(null)
        val st = state!!
        while (st.oneTimePreKeys.size < 8) {
            val nextId = (st.oneTimePreKeys.keys.mapNotNull { it.toIntOrNull() }.maxOrNull() ?: 0) + 1
            st.oneTimePreKeys[nextId.toString()] = generatePair()
        }
        val otps = st.oneTimePreKeys.mapNotNull { (k, v) ->
            k.toIntOrNull()?.let { E2EEOneTimePreKeyWire(it, v.pubB64) }
        }
        return E2EEBundleUpload(
            identityKey = st.identity.pubB64,
            signedPrekeyId = st.signedPreKeyId,
            signedPrekey = st.signedPreKey.pubB64,
            signedPrekeySig = st.signedPreKeySigB64,
            registrationId = st.registrationId,
            oneTimePrekeys = otps
        )
    }

    @Synchronized
    fun hasSession(peerUserId: String): Boolean = state?.sessions?.containsKey(peerUserId) == true

    @Synchronized
    fun safetyNumber(peerUserId: String, peerIdentityPubB64: String): String {
        if (state == null) loadOrInitialize(null)
        val st = state!!
        val a = b64Decode(st.identity.pubB64)
        val b = b64Decode(peerIdentityPubB64)
        val aFirst = compareBytesUnsigned(a, b) <= 0
        val baos = ByteArrayOutputStream()
        if (aFirst) {
            baos.write(a); baos.write(b)
        } else {
            baos.write(b); baos.write(a)
        }
        baos.write(peerUserId.toByteArray(Charsets.UTF_8))
        val digest = MessageDigest.getInstance("SHA-256").digest(baos.toByteArray())
        val groups = ArrayList<String>(5)
        for (i in 0 until 20 step 4) {
            val v = ((digest[i].toLong() and 0xFF) shl 24) or
                ((digest[i + 1].toLong() and 0xFF) shl 16) or
                ((digest[i + 2].toLong() and 0xFF) shl 8) or
                (digest[i + 3].toLong() and 0xFF)
            groups.add(String.format("%05d", v % 100000L))
        }
        return groups.joinToString(" ")
    }

    @Synchronized
    fun initSessionFromClaimedBundle(peerUserId: String, bundle: E2EEBundleClaimed): Boolean {
        if (state == null) loadOrInitialize(null)
        val st = state!!
        val ikPub = b64Decode(bundle.identityKey)
        val spkPub = b64Decode(bundle.signedPrekey)
        if (ikPub.size != 32 || spkPub.size != 32) return false
        val myIkPriv = b64Decode(st.identity.privB64)
        val ek = generatePair()
        val ekPriv = b64Decode(ek.privB64)

        val ikmOut = ByteArrayOutputStream()
        val pad = ByteArray(32) { 0xFF.toByte() }
        ikmOut.write(pad)
        ikmOut.write(x25519Dh(myIkPriv, spkPub))
        ikmOut.write(x25519Dh(ekPriv, ikPub))
        ikmOut.write(x25519Dh(ekPriv, spkPub))
        var usedPrekeyId: Int? = null
        if (!bundle.oneTimePrekey.isNullOrEmpty()) {
            val otpPub = b64Decode(bundle.oneTimePrekey)
            if (otpPub.size == 32) {
                ikmOut.write(x25519Dh(ekPriv, otpPub))
                usedPrekeyId = bundle.oneTimePrekeyId
            }
        }
        val rk0 = hkdfSha256(ByteArray(32), ikmOut.toByteArray(), "TelefamSignal_X3DH_V3".toByteArray(), 32)
        val dhSend = generatePair()
        val dhOut = x25519Dh(b64Decode(dhSend.privB64), spkPub)
        val (rk1, ckSend) = kdfRootKey(rk0, dhOut)

        st.sessions[peerUserId] = RatchetSessionStored(
            peerUserId = peerUserId,
            peerIdentityPubB64 = bundle.identityKey,
            rootKeyB64 = b64Encode(rk1),
            sendChainKeyB64 = b64Encode(ckSend),
            recvChainKeyB64 = "",
            dhSendPrivB64 = dhSend.privB64,
            dhSendPubB64 = dhSend.pubB64,
            dhRecvPubB64 = bundle.signedPrekey,
            hasDhRecv = true,
            sendCounter = 0,
            prevSendCounter = 0,
            recvCounter = 0,
            pendingEphemeralPubB64 = ek.pubB64,
            pendingPrekeyId = usedPrekeyId
        )
        return true
    }

    @Synchronized
    fun encrypt(
        peerUserId: String,
        convId: String,
        senderId: String,
        clientMutationId: String,
        plaintext: ByteArray
    ): EncryptedEnvelope {
        if (state == null) loadOrInitialize(null)
        val st = state!!
        val compressed = compressAggressive(plaintext)

        val selfNonce = randomBytes(12)
        val myIkPriv = b64Decode(st.identity.privB64)
        val selfKey = hmacSha256(myIkPriv, "TF_SELF_V3|$clientMutationId".toByteArray())
        val selfCt = aesGcmEncrypt(selfKey, selfNonce, "SELF|$convId".toByteArray(), compressed)

        val sess = st.sessions[peerUserId]
        if (sess == null) {
            return EncryptedEnvelope(
                ok = true,
                ciphertextBase64 = b64Encode(selfCt),
                header = E2EEHeaderWire(
                    e2eeVersion = 3,
                    senderIdentityPub = st.identity.pubB64,
                    ratchetPub = st.signedPreKey.pubB64,
                    counter = 0,
                    prevCounter = 0,
                    nonce = b64Encode(selfNonce),
                    selfNonce = b64Encode(selfNonce),
                    selfCiphertext = b64Encode(selfCt)
                )
            )
        }

        val (mk, ckNext) = kdfChainKey(b64Decode(sess.sendChainKeyB64))
        sess.sendChainKeyB64 = b64Encode(ckNext)
        val counter = sess.sendCounter
        sess.sendCounter += 1

        val nonce = randomBytes(12)
        val aad = "TF_SIG3|$convId|$senderId|${sess.dhSendPubB64}|$counter".toByteArray()
        val ct = aesGcmEncrypt(mk, nonce, aad, compressed)

        val hdr = E2EEHeaderWire(
            e2eeVersion = 3,
            senderIdentityPub = st.identity.pubB64,
            ratchetPub = sess.dhSendPubB64,
            counter = counter,
            prevCounter = sess.prevSendCounter,
            nonce = b64Encode(nonce),
            ephemeralPub = sess.pendingEphemeralPubB64,
            prekeyId = sess.pendingPrekeyId,
            selfNonce = b64Encode(selfNonce),
            selfCiphertext = b64Encode(selfCt)
        )
        sess.pendingEphemeralPubB64 = null
        sess.pendingPrekeyId = null
        return EncryptedEnvelope(ok = true, ciphertextBase64 = b64Encode(ct), header = hdr)
    }

    @Synchronized
    fun decrypt(
        myUserId: String,
        senderId: String,
        peerUserId: String,
        convId: String,
        clientMutationId: String,
        ciphertextBase64: String,
        header: E2EEHeaderWire?
    ): ByteArray? {
        val priorState = serializeState()
        val plaintext = runCatching {
            decryptInternal(myUserId, senderId, peerUserId, convId, clientMutationId, ciphertextBase64, header)
        }.getOrNull()
        if (plaintext == null) loadOrInitialize(priorState)
        return plaintext
    }

    private fun decryptInternal(
        myUserId: String,
        senderId: String,
        peerUserId: String,
        convId: String,
        clientMutationId: String,
        ciphertextBase64: String,
        header: E2EEHeaderWire?
    ): ByteArray? {
        if (state == null) loadOrInitialize(null)
        val st = state!!
        val hdr = header ?: return null

        if (senderId == myUserId && !hdr.selfNonce.isNullOrEmpty() && !hdr.selfCiphertext.isNullOrEmpty()) {
            val myIkPriv = b64Decode(st.identity.privB64)
            val selfKey = hmacSha256(myIkPriv, "TF_SELF_V3|$clientMutationId".toByteArray())
            val packed = aesGcmDecrypt(
                selfKey,
                b64Decode(hdr.selfNonce),
                "SELF|$convId".toByteArray(),
                b64Decode(hdr.selfCiphertext)
            )
            if (packed != null) return decompressAggressive(packed)
        }

        var sess = st.sessions[peerUserId]
        if (sess == null && !hdr.ephemeralPub.isNullOrEmpty()) {
            val senderIk = b64Decode(hdr.senderIdentityPub)
            val ekPub = b64Decode(hdr.ephemeralPub)
            if (senderIk.size == 32 && ekPub.size == 32) {
                val myIkPriv = b64Decode(st.identity.privB64)
                val mySpkPriv = b64Decode(st.signedPreKey.privB64)
                val ikmOut = ByteArrayOutputStream()
                ikmOut.write(ByteArray(32) { 0xFF.toByte() })
                ikmOut.write(x25519Dh(mySpkPriv, senderIk))
                ikmOut.write(x25519Dh(myIkPriv, ekPub))
                ikmOut.write(x25519Dh(mySpkPriv, ekPub))
                val pid = hdr.prekeyId
                if (pid != null) {
                    val opk = st.oneTimePreKeys.remove(pid.toString())
                    if (opk != null) {
                        ikmOut.write(x25519Dh(b64Decode(opk.privB64), ekPub))
                    }
                }
                val rk0 = hkdfSha256(ByteArray(32), ikmOut.toByteArray(), "TelefamSignal_X3DH_V3".toByteArray(), 32)
                sess = RatchetSessionStored(
                    peerUserId = peerUserId,
                    peerIdentityPubB64 = hdr.senderIdentityPub,
                    rootKeyB64 = b64Encode(rk0),
                    sendChainKeyB64 = "",
                    recvChainKeyB64 = "",
                    dhSendPrivB64 = st.signedPreKey.privB64,
                    dhSendPubB64 = st.signedPreKey.pubB64,
                    dhRecvPubB64 = "",
                    hasDhRecv = false,
                    sendCounter = 0,
                    prevSendCounter = 0,
                    recvCounter = 0,
                    pendingEphemeralPubB64 = null,
                    pendingPrekeyId = null
                )
                st.sessions[peerUserId] = sess
            }
        }

        val active = sess ?: return null
        val ct = b64Decode(ciphertextBase64)
        val nonce = b64Decode(hdr.nonce)
        val aad = "TF_SIG3|$convId|$senderId|${hdr.ratchetPub}|${hdr.counter}".toByteArray()

        val skipKey = "${hdr.ratchetPub}:${hdr.counter}"
        val skippedB64 = active.skippedKeys.remove(skipKey)
        if (skippedB64 != null) {
            val packed = aesGcmDecrypt(b64Decode(skippedB64), nonce, aad, ct)
            if (packed != null) return decompressAggressive(packed)
        }

        if (!active.hasDhRecv || active.dhRecvPubB64 != hdr.ratchetPub) {
            if (active.recvChainKeyB64.isNotEmpty()) {
                var ckTmp = b64Decode(active.recvChainKeyB64)
                var n = active.recvCounter
                while (n < hdr.prevCounter && active.skippedKeys.size < 120) {
                    val (mk, nxt) = kdfChainKey(ckTmp)
                    active.skippedKeys["${active.dhRecvPubB64}:$n"] = b64Encode(mk)
                    ckTmp = nxt
                    n += 1
                }
            }
            val remotePub = b64Decode(hdr.ratchetPub)
            if (remotePub.size != 32) return null
            val rk = b64Decode(active.rootKeyB64)
            val dhPriv = b64Decode(active.dhSendPrivB64)
            val (rk1, ckRecv) = kdfRootKey(rk, x25519Dh(dhPriv, remotePub))
            val newDh = generatePair()
            val (rk2, ckSend) = kdfRootKey(rk1, x25519Dh(b64Decode(newDh.privB64), remotePub))
            active.prevSendCounter = active.sendCounter
            active.sendCounter = 0
            active.recvCounter = 0
            active.dhRecvPubB64 = hdr.ratchetPub
            active.hasDhRecv = true
            active.dhSendPrivB64 = newDh.privB64
            active.dhSendPubB64 = newDh.pubB64
            active.rootKeyB64 = b64Encode(rk2)
            active.recvChainKeyB64 = b64Encode(ckRecv)
            active.sendChainKeyB64 = b64Encode(ckSend)
        }

        var ck = b64Decode(active.recvChainKeyB64)
        while (active.recvCounter < hdr.counter && active.skippedKeys.size < 120) {
            val (mk, nxt) = kdfChainKey(ck)
            active.skippedKeys["${hdr.ratchetPub}:${active.recvCounter}"] = b64Encode(mk)
            ck = nxt
            active.recvCounter += 1
        }
        val (mk, nextCk) = kdfChainKey(ck)
        active.recvChainKeyB64 = b64Encode(nextCk)
        active.recvCounter += 1

        val packed = aesGcmDecrypt(mk, nonce, aad, ct) ?: return null
        return decompressAggressive(packed)
    }

    private fun generatePair(): KeyPairStored {
        val priv = ByteArray(32).also { rng.nextBytes(it) }
        priv[0] = (priv[0].toInt() and 248).toByte()
        priv[31] = (priv[31].toInt() and 127).toByte()
        priv[31] = (priv[31].toInt() or 64).toByte()
        val pub = x25519PublicFromPrivate(priv)
        return KeyPairStored(b64Encode(priv), b64Encode(pub))
    }

    private fun randomBytes(n: Int): ByteArray = ByteArray(n).also { rng.nextBytes(it) }

    companion object {
        private val P = BigInteger.ONE.shiftLeft(255).subtract(BigInteger.valueOf(19))
        private val A24 = BigInteger.valueOf(121665)
        private val BASE_U = ByteArray(32).apply { this[0] = 9 }

        fun compressAggressive(raw: ByteArray): ByteArray {
            if (raw.size <= 24) return "TFZ0".toByteArray() + raw
            val deflater = Deflater(Deflater.BEST_COMPRESSION, false)
            deflater.setInput(raw)
            deflater.finish()
            val out = ByteArrayOutputStream()
            val buf = ByteArray(1024)
            while (!deflater.finished()) {
                val c = deflater.deflate(buf)
                out.write(buf, 0, c)
            }
            deflater.end()
            val zlibBytes = out.toByteArray()
            if (zlibBytes.size + 8 >= raw.size) return "TFZ0".toByteArray() + raw
            val hdr = ByteBuffer.allocate(8)
                .put("TFQ9".toByteArray())
                .putInt(raw.size)
                .array()
            return hdr + zlibBytes
        }

        fun decompressAggressive(packed: ByteArray): ByteArray {
            if (packed.size < 4) return packed
            val magic = String(packed, 0, 4, Charsets.US_ASCII)
            if (magic == "TFZ0") return packed.copyOfRange(4, packed.size)
            if (magic == "TFQ9" && packed.size > 14) {
                return runCatching {
                    val inf = Inflater(false)
                    inf.setInput(packed, 8, packed.size - 8)
                    val out = ByteArrayOutputStream()
                    val buf = ByteArray(1024)
                    while (!inf.finished()) {
                        val n = inf.inflate(buf)
                        if (n == 0 && inf.needsInput()) break
                        out.write(buf, 0, n)
                    }
                    inf.end()
                    out.toByteArray()
                }.getOrDefault(packed)
            }
            if (magic == "TFZ1" && packed.size > 4) {
                return runCatching {
                    val inf = Inflater(true)
                    inf.setInput(packed, 4, packed.size - 4)
                    val out = ByteArrayOutputStream()
                    val buf = ByteArray(1024)
                    while (!inf.finished()) {
                        val n = inf.inflate(buf)
                        if (n == 0 && inf.needsInput()) break
                        out.write(buf, 0, n)
                    }
                    inf.end()
                    out.toByteArray()
                }.getOrDefault(packed)
            }
            return packed
        }

        // Pure Kotlin RFC 7748 X25519 Montgomery ladder (minSdk 24+ safe)
        fun x25519PublicFromPrivate(priv: ByteArray): ByteArray = x25519Dh(priv, BASE_U)

        fun x25519Dh(kBytes: ByteArray, uBytes: ByteArray): ByteArray {
            if (kBytes.size != 32 || uBytes.size != 32) return ByteArray(32)
            val k = kBytes.copyOf()
            k[0] = (k[0].toInt() and 248).toByte()
            k[31] = (k[31].toInt() and 127).toByte()
            k[31] = (k[31].toInt() or 64).toByte()

            val u = uBytes.copyOf()
            u[31] = (u[31].toInt() and 127).toByte()
            val x1 = fromLittleEndian(u).mod(P)

            var x2 = BigInteger.ONE
            var z2 = BigInteger.ZERO
            var x3 = x1
            var z3 = BigInteger.ONE
            var swap = 0

            for (t in 254 downTo 0) {
                val kt = (k[t / 8].toInt() shr (t % 8)) and 1
                swap = swap xor kt
                if (swap != 0) {
                    val tx = x2; x2 = x3; x3 = tx
                    val tz = z2; z2 = z3; z3 = tz
                }
                swap = kt
                val a = x2.add(z2).mod(P)
                val aa = a.multiply(a).mod(P)
                val b = x2.subtract(z2).mod(P)
                val bb = b.multiply(b).mod(P)
                val e = aa.subtract(bb).mod(P)
                val c = x3.add(z3).mod(P)
                val d = x3.subtract(z3).mod(P)
                val da = d.multiply(a).mod(P)
                val cb = c.multiply(b).mod(P)
                val dapcb = da.add(cb).mod(P)
                val damcb = da.subtract(cb).mod(P)
                x3 = dapcb.multiply(dapcb).mod(P)
                z3 = x1.multiply(damcb.multiply(damcb).mod(P)).mod(P)
                x2 = aa.multiply(bb).mod(P)
                z2 = e.multiply(aa.add(A24.multiply(e)).mod(P)).mod(P)
            }
            if (swap != 0) {
                val tx = x2; x2 = x3; x3 = tx
                val tz = z2; z2 = z3; z3 = tz
            }
            val res = x2.multiply(z2.modPow(P.subtract(BigInteger.TWO), P)).mod(P)
            return toLittleEndian32(res)
        }

        private fun fromLittleEndian(b: ByteArray): BigInteger {
            val be = ByteArray(b.size + 1)
            for (i in b.indices) be[b.size - i] = b[i]
            return BigInteger(be)
        }

        private fun toLittleEndian32(v: BigInteger): ByteArray {
            val be = v.toByteArray()
            val out = ByteArray(32)
            for (i in 0 until minOf(32, be.size)) {
                out[i] = be[be.size - 1 - i]
            }
            return out
        }

        private fun hmacSha256(key: ByteArray, data: ByteArray): ByteArray {
            val mac = Mac.getInstance("HmacSHA256")
            mac.init(SecretKeySpec(key, "HmacSHA256"))
            return mac.doFinal(data)
        }

        private fun hkdfSha256(salt: ByteArray, ikm: ByteArray, info: ByteArray, outLen: Int): ByteArray {
            val effectiveSalt = if (salt.isEmpty()) ByteArray(32) else salt
            val prk = hmacSha256(effectiveSalt, ikm)
            val out = ByteArrayOutputStream()
            var t = ByteArray(0)
            var counter = 1
            while (out.size() < outLen) {
                val msg = ByteArrayOutputStream().apply {
                    write(t)
                    write(info)
                    write(counter)
                }.toByteArray()
                t = hmacSha256(prk, msg)
                out.write(t)
                counter++
            }
            return out.toByteArray().copyOf(outLen)
        }

        private fun kdfRootKey(rk: ByteArray, dhOut: ByteArray): Pair<ByteArray, ByteArray> {
            val okm = hkdfSha256(rk, dhOut, "TelefamSignal_Ratchet_V3".toByteArray(), 64)
            return okm.copyOfRange(0, 32) to okm.copyOfRange(32, 64)
        }

        private fun kdfChainKey(ck: ByteArray): Pair<ByteArray, ByteArray> {
            val mk = hmacSha256(ck, byteArrayOf(0x01))
            val nxt = hmacSha256(ck, byteArrayOf(0x02))
            return mk to nxt
        }

        private fun aesGcmEncrypt(key32: ByteArray, nonce12: ByteArray, aad: ByteArray, plaintext: ByteArray): ByteArray {
            val c = Cipher.getInstance("AES/GCM/NoPadding")
            c.init(Cipher.ENCRYPT_MODE, SecretKeySpec(key32, "AES"), GCMParameterSpec(128, nonce12))
            if (aad.isNotEmpty()) c.updateAAD(aad)
            return c.doFinal(plaintext)
        }

        private fun aesGcmDecrypt(key32: ByteArray, nonce12: ByteArray, aad: ByteArray, ctWithTag: ByteArray): ByteArray? {
            if (ctWithTag.size < 16) return null
            return runCatching {
                val c = Cipher.getInstance("AES/GCM/NoPadding")
                c.init(Cipher.DECRYPT_MODE, SecretKeySpec(key32, "AES"), GCMParameterSpec(128, nonce12))
                if (aad.isNotEmpty()) c.updateAAD(aad)
                c.doFinal(ctWithTag)
            }.getOrNull()
        }

        private fun compareBytesUnsigned(a: ByteArray, b: ByteArray): Int {
            val len = minOf(a.size, b.size)
            for (i in 0 until len) {
                val ai = a[i].toInt() and 0xFF
                val bi = b[i].toInt() and 0xFF
                if (ai != bi) return ai - bi
            }
            return a.size - b.size
        }

        private fun b64Encode(b: ByteArray): String = Base64.encodeToString(b, Base64.NO_WRAP)
        private fun b64Decode(s: String): ByteArray = runCatching { Base64.decode(s, Base64.NO_WRAP) }.getOrDefault(ByteArray(0))
    }
}
