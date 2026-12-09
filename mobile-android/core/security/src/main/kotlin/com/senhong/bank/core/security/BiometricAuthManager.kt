package com.senhong.bank.core.security

import android.content.Context
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity

sealed interface BiometricOutcome {
    data object Succeeded : BiometricOutcome
    data class Failed(val errorCode: Int, val message: String) : BiometricOutcome
    data object Cancelled : BiometricOutcome
}

/**
 * Bao bọc AndroidX BiometricPrompt với chuẩn BIOMETRIC_STRONG (Class 3)
 * phục vụ đăng nhập nhanh và xác thực giao dịch theo QĐ 2345/QĐ-NHNN.
 */
class BiometricAuthManager(
    private val context: Context,
) {
    fun canAuthenticateStrong(): Boolean {
        val manager = BiometricManager.from(context)
        return manager.canAuthenticate(BiometricManager.Authenticators.BIOMETRIC_STRONG) ==
            BiometricManager.BIOMETRIC_SUCCESS
    }

    fun authenticate(
        activity: FragmentActivity,
        title: String = "Xác thực sinh trắc học",
        subtitle: String = "Sử dụng vân tay hoặc khuôn mặt để tiếp tục",
        negativeButtonText: String = "Dùng mã PIN",
        onResult: (BiometricOutcome) -> Unit,
    ) {
        val executor = ContextCompat.getMainExecutor(activity)
        val prompt = BiometricPrompt(
            activity,
            executor,
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
                    onResult(BiometricOutcome.Succeeded)
                }

                override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                    if (errorCode == BiometricPrompt.ERROR_NEGATIVE_BUTTON ||
                        errorCode == BiometricPrompt.ERROR_USER_CANCELED
                    ) {
                        onResult(BiometricOutcome.Cancelled)
                    } else {
                        onResult(BiometricOutcome.Failed(errorCode, errString.toString()))
                    }
                }
            },
        )

        val promptInfo = BiometricPrompt.PromptInfo.Builder()
            .setTitle(title)
            .setSubtitle(subtitle)
            .setNegativeButtonText(negativeButtonText)
            .setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_STRONG)
            .build()

        prompt.authenticate(promptInfo)
    }
}
