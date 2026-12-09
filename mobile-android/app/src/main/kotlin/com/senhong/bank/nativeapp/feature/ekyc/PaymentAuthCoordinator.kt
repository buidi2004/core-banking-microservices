package com.senhong.bank.nativeapp.feature.ekyc

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import com.senhong.bank.core.data.repository.EkycAiRepository
import com.senhong.bank.core.data.repository.TransferRepository
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.nativeapp.feature.transfer.PinAuthBottomSheet
import kotlinx.coroutines.launch

/**
 * Bộ điều phối xác thực dùng chung cho mọi luồng giao dịch (Chuyển tiền, Hóa đơn,
 * Nạp ĐT, Rút tiền, Mở/Tất toán tiết kiệm, Vay vốn, Đặt vé máy bay, Mua Vietlott):
 * 1. Kiểm tra ngưỡng QĐ 2345/QĐ-NHNN (>= 10.000.000đ hoặc vượt 20.000.000đ/ngày hoặc ngưỡng riêng).
 * 2. Nếu cần sinh trắc học -> hiển thị `Qd2345FaceVerifyDialog` lấy `biometricToken` 1 lần.
 * 3. Hiển thị `PinAuthBottomSheet` -> gọi `POST /users/pin/verify` lấy `pinToken` 1 lần.
 * 4. Trả về cặp `(pinToken, biometricToken)` cho hành động tài chính thực thi.
 */
@Composable
fun PaymentAuthCoordinatorDialog(
    visible: Boolean,
    amountVnd: Long,
    dailySpentVnd: Long,
    summaryText: String,
    requirePin: Boolean = true,
    requireFaceCheck: Boolean = true,
    ekycAiRepository: EkycAiRepository,
    transferRepository: TransferRepository,
    deviceId: String,
    onForgotPin: () -> Unit = {},
    onDismiss: () -> Unit,
    onAuthorized: (pinToken: String, biometricToken: String?) -> Unit,
) {
    val scope = rememberCoroutineScope()
    var step by remember(visible) { mutableStateOf(PaymentAuthStep.IDLE) }
    var pinInput by remember(visible) { mutableStateOf("") }
    var pinError by remember(visible) { mutableStateOf<String?>(null) }
    var isVerifyingPin by remember(visible) { mutableStateOf(false) }
    var biometricToken by remember(visible) { mutableStateOf<String?>(null) }

    androidx.compose.runtime.LaunchedEffect(visible) {
        if (!visible) {
            step = PaymentAuthStep.IDLE
            pinInput = ""
            pinError = null
            biometricToken = null
            isVerifyingPin = false
            return@LaunchedEffect
        }
        val needFace = requireFaceCheck && ekycAiRepository.isQd2345FaceScanRequired(
            amountVnd = amountVnd,
            dailySpentVnd = dailySpentVnd,
        )
        step = when {
            needFace -> PaymentAuthStep.FACE_VERIFY
            requirePin -> PaymentAuthStep.PIN_VERIFY
            else -> {
                onAuthorized("", null)
                PaymentAuthStep.IDLE
            }
        }
    }

    if (!visible) return

    when (step) {
        PaymentAuthStep.FACE_VERIFY -> Qd2345FaceVerifyDialog(
            ekycAiRepository = ekycAiRepository,
            deviceId = deviceId,
            subtitle = "Giao dịch $summaryText cần xác thực khuôn mặt QĐ 2345",
            onVerified = { token ->
                biometricToken = token
                if (requirePin) {
                    pinInput = ""
                    pinError = null
                    step = PaymentAuthStep.PIN_VERIFY
                } else {
                    step = PaymentAuthStep.IDLE
                    onAuthorized(token, token)
                }
            },
            onDismiss = onDismiss,
        )

        PaymentAuthStep.PIN_VERIFY -> PinAuthBottomSheet(
            pin = pinInput,
            isSubmitting = isVerifyingPin,
            errorMessage = pinError,
            summaryText = summaryText,
            onPinDigit = { digit ->
                if (!isVerifyingPin && pinInput.length < 6) {
                    val next = pinInput + digit
                    pinInput = next
                    pinError = null
                    if (next.length == 6) {
                        scope.launch {
                            isVerifyingPin = true
                            when (val pinRes = transferRepository.verifyPin(next)) {
                                is AppResult.Success -> {
                                    isVerifyingPin = false
                                    step = PaymentAuthStep.IDLE
                                    onAuthorized(pinRes.data, biometricToken)
                                }
                                is AppResult.Failure -> {
                                    isVerifyingPin = false
                                    pinInput = ""
                                    pinError = pinRes.error.message
                                }
                            }
                        }
                    }
                }
            },
            onPinBackspace = {
                if (!isVerifyingPin && pinInput.isNotEmpty()) {
                    pinInput = pinInput.dropLast(1)
                }
            },
            onBiometricPressed = {
                pinError = if (biometricToken != null) {
                    "Khuôn mặt QĐ 2345 đã xác thực. Vui lòng nhập 6 số mã PIN giao dịch."
                } else {
                    "Vui lòng nhập đủ 6 số mã PIN giao dịch để hoàn tất."
                }
            },
            onForgotPin = {
                onDismiss()
                onForgotPin()
            },
            onDismiss = { if (!isVerifyingPin) onDismiss() },
        )

        PaymentAuthStep.IDLE -> Unit
    }
}

private enum class PaymentAuthStep {
    IDLE,
    FACE_VERIFY,
    PIN_VERIFY,
}
