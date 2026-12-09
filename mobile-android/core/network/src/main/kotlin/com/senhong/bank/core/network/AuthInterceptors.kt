package com.senhong.bank.core.network

import com.senhong.bank.core.model.ApiEndpoints
import com.senhong.bank.core.security.TokenStore
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.SharedFlow
import kotlinx.coroutines.flow.asSharedFlow
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull
import okhttp3.Authenticator
import okhttp3.Interceptor
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import okhttp3.Response
import okhttp3.Route

@Serializable
private data class RefreshTokenRequest(
    val refreshToken: String,
)

@Serializable
private data class RefreshTokenPayload(
    // Backend AuthResponse uses `token`; keep accessToken for compatible gateways.
    val token: String? = null,
    val accessToken: String? = null,
    val refreshToken: String? = null,
)

@Serializable
private data class RefreshApiEnvelope(
    val success: Boolean = false,
    val data: RefreshTokenPayload? = null,
)

/**
 * Điều phối làm mới JWT theo cơ chế Single-Flight (Mutex):
 * Khi N request đồng thời nhận 401 hoặc token sắp hết hạn, chỉ DUY NHẤT 1 lệnh gọi POST /auth/refresh
 * được thực thi; các request khác đợi lock và tự động lấy token mới để retry.
 */
class TokenRefreshCoordinator(
    private val tokenStore: TokenStore,
    private val refreshEndpointUrl: String,
    private val refreshClient: OkHttpClient,
    private val json: Json = Json { ignoreUnknownKeys = true },
) {
    private val refreshMutex = Mutex()
    private val _sessionExpiredEvents = MutableSharedFlow<Unit>(extraBufferCapacity = 1)
    val sessionExpiredEvents: SharedFlow<Unit> = _sessionExpiredEvents.asSharedFlow()

    suspend fun refreshIfNeeded(failedAccessToken: String?): String? {
        return refreshMutex.withLock {
            val currentToken = tokenStore.getAccessToken()
            // Nếu một coroutine khác đã refresh thành công trong lúc ta đợi lock -> dùng luôn token mới
            if (!currentToken.isNullOrBlank() &&
                failedAccessToken != null &&
                currentToken != failedAccessToken &&
                !JwtExpiryInspector.isExpiringSoon(currentToken)
            ) {
                return@withLock currentToken
            }

            val refreshToken = tokenStore.getRefreshToken()
            if (refreshToken.isNullOrBlank()) {
                tokenStore.clearUserSession()
                _sessionExpiredEvents.tryEmit(Unit)
                return@withLock null
            }

            val bodyJson = json.encodeToString(RefreshTokenRequest(refreshToken))
            val request = Request.Builder()
                .url(refreshEndpointUrl)
                .post(bodyJson.toRequestBody(JSON_MEDIA_TYPE))
                .header("X-Tunnel-Skip-AntiPhishing-Page", "true")
                .header("ngrok-skip-browser-warning", "true")
                .build()

            val newToken = runCatching {
                refreshClient.newCall(request).execute().use { response ->
                    if (!response.isSuccessful) return@use null
                    val raw = response.body?.string().orEmpty()
                    val envelope = json.decodeFromString<RefreshApiEnvelope>(raw)
                    val access = envelope.data?.accessToken ?: envelope.data?.token
                    val nextRefresh = envelope.data?.refreshToken
                    if (!access.isNullOrBlank()) {
                        tokenStore.saveTokens(access, nextRefresh)
                        access
                    } else {
                        null
                    }
                }
            }.getOrNull()

            if (newToken.isNullOrBlank()) {
                tokenStore.clearUserSession()
                _sessionExpiredEvents.tryEmit(Unit)
            }
            newToken
        }
    }

    companion object {
        private val JSON_MEDIA_TYPE = "application/json; charset=utf-8".toMediaType()
    }
}

/**
 * Đính kèm Authorization Bearer token + headers tunnel/client và chủ động refresh nếu JWT sắp hết hạn.
 */
class AuthInterceptor(
    private val tokenStore: TokenStore,
    private val refreshCoordinator: TokenRefreshCoordinator,
    private val deviceId: String = "",
) : Interceptor {

    override fun intercept(chain: Interceptor.Chain): Response {
        val original = chain.request()
        val path = original.url.encodedPath

        val builder = original.newBuilder()
            .header("X-Tunnel-Skip-AntiPhishing-Page", "true")
            .header("ngrok-skip-browser-warning", "true")

        if (deviceId.isNotBlank() && original.header("X-Device-Id").isNullOrBlank()) {
            builder.header("X-Device-Id", deviceId)
        }

        val isSkipAuth = original.header(HEADER_SKIP_AUTH) == "true" ||
            path.contains(ApiEndpoints.PUBLIC_NOTIFICATIONS) ||
            path.contains(ApiEndpoints.LOGIN) ||
            path.contains(ApiEndpoints.REGISTER) ||
            path.contains(ApiEndpoints.FORGOT_PASSWORD) ||
            path.contains(ApiEndpoints.RESET_PASSWORD) ||
            path.contains(ApiEndpoints.REFRESH)

        if (original.header(HEADER_SKIP_AUTH) != null) {
            builder.removeHeader(HEADER_SKIP_AUTH)
        }

        if (!isSkipAuth) {
            val token = runBlocking {
                val cached = tokenStore.getAccessToken()
                if (!cached.isNullOrBlank() && JwtExpiryInspector.isExpiringSoon(cached)) {
                    refreshCoordinator.refreshIfNeeded(cached) ?: cached
                } else {
                    cached
                }
            }
            if (!token.isNullOrBlank()) {
                builder.header("Authorization", "Bearer $token")
            }
        }

        return chain.proceed(builder.build())
    }

    companion object {
        const val HEADER_SKIP_AUTH = "X-Skip-Auth"
    }
}

/**
 * Xử lý HTTP 401 từ API Gateway:
 * - Phân biệt chặt chẽ Business 401 (sai PIN, sai mật khẩu, lỗi eKYC AI session) -> KHÔNG refresh/logout.
 * - Chỉ refresh & retry tối đa 1 lần cho lỗi hết hạn JWT thực sự.
 */
class TokenAuthenticator(
    private val refreshCoordinator: TokenRefreshCoordinator,
    private val json: Json = Json { ignoreUnknownKeys = true },
) : Authenticator {

    override fun authenticate(route: Route?, response: Response): Request? {
        val request = response.request
        val path = request.url.encodedPath

        // Chặn vòng lặp retry vô hạn
        if (response.priorResponse != null || request.header(HEADER_AUTH_RETRIED) == "true") {
            return null
        }

        if (isBusinessAuthFailure(path, response)) {
            return null
        }

        val failedToken = request.header("Authorization")
            ?.removePrefix("Bearer ")
            ?.trim()

        val newAccessToken = runBlocking {
            refreshCoordinator.refreshIfNeeded(failedToken)
        } ?: return null

        return request.newBuilder()
            .header("Authorization", "Bearer $newAccessToken")
            .header(HEADER_AUTH_RETRIED, "true")
            .build()
    }

    private fun isBusinessAuthFailure(path: String, response: Response): Boolean {
        if (path.contains(ApiEndpoints.LOGIN) ||
            path.contains(ApiEndpoints.REGISTER) ||
            path.contains(ApiEndpoints.REFRESH) ||
            path.contains(ApiEndpoints.PUBLIC_NOTIFICATIONS) ||
            path.contains("/confirm") ||
            path.contains("/pin") ||
            path.contains("/otp")
        ) {
            return true
        }

        val peekBody = runCatching { response.peekBody(8192L).string() }.getOrNull().orEmpty()
        if (peekBody.isBlank()) return false

        return runCatching {
            val obj = json.parseToJsonElement(peekBody) as? JsonObject ?: return@runCatching false
            val errorCode = (obj["errorCode"] as? JsonPrimitive)?.contentOrNull
            val detailEl = obj["detail"]
            val hasDetail = when (detailEl) {
                is JsonPrimitive -> !detailEl.contentOrNull.isNullOrBlank()
                is JsonArray -> detailEl.isNotEmpty()
                is JsonObject -> detailEl.isNotEmpty()
                else -> false
            }
            val error = (obj["error"] as? JsonPrimitive)?.contentOrNull

            val isEkycSessionError = path.contains("/ekyc/ai/") &&
                hasDetail &&
                error != "UNAUTHORIZED"

            isEkycSessionError ||
                errorCode == "INVALID_PIN" ||
                errorCode == "INVALID_CREDENTIALS" ||
                errorCode == "PIN_NOT_SET"
        }.getOrDefault(false)
    }

    companion object {
        private const val HEADER_AUTH_RETRIED = "X-Auth-Retried"
    }
}
