package com.senhong.bank.core.model

import kotlinx.serialization.Serializable

/**
 * Chuẩn hóa response envelope trả về từ API Gateway & các Microservices Sen Hồng Bank.
 * Khớp 1-1 với ApiResponse<T> bên Flutter và ApiResponse.java ở backend.
 */
@Serializable
data class ApiResponse<T>(
    val success: Boolean = false,
    val message: String? = null,
    val errorCode: String? = null,
    val data: T? = null,
)

/**
 * Kết quả bất đồng bộ cho tầng Repository / UseCase (không ném exception ra UI).
 */
sealed interface AppResult<out T> {
    data class Success<T>(val data: T) : AppResult<T>
    data class Failure(val error: AppError) : AppResult<Nothing>
}

data class AppError(
    val message: String,
    val errorCode: String? = null,
    val httpStatus: Int? = null,
    val isSessionExpired: Boolean = false,
    val isNetworkError: Boolean = false,
    val cause: Throwable? = null,
)

object BackendErrorMapper {
    fun toUserMessage(
        rawMessage: String?,
        errorCode: String? = null,
        isNetworkError: Boolean = false,
    ): String {
        if (isNetworkError) {
            return "Không thể kết nối đến máy chủ. Vui lòng kiểm tra mạng và thử lại."
        }
        val code = errorCode.orEmpty()
        val msg = rawMessage.orEmpty().trim()
        val combined = "$code $msg"

        return when {
            combined.contains("Invalid Vietnamese phone number", ignoreCase = true) ->
                "Số điện thoại không đúng định dạng Việt Nam (phải gồm 10 số, bắt đầu bằng 03, 05, 07, 08, 09)."
            combined.contains("ACCOUNT_LOCKED", ignoreCase = true) ||
                combined.contains("temporarily locked", ignoreCase = true) ||
                combined.contains("too many failed", ignoreCase = true) ->
                "Tài khoản đã bị tạm khóa 15 phút do nhập sai thông tin xác thực quá nhiều lần."
            combined.contains("INVALID_PIN", ignoreCase = true) ||
                combined.contains("Invalid PIN", ignoreCase = true) ->
                "Mã PIN giao dịch không chính xác. Vui lòng kiểm tra lại."
            combined.contains("PIN_NOT_SET", ignoreCase = true) ||
                combined.contains("PIN has not been set", ignoreCase = true) ->
                "Bạn chưa thiết lập mã PIN giao dịch. Vui lòng cài đặt mã PIN."
            combined.contains("INSUFFICIENT_BALANCE", ignoreCase = true) ->
                "Số dư khả dụng trong ví không đủ để thực hiện giao dịch này."
            combined.contains("LIMIT_EXCEEDED", ignoreCase = true) ->
                "Giao dịch vượt quá hạn mức tối đa cho phép trong ngày hoặc theo lượt."
            combined.contains("INVALID_OTP", ignoreCase = true) ->
                "Mã OTP xác thực không chính xác. Vui lòng kiểm tra lại."
            combined.contains("OTP_EXPIRED", ignoreCase = true) ->
                "Mã OTP đã hết hạn (5 phút). Vui lòng yêu cầu gửi lại mã mới."
            msg.isNotEmpty() -> msg
            code.isNotEmpty() -> code
            else -> "Đã xảy ra lỗi không xác định. Vui lòng thử lại."
        }
    }
}
