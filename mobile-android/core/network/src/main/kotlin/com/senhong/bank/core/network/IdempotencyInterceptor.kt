package com.senhong.bank.core.network

import okhttp3.Interceptor
import okhttp3.Response
import java.util.UUID

/**
 * Tự động đính kèm Idempotency-Key và X-Idempotency-Key (UUIDv4) cho các lệnh POST tài chính
 * để đảm bảo an toàn chống double-spend / double-charge khi retry mạng.
 * Khớp hoàn toàn với mobile/lib/core/network/idempotency_interceptor.dart.
 */
class IdempotencyInterceptor(
    private val keyGenerator: () -> String = { UUID.randomUUID().toString() },
) : Interceptor {

    override fun intercept(chain: Interceptor.Chain): Response {
        val original = chain.request()
        if (!original.method.equals("POST", ignoreCase = true)) {
            return chain.proceed(original)
        }

        val path = original.url.encodedPath
        val requiresKey = IDEMPOTENT_PATH_FRAGMENTS.any { fragment -> path.contains(fragment) }
        if (!requiresKey) {
            return chain.proceed(original)
        }

        val existingKey = original.header(HEADER_X_IDEMPOTENCY_KEY)
            ?: original.header(HEADER_IDEMPOTENCY_KEY)
            ?: keyGenerator()

        val updated = original.newBuilder()
            .header(HEADER_IDEMPOTENCY_KEY, existingKey)
            .header(HEADER_X_IDEMPOTENCY_KEY, existingKey)
            .build()

        return chain.proceed(updated)
    }

    companion object {
        const val HEADER_IDEMPOTENCY_KEY = "Idempotency-Key"
        const val HEADER_X_IDEMPOTENCY_KEY = "X-Idempotency-Key"

        private val IDEMPOTENT_PATH_FRAGMENTS = listOf(
            "/payments/transfer",
            "/wallets/deposit",
            "/wallets/transfer/init",
            "/wallets/transfer/",
            "/wallets/withdraw",
            "/bills/pay",
            "/bills/topup",
            "/loans/apply",
            "/loans/",
            "/fx/quotes",
            "/remittance/swift",
            "/lifestyle/flights/book",
            "/lifestyle/insurance/pay",
            "/lifestyle/telco/orders",
            "/lifestyle/gamecards/orders",
            "/vas/flights/book",
            "/vas/insurance/pay",
            "/vas/telco/orders",
        )
    }
}
