package com.telefam.company.app

import android.util.Base64
import com.telefam.company.app.security.E2EEHeaderWire
import com.telefam.company.app.security.TelefamSignalEngine
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class TelefamSignalEngineTest {
    @Test
    fun failedDecryptRollsBackTentativeFirstSessionAndPrekeyConsumption() {
        val engine = TelefamSignalEngine()
        engine.loadOrInitialize(null)
        val before = engine.serializeState()
        val fakePub = Base64.encodeToString(ByteArray(32) { 7 }, Base64.NO_WRAP)
        val header = E2EEHeaderWire(
            senderIdentityPub = fakePub,
            ephemeralPub = fakePub,
            prekeyId = 1,
            ratchetPub = "invalid-ratchet-key",
            nonce = "AA==",
            counter = 0
        )

        val result = engine.decrypt(
            myUserId = "recipient",
            senderId = "sender",
            peerUserId = "sender",
            convId = "conversation",
            clientMutationId = "mutation",
            ciphertextBase64 = "AA==",
            header = header
        )

        assertNull(result)
        assertEquals("A failed decrypt must not consume keys or advance the ratchet", before, engine.serializeState())
    }
}
