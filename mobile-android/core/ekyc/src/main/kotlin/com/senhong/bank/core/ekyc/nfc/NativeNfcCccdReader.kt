package com.senhong.bank.core.ekyc.nfc

import android.app.Activity
import android.nfc.NfcAdapter
import android.nfc.Tag
import android.nfc.tech.IsoDep
import android.os.Bundle
import android.os.Process
import com.senhong.ekyc_sdk.card.CardOcrAndMrzParser
import com.senhong.ekyc_sdk.nfc.CccdJmrtdSession
import com.senhong.ekyc_sdk.nfc.NfcChipException
import com.senhong.ekyc_sdk.nfc.NfcReadRequest
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import net.sf.scuba.smartcards.IsoDepCardService

import java.util.Base64
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledExecutorService
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong

data class CccdChipResult(
    val citizenId: String,
    val fullName: String,
    val dateOfBirth: String,
    val gender: String,
    val nationality: String,
    val placeOfOrigin: String,
    val placeOfResidence: String,
    val expiryDate: String,
    val authMethod: String,
    val rawFields: Map<String, Any?>,
    val facePhotoBytes: ByteArray? = null,
    val facePhotoBase64: String? = null,
)

sealed interface NfcCccdState {
    data object Idle : NfcCccdState
    data object WaitingForCard : NfcCccdState
    data class Reading(val progress: Double, val stage: String, val message: String) : NfcCccdState
    data class Success(val result: CccdChipResult) : NfcCccdState
    data class Error(val message: String) : NfcCccdState
}

/**
 * Trình đọc chip CCCD gắn chip chuẩn ICAO 9303 (PACE CAN / BAC MRZ) cho Android Native.
 * Gắn trực tiếp vào Activity qua NfcAdapter.enableReaderMode và gọi lại lõi CccdJmrtdSession.
 */
class NativeNfcCccdReader(
    private val scope: CoroutineScope = CoroutineScope(SupervisorJob() + Dispatchers.IO),
) {
    private val _state = MutableStateFlow<NfcCccdState>(NfcCccdState.Idle)
    val state: StateFlow<NfcCccdState> = _state.asStateFlow()

    private var boundActivity: Activity? = null
    private val session = CccdJmrtdSession()
    private val scheduler: ScheduledExecutorService = Executors.newSingleThreadScheduledExecutor()
    private val sessionGeneration = AtomicLong(0L)
    private val activeTagProcessing = AtomicBoolean(false)
    @Volatile
    private var pendingReleaseTask: ScheduledFuture<*>? = null

    fun isNfcSupported(activity: Activity): Boolean = NfcAdapter.getDefaultAdapter(activity) != null

    fun isNfcEnabled(activity: Activity): Boolean = NfcAdapter.getDefaultAdapter(activity)?.isEnabled == true

    /**
     * Khởi chạy đọc NFC tự động bằng toàn bộ khóa xác thực từ bước quét camera (OCR/QR/MRZ).
     * Ưu tiên BAC nếu có đủ (Số CCCD + Ngày sinh + Ngày hết hạn + 25/40/60 fallback),
     * kèm fallback CAN 6 số cuối để JMRTD Session tự chuyển PACE↔BAC khi cần.
     */
    fun startReadingAuto(
        activity: Activity,
        documentNumber: String?,
        birthDate: String?,
        expiryDate: String?,
        canSixDigits: String?,
    ): Boolean {
        val request = buildAutoRequest(
            documentNumber = documentNumber,
            birthDate = birthDate,
            expiryDate = expiryDate,
            canSixDigits = canSixDigits,
        )
        if (request == null) {
            _state.value = NfcCccdState.Error(
                "Chưa đủ khóa bảo mật (CAN 6 số hoặc thông tin MRZ) để đọc chip tự động.",
            )
            return false
        }
        beginReaderMode(activity, request)
        return true
    }

    fun startReadingWithCan(
        activity: Activity,
        canSixDigits: String,
        fallbackDocumentNumber: String? = null,
        fallbackBirthDate: String? = null,
        fallbackExpiryDate: String? = null,
    ) {
        val cleanCan = canSixDigits.filter { it.isDigit() }.takeLast(6)
        if (cleanCan.length != 6) {
            _state.value = NfcCccdState.Error("Mã CAN phải gồm đúng 6 chữ số cuối của số CCCD.")
            return
        }
        val cleanDoc = fallbackDocumentNumber.orEmpty().trim().uppercase().filter { it.isLetterOrDigit() }
            .takeIf { it.length >= 6 }
        val cleanDob = fallbackBirthDate.orEmpty().let { normalizeToYYMMDD(it) }.takeIf { it.length == 6 }
        val rawExp = fallbackExpiryDate.orEmpty().let { normalizeToYYMMDD(it) }.takeIf { it.length == 6 }
        val fallbackExpiries = buildList {
            if (cleanDob != null) {
                addAll(CardOcrAndMrzParser.candidateVietnameseCccdExpiryYYMMDDs(cleanDob))
            }
        }.filter { it != rawExp }.distinct()
        val request = NfcReadRequest(
            authMode = "pace",
            documentNumber = cleanDoc,
            dateOfBirth = cleanDob,
            dateOfExpiry = rawExp ?: fallbackExpiries.firstOrNull(),
            can = cleanCan,
            fallbackCan = cleanCan,
            fallbackExpiryDates = fallbackExpiries,
            includeSod = true,
        )
        beginReaderMode(activity, request)
    }

    /**
     * Đọc chip CCCD qua giao thức BAC/MRZ (khớp Flutter `NfcReaderScreen.startReadingWithBac`).
     * Chấp nhận ngày dạng DD/MM/YYYY, YYYY-MM-DD hoặc YYMMDD.
     */
    fun startReadingWithBac(
        activity: Activity,
        documentNumber: String,
        birthDate: String,
        expiryDate: String,
    ) {
        val cleanDoc = documentNumber.trim().uppercase().filter { it.isLetterOrDigit() }
        val cleanDob = normalizeToYYMMDD(birthDate)
        val cleanExp = normalizeToYYMMDD(expiryDate)
        if (cleanDoc.length < 6 || cleanDob.length != 6 || cleanExp.length != 6) {
            _state.value = NfcCccdState.Error(
                "Vui lòng nhập đủ Số CCCD và Ngày sinh / Ngày hết hạn hợp lệ (DD/MM/YYYY hoặc YYMMDD).",
            )
            return
        }
        val fallbackExpiries = CardOcrAndMrzParser.candidateVietnameseCccdExpiryYYMMDDs(cleanDob)
            .filter { it != cleanExp }
        val derivedCan = if (cleanDoc.all { it.isDigit() } && cleanDoc.length >= 6) cleanDoc.takeLast(6) else null
        val request = NfcReadRequest(
            authMode = "bac",
            documentNumber = cleanDoc,
            dateOfBirth = cleanDob,
            dateOfExpiry = cleanExp,
            can = derivedCan,
            fallbackCan = derivedCan,
            fallbackExpiryDates = fallbackExpiries,
            includeSod = true,
        )
        beginReaderMode(activity, request)
    }

    private fun beginReaderMode(activity: Activity, request: NfcReadRequest) {
        val adapter = NfcAdapter.getDefaultAdapter(activity)
        if (adapter == null) {
            _state.value = NfcCccdState.Error("Thiết bị này không hỗ trợ phần cứng NFC.")
            return
        }
        if (!adapter.isEnabled) {
            _state.value = NfcCccdState.Error("Vui lòng bật NFC trong Cài đặt thiết bị trước khi quét CCCD.")
            return
        }

        CccdJmrtdSession.warmUpCrypto()
        pendingReleaseTask?.cancel(false)
        pendingReleaseTask = null
        val myGeneration = sessionGeneration.incrementAndGet()
        activeTagProcessing.set(false)
        boundActivity = activity
        _state.value = NfcCccdState.WaitingForCard

        val flags = NfcAdapter.FLAG_READER_NFC_A or
            NfcAdapter.FLAG_READER_NFC_B or
            NfcAdapter.FLAG_READER_NFC_F or
            NfcAdapter.FLAG_READER_NFC_V or
            NfcAdapter.FLAG_READER_SKIP_NDEF_CHECK

        val extras = Bundle().apply {
            putInt(NfcAdapter.EXTRA_READER_PRESENCE_CHECK_DELAY, READER_PRESENCE_CHECK_DELAY_MS)
        }

        adapter.enableReaderMode(
            activity,
            { tag: Tag -> handleDiscoveredTag(tag, request, myGeneration) },
            flags,
            extras,
        )
    }

    companion object {
        private const val READER_PRESENCE_CHECK_DELAY_MS = 3000
        private const val TAG_SETTLE_DELAY_MS = 25L
        private const val ISODEP_TIMEOUT_MS = 2500
        private const val CHIP_CONNECT_WATCHDOG_MS = 1200L
        private const val OPERATION_TIMEOUT_MS = 25_000L
        private const val READER_MODE_RELEASE_DELAY_MS = 1200L

        /**
         * Xây dựng [NfcReadRequest] từ thông tin OCR/QR/MRZ đã có.
         * Ưu tiên BAC khi đủ doc+dob(+exp hoặc candidate 25/40/60) và luôn kèm CAN 6 số để tự fallback PACE↔BAC.
         */
        internal fun buildAutoRequest(
            documentNumber: String?,
            birthDate: String?,
            expiryDate: String?,
            canSixDigits: String?,
        ): NfcReadRequest? {
            val cleanDoc = documentNumber.orEmpty().trim().uppercase().filter { it.isLetterOrDigit() }
            val cleanDob = birthDate.orEmpty().let { normalizeToYYMMDD(it) }
            val rawExp = expiryDate.orEmpty().let { normalizeToYYMMDD(it) }
            val explicitCan = canSixDigits.orEmpty().filter { it.isDigit() }.let {
                if (it.length >= 6) it.takeLast(6) else ""
            }
            val derivedDocCan = if (cleanDoc.length >= 6 && cleanDoc.all { it.isDigit() }) {
                cleanDoc.takeLast(6)
            } else {
                ""
            }
            val effectiveCan = explicitCan.ifEmpty { derivedDocCan }.takeIf { it.length == 6 }

            val candidateExpiries = if (cleanDob.length == 6) {
                CardOcrAndMrzParser.candidateVietnameseCccdExpiryYYMMDDs(cleanDob)
            } else {
                emptyList()
            }
            val primaryExp = rawExp.takeIf { it.length == 6 }
                ?: candidateExpiries.firstOrNull().orEmpty()
            val fallbackExpiries = candidateExpiries.filter { it != primaryExp }.distinct()

            val hasFullBac = cleanDoc.length >= 9 && cleanDob.length == 6 && primaryExp.length == 6
            return when {
                hasFullBac -> NfcReadRequest(
                    authMode = "bac",
                    documentNumber = cleanDoc,
                    dateOfBirth = cleanDob,
                    dateOfExpiry = primaryExp,
                    can = effectiveCan,
                    fallbackCan = effectiveCan,
                    fallbackExpiryDates = fallbackExpiries,
                    includeSod = true,
                )
                effectiveCan != null -> NfcReadRequest(
                    authMode = "pace",
                    documentNumber = cleanDoc.takeIf { it.length >= 6 },
                    dateOfBirth = cleanDob.takeIf { it.length == 6 },
                    dateOfExpiry = primaryExp.takeIf { it.length == 6 },
                    can = effectiveCan,
                    fallbackCan = effectiveCan,
                    fallbackExpiryDates = fallbackExpiries,
                    includeSod = true,
                )
                else -> null
            }
        }

        /**
         * Chuẩn hoá ngày sang YYMMDD cho chuẩn ICAO 9303 BACKey (khớp Flutter `normalizeToYYMMDD`).
         */
        fun normalizeToYYMMDD(raw: String): String {
            val cleaned = raw.trim()
            if (cleaned.isEmpty()) return ""
            val slashOrDash = cleaned.split('/', '-', '.')
            if (slashOrDash.size == 3) {
                val p0 = slashOrDash[0].filter { it.isDigit() }
                val p1 = slashOrDash[1].filter { it.isDigit() }.padStart(2, '0')
                val p2 = slashOrDash[2].filter { it.isDigit() }
                return when {
                    p0.length == 4 && p1.length == 2 && p2.length >= 2 ->
                        "${p0.takeLast(2)}$p1${p2.padStart(2, '0').takeLast(2)}"
                    p2.length == 4 && p1.length == 2 && p0.length >= 2 ->
                        "${p2.takeLast(2)}$p1${p0.padStart(2, '0').takeLast(2)}"
                    else -> ""
                }
            }
            val digits = cleaned.filter { it.isDigit() }
            return when (digits.length) {
                6 -> digits
                8 -> {
                    if (digits.startsWith("19") || digits.startsWith("20")) {
                        digits.substring(2, 8)
                    } else {
                        "${digits.substring(6, 8)}${digits.substring(2, 4)}${digits.substring(0, 2)}"
                    }
                }
                else -> ""
            }
        }
    }

    fun stopReading() {
        sessionGeneration.incrementAndGet()
        pendingReleaseTask?.cancel(false)
        pendingReleaseTask = null
        activeTagProcessing.set(false)
        boundActivity?.let { activity ->
            runCatching { NfcAdapter.getDefaultAdapter(activity)?.disableReaderMode(activity) }
        }
        boundActivity = null
    }

    private fun stopReadingDelayed(expectedGen: Long) {
        pendingReleaseTask?.cancel(false)
        pendingReleaseTask = scheduler.schedule({
            if (sessionGeneration.get() == expectedGen) {
                boundActivity?.let { activity ->
                    runCatching { NfcAdapter.getDefaultAdapter(activity)?.disableReaderMode(activity) }
                }
                boundActivity = null
            }
        }, READER_MODE_RELEASE_DELAY_MS, TimeUnit.MILLISECONDS)
    }

    fun reset() {
        stopReading()
        _state.value = NfcCccdState.Idle
    }

    fun release() {
        stopReading()
        runCatching { scheduler.shutdown() }
    }

    private fun handleDiscoveredTag(tag: Tag, request: NfcReadRequest, sessionGen: Long) {
        if (sessionGeneration.get() != sessionGen || !activeTagProcessing.compareAndSet(false, true)) {
            return
        }
        scope.launch {
            val isoDep = IsoDep.get(tag)
            if (isoDep == null) {
                activeTagProcessing.set(false)
                _state.value = NfcCccdState.Error("Thẻ không phải chuẩn ISO-DEP (CCCD gắn chip).")
                return@launch
            }
            val prevPriority = runCatching { Process.getThreadPriority(Process.myTid()) }.getOrNull()
            runCatching { Process.setThreadPriority(Process.THREAD_PRIORITY_URGENT_DISPLAY) }

            val finished = AtomicBoolean(false)
            val watchdogTask = scheduler.schedule({
                if (!finished.get() && sessionGeneration.get() == sessionGen) {
                    _state.value = NfcCccdState.Reading(
                        progress = 0.08,
                        stage = "CHIP_CONNECTING",
                        message = "Phản hồi chip chậm — hãy giữ yên CCCD sát vùng ăng-ten NFC.",
                    )
                }
            }, CHIP_CONNECT_WATCHDOG_MS, TimeUnit.MILLISECONDS)

            val timeoutTask = scheduler.schedule({
                if (finished.compareAndSet(false, true) && sessionGeneration.get() == sessionGen) {
                    runCatching { isoDep.close() }
                    stopReadingDelayed(sessionGen)
                    _state.value = NfcCccdState.Error(
                        "Hết thời gian đọc chip CCCD (25 giây). Vui lòng giữ yên thẻ sát mặt lưng và thử lại.",
                    )
                }
            }, OPERATION_TIMEOUT_MS, TimeUnit.MILLISECONDS)

            try {
                Thread.sleep(TAG_SETTLE_DELAY_MS)
                isoDep.timeout = ISODEP_TIMEOUT_MS
                if (!isoDep.isConnected) {
                    isoDep.connect()
                }
                val cardService = IsoDepCardService(isoDep)

                val rawMap = session.read(
                    cardService = cardService,
                    request = request,
                    onProgress = { progress, stage, message ->
                        if (!finished.get() && sessionGeneration.get() == sessionGen) {
                            _state.value = NfcCccdState.Reading(progress, stage, message)
                        }
                    },
                )

                val rawPhotoBytes = rawMap["facePhotoBytes"] as? ByteArray
                val photoBase64 = rawPhotoBytes?.takeIf { it.isNotEmpty() }?.let {
                    Base64.getEncoder().encodeToString(it)
                }
                val sanitizedFields = rawMap.filterKeys { it != "facePhotoBytes" && it != "dg13Bytes" }
                val dg11Map = rawMap["dg11"] as? Map<*, *>
                val parsed = CccdChipResult(
                    citizenId = rawMap["cccdNumber"]?.toString()?.takeIf { it.isNotBlank() }
                        ?: rawMap["citizenId"]?.toString()?.takeIf { it.isNotBlank() }
                        ?: rawMap["documentNumber"]?.toString()?.takeIf { it.isNotBlank() }
                        ?: rawMap["mrzDocumentNumber"]?.toString().orEmpty(),
                    fullName = rawMap["fullName"]?.toString()?.takeIf { it.isNotBlank() }
                        ?: dg11Map?.get("nameOfHolder")?.toString().orEmpty(),
                    dateOfBirth = rawMap["dateOfBirth"]?.toString().orEmpty(),
                    gender = rawMap["gender"]?.toString().orEmpty(),
                    nationality = rawMap["nationality"]?.toString().orEmpty(),
                    placeOfOrigin = rawMap["placeOfOrigin"]?.toString()?.takeIf { it.isNotBlank() }
                        ?: dg11Map?.get("placeOfBirth")?.toString().orEmpty(),
                    placeOfResidence = rawMap["placeOfResidence"]?.toString()?.takeIf { it.isNotBlank() }
                        ?: dg11Map?.get("permanentAddress")?.toString().orEmpty(),
                    expiryDate = rawMap["expiryDate"]?.toString().orEmpty(),
                    authMethod = rawMap["authMethod"]?.toString() ?: "PACE",
                    rawFields = sanitizedFields,
                    facePhotoBytes = rawPhotoBytes,
                    facePhotoBase64 = photoBase64,
                )
                if (finished.compareAndSet(false, true) && sessionGeneration.get() == sessionGen) {
                    stopReadingDelayed(sessionGen)
                    _state.value = NfcCccdState.Success(parsed)
                }
            } catch (e: NfcChipException) {
                if (finished.compareAndSet(false, true) && sessionGeneration.get() == sessionGen) {
                    stopReadingDelayed(sessionGen)
                    val friendly = when (e.errorCode) {
                        NfcChipException.CODE_TAG_LOST ->
                            "Thẻ CCCD bị dịch chuyển quá sớm khi đang đọc chip. Vui lòng giữ yên thẻ sát vùng NFC."
                        NfcChipException.CODE_AUTH_FAILED_CAN ->
                            "Sai mã CAN 6 số cuối hoặc thẻ yêu cầu xác thực BAC. Vui lòng kiểm tra lại số CCCD/ngày sinh/hết hạn."
                        NfcChipException.CODE_AUTH_FAILED_BAC ->
                            "Thông tin MRZ (Số CCCD / Ngày sinh / Ngày hết hạn) không khớp với chip. Vui lòng quét lại hoặc nhập thủ công."
                        NfcChipException.CODE_TIMEOUT ->
                            "Mất kết nối hoặc chip phản hồi quá chậm. Hãy giữ yên thẻ sát mặt lưng."
                        else -> e.message
                    }
                    _state.value = NfcCccdState.Error(friendly)
                }
            } catch (e: Exception) {
                if (finished.compareAndSet(false, true) && sessionGeneration.get() == sessionGen) {
                    stopReadingDelayed(sessionGen)
                    _state.value = NfcCccdState.Error(
                        e.message ?: "Không đọc được chip CCCD. Vui lòng giữ thẻ sát mặt lưng điện thoại.",
                    )
                }
            } finally {
                watchdogTask.cancel(false)
                timeoutTask.cancel(false)
                prevPriority?.let { runCatching { Process.setThreadPriority(it) } }
                runCatching { isoDep.close() }
                activeTagProcessing.set(false)
            }
        }
    }
}
