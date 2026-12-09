package com.senhong.bank.nativeapp.feature.transfer

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import com.senhong.bank.core.data.repository.BeneficiaryItem
import com.senhong.bank.core.data.repository.EkycAiRepository
import com.senhong.bank.core.data.repository.RecipientProfile
import com.senhong.bank.core.data.repository.TransferReceipt
import com.senhong.bank.core.data.repository.TransferRepository
import com.senhong.bank.core.model.AppResult
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import java.math.BigDecimal
import java.util.UUID

enum class TransferStep { RECIPIENT, AMOUNT, CONFIRM, CONFIRM_PIN, RECEIPT }

data class TransferUiState(
    val step: TransferStep = TransferStep.RECIPIENT,
    val serviceModeIndex: Int = 0,
    val recipientQuery: String = "",
    val recipient: RecipientProfile? = null,
    val isLookingUp: Boolean = false,
    val lookupError: String? = null,
    val beneficiaries: List<BeneficiaryItem> = emptyList(),
    val isLoadingBeneficiaries: Boolean = false,
    val amountInput: String = "",
    val note: String = "Chuyen tien",
    val selectedGreetingIndex: Int = 0,
    val saveBeneficiary: Boolean = true,
    val beneficiaryAlias: String = "",
    val estimatedFee: BigDecimal = BigDecimal.ZERO,
    val feeEstimateAvailable: Boolean = true,
    val isPinSheetOpen: Boolean = false,
    val showQd2345FaceDialog: Boolean = false,
    val biometricToken: String? = null,
    val pinInput: String = "",
    val pinError: String? = null,
    val isAccountLocked: Boolean = false,
    val idempotencyKey: String? = null,
    val isLoading: Boolean = false,
    val isSubmitting: Boolean = false,
    val errorMessage: String? = null,
    val receipt: TransferReceipt? = null,
)

class TransferViewModel(
    private val transferRepository: TransferRepository,
    private val ekycAiRepository: EkycAiRepository? = null,
) : ViewModel() {

    private val _uiState = MutableStateFlow(TransferUiState())
    val uiState: StateFlow<TransferUiState> = _uiState.asStateFlow()

    private var myPhoneClean: String = ""
    private var debounceLookupJob: Job? = null

    fun setMyPhoneNumber(phone: String) {
        myPhoneClean = phone.replace(Regex("[\\s.-]"), "")
    }

    fun loadBeneficiaries() {
        viewModelScope.launch {
            _uiState.update { it.copy(isLoadingBeneficiaries = true) }
            when (val res = transferRepository.getBeneficiaries()) {
                is AppResult.Success -> _uiState.update {
                    it.copy(isLoadingBeneficiaries = false, beneficiaries = res.data)
                }
                is AppResult.Failure -> _uiState.update {
                    it.copy(isLoadingBeneficiaries = false)
                }
            }
        }
    }

    fun selectServiceMode(index: Int) {
        _uiState.update { it.copy(serviceModeIndex = index) }
    }

    fun updateRecipientQuery(value: String, autoLookup: Boolean = true) {
        _uiState.update {
            it.copy(
                recipientQuery = value,
                recipient = if (value == it.recipientQuery) it.recipient else null,
                lookupError = null,
                errorMessage = null,
            )
        }
        debounceLookupJob?.cancel()
        val clean = value.trim().replace(Regex("[\\s.-]"), "")
        if (clean.isEmpty()) {
            _uiState.update { it.copy(isLookingUp = false, recipient = null, lookupError = null) }
            return
        }
        if (autoLookup && clean.length >= 8) {
            debounceLookupJob = viewModelScope.launch {
                delay(350L)
                lookupRecipient()
            }
        }
    }

    fun applyParsedTransfer(parsed: ParsedTransferInfo) {
        val acc = parsed.accountNumber?.trim().orEmpty()
        if (acc.isNotEmpty()) {
            _uiState.update {
                it.copy(
                    recipientQuery = acc,
                    amountInput = parsed.amount?.toLong()?.takeIf { a -> a > 0L }?.toString() ?: it.amountInput,
                    note = parsed.note?.takeIf { n -> n.isNotBlank() } ?: it.note,
                    lookupError = null,
                    errorMessage = null,
                )
            }
            lookupRecipient(advanceWhenAmountPresent = parsed.amount != null && parsed.amount > BigDecimal.ZERO)
        } else if (parsed.rawText.isNotBlank()) {
            updateRecipientQuery(parsed.rawText, autoLookup = false)
            lookupRecipient()
        }
    }

    fun lookupRecipient(advanceWhenAmountPresent: Boolean = false) {
        val query = _uiState.value.recipientQuery.trim()
        val clean = query.replace(Regex("[\\s.-]"), "")
        if (clean.isEmpty()) {
            _uiState.update {
                it.copy(lookupError = "Vui lòng nhập SĐT, mã ví hoặc số tài khoản người nhận")
            }
            return
        }
        val phoneClean = when {
            clean.startsWith("+84") -> "0" + clean.substring(3)
            clean.startsWith("84") && clean.length == 11 -> "0" + clean.substring(2)
            else -> clean
        }
        if (myPhoneClean.isNotEmpty() && phoneClean == myPhoneClean) {
            _uiState.update {
                it.copy(
                    isLookingUp = false,
                    recipient = null,
                    lookupError = "Không thể chuyển tiền vào chính tài khoản của bạn",
                )
            }
            return
        }

        viewModelScope.launch {
            _uiState.update { it.copy(isLookingUp = true, isLoading = true, lookupError = null, errorMessage = null) }
            when (val result = transferRepository.lookupRecipient(clean)) {
                is AppResult.Success -> {
                    _uiState.update {
                        it.copy(
                            isLookingUp = false,
                            isLoading = false,
                            recipient = result.data,
                            lookupError = null,
                            idempotencyKey = null,
                        )
                    }
                    if (advanceWhenAmountPresent) {
                        continueToAmount()
                    }
                }
                is AppResult.Failure -> _uiState.update {
                    it.copy(
                        isLookingUp = false,
                        isLoading = false,
                        recipient = null,
                        lookupError = "Không tìm thấy tài khoản SenBank với SĐT/STK này",
                    )
                }
            }
        }
    }

    fun selectBeneficiaryAndContinue(item: BeneficiaryItem) {
        debounceLookupJob?.cancel()
        _uiState.update {
            it.copy(
                recipientQuery = item.accountNumber,
                recipient = RecipientProfile(
                    userId = item.walletId,
                    walletId = item.walletId,
                    fullName = item.name,
                    phoneNumber = item.accountNumber,
                    alias = null,
                ),
                lookupError = null,
                errorMessage = null,
                idempotencyKey = null,
                step = TransferStep.AMOUNT,
            )
        }
        // Đồng bộ lại ownerId chính xác từ backend để giao dịch không bị thiếu targetUserId
        viewModelScope.launch {
            when (val res = transferRepository.lookupRecipient(item.accountNumber)) {
                is AppResult.Success -> _uiState.update { st ->
                    if (st.recipientQuery == item.accountNumber) st.copy(recipient = res.data) else st
                }
                is AppResult.Failure -> Unit
            }
        }
    }

    fun continueToAmount() {
        val state = _uiState.value
        if (state.isLoading) return
        if (state.recipient != null) {
            _uiState.update { it.copy(step = TransferStep.AMOUNT, errorMessage = null) }
            return
        }
        lookupRecipient(advanceWhenAmountPresent = true)
    }

    fun updateAmount(digitsOnly: String) {
        val clean = digitsOnly.filter { it.isDigit() }.take(12)
        _uiState.update { it.copy(amountInput = clean, idempotencyKey = null, errorMessage = null) }
    }

    fun updateNote(value: String) {
        _uiState.update { it.copy(note = value.take(140), idempotencyKey = null) }
    }

    fun selectGreetingCard(index: Int, defaultNote: String) {
        _uiState.update { it.copy(selectedGreetingIndex = index, note = defaultNote, idempotencyKey = null) }
    }

    fun setSaveBeneficiary(save: Boolean) {
        _uiState.update { it.copy(saveBeneficiary = save) }
    }

    fun updateBeneficiaryAlias(alias: String) {
        _uiState.update { it.copy(beneficiaryAlias = alias.take(40)) }
    }

    fun proceedToConfirm() {
        if (_uiState.value.isLoading) return
        val amount = _uiState.value.amountInput.toBigDecimalOrNull()
        if (amount == null || amount < BigDecimal("1000")) {
            _uiState.update { it.copy(errorMessage = "Số tiền chuyển tối thiểu là 1.000 đ.") }
            return
        }
        viewModelScope.launch {
            _uiState.update { it.copy(isLoading = true, errorMessage = null) }
            val feeResult = transferRepository.estimateFee(amount)
            val fee = when (feeResult) {
                is AppResult.Success -> feeResult.data
                is AppResult.Failure -> BigDecimal.ZERO
            }
            _uiState.update {
                it.copy(
                    isLoading = false,
                    estimatedFee = fee,
                    feeEstimateAvailable = true,
                    pinInput = "",
                    pinError = null,
                    isPinSheetOpen = false,
                    step = TransferStep.CONFIRM,
                )
            }
        }
    }

    fun openPinSheet() {
        if (_uiState.value.isSubmitting) return
        _uiState.update {
            it.copy(
                isPinSheetOpen = true,
                pinInput = "",
                pinError = null,
                errorMessage = null,
            )
        }
    }

    fun closePinSheet() {
        if (_uiState.value.isSubmitting) return
        _uiState.update {
            it.copy(
                isPinSheetOpen = false,
                pinInput = "",
                pinError = null,
            )
        }
    }

    fun dismissAccountLockedDialog() {
        _uiState.update { it.copy(isAccountLocked = false) }
    }

    fun showBiometricHint(amount: BigDecimal) {
        val msg = if (amount >= BigDecimal("10000000")) {
            "Vui lòng nhập đủ mã PIN 6 số. Giao dịch từ 10.000.000 đ tuân thủ xác thực QĐ 2345/QĐ-NHNN."
        } else {
            "Vui lòng nhập đủ mã PIN 6 số để xác nhận giao dịch."
        }
        _uiState.update { it.copy(pinError = msg) }
    }

    fun proceedToPinConfirm() {
        openPinSheet()
    }

    fun requestPinConfirmWithQd2345(dailySpent: BigDecimal = BigDecimal.ZERO) {
        val state = _uiState.value
        if (state.isSubmitting) return
        val amountLong = state.amountInput.toBigDecimalOrNull()?.toLong() ?: 0L
        val dailyLong = dailySpent.toLong().coerceAtLeast(0L)
        viewModelScope.launch {
            val needFace = ekycAiRepository?.isQd2345FaceScanRequired(
                amountVnd = amountLong,
                dailySpentVnd = dailyLong,
            ) ?: (amountLong >= 10_000_000L || (dailyLong + amountLong) > 20_000_000L)
            if (needFace && state.biometricToken.isNullOrBlank()) {
                _uiState.update { it.copy(showQd2345FaceDialog = true, errorMessage = null, pinError = null) }
            } else {
                openPinSheet()
            }
        }
    }

    fun onQd2345Verified(biometricToken: String) {
        _uiState.update {
            it.copy(
                showQd2345FaceDialog = false,
                biometricToken = biometricToken,
            )
        }
        openPinSheet()
    }

    fun dismissQd2345Dialog() {
        _uiState.update { it.copy(showQd2345FaceDialog = false) }
    }

    fun appendPinDigit(digit: Char) {
        val st = _uiState.value
        if (st.pinInput.length >= 6 || st.isSubmitting) return
        val next = st.pinInput + digit
        _uiState.update { it.copy(pinInput = next, pinError = null, errorMessage = null) }
        if (next.length == 6) {
            submitTransfer(rawPin = next)
        }
    }

    fun backspacePin() {
        val st = _uiState.value
        if (st.pinInput.isNotEmpty() && !st.isSubmitting) {
            _uiState.update { it.copy(pinInput = st.pinInput.dropLast(1)) }
        }
    }

    private fun submitTransfer(rawPin: String) {
        val state = _uiState.value
        val recipient = state.recipient ?: return
        val amount = state.amountInput.toBigDecimalOrNull() ?: return
        if (state.isSubmitting) return

        val stableKey = state.idempotencyKey
            ?: "MOBILE-${recipient.userId}-${System.currentTimeMillis()}-${UUID.randomUUID().toString().take(6)}"

        viewModelScope.launch {
            _uiState.update {
                it.copy(
                    isSubmitting = true,
                    isLoading = true,
                    idempotencyKey = stableKey,
                    pinError = null,
                    errorMessage = null,
                )
            }

            // 1. Đảm bảo có targetUserId chính xác nếu người dùng chọn từ danh bạ chưa có ownerId
            var resolvedRecipient = recipient
            if (resolvedRecipient.userId.isBlank()) {
                val query = resolvedRecipient.phoneNumber?.takeIf { it.isNotBlank() } ?: state.recipientQuery
                when (val lookup = transferRepository.lookupRecipient(query)) {
                    is AppResult.Success -> {
                        resolvedRecipient = lookup.data
                        _uiState.update { it.copy(recipient = resolvedRecipient) }
                    }
                    is AppResult.Failure -> {
                        _uiState.update {
                            it.copy(
                                isSubmitting = false,
                                isLoading = false,
                                pinInput = "",
                                pinError = lookup.error.message,
                            )
                        }
                        return@launch
                    }
                }
            }

            // 2. Xác thực mã PIN qua POST /api/v1/users/pin/verify để lấy pinToken hợp lệ
            val pinTokenResult = transferRepository.verifyPin(rawPin)
            val pinToken = when (pinTokenResult) {
                is AppResult.Success -> pinTokenResult.data
                is AppResult.Failure -> {
                    val msg = pinTokenResult.error.message
                    val isLocked = msg.contains("khóa 15 phút", ignoreCase = true) ||
                        msg.contains("bị khóa", ignoreCase = true) ||
                        msg.contains("locked", ignoreCase = true)
                    _uiState.update {
                        it.copy(
                            isSubmitting = false,
                            isLoading = false,
                            pinInput = "",
                            isPinSheetOpen = if (isLocked) false else it.isPinSheetOpen,
                            isAccountLocked = isLocked,
                            pinError = if (isLocked) null else msg,
                        )
                    }
                    return@launch
                }
            }

            // 3. Gửi lệnh chuyển tiền P2P tới Saga Orchestrator kèm pinToken + biometricToken (QĐ 2345) + idempotencyKey
            val result = transferRepository.executeTransfer(
                targetUserId = resolvedRecipient.userId,
                recipientName = resolvedRecipient.fullName,
                amount = amount,
                note = state.note.ifBlank { "Chuyen tien" },
                idempotencyKey = stableKey,
                pinToken = pinToken,
                biometricToken = state.biometricToken,
            )

            when (result) {
                is AppResult.Success -> {
                    // 4. Lưu vào danh bạ thụ hưởng nếu người dùng chọn
                    val targetContact = resolvedRecipient.phoneNumber?.takeIf { it.isNotBlank() }
                        ?: resolvedRecipient.alias?.takeIf { it.isNotBlank() }
                        ?: resolvedRecipient.walletId
                    if (state.saveBeneficiary && targetContact.isNotBlank()) {
                        val nickname = state.beneficiaryAlias.trim().ifEmpty { resolvedRecipient.fullName }
                        runCatching {
                            transferRepository.addBeneficiary(
                                walletId = resolvedRecipient.walletId,
                                nickname = nickname,
                                accountNumber = targetContact,
                            )
                        }
                    }

                    _uiState.update {
                        it.copy(
                            isSubmitting = false,
                            isLoading = false,
                            isPinSheetOpen = false,
                            biometricToken = null,
                            pinInput = "",
                            pinError = null,
                            receipt = result.data,
                            step = TransferStep.RECEIPT,
                        )
                    }
                }
                is AppResult.Failure -> {
                    val msg = result.error.message
                    val requiresBio = result.error.errorCode.equals("BIOMETRIC_AUTH_REQUIRED", ignoreCase = true) ||
                        msg.contains("2345", ignoreCase = true) ||
                        msg.contains("khuôn mặt", ignoreCase = true)
                    _uiState.update {
                        it.copy(
                            isSubmitting = false,
                            isLoading = false,
                            isPinSheetOpen = if (requiresBio) false else it.isPinSheetOpen,
                            showQd2345FaceDialog = requiresBio,
                            biometricToken = if (requiresBio) null else it.biometricToken,
                            idempotencyKey = null,
                            pinInput = "",
                            pinError = if (requiresBio) null else msg,
                        )
                    }
                }
            }
        }
    }

    suspend fun saveTemplateFromResult(): Result<Unit> {
        val st = _uiState.value
        val rec = st.recipient ?: return Result.failure(IllegalStateException("Thiếu thông tin người nhận"))
        val phone = rec.phoneNumber?.takeIf { it.isNotBlank() } ?: st.recipientQuery
        return when (
            val res = transferRepository.addBeneficiary(
                walletId = rec.walletId,
                nickname = st.beneficiaryAlias.trim().ifEmpty { rec.fullName },
                accountNumber = phone,
            )
        ) {
            is AppResult.Success -> Result.success(Unit)
            is AppResult.Failure -> Result.failure(IllegalStateException(res.error.message))
        }
    }

    suspend fun scheduleRecurringTransfer(
        frequency: String,
        nextExecutionAtIso: String,
        cycleLabel: String,
    ): Result<Unit> {
        val st = _uiState.value
        val amount = st.amountInput.toBigDecimalOrNull()
            ?: st.receipt?.amount
            ?: return Result.failure(IllegalStateException("Số tiền không hợp lệ"))
        val target = st.recipient?.phoneNumber?.takeIf { it.isNotBlank() }
            ?: st.recipientQuery.ifBlank { st.receipt?.recipientName.orEmpty() }
        val resolvedTargetUserId = st.recipient?.userId?.takeIf { it.isNotBlank() } ?: target
        return when (
            val res = transferRepository.createScheduledTransfer(
                targetAccountNumber = target,
                amount = amount,
                note = "Chuyển tiền định kỳ: $cycleLabel",
                frequency = frequency,
                nextExecutionAtIso = nextExecutionAtIso,
                targetUserId = resolvedTargetUserId,
                targetPhoneNumber = st.recipient?.phoneNumber,
                targetCustomerName = st.recipient?.fullName,
            )
        ) {
            is AppResult.Success -> Result.success(Unit)
            is AppResult.Failure -> Result.failure(IllegalStateException(res.error.message))
        }
    }

    fun goBack(): Boolean {
        val current = _uiState.value
        if (current.isPinSheetOpen) {
            if (!current.isSubmitting) closePinSheet()
            return true
        }
        return when (current.step) {
            TransferStep.AMOUNT -> {
                _uiState.update { it.copy(step = TransferStep.RECIPIENT, errorMessage = null) }
                true
            }
            TransferStep.CONFIRM -> {
                _uiState.update { it.copy(step = TransferStep.AMOUNT, errorMessage = null) }
                true
            }
            TransferStep.CONFIRM_PIN -> {
                _uiState.update { it.copy(step = TransferStep.CONFIRM, pinInput = "", pinError = null, errorMessage = null) }
                true
            }
            else -> false
        }
    }

    fun reset() {
        debounceLookupJob?.cancel()
        val cachedBeneficiaries = _uiState.value.beneficiaries
        _uiState.value = TransferUiState(beneficiaries = cachedBeneficiaries)
    }

    class Factory(
        private val transferRepository: TransferRepository,
        private val ekycAiRepository: EkycAiRepository? = null,
    ) : ViewModelProvider.Factory {
        @Suppress("UNCHECKED_CAST")
        override fun <T : ViewModel> create(modelClass: Class<T>): T {
            return TransferViewModel(transferRepository, ekycAiRepository) as T
        }
    }
}
