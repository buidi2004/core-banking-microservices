package com.senhong.ekyc_sdk.nfc

import android.app.Activity
import android.content.Context
import android.nfc.NfcAdapter
import android.nfc.Tag
import android.nfc.tech.IsoDep
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.util.Log
import com.senhong.ekyc_sdk.NfcModuleDelegate
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import net.sf.scuba.smartcards.IsoDepCardService
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledExecutorService
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicReference

/**
 * Native Android [NfcModuleDelegate] using [NfcAdapter.enableReaderMode] and JMRTD.
 *
 * Configuration tuned for Vietnam CCCD chips across Samsung, Xiaomi, and Pixel NFC stacks:
 * - Reader flags: NFC_A | NFC_B | NFC_F | NFC_V | SKIP_NDEF_CHECK
 * - Connect UI watchdog: 1200 ms; OS presence-check delay: 3000 ms
 * - Tag settle delay before APDU: 25 ms
 * - IsoDep transceive timeout: 2500 ms
 */
class AndroidNfcModuleDelegate(
    private val jmrtdSession: CccdJmrtdSession = CccdJmrtdSession(
        perfLogger = { msg -> Log.i("SenHongNfc", msg) },
    ),
) : NfcModuleDelegate {

    companion object {
        private const val TAG = "SenHongNfc"
        private const val READER_FLAGS =
            NfcAdapter.FLAG_READER_NFC_A or
                NfcAdapter.FLAG_READER_NFC_B or
                NfcAdapter.FLAG_READER_NFC_F or
                NfcAdapter.FLAG_READER_NFC_V or
                NfcAdapter.FLAG_READER_SKIP_NDEF_CHECK

        private const val WATCHDOG_MS = 1200L
        private const val PRESENCE_CHECK_DELAY_MS = 3000
        private const val READER_MODE_RELEASE_DELAY_MS = 1200L
        private const val SETTLE_DELAY_MS = 25L
        private const val ISODEP_TIMEOUT_MS = 2500
        private const val DEFAULT_OPERATION_TIMEOUT_MS = 25_000L
    }

    private var appContext: Context? = null
    private var activity: Activity? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile
    private var nfcExecutor = Executors.newSingleThreadExecutor()
    @Volatile
    private var watchdogExecutor: ScheduledExecutorService = Executors.newSingleThreadScheduledExecutor()

    private val progressSink = AtomicReference<EventChannel.EventSink?>(null)
    private val activeRead = AtomicReference<ActiveReadSession?>(null)

    private data class ActiveReadSession(
        val request: NfcReadRequest,
        val result: MethodChannel.Result,
        val completed: AtomicBoolean = AtomicBoolean(false),
        val tagDetected: AtomicBoolean = AtomicBoolean(false),
        val activeIsoDep: AtomicReference<IsoDep?> = AtomicReference(null),
        var operationTimeoutFuture: ScheduledFuture<*>? = null,
        var connectWatchdogFuture: ScheduledFuture<*>? = null,
    )

    override fun onAttachedToEngine(applicationContext: Context, binaryMessenger: BinaryMessenger) {
        appContext = applicationContext
        if (nfcExecutor.isShutdown) {
            nfcExecutor = Executors.newSingleThreadExecutor()
        }
        if (watchdogExecutor.isShutdown) {
            watchdogExecutor = Executors.newSingleThreadScheduledExecutor()
        }
    }

    override fun onDetachedFromEngine() {
        cancelActiveSession(reasonCode = NfcChipException.CODE_CANCELLED, message = "Plugin detached")
        appContext = null
        progressSink.set(null)
        runCatching { nfcExecutor.shutdownNow() }
        runCatching { watchdogExecutor.shutdownNow() }
    }

    override fun onAttachedToActivity(activity: Activity) {
        this.activity = activity
    }

    override fun onDetachedFromActivity() {
        disableReaderModeSafe(activity)
        cancelActiveSession(reasonCode = NfcChipException.CODE_CANCELLED, message = "Activity detached")
        this.activity = null
    }

    override fun onProgressListen(arguments: Any?, events: EventChannel.EventSink?) {
        progressSink.set(events)
    }

    override fun onProgressCancel(arguments: Any?) {
        progressSink.set(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isNfcAvailable" -> {
                val adapter = resolveAdapter()
                result.success(adapter != null && adapter.isEnabled)
            }

            "cancelRead" -> {
                cancelActiveSession(
                    reasonCode = NfcChipException.CODE_CANCELLED,
                    message = "Phiên đọc NFC đã bị hủy.",
                )
                result.success(true)
            }

            "readChip" -> handleReadChip(call, result)

            else -> result.notImplemented()
        }
    }

    private fun handleReadChip(call: MethodCall, result: MethodChannel.Result) {
        val currentActivity = activity
        if (currentActivity == null) {
            result.error(
                NfcChipException.CODE_NFC_UNAVAILABLE,
                "Không tìm thấy Activity hiện hành để bật NFC ReaderMode.",
                null,
            )
            return
        }

        val adapter = resolveAdapter()
        if (adapter == null || !adapter.isEnabled) {
            result.error(
                NfcChipException.CODE_NFC_UNAVAILABLE,
                "Thiết bị không hỗ trợ NFC hoặc chưa bật NFC trong cài đặt.",
                null,
            )
            return
        }

        cancelActiveSession(
            reasonCode = NfcChipException.CODE_CANCELLED,
            message = "Đã thay thế bởi phiên đọc NFC mới.",
        )

        val fallbackListRaw = call.argument<List<*>>("fallbackExpiryDates").orEmpty()
        val request = NfcReadRequest(
            authMode = call.argument<String>("authMode") ?: "BAC",
            documentNumber = call.argument<String>("documentNumber"),
            dateOfBirth = call.argument<String>("dateOfBirth"),
            dateOfExpiry = call.argument<String>("dateOfExpiry"),
            can = call.argument<String>("can"),
            fallbackCan = call.argument<String>("fallbackCan"),
            fallbackExpiryDates = fallbackListRaw.mapNotNull { it?.toString() },
            includeSod = call.argument<Boolean>("includeSod") ?: true,
        )
        val timeoutMs = (call.argument<Number>("timeoutMs")?.toLong() ?: DEFAULT_OPERATION_TIMEOUT_MS)
            .coerceIn(3000L, 60_000L)

        if (nfcExecutor.isShutdown) {
            nfcExecutor = Executors.newSingleThreadExecutor()
        }
        if (watchdogExecutor.isShutdown) {
            watchdogExecutor = Executors.newSingleThreadScheduledExecutor()
        }
        // Pre-warm BouncyCastle & JCE primitives while waiting for the card tap.
        nfcExecutor.execute { CccdJmrtdSession.warmUpCrypto() }

        val session = ActiveReadSession(request = request, result = result)
        activeRead.set(session)

        session.operationTimeoutFuture = watchdogExecutor.schedule(
            {
                finishSessionWithError(
                    session,
                    NfcChipException.CODE_TIMEOUT,
                    "Hết thời gian chờ kết nối thẻ CCCD. Vui lòng áp thẻ sát lưng máy và thử lại.",
                    null,
                )
            },
            timeoutMs,
            TimeUnit.MILLISECONDS,
        )

        emitProgress(0.05, "Đang chờ áp thẻ CCCD vào mặt lưng điện thoại...", "WAITING", session)

        val extras = Bundle().apply {
            putInt(NfcAdapter.EXTRA_READER_PRESENCE_CHECK_DELAY, PRESENCE_CHECK_DELAY_MS)
        }

        try {
            adapter.enableReaderMode(
                currentActivity,
                { tag -> onTagDiscovered(session, tag) },
                READER_FLAGS,
                extras,
            )
        } catch (e: Exception) {
            finishSessionWithError(
                session,
                NfcChipException.CODE_NFC_UNAVAILABLE,
                "Không thể kích hoạt NFC ReaderMode: ${e.message}",
                e.toString(),
            )
        }
    }

    private fun onTagDiscovered(session: ActiveReadSession, tag: Tag) {
        if (session.completed.get() || activeRead.get() != session) return
        if (!session.tagDetected.compareAndSet(false, true)) return

        emitProgress(
            0.12,
            "Đã bắt được sóng chip CCCD — giữ nguyên vị trí thẻ trên lưng máy!",
            "TAG_DETECTED",
            session,
        )

        // 1200ms watchdog guarding initial IsoDep settle + connect handshake
        session.connectWatchdogFuture = watchdogExecutor.schedule(
            {
                if (!session.completed.get() && activeRead.get() == session) {
                    emitProgress(
                        0.10,
                        "Phản hồi chip chậm — giữ yên thẻ sát mặt lưng điện thoại...",
                        "WATCHDOG",
                        session,
                    )
                }
            },
            WATCHDOG_MS,
            TimeUnit.MILLISECONDS,
        )

        nfcExecutor.execute {
            if (session.completed.get() || activeRead.get() != session) return@execute
            val prevPriority = runCatching { Process.getThreadPriority(Process.myTid()) }.getOrNull()
            runCatching { Process.setThreadPriority(Process.THREAD_PRIORITY_URGENT_DISPLAY) }
            val isoDep = IsoDep.get(tag)
            if (isoDep == null) {
                if (prevPriority != null) runCatching { Process.setThreadPriority(prevPriority) }
                finishSessionWithError(
                    session,
                    NfcChipException.CODE_NOT_ISODEP,
                    "Thẻ không phải thẻ CCCD gắn chip (ISO 7816 / IsoDep).",
                    null,
                )
                return@execute
            }

            session.activeIsoDep.set(isoDep)
            try {
                // Short RF field settle delay before first APDU
                Thread.sleep(SETTLE_DELAY_MS)
                if (session.completed.get() || activeRead.get() != session) return@execute
                val connectStartNs = System.nanoTime()
                isoDep.connect()
                isoDep.timeout = ISODEP_TIMEOUT_MS
                val connectMs = (System.nanoTime() - connectStartNs) / 1_000_000
                session.connectWatchdogFuture?.cancel(false)

                val cardService = IsoDepCardService(isoDep)
                val payload = jmrtdSession.read(cardService, session.request) { progress, message, stage ->
                    emitProgress(progress, message, stage, session)
                }
                val totalWallMs = connectMs + ((payload["readDurationMs"] as? Number)?.toLong() ?: 0L)
                Log.i(TAG, "NFC read completed: isoDepConnect=${connectMs}ms total=${totalWallMs}ms auth=${payload["authMethod"]}")
                finishSessionWithSuccess(session, payload)
            } catch (e: NfcChipException) {
                finishSessionWithError(session, e.errorCode, e.message, e.detail)
            } catch (e: Exception) {
                finishSessionWithError(
                    session,
                    NfcChipException.CODE_READ_FAILED,
                    e.message ?: "Lỗi giao tiếp sóng NFC",
                    e.toString(),
                )
            } finally {
                session.activeIsoDep.set(null)
                try {
                    isoDep.close()
                } catch (_: Exception) {
                }
                if (prevPriority != null) {
                    runCatching { Process.setThreadPriority(prevPriority) }
                }
            }
        }
    }

    private fun finishSessionWithSuccess(session: ActiveReadSession, payload: Map<String, Any?>) {
        if (!session.completed.compareAndSet(false, true)) return
        cleanupSession(session)
        mainHandler.post {
            session.result.success(payload)
        }
    }

    private fun cancelActiveSession(reasonCode: String, message: String) {
        val current = activeRead.getAndSet(null) ?: return
        finishSessionWithError(current, reasonCode, message, null, immediateDisable = true)
    }

    private fun finishSessionWithError(
        session: ActiveReadSession,
        code: String,
        message: String,
        detail: String?,
        immediateDisable: Boolean = false,
    ) {
        if (!session.completed.compareAndSet(false, true)) return
        cleanupSession(session, immediateDisable = immediateDisable)
        mainHandler.post {
            session.result.error(code, message, detail)
        }
    }

    private fun cleanupSession(session: ActiveReadSession, immediateDisable: Boolean = false) {
        session.operationTimeoutFuture?.cancel(false)
        session.connectWatchdogFuture?.cancel(false)
        runCatching { session.activeIsoDep.getAndSet(null)?.close() }
        activeRead.compareAndSet(session, null)
        if (immediateDisable || watchdogExecutor.isShutdown) {
            disableReaderModeSafe(activity, onlyWhenNoActiveSession = true)
        } else {
            // Delay ReaderMode release briefly so Samsung/Android doesn't immediately emit
            // a system TAG_DISCOVERED popup while the user is lifting the CCCD card off the back.
            watchdogExecutor.schedule(
                { disableReaderModeSafe(activity, onlyWhenNoActiveSession = true) },
                READER_MODE_RELEASE_DELAY_MS,
                TimeUnit.MILLISECONDS,
            )
        }
    }

    private fun disableReaderModeSafe(targetActivity: Activity?, onlyWhenNoActiveSession: Boolean = false) {
        val act = targetActivity ?: return
        try {
            val adapter = resolveAdapter() ?: return
            act.runOnUiThread {
                if (onlyWhenNoActiveSession && activeRead.get() != null) {
                    return@runOnUiThread
                }
                try {
                    adapter.disableReaderMode(act)
                } catch (_: Exception) {
                }
            }
        } catch (_: Exception) {
        }
    }

    private fun emitProgress(
        progress: Double,
        message: String,
        stage: String,
        session: ActiveReadSession? = null,
    ) {
        if (session != null && (session.completed.get() || activeRead.get() != session)) return
        val sink = progressSink.get() ?: return
        mainHandler.post {
            if (session != null && (session.completed.get() || activeRead.get() != session)) {
                return@post
            }
            progressSink.get()?.success(
                mapOf(
                    "progress" to progress,
                    "message" to message,
                    "stage" to stage,
                ),
            ) ?: run { sink }
        }
    }

    private fun resolveAdapter(): NfcAdapter? {
        val ctx = activity ?: appContext ?: return null
        return NfcAdapter.getDefaultAdapter(ctx)
    }
}
