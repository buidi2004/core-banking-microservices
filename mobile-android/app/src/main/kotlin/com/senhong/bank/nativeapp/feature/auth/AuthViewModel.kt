package com.senhong.bank.nativeapp.feature.auth

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import com.senhong.bank.core.data.repository.AuthRepository
import com.senhong.bank.core.data.repository.UserSession
import com.senhong.bank.core.model.AppResult
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharedFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

enum class AuthScreenMode {
    LOGIN,
    TERMS_GATE,
    REGISTER,
    OTP_VERIFY,
    ONBOARDING_EKYC_CARD_SCAN,
    ONBOARDING_EKYC_NFC,
    ONBOARDING_EKYC_LIVENESS,
    SET_PIN,
}

data class PendingRegistration(
    val phoneNumber: String = "",
    val fullName: String = "",
    val email: String = "",
    val password: String = "",
    val referralCode: String = "",
    val otpVerified: Boolean = false,
)

data class AuthUiState(
    val isCheckingSession: Boolean = true,
    val session: UserSession? = null,
    val pendingSession: UserSession? = null,
    val mode: AuthScreenMode = AuthScreenMode.LOGIN,
    val termsReturnMode: AuthScreenMode = AuthScreenMode.LOGIN,
    val termsAcceptedForRegistration: Boolean = false,
    val pendingRegistration: PendingRegistration? = null,
    val postRegisterReferralCode: String? = null,
    val hasSavedBiometric: Boolean = false,
    val savedPhone: String? = null,
    val savedName: String? = null,
    val isLoading: Boolean = false,
    val isResendingOtp: Boolean = false,
    val errorMessage: String? = null,
    val infoMessage: String? = null,
)

class AuthViewModel(
    private val authRepository: AuthRepository,
    private val deviceId: String,
    private val sessionExpiredEvents: SharedFlow<Unit>,
) : ViewModel() {

    private val _uiState = MutableStateFlow(AuthUiState())
    val uiState: StateFlow<AuthUiState> = _uiState.asStateFlow()

    init {
        viewModelScope.launch {
            val snapshot = authRepository.checkStartupLockState()
            // Khớp Flutter (AppSession.unlocked = false khi khởi động): luôn giữ session = null
            // tại Splash/Lock để người dùng mở khóa bằng Sinh trắc học 1 chạm hoặc Mật khẩu.
            _uiState.update {
                it.copy(
                    isCheckingSession = false,
                    session = null,
                    hasSavedBiometric = snapshot.hasSavedBiometric,
                    savedPhone = snapshot.savedPhone,
                    savedName = snapshot.savedName,
                    infoMessage = if (snapshot.sessionExpired) {
                        "Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại hoặc dùng sinh trắc học."
                    } else {
                        null
                    },
                )
            }
        }
        viewModelScope.launch {
            sessionExpiredEvents.collect {
                _uiState.update {
                    it.copy(
                        session = null,
                        pendingSession = null,
                        isLoading = false,
                        mode = AuthScreenMode.LOGIN,
                        errorMessage = "Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.",
                    )
                }
            }
        }
    }

    fun switchMode(mode: AuthScreenMode) {
        _uiState.update { it.copy(mode = mode, errorMessage = null, infoMessage = null) }
    }

    fun startRegistrationFlow() {
        _uiState.update {
            it.copy(
                mode = AuthScreenMode.TERMS_GATE,
                termsReturnMode = AuthScreenMode.LOGIN,
                termsAcceptedForRegistration = false,
                pendingRegistration = null,
                pendingSession = null,
                isLoading = false,
                isResendingOtp = false,
                errorMessage = null,
                infoMessage = null,
            )
        }
    }

    fun openTermsGateFromRegistration(
        phoneNumber: String,
        fullName: String,
        email: String,
        password: String,
        referralCode: String,
    ) {
        val cleanPhone = AuthRepository.normalizeVnPhone(phoneNumber.trim())
        val cleanEmail = email.trim()
        _uiState.update { state ->
            val existing = state.pendingRegistration
            val keepOtpVerified = existing != null &&
                existing.phoneNumber == cleanPhone &&
                existing.email == cleanEmail &&
                existing.otpVerified
            state.copy(
                mode = AuthScreenMode.TERMS_GATE,
                termsReturnMode = AuthScreenMode.REGISTER,
                pendingRegistration = PendingRegistration(
                    phoneNumber = phoneNumber.trim(),
                    fullName = fullName,
                    email = cleanEmail,
                    password = password,
                    referralCode = referralCode,
                    otpVerified = keepOtpVerified,
                ),
                errorMessage = null,
                infoMessage = null,
            )
        }
    }

    fun acceptTermsForRegistration() {
        _uiState.update {
            it.copy(
                termsAcceptedForRegistration = true,
                mode = AuthScreenMode.REGISTER,
                errorMessage = null,
                infoMessage = "Đã chấp thuận Điều khoản dịch vụ! Bắt đầu đăng ký tài khoản.",
            )
        }
    }

    fun cancelRegistrationToLogin() {
        _uiState.update { state ->
            val createdPending = state.pendingSession != null
            state.copy(
                mode = AuthScreenMode.LOGIN,
                termsReturnMode = AuthScreenMode.LOGIN,
                termsAcceptedForRegistration = false,
                pendingRegistration = null,
                pendingSession = null,
                isLoading = false,
                isResendingOtp = false,
                errorMessage = null,
                infoMessage = if (createdPending) {
                    "Tài khoản đã được tạo. Vui lòng đăng nhập để hoàn tất thiết lập ví."
                } else {
                    null
                },
            )
        }
    }

    fun navigateBackFromCurrentMode() {
        when (_uiState.value.mode) {
            AuthScreenMode.TERMS_GATE -> {
                if (_uiState.value.termsReturnMode == AuthScreenMode.REGISTER) {
                    _uiState.update {
                        it.copy(
                            mode = AuthScreenMode.REGISTER,
                            errorMessage = null,
                            infoMessage = null,
                        )
                    }
                } else {
                    cancelRegistrationToLogin()
                }
            }
            AuthScreenMode.REGISTER -> cancelRegistrationToLogin()
            AuthScreenMode.OTP_VERIFY -> {
                _uiState.update {
                    it.copy(
                        mode = AuthScreenMode.REGISTER,
                        isResendingOtp = false,
                        errorMessage = null,
                        infoMessage = null,
                    )
                }
            }
            AuthScreenMode.ONBOARDING_EKYC_CARD_SCAN -> cancelRegistrationToLogin()
            AuthScreenMode.ONBOARDING_EKYC_NFC -> switchMode(AuthScreenMode.ONBOARDING_EKYC_CARD_SCAN)
            AuthScreenMode.ONBOARDING_EKYC_LIVENESS -> switchMode(AuthScreenMode.ONBOARDING_EKYC_NFC)
            AuthScreenMode.SET_PIN -> switchMode(AuthScreenMode.ONBOARDING_EKYC_LIVENESS)
            AuthScreenMode.LOGIN -> Unit
        }
    }

    fun clearMessages() {
        _uiState.update { it.copy(errorMessage = null, infoMessage = null) }
    }

    fun clearRememberedAccount() {
        viewModelScope.launch {
            authRepository.clearRememberedCredentials()
            _uiState.update {
                it.copy(
                    hasSavedBiometric = false,
                    savedPhone = null,
                    savedName = null,
                    errorMessage = null,
                    infoMessage = null,
                )
            }
        }
    }

    fun login(phoneNumber: String, password: String, rememberAccount: Boolean = true) {
        val cleanPhone = phoneNumber.trim()
        if (cleanPhone.isBlank() || password.isBlank()) {
            _uiState.update { it.copy(errorMessage = "Vui lòng nhập đầy đủ số điện thoại và mật khẩu.") }
            return
        }
        viewModelScope.launch {
            _uiState.update { it.copy(isLoading = true, errorMessage = null, infoMessage = null) }
            when (val result = authRepository.login(cleanPhone, password, deviceId, rememberAccount)) {
                is AppResult.Success -> _uiState.update {
                    it.copy(
                        isLoading = false,
                        session = result.data,
                        hasSavedBiometric = rememberAccount,
                        savedPhone = if (rememberAccount) result.data.phoneNumber else null,
                        savedName = if (rememberAccount) result.data.fullName else null,
                        errorMessage = null,
                    )
                }
                is AppResult.Failure -> _uiState.update {
                    it.copy(isLoading = false, errorMessage = result.error.message)
                }
            }
        }
    }

    fun unlockWithBiometric() {
        if (_uiState.value.isLoading) return
        viewModelScope.launch {
            _uiState.update { it.copy(isLoading = true, errorMessage = null, infoMessage = null) }
            when (val result = authRepository.unlockWithBiometric(deviceId)) {
                is AppResult.Success -> _uiState.update {
                    it.copy(
                        isLoading = false,
                        session = result.data,
                        hasSavedBiometric = true,
                        savedPhone = result.data.phoneNumber,
                        savedName = result.data.fullName,
                        errorMessage = null,
                    )
                }
                is AppResult.Failure -> _uiState.update {
                    it.copy(isLoading = false, errorMessage = result.error.message)
                }
            }
        }
    }

    fun register(
        phoneNumber: String,
        fullName: String,
        password: String,
        email: String = "",
    ) {
        val cleanPhone = AuthRepository.normalizeVnPhone(phoneNumber.trim())
        val cleanName = fullName.trim()
        val cleanEmail = email.trim().takeIf { it.isNotEmpty() }
        if (cleanPhone.isBlank() || cleanName.isBlank() || password.isBlank()) {
            _uiState.update { it.copy(errorMessage = "Vui lòng nhập đầy đủ thông tin đăng ký.") }
            return
        }
        viewModelScope.launch {
            _uiState.update { it.copy(isLoading = true, errorMessage = null, infoMessage = null) }
            when (
                val regRes = authRepository.register(
                    phoneNumber = cleanPhone,
                    fullName = cleanName,
                    password = password,
                    deviceId = deviceId,
                    email = cleanEmail,
                )
            ) {
                is AppResult.Success -> {
                    val createdSession = regRes.data
                    if (createdSession != null) {
                        _uiState.update {
                            it.copy(
                                isLoading = false,
                                session = createdSession,
                                hasSavedBiometric = true,
                                savedPhone = createdSession.phoneNumber,
                                savedName = createdSession.fullName,
                                mode = AuthScreenMode.LOGIN,
                                errorMessage = null,
                            )
                        }
                    } else {
                        _uiState.update {
                            it.copy(
                                isLoading = false,
                                mode = AuthScreenMode.LOGIN,
                                infoMessage = "Đăng ký thành công! Vui lòng đăng nhập.",
                            )
                        }
                    }
                }
                is AppResult.Failure -> _uiState.update {
                    it.copy(isLoading = false, errorMessage = regRes.error.message)
                }
            }
        }
    }

    /**
     * Bước 1 -> Bước 2 Đăng ký (khớp Flutter `RegisterScreen` -> `OtpVerificationScreen`):
     * Gửi OTP tới Gmail trước khi tạo tài khoản. Tài khoản chỉ được tạo sau khi OTP được xác thực.
     */
    fun initiateRegistration(
        phoneNumber: String,
        fullName: String,
        email: String,
        password: String,
        referralCode: String = "",
    ) {
        if (_uiState.value.isLoading) return
        val cleanPhone = AuthRepository.normalizeVnPhone(phoneNumber.trim())
        val cleanName = fullName.trim()
        val cleanEmail = email.trim()
        val cleanReferral = referralCode.trim().uppercase()
        if (cleanPhone.isBlank() || cleanName.isBlank() || cleanEmail.isBlank() || password.length < 6) {
            _uiState.update { it.copy(errorMessage = "Vui lòng nhập đầy đủ thông tin đăng ký hợp lệ.") }
            return
        }

        val draft = PendingRegistration(
            phoneNumber = cleanPhone,
            fullName = cleanName,
            email = cleanEmail,
            password = password,
            referralCode = cleanReferral,
            otpVerified = false,
        )

        viewModelScope.launch {
            _uiState.update {
                it.copy(
                    isLoading = true,
                    pendingRegistration = draft,
                    errorMessage = null,
                    infoMessage = null,
                )
            }
            when (
                val otpRes = authRepository.sendOtp(
                    phoneNumber = cleanPhone,
                    purpose = "REGISTER",
                    email = cleanEmail,
                    skipAuth = true,
                )
            ) {
                is AppResult.Success -> _uiState.update {
                    it.copy(
                        isLoading = false,
                        pendingRegistration = draft,
                        mode = AuthScreenMode.OTP_VERIFY,
                        infoMessage = "Mã OTP đã gửi tới Gmail $cleanEmail. Vui lòng nhập OTP để hoàn tất đăng ký.",
                    )
                }
                is AppResult.Failure -> _uiState.update {
                    it.copy(isLoading = false, errorMessage = otpRes.error.message)
                }
            }
        }
    }

    fun resendRegistrationOtp(onResult: (Boolean, String) -> Unit) {
        val pending = _uiState.value.pendingRegistration ?: return
        if (_uiState.value.isLoading || _uiState.value.isResendingOtp) return
        viewModelScope.launch {
            _uiState.update { it.copy(isResendingOtp = true, errorMessage = null) }
            when (
                val res = authRepository.sendOtp(
                    phoneNumber = pending.phoneNumber,
                    purpose = "REGISTER",
                    email = pending.email,
                    skipAuth = true,
                )
            ) {
                is AppResult.Success -> {
                    _uiState.update { state ->
                        state.copy(
                            isResendingOtp = false,
                            pendingRegistration = state.pendingRegistration?.copy(otpVerified = false),
                        )
                    }
                    onResult(true, "Đã gửi lại mã OTP tới ${pending.email}")
                }
                is AppResult.Failure -> {
                    _uiState.update { it.copy(isResendingOtp = false) }
                    onResult(false, "Không gửi được OTP: ${res.error.message}")
                }
            }
        }
    }

    fun verifyRegistrationOtpAndCreateAccount(
        otpCode: String,
        onError: (String) -> Unit,
    ) {
        val pending = _uiState.value.pendingRegistration ?: return
        if (_uiState.value.isLoading || _uiState.value.isResendingOtp) return

        viewModelScope.launch {
            _uiState.update { it.copy(isLoading = true, errorMessage = null) }
            // BE OtpService xóa key Redis ngay khi verify thành công nên tránh gọi verifyOtp lại nếu register cần retry.
            if (!pending.otpVerified) {
                when (
                    val verifyRes = authRepository.verifyOtp(
                        phoneNumber = pending.phoneNumber,
                        code = otpCode,
                        purpose = "REGISTER",
                        skipAuth = true,
                    )
                ) {
                    is AppResult.Failure -> {
                        _uiState.update { it.copy(isLoading = false) }
                        onError(verifyRes.error.message)
                        return@launch
                    }
                    is AppResult.Success -> {
                        if (!verifyRes.data.verified) {
                            _uiState.update { it.copy(isLoading = false) }
                            onError("Mã OTP không đúng hoặc đã hết hạn")
                            return@launch
                        }
                        _uiState.update { state ->
                            state.copy(pendingRegistration = state.pendingRegistration?.copy(otpVerified = true))
                        }
                    }
                }
            }

            when (
                val regRes = authRepository.register(
                    phoneNumber = pending.phoneNumber,
                    fullName = pending.fullName,
                    password = pending.password,
                    deviceId = deviceId,
                    email = pending.email,
                )
            ) {
                is AppResult.Failure -> {
                    _uiState.update { it.copy(isLoading = false) }
                    onError("Tạo tài khoản thất bại: ${regRes.error.message}")
                }
                is AppResult.Success -> {
                    val createdSession = regRes.data
                    val pendingReferral = pending.referralCode.takeIf { it.isNotBlank() }
                    if (createdSession != null) {
                        // Khớp Flutter stepper: 1 Thông tin -> 2 Quét CCCD (Camera 2 mặt -> NFC) -> 3 Khuôn mặt -> 4 Tạo mã PIN
                        _uiState.update {
                            it.copy(
                                isLoading = false,
                                pendingSession = createdSession,
                                pendingRegistration = null,
                                postRegisterReferralCode = pendingReferral,
                                termsAcceptedForRegistration = false,
                                hasSavedBiometric = true,
                                savedPhone = createdSession.phoneNumber,
                                savedName = createdSession.fullName,
                                mode = AuthScreenMode.ONBOARDING_EKYC_CARD_SCAN,
                                errorMessage = null,
                                infoMessage = null,
                            )
                        }
                    } else {
                        _uiState.update {
                            it.copy(
                                isLoading = false,
                                pendingRegistration = null,
                                termsAcceptedForRegistration = false,
                                mode = AuthScreenMode.LOGIN,
                                errorMessage = null,
                                infoMessage = "Đăng ký thành công! Vui lòng đăng nhập.",
                            )
                        }
                    }
                }
            }
        }
    }

    fun submitOnboardingPin(
        pin: String,
        onError: (String) -> Unit,
        onSuccess: () -> Unit,
    ) {
        val currentState = _uiState.value
        if (currentState.pendingSession == null && currentState.session == null) {
            onError("Vui lòng đăng nhập hoặc hoàn tất đăng ký trước khi thiết lập mã PIN.")
            return
        }
        if (currentState.isLoading) return
        viewModelScope.launch {
            _uiState.update { it.copy(isLoading = true, errorMessage = null) }
            when (val res = authRepository.setPin(pin)) {
                is AppResult.Success -> {
                    // Mã giới thiệu phải được áp dụng cả khi người dùng hoàn tất luồng tạo PIN,
                    // không chỉ ở completeOnboardingToHome.
                    val pendingReferral = _uiState.value.postRegisterReferralCode
                    if (!pendingReferral.isNullOrBlank()) {
                        runCatching { authRepository.applyReferralCode(pendingReferral) }
                    }
                    _uiState.update { state ->
                        state.copy(
                            isLoading = false,
                            session = state.pendingSession ?: state.session,
                            pendingSession = null,
                            pendingRegistration = null,
                            postRegisterReferralCode = null,
                            termsAcceptedForRegistration = false,
                            mode = AuthScreenMode.LOGIN,
                            errorMessage = null,
                        )
                    }
                    onSuccess()
                }
                is AppResult.Failure -> {
                    _uiState.update { it.copy(isLoading = false) }
                    onError(res.error.message)
                }
            }
        }
    }

    fun completeOnboardingToHome() {
        val pendingReferral = _uiState.value.postRegisterReferralCode
        _uiState.update { state ->
            val resolved = state.pendingSession
            if (resolved != null) {
                state.copy(
                    session = resolved,
                    pendingSession = null,
                    pendingRegistration = null,
                    postRegisterReferralCode = null,
                    termsAcceptedForRegistration = false,
                    mode = AuthScreenMode.LOGIN,
                    errorMessage = null,
                    infoMessage = null,
                )
            } else {
                // Không dùng restoreSession() khi chưa mở khóa để tránh vượt màn khóa đăng nhập.
                state.copy(
                    session = null,
                    pendingSession = null,
                    pendingRegistration = null,
                    postRegisterReferralCode = null,
                    mode = AuthScreenMode.LOGIN,
                    errorMessage = null,
                    infoMessage = "Vui lòng đăng nhập để truy cập trang chủ.",
                )
            }
        }
        if (!pendingReferral.isNullOrBlank() && _uiState.value.session != null) {
            viewModelScope.launch {
                runCatching { authRepository.applyReferralCode(pendingReferral) }
            }
        }
    }

    fun logout() {
        viewModelScope.launch {
            authRepository.logout(deviceId = deviceId)
            _uiState.update {
                it.copy(
                    session = null,
                    pendingSession = null,
                    pendingRegistration = null,
                    hasSavedBiometric = false,
                    mode = AuthScreenMode.LOGIN,
                    errorMessage = null,
                    infoMessage = null,
                )
            }
        }
    }

    class Factory(
        private val authRepository: AuthRepository,
        private val deviceId: String,
        private val sessionExpiredEvents: SharedFlow<Unit>,
    ) : ViewModelProvider.Factory {
        @Suppress("UNCHECKED_CAST")
        override fun <T : ViewModel> create(modelClass: Class<T>): T {
            return AuthViewModel(authRepository, deviceId, sessionExpiredEvents) as T
        }
    }
}
