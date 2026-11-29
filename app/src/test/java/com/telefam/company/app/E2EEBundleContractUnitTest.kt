package com.telefam.company.app

import com.telefam.company.app.network.E2EEBundleClaimedDto
import com.telefam.company.app.network.E2EEBundleUploadDto
import com.telefam.company.app.network.OneTimePreKeyUploadDto
import com.telefam.company.app.network.TelefamApiService
import com.telefam.company.app.network.TelefamNetworkClient
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import retrofit2.http.GET
import retrofit2.http.PUT

class E2EEBundleContractUnitTest {
    @Test
    fun uploadBundle_usesGatewayJsonFieldNames() {
        val dto = E2EEBundleUploadDto(
            identityKey = "identity-pub",
            signedPrekeyId = 7,
            signedPrekey = "signed-pub",
            signedPrekeySig = "signature",
            registrationId = 42,
            oneTimePrekeys = listOf(OneTimePreKeyUploadDto(9, "one-time-pub"))
        )
        val json = TelefamNetworkClient.moshi.adapter(E2EEBundleUploadDto::class.java).toJson(dto)

        assertTrue(json.contains("\"identity_key_pub\":\"identity-pub\""))
        assertTrue(json.contains("\"signed_prekey_pub\":\"signed-pub\""))
        assertTrue(json.contains("\"public_key\":\"one-time-pub\""))
        assertFalse(json.contains("\"identity_key\""))
        assertFalse(json.contains("\"signed_prekey\""))
    }

    @Test
    fun claimedBundle_readsGatewayJsonFieldNames() {
        val json = """{"user_id":"peer","identity_key_pub":"identity-pub","signed_prekey_id":7,"signed_prekey_pub":"signed-pub","signed_prekey_sig":"signature","registration_id":42,"one_time_prekey_id":9,"one_time_prekey_pub":"one-time-pub"}"""
        val dto = TelefamNetworkClient.moshi.adapter(E2EEBundleClaimedDto::class.java).fromJson(json)

        assertNotNull(dto)
        assertEquals("identity-pub", dto!!.identityKey)
        assertEquals("signed-pub", dto.signedPrekey)
        assertEquals(9, dto.oneTimePrekeyId)
        assertEquals("one-time-pub", dto.oneTimePrekey)
    }

    @Test
    fun claimBundle_usesGatewayGetRoute() {
        val method = TelefamApiService::class.java.declaredMethods.first { it.name == "claimE2EEBundle" }
        assertEquals("/v1/e2ee/keys/bundle/{id}", method.getAnnotation(GET::class.java)?.value)
    }

    @Test
    fun uploadBundle_usesGatewayPutRoute() {
        val method = TelefamApiService::class.java.declaredMethods.first { it.name == "uploadE2EEBundle" }
        assertNotNull(method.getAnnotation(PUT::class.java))
        assertEquals("/v1/e2ee/keys/bundle", method.getAnnotation(PUT::class.java)?.value)
    }
}
