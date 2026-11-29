package com.telefam.company.app

import com.telefam.company.app.network.ConversationAckRequest
import com.telefam.company.app.network.TelefamApiService
import com.squareup.moshi.Moshi
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Test
import retrofit2.http.Body

class ConversationAckContractUnitTest {
    @Test
    fun seenAckSerializesTheActionExpectedByGateway() {
        val json = Moshi.Builder().build().adapter(ConversationAckRequest::class.java)
            .toJson(ConversationAckRequest("seen"))
        assertEquals("{\"action\":\"seen\"}", json)
    }

    @Test
    fun ackEndpointHasRequestBodyForGatewayAction() {
        val method = TelefamApiService::class.java.declaredMethods
            .first { it.name == "ackConversationSeen" }
        assertNotNull(method.parameterAnnotations.flatten().firstOrNull { it is Body })
    }
}
