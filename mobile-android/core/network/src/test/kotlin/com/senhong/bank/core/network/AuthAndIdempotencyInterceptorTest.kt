package com.senhong.bank.core.network

import com.senhong.bank.core.security.InMemoryTokenStore
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.runBlocking
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import okhttp3.mockwebserver.Dispatcher
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import okhttp3.mockwebserver.RecordedRequest
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import java.util.Base64
import java.util.concurrent.atomic.AtomicInteger

class AuthAndIdempotencyInterceptorTest {

    private lateinit var server: MockWebServer

    @Before
    fun setUp() {
        server = MockWebServer()
        server.start()
    }

    @After
    fun tearDown() {
        server.shutdown()
    }

    @Test
    fun concurrent401Requests_triggerSingleRefreshOnly() = runBlocking {
        val refreshCount = AtomicInteger(0)
        val freshToken = buildJwt(expEpochSeconds = (System.currentTimeMillis() / 1000L) + 3600L)
        val expiredToken = buildJwt(expEpochSeconds = (System.currentTimeMillis() / 1000L) + 600L)

        server.dispatcher = object : Dispatcher() {
            override fun dispatch(request: RecordedRequest): MockResponse {
                return when {
                    request.path?.contains("/auth/refresh") == true -> {
                        refreshCount.incrementAndGet()
                        Thread.sleep(60)
                        MockResponse()
                            .setResponseCode(200)
                            .setBody("""{"success":true,"data":{"token":"$freshToken","refreshToken":"r2"}}""")
                    }
                    request.getHeader("Authorization") == "Bearer $freshToken" -> {
                        MockResponse().setResponseCode(200).setBody("""{"success":true}""")
                    }
                    else -> {
                        MockResponse().setResponseCode(401).setBody("""{"error":"UNAUTHORIZED"}""")
                    }
                }
            }
        }

        val store = InMemoryTokenStore(
            initialAccessToken = expiredToken,
            initialRefreshToken = "r1",
        )
        val stack = NetworkClientFactory.create(
            config = NetworkConfig(
                baseUrl = server.url("/api/v1/").toString(),
                wsUrl = "ws://localhost/ws-native",
            ),
            tokenStore = store,
        )

        val statuses = (1..5).map {
            async {
                val req = Request.Builder()
                    .url(server.url("/api/v1/wallets/me"))
                    .get()
                    .build()
                stack.okHttpClient.newCall(req).execute().use { it.code }
            }
        }.awaitAll()

        assertEquals(listOf(200, 200, 200, 200, 200), statuses)
        assertEquals(1, refreshCount.get())
        assertEquals(freshToken, store.getAccessToken())
    }

    @Test
    fun business401InvalidPin_doesNotRefreshOrClearSession() = runBlocking {
        val refreshCount = AtomicInteger(0)
        val token = buildJwt(expEpochSeconds = (System.currentTimeMillis() / 1000L) + 3600L)

        server.dispatcher = object : Dispatcher() {
            override fun dispatch(request: RecordedRequest): MockResponse {
                return if (request.path?.contains("/auth/refresh") == true) {
                    refreshCount.incrementAndGet()
                    MockResponse().setResponseCode(200)
                } else {
                    MockResponse()
                        .setResponseCode(401)
                        .setBody("""{"success":false,"errorCode":"INVALID_PIN","message":"Invalid PIN"}""")
                }
            }
        }

        val store = InMemoryTokenStore(initialAccessToken = token, initialRefreshToken = "r1")
        val stack = NetworkClientFactory.create(
            config = NetworkConfig(
                baseUrl = server.url("/api/v1/").toString(),
                wsUrl = "ws://localhost/ws-native",
            ),
            tokenStore = store,
        )

        val req = Request.Builder()
            .url(server.url("/api/v1/payments/transfer"))
            .post("{}".toRequestBody("application/json".toMediaType()))
            .build()

        val code = stack.okHttpClient.newCall(req).execute().use { it.code }
        assertEquals(401, code)
        assertEquals(0, refreshCount.get())
        assertEquals(token, store.getAccessToken())
    }

    @Test
    fun idempotencyInterceptor_attachesKeysOnlyForIdempotentPostEndpoints() {
        server.enqueue(MockResponse().setResponseCode(200))
        server.enqueue(MockResponse().setResponseCode(200))

        val store = InMemoryTokenStore()
        val stack = NetworkClientFactory.create(
            config = NetworkConfig(
                baseUrl = server.url("/api/v1/").toString(),
                wsUrl = "ws://localhost/ws-native",
            ),
            tokenStore = store,
        )

        val postTransfer = Request.Builder()
            .url(server.url("/api/v1/payments/transfer"))
            .post("{}".toRequestBody("application/json".toMediaType()))
            .build()
        stack.okHttpClient.newCall(postTransfer).execute().close()

        val getWallet = Request.Builder()
            .url(server.url("/api/v1/wallets/me"))
            .get()
            .build()
        stack.okHttpClient.newCall(getWallet).execute().close()

        val recordedPost = server.takeRequest()
        val key1 = recordedPost.getHeader(IdempotencyInterceptor.HEADER_IDEMPOTENCY_KEY)
        val key2 = recordedPost.getHeader(IdempotencyInterceptor.HEADER_X_IDEMPOTENCY_KEY)
        assertNotNull(key1)
        assertEquals(key1, key2)

        val recordedGet = server.takeRequest()
        assertNull(recordedGet.getHeader(IdempotencyInterceptor.HEADER_IDEMPOTENCY_KEY))
    }

    @Test
    fun jwtExpiryInspector_detectsExpiringSoonAndFreshTokens() {
        val now = 1_700_000_000L
        val soonJwt = buildJwt(now + 10L)
        val freshJwt = buildJwt(now + 600L)

        assertTrue(JwtExpiryInspector.isExpiringSoon(soonJwt, nowEpochSeconds = now))
        assertFalse(JwtExpiryInspector.isExpiringSoon(freshJwt, nowEpochSeconds = now))
    }

    private fun buildJwt(expEpochSeconds: Long): String {
        val header = Base64.getUrlEncoder().withoutPadding()
            .encodeToString("""{"alg":"HS256","typ":"JWT"}""".toByteArray())
        val payload = Base64.getUrlEncoder().withoutPadding()
            .encodeToString("""{"sub":"user-1","exp":$expEpochSeconds}""".toByteArray())
        return "$header.$payload.signature"
    }
}
