package com.fintech.savings.presentation

import com.fasterxml.jackson.annotation.JsonAlias
import com.fasterxml.jackson.databind.ObjectMapper
import com.fintech.savings.application.SavingsApplicationService
import com.fintech.savings.domain.*
import jakarta.validation.Valid
import jakarta.validation.constraints.DecimalMin
import jakarta.validation.constraints.NotBlank
import jakarta.validation.constraints.NotNull
import org.springframework.http.HttpStatus
import org.springframework.http.ResponseEntity
import org.springframework.web.bind.annotation.*
import org.springframework.web.client.HttpClientErrorException
import org.springframework.web.server.ResponseStatusException
import java.math.BigDecimal

data class ApiResponse<T>(
    val success: Boolean,
    val message: String,
    val data: T? = null,
    val errorCode: String? = null
) {
    companion object {
        fun <T> ok(message: String, data: T): ApiResponse<T> = ApiResponse(true, message, data, null)
        fun err(code: String, message: String): ApiResponse<Nothing?> = ApiResponse(false, message, null, code)
    }
}

data class OpenSavingsHttpRequest(
    val walletId: String? = null,
    @field:NotBlank val productType: String = "",
    @field:NotNull val termMonths: Int? = null,
    @field:NotNull @field:DecimalMin("100000") val depositAmount: BigDecimal? = null,
    val rolloverType: String? = "AUTO_ROLLOVER_ALL",
    val pinToken: String? = null
)

data class SettleSavingsHttpRequest(
    val pinToken: String? = null
)

data class PartialWithdrawHttpRequest(
    @field:NotNull(message = "Số tiền rút không được để trống")
    @field:DecimalMin(value = "100000", message = "Số tiền rút tối thiểu là 100.000 VND")
    @JsonAlias("amount")
    val withdrawAmount: BigDecimal? = null,
    val pinToken: String? = null
)

@RestController
class HealthController {
    @GetMapping("/healthz")
    fun healthz(): ResponseEntity<ApiResponse<Map<String, Any>>> =
        ResponseEntity.ok(
            ApiResponse.ok(
                "UP",
                mapOf(
                    "status" to "UP",
                    "service" to "savings-wealth-service",
                    "language" to "kotlin",
                    "database" to "postgresql"
                )
            )
        )

    @GetMapping("/readyz")
    fun readyz(): ResponseEntity<ApiResponse<Map<String, Any>>> =
        ResponseEntity.ok(ApiResponse.ok("READY", mapOf("status" to "READY")))
}

@RestController
@RequestMapping("/api/v1/savings")
class SavingsController(
    private val service: SavingsApplicationService
) {

    @GetMapping("/products")
    fun getProducts(): ResponseEntity<ApiResponse<List<SavingsProductDto>>> =
        ResponseEntity.ok(ApiResponse.ok("Lấy danh sách sản phẩm tiết kiệm thành công", service.getProducts()))

    @GetMapping("/admin/accounts")
    fun getAllSavingsAccounts(
        @RequestHeader(value = "X-User-Role", required = false) userRole: String?,
        @RequestHeader(value = "X-User-Roles", required = false) userRoles: String?
    ): ResponseEntity<ApiResponse<List<SavingsAccountResponse>>> {
        requireStaff(userRole, userRoles)
        return ResponseEntity.ok(
            ApiResponse.ok("Lấy toàn bộ danh sách sổ tiết kiệm thành công", service.getAllSavingsAccounts())
        )
    }

    @PostMapping("/admin/accrue-daily")
    fun accrueDaily(
        @RequestHeader(value = "X-User-Role", required = false) userRole: String?,
        @RequestHeader(value = "X-User-Roles", required = false) userRoles: String?
    ): ResponseEntity<ApiResponse<Map<String, Any>>> {
        requireStaff(userRole, userRoles)
        return ResponseEntity.ok(
            ApiResponse.ok("Dự thu lãi tiết kiệm hằng ngày thành công", service.accrueDailyInterest())
        )
    }

    @PostMapping("/accounts")
    fun openSavings(
        @RequestHeader(value = "X-User-Id", required = false) userId: String?,
        @RequestHeader(value = "X-Idempotency-Key", required = false) idempotencyKey: String?,
        @Valid @RequestBody request: OpenSavingsHttpRequest
    ): ResponseEntity<ApiResponse<SavingsAccountResponse>> {
        val uid = requireUser(userId)
        val res = service.openSavings(
            OpenSavingsCommand(
                userId = uid,
                walletId = request.walletId,
                productType = request.productType,
                termMonths = request.termMonths!!,
                depositAmount = request.depositAmount!!,
                rolloverType = request.rolloverType,
                pinToken = request.pinToken,
                idempotencyKey = idempotencyKey
            )
        )
        return ResponseEntity.ok(ApiResponse.ok("Mở sổ tiết kiệm thành công", res))
    }

    @GetMapping("/accounts")
    fun getUserSavings(
        @RequestHeader(value = "X-User-Id", required = false) userId: String?
    ): ResponseEntity<ApiResponse<List<SavingsAccountResponse>>> {
        val uid = requireUser(userId)
        return ResponseEntity.ok(
            ApiResponse.ok("Lấy danh sách sổ tiết kiệm thành công", service.getUserSavings(uid))
        )
    }

    @GetMapping("/accounts/{id}")
    fun getSavingsDetail(
        @RequestHeader(value = "X-User-Id", required = false) userId: String?,
        @PathVariable("id") id: String
    ): ResponseEntity<ApiResponse<SavingsAccountResponse>> {
        val uid = requireUser(userId)
        return ResponseEntity.ok(
            ApiResponse.ok("Lấy chi tiết sổ tiết kiệm thành công", service.getSavingsDetail(id, uid))
        )
    }

    @PostMapping("/accounts/{id}/settle")
    fun settleSavings(
        @RequestHeader(value = "X-User-Id", required = false) userId: String?,
        @RequestHeader(value = "X-Idempotency-Key", required = false) idempotencyKey: String?,
        @PathVariable("id") id: String,
        @RequestBody(required = false) request: SettleSavingsHttpRequest?
    ): ResponseEntity<ApiResponse<SettleSavingsResponse>> {
        val uid = requireUser(userId)
        val response = service.settleSavings(
            SettleSavingsCommand(
                accountIdOrNumber = id,
                userId = uid,
                pinToken = request?.pinToken,
                idempotencyKey = idempotencyKey
            )
        )
        return ResponseEntity.ok(ApiResponse.ok(response.message, response))
    }

    @PostMapping("/accounts/{id}/withdraw-partial")
    fun withdrawPartial(
        @RequestHeader(value = "X-User-Id", required = false) userId: String?,
        @RequestHeader(value = "X-User-Role", required = false) userRole: String?,
        @RequestHeader(value = "X-User-Roles", required = false) userRoles: String?,
        @RequestHeader(value = "X-Idempotency-Key", required = false) idempotencyKey: String?,
        @PathVariable("id") id: String,
        @Valid @RequestBody request: PartialWithdrawHttpRequest
    ): ResponseEntity<ApiResponse<SettleSavingsResponse>> {
        val uid = requireUser(userId)
        val response = service.withdrawPartial(
            PartialWithdrawCommand(
                accountIdOrNumber = id,
                userId = uid,
                withdrawAmount = request.withdrawAmount!!,
                pinToken = request.pinToken,
                idempotencyKey = idempotencyKey,
                adminOverride = isStaffRole(userRole, userRoles)
            )
        )
        return ResponseEntity.ok(ApiResponse.ok(response.message, response))
    }

    private fun isStaffRole(role: String?, roles: String?): Boolean {
        val combined = "${role.orEmpty()},${roles.orEmpty()}".uppercase()
        return listOf("TELLER", "MANAGER", "ADMIN", "AUDITOR", "STAFF").any { combined.contains(it) }
    }

    private fun requireUser(userId: String?): String {
        val clean = userId?.trim().orEmpty()
        if (clean.isEmpty()) {
            throw ResponseStatusException(HttpStatus.UNAUTHORIZED, "Missing trusted header X-User-Id")
        }
        return clean
    }

    private fun requireStaff(role: String?, roles: String?) {
        val combined = "${role.orEmpty()},${roles.orEmpty()}".uppercase()
        val allowed = listOf("TELLER", "MANAGER", "ADMIN", "AUDITOR", "STAFF").any { combined.contains(it) }
        if (!allowed) {
            throw ResponseStatusException(HttpStatus.FORBIDDEN, "Only bank staff may access admin savings accounts")
        }
    }
}

@RestControllerAdvice
class GlobalExceptionHandler {
    @ExceptionHandler(ResponseStatusException::class)
    fun handleStatus(ex: ResponseStatusException): ResponseEntity<ApiResponse<Nothing?>> =
        ResponseEntity.status(ex.statusCode)
            .body(ApiResponse.err(ex.statusCode.toString(), ex.reason ?: "Request rejected"))

    @ExceptionHandler(NoSuchElementException::class)
    fun handleNotFound(ex: NoSuchElementException): ResponseEntity<ApiResponse<Nothing?>> =
        ResponseEntity.status(HttpStatus.NOT_FOUND)
            .body(ApiResponse.err("NOT_FOUND", ex.message ?: "Resource not found"))

    @ExceptionHandler(IllegalArgumentException::class)
    fun handleBadRequest(ex: IllegalArgumentException): ResponseEntity<ApiResponse<Nothing?>> =
        ResponseEntity.status(HttpStatus.BAD_REQUEST)
            .body(ApiResponse.err("VALIDATION_ERROR", ex.message ?: "Invalid argument"))

    @ExceptionHandler(IllegalStateException::class)
    fun handleIllegalState(ex: IllegalStateException): ResponseEntity<ApiResponse<Nothing?>> =
        ResponseEntity.status(HttpStatus.BAD_REQUEST)
            .body(ApiResponse.err("ILLEGAL_STATE", ex.message ?: "Operation failed"))

    @ExceptionHandler(HttpClientErrorException::class)
    fun handleDownstream(ex: HttpClientErrorException): ResponseEntity<ApiResponse<Nothing?>> {
        val raw = ex.responseBodyAsString
        val (code, msg) = if (raw.isNotBlank()) {
            runCatching {
                val node = ObjectMapper().readTree(raw)
                val c = node.path("errorCode").asText("").ifBlank {
                    node.path("error").asText("DOWNSTREAM_ERROR")
                }
                val m = node.path("message").asText("").ifBlank { ex.message ?: "Payment bridge error" }
                c to m
            }.getOrElse { "DOWNSTREAM_ERROR" to raw }
        } else {
            "DOWNSTREAM_ERROR" to (ex.message ?: "Payment bridge error")
        }
        return ResponseEntity.status(ex.statusCode).body(ApiResponse.err(code, msg))
    }
}
