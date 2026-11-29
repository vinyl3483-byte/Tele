package com.telefam.company.app.network

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.Response
import okhttp3.WebSocket
import okhttp3.WebSocketListener
import org.json.JSONObject
import java.util.concurrent.TimeUnit

class TelefamRealtimeClient(
    private val onConnectionChange: (Boolean) -> Unit,
    private val onEvent: (eventType: String, data: JSONObject) -> Unit
) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val client = OkHttpClient.Builder()
        .pingInterval(22, TimeUnit.SECONDS)
        .retryOnConnectionFailure(true)
        .build()

    @Volatile
    private var webSocket: WebSocket? = null

    @Volatile
    private var activeUrl: String? = null

    @Volatile
    private var shouldStayConnected: Boolean = false

    private var reconnectJob: Job? = null

    fun connect(wsUrl: String) {
        if (activeUrl == wsUrl && webSocket != null) return
        disconnect()
        activeUrl = wsUrl
        shouldStayConnected = true
        openSocket(wsUrl)
    }

    fun disconnect() {
        shouldStayConnected = false
        reconnectJob?.cancel()
        reconnectJob = null
        activeUrl = null
        webSocket?.close(1000, "signout")
        webSocket = null
        onConnectionChange(false)
    }

    fun sendJson(payload: JSONObject) {
        webSocket?.send(payload.toString())
    }

    private fun openSocket(url: String) {
        val req = Request.Builder().url(url).build()
        webSocket = client.newWebSocket(req, object : WebSocketListener() {
            override fun onOpen(webSocket: WebSocket, response: Response) {
                onConnectionChange(true)
            }

            override fun onMessage(webSocket: WebSocket, text: String) {
                runCatching {
                    val obj = JSONObject(text)
                    val evType = obj.optString("type", "")
                    val data = obj.optJSONObject("data") ?: obj
                    if (evType.isNotEmpty()) {
                        onEvent(evType, data)
                    }
                }
            }

            override fun onClosed(webSocket: WebSocket, code: Int, reason: String) {
                onConnectionChange(false)
                scheduleReconnect()
            }

            override fun onFailure(webSocket: WebSocket, t: Throwable, response: Response?) {
                onConnectionChange(false)
                scheduleReconnect()
            }
        })
    }

    private fun scheduleReconnect() {
        val url = activeUrl ?: return
        if (!shouldStayConnected) return
        reconnectJob?.cancel()
        reconnectJob = scope.launch {
            delay(2800L)
            if (shouldStayConnected && activeUrl == url) {
                openSocket(url)
            }
        }
    }
}
