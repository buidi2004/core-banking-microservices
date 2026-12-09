package com.senhong.bank.core.network

import com.senhong.bank.core.model.ApiEndpoints
import com.senhong.bank.core.security.TokenStore
import kotlinx.serialization.json.Json
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.logging.HttpLoggingInterceptor
import retrofit2.Retrofit
import retrofit2.converter.kotlinx.serialization.asConverterFactory
import java.util.concurrent.TimeUnit

data class NetworkStack(
    val okHttpClient: OkHttpClient,
    val retrofit: Retrofit,
    val refreshCoordinator: TokenRefreshCoordinator,
    val json: Json,
)

object NetworkClientFactory {
    fun create(
        config: NetworkConfig,
        tokenStore: TokenStore,
    ): NetworkStack {
        val json = Json {
            ignoreUnknownKeys = true
            isLenient = true
            explicitNulls = false
            coerceInputValues = true
        }

        val normalizedBaseUrl = if (config.baseUrl.endsWith("/")) {
            config.baseUrl
        } else {
            "${config.baseUrl}/"
        }

        val refreshClient = OkHttpClient.Builder()
            .connectTimeout(config.connectTimeoutSeconds, TimeUnit.SECONDS)
            .readTimeout(config.readTimeoutSeconds, TimeUnit.SECONDS)
            .writeTimeout(config.writeTimeoutSeconds, TimeUnit.SECONDS)
            .build()

        val refreshEndpoint = "${normalizedBaseUrl.trimEnd('/')}${ApiEndpoints.REFRESH}"
        val refreshCoordinator = TokenRefreshCoordinator(
            tokenStore = tokenStore,
            refreshEndpointUrl = refreshEndpoint,
            refreshClient = refreshClient,
            json = json,
        )

        val okHttpBuilder = OkHttpClient.Builder()
            .connectTimeout(config.connectTimeoutSeconds, TimeUnit.SECONDS)
            .readTimeout(config.readTimeoutSeconds, TimeUnit.SECONDS)
            .writeTimeout(config.writeTimeoutSeconds, TimeUnit.SECONDS)
            .addInterceptor(IdempotencyInterceptor())
            .addInterceptor(AuthInterceptor(tokenStore, refreshCoordinator, config.deviceId))
            .authenticator(TokenAuthenticator(refreshCoordinator, json))

        if (config.isDebugLoggingEnabled) {
            okHttpBuilder.addInterceptor(
                HttpLoggingInterceptor().apply {
                    level = HttpLoggingInterceptor.Level.BASIC
                    redactHeader("Authorization")
                    redactHeader("Cookie")
                },
            )
        }

        val okHttpClient = okHttpBuilder.build()
        val retrofit = Retrofit.Builder()
            .baseUrl(normalizedBaseUrl)
            .client(okHttpClient)
            .addConverterFactory(json.asConverterFactory("application/json; charset=UTF-8".toMediaType()))
            .build()

        return NetworkStack(
            okHttpClient = okHttpClient,
            retrofit = retrofit,
            refreshCoordinator = refreshCoordinator,
            json = json,
        )
    }
}
