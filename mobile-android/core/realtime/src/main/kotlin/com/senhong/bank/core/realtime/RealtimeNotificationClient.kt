package com.senhong.bank.core.realtime

import com.senhong.bank.core.model.ApiEndpoints
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharedFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asSharedFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.Response
import okhttp3.WebSocket
import okhttp3.WebSocketListener
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicInteger

enum class RealtimeConnectionState {
    DISCONNECTED,
    CONNECTING,
    CONNECTED,
}

/**
 * Chống trùng thông báo khi cùng 1 giao dịch đi qua cả wallet topic + user topic
 * hoặc RabbitMQ + Kafka. Khớp chính xác cửa sổ 30s và key `txId|status|walletId` bên Flutter.
 */
class NotificationDeduplicator(
    private val windowMs: Long = 30_000L,
    private val clockMs: () -> Long = { System.currentTimeMillis() },
) {
    private val recentDeliveries = ConcurrentHashMap<String, Long>()

    fun shouldEmit(payload: JsonObject): Boolean {
        val txId = ((payload["transactionId"] ?: payload["id"]) as? JsonPrimitive)?.contentOrNull.orEmpty()
        if (txId.isEmpty()) return true

        val status = (payload["status"] as? JsonPrimitive)?.contentOrNull.orEmpty()
        val walletId = (payload["walletId"] as? JsonPrimitive)?.contentOrNull.orEmpty()
        val key = "$txId|$status|$walletId"

        val now = clockMs()
        recentDeliveries.entries.removeIf { (_, ts) -> now - ts > windowMs }

        val previous = recentDeliveries.putIfAbsent(key, now)
        return previous == null
    }
}

/**
 * Client nhận thông báo biến động số dư và CSKH realtime qua STOMP WebSocket (`/ws-native`).
 */
class RealtimeNotificationClient(
    private val okHttpClient: OkHttpClient,
    private val wsUrl: String,
    private val deduplicator: NotificationDeduplicator = NotificationDeduplicator(),
    private val json: Json = Json { ignoreUnknownKeys = true },
    private val scope: CoroutineScope = CoroutineScope(SupervisorJob() + Dispatchers.IO),
) {
    private val _connectionState = MutableStateFlow(RealtimeConnectionState.DISCONNECTED)
    val connectionState: StateFlow<RealtimeConnectionState> = _connectionState.asStateFlow()

    private val _notifications = MutableSharedFlow<JsonObject>(extraBufferCapacity = 64)
    val notifications: SharedFlow<JsonObject> = _notifications.asSharedFlow()

    private val subscribedTopics = ConcurrentHashMap.newKeySet<String>()
    private val activeSupportTickets = ConcurrentHashMap.newKeySet<String>()
    private val subIdCounter = AtomicInteger(0)

    @Volatile
    private var webSocket: WebSocket? = null

    @Volatile
    private var activeAccessToken: String? = null

    @Volatile
    private var activeWalletId: String? = null

    @Volatile
    private var activeUserId: String? = null

    @Volatile
    private var shouldReconnect: Boolean = false

    private var reconnectJob: Job? = null

    fun connect(
        accessToken: String,
        walletId: String? = null,
        userId: String? = null,
    ) {
        activeAccessToken = accessToken
        if (!walletId.isNullOrBlank()) activeWalletId = walletId
        if (!userId.isNullOrBlank()) activeUserId = userId
        shouldReconnect = true

        if (_connectionState.value == RealtimeConnectionState.CONNECTED) {
            subscribeDefaultTopics()
            return
        }

        openSocket(accessToken)
    }

    fun subscribeSupportTicket(ticketId: String) {
        val clean = ticketId.trim()
        if (clean.isBlank()) return
        activeSupportTickets.add(clean)
        subscribeTopic(ApiEndpoints.supportTicketTopic(clean))
    }

    fun unsubscribeSupportTicket(ticketId: String) {
        val clean = ticketId.trim()
        if (clean.isBlank()) return
        activeSupportTickets.remove(clean)
        subscribedTopics.remove(ApiEndpoints.supportTicketTopic(clean))
    }

    fun disconnect() {
        shouldReconnect = false
        reconnectJob?.cancel()
        reconnectJob = null
        activeSupportTickets.clear()
        subscribedTopics.clear()
        webSocket?.let { socket ->
            socket.send(StompFrameCodec.encodeDisconnect())
            socket.close(1000, "Client disconnect")
        }
        webSocket = null
        _connectionState.value = RealtimeConnectionState.DISCONNECTED
    }

    internal fun dispatchPayload(payload: JsonObject) {
        if (deduplicator.shouldEmit(payload)) {
            _notifications.tryEmit(payload)
        }
    }

    private fun openSocket(accessToken: String) {
        _connectionState.value = RealtimeConnectionState.CONNECTING
        val request = Request.Builder()
            .url(wsUrl)
            .header("Authorization", "Bearer $accessToken")
            .header("X-Requested-With", "XMLHttpRequest")
            .header("X-Tunnel-Skip-AntiPhishing-Page", "true")
            .header("ngrok-skip-browser-warning", "true")
            .build()

        webSocket = okHttpClient.newWebSocket(
            request,
            object : WebSocketListener() {
                override fun onOpen(webSocket: WebSocket, response: Response) {
                    webSocket.send(StompFrameCodec.encodeConnect(accessToken))
                }

                override fun onMessage(webSocket: WebSocket, text: String) {
                    val frame = StompFrameCodec.decode(text) ?: return
                    when (frame.command) {
                        "CONNECTED" -> {
                            _connectionState.value = RealtimeConnectionState.CONNECTED
                            subscribedTopics.clear()
                            subscribeDefaultTopics()
                        }
                        "MESSAGE" -> {
                            val payload = runCatching {
                                json.parseToJsonElement(frame.body) as? JsonObject
                            }.getOrNull()
                            if (payload != null) {
                                dispatchPayload(payload)
                            }
                        }
                    }
                }

                override fun onFailure(webSocket: WebSocket, t: Throwable, response: Response?) {
                    handleDisconnect()
                }

                override fun onClosed(webSocket: WebSocket, code: Int, reason: String) {
                    handleDisconnect()
                }
            },
        )
    }

    private fun subscribeDefaultTopics() {
        activeWalletId?.takeIf { it.isNotBlank() }?.let { walletId ->
            subscribeTopic(ApiEndpoints.walletNotificationTopic(walletId))
        }
        activeUserId?.takeIf { it.isNotBlank() }?.let { userId ->
            subscribeTopic(ApiEndpoints.userNotificationTopic(userId))
        }
        activeSupportTickets.forEach { ticketId ->
            subscribeTopic(ApiEndpoints.supportTicketTopic(ticketId))
        }
    }

    private fun subscribeTopic(destination: String) {
        val socket = webSocket ?: return
        if (_connectionState.value != RealtimeConnectionState.CONNECTED) return
        if (subscribedTopics.add(destination)) {
            val id = "sub-${subIdCounter.incrementAndGet()}"
            socket.send(StompFrameCodec.encodeSubscribe(id, destination))
        }
    }

    private fun handleDisconnect() {
        _connectionState.value = RealtimeConnectionState.DISCONNECTED
        subscribedTopics.clear()
        webSocket = null

        val token = activeAccessToken
        if (shouldReconnect && !token.isNullOrBlank()) {
            reconnectJob?.cancel()
            reconnectJob = scope.launch {
                delay(RECONNECT_DELAY_MS)
                if (shouldReconnect) {
                    openSocket(token)
                }
            }
        }
    }

    companion object {
        private const val RECONNECT_DELAY_MS = 5_000L
    }
}
