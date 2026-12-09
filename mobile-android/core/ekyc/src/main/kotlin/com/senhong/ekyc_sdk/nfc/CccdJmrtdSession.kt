package com.senhong.ekyc_sdk.nfc

import android.util.Base64
import net.sf.scuba.smartcards.CardService
import net.sf.scuba.smartcards.CardServiceException
import net.sf.scuba.smartcards.CommandAPDU
import org.bouncycastle.jce.provider.BouncyCastleProvider
import org.jmrtd.BACKey
import org.jmrtd.PACEKeySpec
import org.jmrtd.PassportService
import org.jmrtd.lds.CardAccessFile
import org.jmrtd.lds.PACEInfo
import org.jmrtd.lds.icao.COMFile
import org.jmrtd.lds.icao.DG11File
import org.jmrtd.lds.icao.DG12File
import org.jmrtd.lds.icao.DG1File
import org.jmrtd.lds.icao.DG2File
import org.jmrtd.lds.iso19794.FaceImageInfo
import org.jmrtd.protocol.DESedeSecureMessagingWrapper
import org.jmrtd.protocol.ReadBinaryAPDUSender
import org.jmrtd.protocol.SecureMessagingWrapper
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.security.KeyFactory
import java.security.MessageDigest
import java.security.Security
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import javax.crypto.Cipher

data class NfcReadRequest(
    val authMode: String,
    val documentNumber: String?,
    val dateOfBirth: String?,
    val dateOfExpiry: String?,
    val can: String?,
    val fallbackCan: String?,
    val fallbackExpiryDates: List<String>,
    val includeSod: Boolean,
)

/**
 * JMRTD + BouncyCastle ICAO 9303 session for Vietnam chip-based CCCD.
 *
 * Reads EF.CardAccess, performs PACE (CAN) or BAC (MRZ) with automatic fallback,
 * reads raw BER-TLV EF.DG1, EF.COM, EF.DG2 (JPEG/JP2), EF.DG13 (UTF-8),
 * best-effort EF.DG11 / EF.DG12, and full EF.SOD for backend Passive Authentication.
 */
class CccdJmrtdSession(
    private val base64Encoder: (ByteArray) -> String = { bytes ->
        Base64.encodeToString(bytes, Base64.NO_WRAP)
    },
    private val perfLogger: (String) -> Unit = { _ -> },
) {
    companion object {
        internal const val BLOCKSIZE_PLAIN = 256
        internal const val BLOCKSIZE_BAC_DESEDE = 231
        internal const val BLOCKSIZE_PACE_AES = PassportService.DEFAULT_MAX_BLOCKSIZE
        internal const val BLOCKSIZE_EXTENDED_INITIAL = 2048
        internal const val BLOCKSIZE_EXTENDED_STEPDOWN = 1024

        @Volatile
        private var cryptoWarmedUp = false

        private val COM_TAG_MAP = mapOf(
            0x61 to "DG1",
            0x75 to "DG2",
            0x6B to "DG11",
            0x6C to "DG12",
            0x6D to "DG13",
        )

        init {
            ensureBouncyCastleRegistered()
        }

        fun ensureBouncyCastleRegistered() {
            val existing = Security.getProvider(BouncyCastleProvider.PROVIDER_NAME)
            val providers = Security.getProviders()
            val index = if (existing != null) providers.indexOf(existing) else -1
            if (existing == null ||
                existing.javaClass.name != BouncyCastleProvider::class.java.name ||
                index > 1
            ) {
                Security.removeProvider(BouncyCastleProvider.PROVIDER_NAME)
                Security.insertProviderAt(BouncyCastleProvider(), 1)
            }
        }

        /**
         * Pre-initializes JCE/BouncyCastle crypto primitives before tag contact
         * so cold provider resolution does not stall BAC/PACE handshake while holding the card.
         */
        fun warmUpCrypto() {
            if (cryptoWarmedUp) return
            ensureBouncyCastleRegistered()
            runCatching {
                MessageDigest.getInstance("SHA-1")
                MessageDigest.getInstance("SHA-256")
                Cipher.getInstance("DESede/CBC/NoPadding")
                KeyFactory.getInstance("ECDH", BouncyCastleProvider.PROVIDER_NAME)
            }
            cryptoWarmedUp = true
        }

        internal fun parseBerTlvExpectedLength(bytes: ByteArray): Int? {
            if (bytes.size < 2) return null
            var idx = 0
            val firstTagByte = bytes[idx++].toInt() and 0xFF
            if ((firstTagByte and 0x1F) == 0x1F) {
                while (idx < bytes.size && (bytes[idx].toInt() and 0x80) != 0) {
                    idx++
                }
                if (idx >= bytes.size) return null
                idx++
            }
            if (idx >= bytes.size) return null
            val firstLenByte = bytes[idx++].toInt() and 0xFF
            if (firstLenByte < 0x80) {
                return idx + firstLenByte
            }
            val numLenBytes = firstLenByte and 0x7F
            if (numLenBytes == 0 || numLenBytes > 3 || idx + numLenBytes > bytes.size) {
                return null
            }
            var contentLen = 0
            for (i in 0 until numLenBytes) {
                contentLen = (contentLen shl 8) or (bytes[idx + i].toInt() and 0xFF)
            }
            idx += numLenBytes
            return if (contentLen >= 0) idx + contentLen else null
        }

        internal fun isValidSodEnvelope(sodBytes: ByteArray): Boolean {
            if (sodBytes.size < 4 || sodBytes[0] != 0x77.toByte()) return false
            val expectedLen = parseBerTlvExpectedLength(sodBytes) ?: return false
            return sodBytes.size >= expectedLen
        }

        internal fun normalizeBacDocumentNumber(raw: String?): String? {
            val clean = raw?.replace(Regex("\\s+"), "")?.trim() ?: return null
            if (clean.isEmpty()) return null
            return if (clean.length == 12) clean.substring(3) else clean
        }

        internal fun detectPortraitMime(bytes: ByteArray): String {
            if (bytes.size >= 3 &&
                bytes[0] == 0xFF.toByte() &&
                bytes[1] == 0xD8.toByte() &&
                bytes[2] == 0xFF.toByte()
            ) {
                return "image/jpeg"
            }
            if (bytes.size >= 8 &&
                bytes[0] == 0x00.toByte() &&
                bytes[1] == 0x00.toByte() &&
                bytes[2] == 0x00.toByte() &&
                bytes[3] == 0x0C.toByte() &&
                bytes[4] == 0x6A.toByte() &&
                bytes[5] == 0x50.toByte()
            ) {
                return "image/jp2"
            }
            if (bytes.size >= 4 &&
                bytes[0] == 0xFF.toByte() &&
                bytes[1] == 0x4F.toByte() &&
                bytes[2] == 0xFF.toByte() &&
                bytes[3] == 0x51.toByte()
            ) {
                return "image/jp2"
            }
            return "image/jpeg"
        }

        internal fun extractDg2Portrait(dg2Bytes: ByteArray): Pair<ByteArray, String>? {
            try {
                val dg2File = DG2File(ByteArrayInputStream(dg2Bytes))
                for (faceInfo in dg2File.faceInfos) {
                    for (imgInfo in faceInfo.faceImageInfos) {
                        val len = imgInfo.imageLength
                        val raw = imgInfo.imageInputStream.use { stream ->
                            if (len > 0) {
                                val buf = ByteArray(len)
                                var offset = 0
                                while (offset < len) {
                                    val n = stream.read(buf, offset, len - offset)
                                    if (n <= 0) break
                                    offset += n
                                }
                                if (offset == len) buf else buf.copyOf(offset)
                            } else {
                                stream.readBytes()
                            }
                        }
                        if (raw.isNotEmpty()) {
                            val mime = if (imgInfo.imageDataType == FaceImageInfo.IMAGE_DATA_TYPE_JPEG2000) {
                                "image/jp2"
                            } else {
                                detectPortraitMime(raw)
                            }
                            return raw to mime
                        }
                    }
                }
            } catch (_: Exception) {
                // Fallback scan below handles non-standard CBEFF headers on some card batches.
            }
            return scanEmbeddedImageFallback(dg2Bytes)
        }

        private fun scanEmbeddedImageFallback(bytes: ByteArray): Pair<ByteArray, String>? {
            // Look for JPEG SOI (FF D8 FF E0/E1/DB) to EOI (FF D9)
            for (i in 0 until bytes.size - 3) {
                if (bytes[i] == 0xFF.toByte() &&
                    bytes[i + 1] == 0xD8.toByte() &&
                    bytes[i + 2] == 0xFF.toByte()
                ) {
                    var end = bytes.size
                    for (j in bytes.size - 2 downTo i + 3) {
                        if (bytes[j] == 0xFF.toByte() && bytes[j + 1] == 0xD9.toByte()) {
                            end = j + 2
                            break
                        }
                    }
                    return bytes.copyOfRange(i, end) to "image/jpeg"
                }
            }
            // Look for JP2 box signature: 00 00 00 0C 6A 50 20 20
            for (i in 0 until bytes.size - 8) {
                if (bytes[i] == 0x00.toByte() &&
                    bytes[i + 1] == 0x00.toByte() &&
                    bytes[i + 2] == 0x00.toByte() &&
                    bytes[i + 3] == 0x0C.toByte() &&
                    bytes[i + 4] == 0x6A.toByte() &&
                    bytes[i + 5] == 0x50.toByte() &&
                    bytes[i + 6] == 0x20.toByte() &&
                    bytes[i + 7] == 0x20.toByte()
                ) {
                    return bytes.copyOfRange(i, bytes.size) to "image/jp2"
                }
            }
            // Look for J2K codestream header: FF 4F FF 51
            for (i in 0 until bytes.size - 4) {
                if (bytes[i] == 0xFF.toByte() &&
                    bytes[i + 1] == 0x4F.toByte() &&
                    bytes[i + 2] == 0xFF.toByte() &&
                    bytes[i + 3] == 0x51.toByte()
                ) {
                    return bytes.copyOfRange(i, bytes.size) to "image/jp2"
                }
            }
            return null
        }

        internal fun formatMrzLines(rawEncoded: String?): List<String> {
            val compact = rawEncoded?.replace(Regex("[\\r\\n\\s]+"), "")?.trim() ?: return emptyList()
            if (compact.isEmpty()) return emptyList()
            if (compact.length == 90) {
                return listOf(
                    compact.substring(0, 30),
                    compact.substring(30, 60),
                    compact.substring(60, 90),
                )
            }
            return compact.chunked(30)
        }

        internal fun extractCccd12FromOptionalData(optionalData: String?): String? {
            if (optionalData.isNullOrEmpty()) return null
            val clean = optionalData.replace(Regex("[^0-9A-Za-z<]"), "")
            val match0 = Regex("(0\\d{11})").find(clean) ?: Regex("(\\d{12})").find(clean)
            return match0?.groupValues?.getOrNull(1)
        }

        private fun formatMrzDateToDdMmYyyy(yymmdd: String?, isBirth: Boolean): String? {
            val clean = yymmdd?.trim() ?: return null
            if (!Regex("^\\d{6}$").matches(clean)) return null
            val yy = clean.substring(0, 2).toInt()
            val mm = clean.substring(2, 4)
            val dd = clean.substring(4, 6)
            val nowYy = SimpleDateFormat("yy", Locale.US).format(Date()).toInt()
            val year = if (isBirth && yy > nowYy) 1900 + yy else 2000 + yy
            return "$dd/$mm/$year"
        }

        private fun normalizeGender(genderName: String?): String? {
            return when (genderName?.uppercase(Locale.ROOT)) {
                "MALE", "M" -> "Nam"
                "FEMALE", "F" -> "Nữ"
                else -> genderName?.takeIf { it.isNotBlank() }
            }
        }

        private fun normalizeCountry(code: String?): String? {
            val upper = code?.trim()?.uppercase(Locale.ROOT) ?: return null
            if (upper.isEmpty()) return null
            return if (upper == "VNM") "Việt Nam" else upper
        }
    }

    internal class SessionTransportCaps(
        var extendedChunkSize: Int = 0,
    )

    private class ExtendedSmDesyncException(cause: Throwable) : RuntimeException(cause)

    fun read(
        cardService: CardService,
        request: NfcReadRequest,
        onProgress: (Double, String, String) -> Unit,
    ): Map<String, Any?> {
        return try {
            readInternal(
                cardService = cardService,
                request = request,
                allowExtendedApdu = cardService.isExtendedAPDULengthSupported,
                onProgress = onProgress,
            )
        } catch (_: ExtendedSmDesyncException) {
            // Rare card batch rejected extended SM unwrapped (non-6700): re-run immediately in safe short-APDU mode.
            perfLogger("NFC_PERF extended SM probe desync — cleanly retrying in short-APDU mode")
            readInternal(
                cardService = cardService,
                request = request,
                allowExtendedApdu = false,
                onProgress = onProgress,
            )
        }
    }

    private fun readInternal(
        cardService: CardService,
        request: NfcReadRequest,
        allowExtendedApdu: Boolean,
        onProgress: (Double, String, String) -> Unit,
    ): Map<String, Any?> {
        val sessionStartNs = System.nanoTime()
        warmUpCrypto()
        val transportCaps = SessionTransportCaps(
            extendedChunkSize = if (allowExtendedApdu) BLOCKSIZE_EXTENDED_INITIAL else 0,
        )
        val service = PassportService(
            cardService,
            PassportService.NORMAL_MAX_TRANCEIVE_LENGTH,
            PassportService.EXTENDED_MAX_TRANCEIVE_LENGTH,
            PassportService.DEFAULT_MAX_BLOCKSIZE,
            false,
            true,
        )

        try {
            service.open()

            val preferPace = request.authMode.equals("PACE", ignoreCase = true)
            val bacDocCheck = normalizeBacDocumentNumber(request.documentNumber)
            val dobCheck = request.dateOfBirth?.trim()
            val expCheck = request.dateOfExpiry?.trim()
            val hasBacCreds = !bacDocCheck.isNullOrEmpty() &&
                !dobCheck.isNullOrEmpty() && Regex("^\\d{6}$").matches(dobCheck) &&
                !expCheck.isNullOrEmpty() && Regex("^\\d{6}$").matches(expCheck)

            // Fast-path: khi mở khóa bằng BAC (MRZ đã có đủ), bỏ qua đọc EF.CardAccess trước
            // (tiết kiệm 3-4 APDU ~150ms) và chỉ đọc lazy nếu BAC từ chối cần fallback PACE.
            var cardAccessMs = 0L
            var paceInfo: PACEInfo? = null
            var cardAccessChecked = false
            val resolvePaceInfo: () -> PACEInfo? = {
                if (!cardAccessChecked) {
                    cardAccessChecked = true
                    onProgress(0.16, "Đang đọc EF.CardAccess từ chip...", "CARD_ACCESS")
                    val t0 = System.nanoTime()
                    paceInfo = readFirstPaceInfo(service)
                    cardAccessMs += (System.nanoTime() - t0) / 1_000_000
                }
                paceInfo
            }
            if (preferPace || !hasBacCreds) {
                resolvePaceInfo()
            }

            val authStartNs = System.nanoTime()
            val authMethod = authenticateWithFallback(
                service = service,
                request = request,
                resolvePaceInfo = resolvePaceInfo,
                onProgress = onProgress,
            )
            val authMs = (System.nanoTime() - authStartNs) / 1_000_000
            val cardAccessPresent = (paceInfo != null)

            // Phase 1 — RF Burst (chỉ truyền APDU liên tục, hoãn giải mã DG2/Base64 sang sau khi đóng RF):
            // 1. EF.DG1 (1 APDU qua SFI 0x81)
            onProgress(0.32, "Đang đọc dữ liệu nhân thân (EF.DG1)...", "DG1")
            val dg1StartNs = System.nanoTime()
            val dg1Bytes = readRawFile(service, PassportService.EF_DG1, PassportService.SFI_DG1.toInt(), transportCaps)
            val dg1Ms = (System.nanoTime() - dg1StartNs) / 1_000_000

            // 2. EF.DG2 (ảnh chân dung JPEG / JP2 — Extended 2048B/1024B hoặc fallback 231B/223B + progress theo chunk)
            var dg2Bytes: ByteArray? = null
            var dg2Ms = 0L
            onProgress(0.42, "Đang tải ảnh chân dung chip (EF.DG2)...", "DG2")
            val dg2StartNs = System.nanoTime()
            var lastDg2Bucket = -1
            try {
                dg2Bytes = readRawFile(
                    service = service,
                    fid = PassportService.EF_DG2,
                    sfi = PassportService.SFI_DG2.toInt(),
                    caps = transportCaps,
                ) { bytesRead, totalExpected ->
                    if (totalExpected > 0) {
                        val frac = (bytesRead.toDouble() / totalExpected).coerceIn(0.0, 1.0)
                        val bucket = (frac * 8).toInt() // mượt ~5% mỗi nhịp
                        if (bucket > lastDg2Bucket && frac < 1.0) {
                            lastDg2Bucket = bucket
                            onProgress(
                                0.42 + (0.40 * frac),
                                "Đang tải ảnh chân dung chip (${(frac * 100).toInt()}%)...",
                                "DG2",
                            )
                        }
                    }
                }
            } catch (e: CardServiceException) {
                if (isConnectionOrTimeoutError(e)) throw e
            }
            dg2Ms = (System.nanoTime() - dg2StartNs) / 1_000_000

            // 3. EF.DG13 (UTF-8 dữ liệu công dân C06 Việt Nam)
            var dg13Bytes: ByteArray? = null
            var dg13Ms = 0L
            onProgress(0.84, "Đang đọc thông tin cư trú & chi tiết (EF.DG13)...", "DG13")
            val dg13StartNs = System.nanoTime()
            try {
                dg13Bytes = readRawFile(service, PassportService.EF_DG13, PassportService.SFI_DG13.toInt(), transportCaps)
            } catch (e: CardServiceException) {
                if (isConnectionOrTimeoutError(e)) throw e
            }
            dg13Ms = (System.nanoTime() - dg13StartNs) / 1_000_000

            // Chỉ đọc EF.COM + DG11/DG12 khi EF.DG13 không tồn tại (hộ chiếu/phôi thẻ non-VN),
            // tiết kiệm ~60ms EF.COM + ~120ms thăm dò trên mọi CCCD Việt Nam.
            var comBytes: ByteArray? = null
            var comMs = 0L
            var dg11Bytes: ByteArray? = null
            var dg12Bytes: ByteArray? = null
            if (dg13Bytes == null || dg13Bytes.isEmpty()) {
                val comStartNs = System.nanoTime()
                val comTags = mutableSetOf<Int>()
                try {
                    comBytes = readRawFile(service, PassportService.EF_COM, PassportService.SFI_COM.toInt(), transportCaps)
                    COMFile(ByteArrayInputStream(comBytes)).tagList?.forEach { comTags.add(it) }
                } catch (_: Exception) {
                }
                comMs = (System.nanoTime() - comStartNs) / 1_000_000

                if (comTags.isEmpty() || comTags.contains(0x6B)) {
                    try {
                        dg11Bytes = readRawFile(service, PassportService.EF_DG11, PassportService.SFI_DG11.toInt(), transportCaps)
                    } catch (e: CardServiceException) {
                        if (isConnectionOrTimeoutError(e)) throw e
                    } catch (_: Exception) {
                    }
                }
                if (comTags.isEmpty() || comTags.contains(0x6C)) {
                    try {
                        dg12Bytes = readRawFile(service, PassportService.EF_DG12, PassportService.SFI_DG12.toInt(), transportCaps)
                    } catch (e: CardServiceException) {
                        if (isConnectionOrTimeoutError(e)) throw e
                    } catch (_: Exception) {
                    }
                }
            }

            // 4. Full EF.SOD cho Passive Authentication trên backend
            var sodBytes: ByteArray? = null
            var sodMs = 0L
            if (request.includeSod) {
                onProgress(0.92, "Đang đọc chữ ký số xác thực EF.SOD...", "SOD")
                val sodStartNs = System.nanoTime()
                try {
                    sodBytes = readRawFile(service, PassportService.EF_SOD, PassportService.SFI_SOD.toInt(), transportCaps)
                } catch (e: CardServiceException) {
                    if (isConnectionOrTimeoutError(e)) throw e
                } catch (_: Exception) {
                }
                sodMs = (System.nanoTime() - sodStartNs) / 1_000_000
            }

            val rfEndNs = System.nanoTime()
            val rfMs = (rfEndNs - sessionStartNs) / 1_000_000
            // Đóng kênh RF ngay lập tức trước khi decode BER-TLV & Base64 để không giữ thẻ chờ CPU!
            try {
                service.close()
            } catch (_: Exception) {
            }
            onProgress(0.97, "Đã đọc xong chip — đang hoàn tất dữ liệu...", "PROCESSING")

            // Phase 2 — Decode & Base64 offline sau khi RF đã giải phóng
            val dataGroupsMap = linkedMapOf<String, String>()
            val dataGroupsRead = mutableListOf<String>()

            dataGroupsMap["DG1"] = base64Encoder(dg1Bytes)
            dataGroupsRead.add("DG1")
            val dg1File = DG1File(ByteArrayInputStream(dg1Bytes))
            val mrz = dg1File.mrzInfo
            val mrzRawString = mrz.toString().replace("\r", "").replace("\n", "")
            val mrzLines = formatMrzLines(mrzRawString)
            val dg1Cccd12 = extractCccd12FromOptionalData(mrz.optionalData1)

            var facePhotoBytes: ByteArray? = null
            var facePhotoMime: String? = null
            if (dg2Bytes != null && dg2Bytes.isNotEmpty()) {
                dataGroupsMap["DG2"] = base64Encoder(dg2Bytes)
                dataGroupsRead.add("DG2")
                val extracted = extractDg2Portrait(dg2Bytes)
                facePhotoBytes = extracted?.first
                facePhotoMime = extracted?.second
            }

            var dg13Data: com.senhong.bank.core.ekyc.nfc.Dg13Data? = null
            if (dg13Bytes != null && dg13Bytes.isNotEmpty()) {
                dataGroupsMap["DG13"] = base64Encoder(dg13Bytes)
                dataGroupsRead.add("DG13")
                try {
                    dg13Data = com.senhong.bank.core.ekyc.nfc.Dg13Parser.parse(dg13Bytes)
                } catch (_: Exception) {
                }
            }

            var dg11Map: Map<String, Any?>? = null
            if (dg11Bytes != null && dg11Bytes.isNotEmpty()) {
                try {
                    dataGroupsMap["DG11"] = base64Encoder(dg11Bytes)
                    dataGroupsRead.add("DG11")
                    val dg11 = DG11File(ByteArrayInputStream(dg11Bytes))
                    dg11Map = mapOf(
                        "nameOfHolder" to dg11.nameOfHolder
                            ?.replace("<", " ")
                            ?.replace(Regex("\\s+"), " ")
                            ?.trim()
                            ?.takeIf { it.isNotEmpty() },
                        "personalNumber" to dg11.personalNumber?.trim(),
                        "permanentAddress" to dg11.permanentAddress
                            ?.map { it.replace("<", " ").trim() }
                            ?.filter { it.isNotEmpty() }
                            ?.joinToString(", ")
                            ?.takeIf { it.isNotEmpty() },
                        "placeOfBirth" to dg11.placeOfBirth
                            ?.map { it.replace("<", " ").trim() }
                            ?.filter { it.isNotEmpty() }
                            ?.joinToString(", ")
                            ?.takeIf { it.isNotEmpty() },
                    )
                } catch (_: Exception) {
                }
            }

            var dg12Map: Map<String, Any?>? = null
            if (dg12Bytes != null && dg12Bytes.isNotEmpty()) {
                try {
                    dataGroupsMap["DG12"] = base64Encoder(dg12Bytes)
                    dataGroupsRead.add("DG12")
                    val dg12 = DG12File(ByteArrayInputStream(dg12Bytes))
                    dg12Map = mapOf(
                        "issueDate" to dg12.dateOfIssue?.trim(),
                        "issuingAuthority" to dg12.issuingAuthority?.trim(),
                    )
                } catch (_: Exception) {
                }
            }

            if (sodBytes != null && isValidSodEnvelope(sodBytes)) {
                dataGroupsRead.add("SOD")
            }

            val totalMs = (System.nanoTime() - sessionStartNs) / 1_000_000
            val parseMs = totalMs - rfMs
            perfLogger(
                "NFC_PERF mode=$authMethod extChunk=${transportCaps.extendedChunkSize} rf=${rfMs}ms parse=${parseMs}ms total=${totalMs}ms " +
                    "cardAccess=${cardAccessMs}ms auth=${authMs}ms dg1=${dg1Ms}ms com=${comMs}ms " +
                    "dg2=${dg2Ms}ms(${dg2Bytes?.size ?: 0}B) dg13=${dg13Ms}ms(${dg13Bytes?.size ?: 0}B) sod=${sodMs}ms(${sodBytes?.size ?: 0}B)",
            )

            onProgress(1.0, "Đọc chip thành công", "DONE")

            val fullNameFromMrz = listOfNotNull(
                mrz.primaryIdentifier?.replace("<", " ")?.trim(),
                mrz.secondaryIdentifier?.replace("<", " ")?.trim(),
            ).filter { it.isNotEmpty() }.joinToString(" ").ifEmpty { null }

            val paEvidence = linkedMapOf<String, Any?>(
                "format" to "ICAO_9303_PA_V1",
                "authMethod" to authMethod,
                "cardAccessPresent" to cardAccessPresent,
                "dataGroups" to dataGroupsMap,
            )
            if (sodBytes != null && sodBytes.isNotEmpty()) {
                paEvidence["sodBytes"] = base64Encoder(sodBytes)
            }
            if (comBytes != null && comBytes.isNotEmpty()) {
                paEvidence["comBytes"] = base64Encoder(comBytes)
            }

            return linkedMapOf(
                "authMethod" to authMethod,
                "dataGroupsRead" to dataGroupsRead,
                "dg1Present" to true,
                "dg2Present" to (facePhotoBytes != null && facePhotoBytes.isNotEmpty()),
                "dg11Present" to (dg11Map != null),
                "dg12Present" to (dg12Map != null),
                "dg13Present" to (dg13Bytes != null && dg13Bytes.isNotEmpty()),
                "sodPresent" to (sodBytes != null && sodBytes.isNotEmpty()),
                "mrzDocumentNumber" to mrz.documentNumber?.trim(),
                "cccdNumber" to dg1Cccd12,
                "fullName" to fullNameFromMrz,
                "dateOfBirth" to formatMrzDateToDdMmYyyy(mrz.dateOfBirth, isBirth = true),
                "expiryDate" to formatMrzDateToDdMmYyyy(mrz.dateOfExpiry, isBirth = false),
                "gender" to normalizeGender(mrz.gender?.name),
                "nationality" to normalizeCountry(mrz.nationality),
                "mrzRawLines" to mrzLines,
                "facePhotoBytes" to facePhotoBytes,
                "facePhotoMime" to facePhotoMime,
                "dg11" to dg11Map,
                "dg12" to dg12Map,
                "dg13Bytes" to dg13Bytes,
                "dg13" to dg13Data?.asMap(),
                "placeOfOrigin" to dg13Data?.placeOfOrigin,
                "placeOfResidence" to dg13Data?.placeOfResidence,
                "ethnicity" to dg13Data?.ethnicity,
                "religion" to dg13Data?.religion,
                "personalIdentification" to dg13Data?.personalIdentification,
                "issueDate" to (dg13Data?.issueDate ?: dg12Map?.get("issueDate")),
                "issuingAuthority" to dg12Map?.get("issuingAuthority"),
                "fatherName" to dg13Data?.fatherName,
                "motherName" to dg13Data?.motherName,
                "spouseName" to dg13Data?.spouseName,
                "oldDocumentNumber" to dg13Data?.oldDocumentNumber,
                "paEvidence" to paEvidence,
                "readDurationMs" to totalMs,
            )
        } catch (e: ExtendedSmDesyncException) {
            throw e
        } catch (e: NfcChipException) {
            throw e
        } catch (e: CardServiceException) {
            throw mapCardServiceException(e, request.authMode)
        } catch (e: Exception) {
            throw NfcChipException(
                NfcChipException.CODE_READ_FAILED,
                e.message ?: "Lỗi đọc chip CCCD",
                detail = e.toString(),
                cause = e,
            )
        } finally {
            try {
                service.close()
            } catch (_: Exception) {
            }
        }
    }

    private fun readFirstPaceInfo(service: PassportService): PACEInfo? {
        return try {
            val bytes = readRawFile(service, PassportService.EF_CARD_ACCESS)
            val cardAccess = CardAccessFile(ByteArrayInputStream(bytes))
            cardAccess.securityInfos.filterIsInstance<PACEInfo>().firstOrNull()
        } catch (_: Exception) {
            null
        }
    }

    private fun authenticateWithFallback(
        service: PassportService,
        request: NfcReadRequest,
        resolvePaceInfo: () -> PACEInfo?,
        onProgress: (Double, String, String) -> Unit,
    ): String {
        val preferPace = request.authMode.equals("PACE", ignoreCase = true)
        val bacDoc = normalizeBacDocumentNumber(request.documentNumber)
        val dob = request.dateOfBirth?.trim()
        val exp = request.dateOfExpiry?.trim()
        val can = request.can?.trim()?.takeIf { Regex("^\\d{6}$").matches(it) }
        val fallbackCan = request.fallbackCan?.trim()?.takeIf { Regex("^\\d{6}$").matches(it) }
        val bacCreds = if (
            !bacDoc.isNullOrEmpty() &&
            !dob.isNullOrEmpty() && Regex("^\\d{6}$").matches(dob) &&
            !exp.isNullOrEmpty() && Regex("^\\d{6}$").matches(exp)
        ) {
            Triple(bacDoc, dob, exp)
        } else {
            null
        }

        if (preferPace) {
            if (can == null) {
                throw NfcChipException(
                    NfcChipException.CODE_AUTH_FAILED_CAN,
                    "Số CAN phải gồm đúng 6 chữ số",
                )
            }
            val paceInfo = resolvePaceInfo()
            if (paceInfo != null) {
                onProgress(0.24, "Đang thiết lập kênh bảo mật PACE (CAN)...", "AUTH")
                try {
                    val paramSpec = PACEInfo.toParameterSpec(paceInfo.parameterId)
                    service.doPACE(
                        PACEKeySpec.createCANKey(can),
                        paceInfo.objectIdentifier,
                        paramSpec,
                        null,
                    )
                    service.sendSelectApplet(true)
                    return "PACE (CAN)"
                } catch (e: CardServiceException) {
                    if (isConnectionOrTimeoutError(e)) throw e
                    if (bacCreds != null) {
                        onProgress(0.28, "PACE thất bại — chuyển sang BAC (MRZ)...", "AUTH")
                        service.sendSelectApplet(false)
                        return performBacWithExpiryFallbacks(service, bacCreds.first, bacCreds.second, bacCreds.third, request.fallbackExpiryDates)
                    }
                    throw NfcChipException(
                        NfcChipException.CODE_AUTH_FAILED_CAN,
                        "Không xác thực được CAN/PACE. Hãy kiểm tra 6 số CAN trên thẻ và thử lại.",
                        detail = e.toString(),
                        cause = e,
                    )
                }
            } else if (bacCreds != null) {
                onProgress(0.26, "Thẻ không dùng PACE — chuyển sang BAC (MRZ)...", "AUTH")
                service.sendSelectApplet(false)
                return performBacWithExpiryFallbacks(service, bacCreds.first, bacCreds.second, bacCreds.third, request.fallbackExpiryDates)
            } else {
                throw NfcChipException(
                    NfcChipException.CODE_UNSUPPORTED_CARD,
                    "Thẻ CCCD không quảng bá EF.CardAccess PACEInfo.",
                )
            }
        }

        // BAC primary path
        if (bacCreds == null) {
            val paceInfo = resolvePaceInfo()
            if (fallbackCan != null && paceInfo != null) {
                onProgress(0.24, "Đang thiết lập kênh bảo mật PACE (CAN)...", "AUTH")
                try {
                    val paramSpec = PACEInfo.toParameterSpec(paceInfo.parameterId)
                    service.doPACE(
                        PACEKeySpec.createCANKey(fallbackCan),
                        paceInfo.objectIdentifier,
                        paramSpec,
                        null,
                    )
                    service.sendSelectApplet(true)
                    return "PACE (CAN)"
                } catch (e: Exception) {
                    if (e is CardServiceException && isConnectionOrTimeoutError(e)) {
                        throw mapCardServiceException(e, "PACE")
                    }
                    throw NfcChipException(
                        NfcChipException.CODE_AUTH_FAILED_CAN,
                        "Không xác thực được PACE bằng 6 số CAN dự phòng: ${e.message}",
                        detail = e.toString(),
                        cause = e,
                    )
                }
            }
            throw NfcChipException(
                NfcChipException.CODE_AUTH_FAILED_BAC,
                "Thiếu thông tin BAC hợp lệ (Số thẻ / Ngày sinh / Ngày hết hạn YYMMDD).",
            )
        }

        onProgress(0.24, "Đang thiết lập kênh bảo mật BAC (MRZ)...", "AUTH")
        service.sendSelectApplet(false)
        return try {
            performBacWithExpiryFallbacks(service, bacCreds.first, bacCreds.second, bacCreds.third, request.fallbackExpiryDates)
        } catch (bacEx: NfcChipException) {
            if (bacEx.errorCode == NfcChipException.CODE_TAG_LOST ||
                bacEx.errorCode == NfcChipException.CODE_TIMEOUT
            ) {
                throw bacEx
            }
            try {
                service.sendSelectMF()
            } catch (_: Exception) {
            }
            val paceInfo = resolvePaceInfo()
            if (fallbackCan != null && paceInfo != null) {
                onProgress(0.28, "BAC từ chối — tự động chuyển sang PACE (CAN)...", "AUTH")
                try {
                    val paramSpec = PACEInfo.toParameterSpec(paceInfo.parameterId)
                    service.doPACE(
                        PACEKeySpec.createCANKey(fallbackCan),
                        paceInfo.objectIdentifier,
                        paramSpec,
                        null,
                    )
                    service.sendSelectApplet(true)
                    return "PACE (CAN)"
                } catch (paceEx: CardServiceException) {
                    if (isConnectionOrTimeoutError(paceEx)) throw paceEx
                    throw NfcChipException(
                        NfcChipException.CODE_AUTH_FAILED_CAN,
                        "Cả BAC và PACE (CAN) đều không khớp với thẻ.",
                        detail = paceEx.toString(),
                        cause = paceEx,
                    )
                }
            }
            if (paceInfo != null && (bacEx.detail?.contains("6982") == true || bacEx.detail?.contains("6A86") == true)) {
                throw NfcChipException(
                    NfcChipException.CODE_PACE_REQUIRED,
                    "Thẻ yêu cầu xác thực PACE — cần nhập 6 số CAN in trên thẻ.",
                    detail = bacEx.detail,
                    cause = bacEx,
                )
            }
            throw bacEx
        }
    }

    private fun performBacWithExpiryFallbacks(
        service: PassportService,
        bacDoc: String,
        dob: String,
        primaryExpiry: String,
        fallbackExpiryDates: List<String>,
    ): String {
        val candidates = linkedSetOf(primaryExpiry)
        fallbackExpiryDates.forEach {
            val clean = it.trim()
            if (Regex("^\\d{6}$").matches(clean)) {
                candidates.add(clean)
            }
        }

        var lastError: CardServiceException? = null
        for (candidateExp in candidates) {
            try {
                service.doBAC(BACKey(bacDoc, dob, candidateExp))
                return "BAC (MRZ)"
            } catch (e: CardServiceException) {
                if (isConnectionOrTimeoutError(e)) throw e
                lastError = e
            }
        }
        throw mapCardServiceException(lastError ?: CardServiceException("BAC failed"), "BAC")
    }

    internal fun optimalBlockSize(wrapper: SecureMessagingWrapper?): Int {
        return when (wrapper) {
            null -> BLOCKSIZE_PLAIN
            is DESedeSecureMessagingWrapper -> BLOCKSIZE_BAC_DESEDE
            else -> BLOCKSIZE_PACE_AES
        }
    }

    /**
     * Đọc EF nhanh bằng SFI (Short File Identifier) + chunk full-size (231B BAC / 223B PACE / 256B plain):
     * - Bỏ qua APDU `SELECT FILE` và micro-probe 8 byte của JMRTD `DefaultFileSystem`.
     * - Các file nhỏ (EF.DG1, EF.COM, EF.CardAccess) đọc xong trong đúng 1 APDU duy nhất.
     * - Tự động fallback sang `service.getInputStream` chuẩn nếu phôi thẻ không hỗ trợ SFI.
     */
    internal fun readRawFile(
        service: PassportService,
        fid: Short,
        sfi: Int? = null,
        caps: SessionTransportCaps? = null,
        onChunkProgress: ((Int, Int) -> Unit)? = null,
    ): ByteArray {
        val initialBlockSize = optimalBlockSize(service.wrapper)
        if (sfi != null && sfi in 1..30) {
            try {
                return readRawFileFastSfi(service, fid, sfi, initialBlockSize, caps, onChunkProgress)
            } catch (e: ExtendedSmDesyncException) {
                throw e
            } catch (e: CardServiceException) {
                if (isConnectionOrTimeoutError(e)) throw e
                // Card/batch does not support SFI short read — fall back transparently to standard JMRTD stream.
            } catch (_: Exception) {
                // Fall back to standard JMRTD stream cleanly.
            }
        }
        return readRawFileStandard(service, fid, initialBlockSize)
    }

    private fun readRawFileFastSfi(
        service: PassportService,
        fid: Short,
        sfi: Int,
        initialBlockSize: Int,
        caps: SessionTransportCaps? = null,
        onChunkProgress: ((Int, Int) -> Unit)? = null,
    ): ByteArray {
        val sender = ReadBinaryAPDUSender(service.secureMessagingAPDUSender)
        val sfiParam = 0x80 or (sfi and 0x1F)
        var blockSize = initialBlockSize
        var firstChunk: ByteArray? = null
        var firstAttempt = 0
        while (firstChunk == null && firstAttempt < 2) {
            firstAttempt++
            try {
                firstChunk = sender.sendReadBinary(service.wrapper, sfiParam, 0, blockSize, true, false)
            } catch (e: CardServiceException) {
                if (isConnectionOrTimeoutError(e)) throw e
                val sw = e.sw and 0xFFFF
                if ((sw and 0xFF00) == 0x6C00) {
                    val exact = if ((sw and 0xFF) == 0) 256 else (sw and 0xFF)
                    blockSize = minOf(blockSize, exact)
                } else if (sw == 0x6700 && blockSize > BLOCKSIZE_PACE_AES) {
                    blockSize = BLOCKSIZE_PACE_AES
                } else {
                    throw e
                }
            }
        }
        val first = firstChunk ?: throw CardServiceException("Empty SFI chunk for fid=0x${fid.toString(16)}")
        val expectedLen = parseBerTlvExpectedLength(first)
            ?: throw CardServiceException("Unrecognized BER-TLV header for fid=0x${fid.toString(16)}")
        onChunkProgress?.invoke(minOf(first.size, expectedLen), expectedLen)
        if (expectedLen <= first.size) {
            return if (first.size == expectedLen) first else first.copyOfRange(0, expectedLen)
        }

        val out = ByteArray(expectedLen)
        System.arraycopy(first, 0, out, 0, first.size)
        var offset = first.size
        var selectedAfterSfi = false

        while (offset < expectedLen) {
            val remaining = expectedLen - offset
            val extendedSize = caps?.extendedChunkSize ?: 0
            if (extendedSize > 256 && remaining >= 400 && offset <= 0x7FFF) {
                val extRead = minOf(extendedSize, minOf(remaining, 0x7FFF - offset + 1))
                val p1 = (offset shr 8) and 0x7F
                val p2 = offset and 0xFF
                val cmd = CommandAPDU(0x00, 0xB0, p1, p2, extRead)
                val extResp = try {
                    service.secureMessagingAPDUSender.transmit(service.wrapper, cmd)
                } catch (e: CardServiceException) {
                    if (isConnectionOrTimeoutError(e)) throw e
                    val msg = e.message?.lowercase(Locale.ROOT) ?: ""
                    if (msg.contains("transmission of wrapped apdu")) {
                        // Card returned unwrapped non-6700 SW on extended SM probe, incrementing card SSC inconsistently.
                        throw ExtendedSmDesyncException(e)
                    }
                    caps?.extendedChunkSize = 0
                    null
                }
                if (extResp != null) {
                    val sw = extResp.sw and 0xFFFF
                    val data = extResp.data
                    if ((sw == 0x9000 || (sw == 0x6282 && data.isNotEmpty())) && data.isNotEmpty()) {
                        val copyLen = minOf(data.size, remaining)
                        System.arraycopy(data, 0, out, offset, copyLen)
                        offset += copyLen
                        onChunkProgress?.invoke(offset, expectedLen)
                        if (data.size < extRead && offset < expectedLen) {
                            if (data.size <= 256) {
                                caps?.extendedChunkSize = 0
                                blockSize = minOf(blockSize, data.size)
                            } else {
                                caps?.extendedChunkSize = data.size
                            }
                        }
                        continue
                    } else if (sw == 0x6700) {
                        caps?.extendedChunkSize = if (extRead > BLOCKSIZE_EXTENDED_STEPDOWN) BLOCKSIZE_EXTENDED_STEPDOWN else 0
                        continue
                    } else if (!selectedAfterSfi && (sw == 0x6986 || sw == 0x6A86)) {
                        sender.sendSelectFile(service.wrapper, fid)
                        selectedAfterSfi = true
                        continue
                    } else {
                        caps?.extendedChunkSize = 0
                    }
                }
            }

            val toRead = minOf(blockSize, remaining)
            val isExtendedOffset = offset > 0x7FFF
            val chunk = try {
                sender.sendReadBinary(service.wrapper, 0, offset, toRead, false, isExtendedOffset)
            } catch (e: CardServiceException) {
                if (isConnectionOrTimeoutError(e)) throw e
                val sw = e.sw and 0xFFFF
                if (!selectedAfterSfi && (sw == 0x6986 || sw == 0x6A86 || sw == 0x6A81)) {
                    sender.sendSelectFile(service.wrapper, fid)
                    selectedAfterSfi = true
                    continue
                } else if ((sw and 0xFF00) == 0x6C00) {
                    val exact = if ((sw and 0xFF) == 0) 256 else (sw and 0xFF)
                    blockSize = minOf(blockSize, exact)
                    continue
                } else if (sw == 0x6700 && blockSize > BLOCKSIZE_PACE_AES) {
                    blockSize = BLOCKSIZE_PACE_AES
                    continue
                } else {
                    throw e
                }
            }
            if (chunk == null || chunk.isEmpty()) {
                throw CardServiceException("Unexpected EOF at offset=$offset/$expectedLen")
            }
            val copyLen = minOf(chunk.size, expectedLen - offset)
            System.arraycopy(chunk, 0, out, offset, copyLen)
            offset += copyLen
            onChunkProgress?.invoke(offset, expectedLen)
            if (chunk.size in 1 until toRead && offset < expectedLen) {
                blockSize = minOf(blockSize, chunk.size)
            }
        }
        return out
    }

    private fun readRawFileStandard(service: PassportService, fid: Short, blockSize: Int): ByteArray {
        val stream = service.getInputStream(fid, blockSize)
        stream.use { input ->
            val out = ByteArrayOutputStream(if (fid == PassportService.EF_DG2) 16 * 1024 else 2048)
            val buf = ByteArray(2048)
            while (true) {
                val read = input.read(buf)
                if (read <= 0) break
                out.write(buf, 0, read)
            }
            return out.toByteArray()
        }
    }

    private fun isConnectionOrTimeoutError(e: CardServiceException): Boolean {
        val msg = e.toString().lowercase(Locale.ROOT)
        return msg.contains("lost") ||
            msg.contains("disconnect") ||
            msg.contains("transceive") ||
            msg.contains("timeout") ||
            msg.contains("tag was lost")
    }

    private fun mapCardServiceException(e: CardServiceException, authMode: String): NfcChipException {
        val sw = e.sw
        val msg = e.toString().lowercase(Locale.ROOT)
        if (msg.contains("timeout")) {
            return NfcChipException(
                NfcChipException.CODE_TIMEOUT,
                "Hết thời gian đọc chip. Hãy áp thẻ sát vùng NFC và giữ yên trong lúc đọc.",
                detail = e.toString(),
                cause = e,
            )
        }
        if (msg.contains("lost") || msg.contains("disconnect") || msg.contains("transceive")) {
            return NfcChipException(
                NfcChipException.CODE_TAG_LOST,
                "Kết nối với thẻ bị ngắt. Hãy đặt lại thẻ và giữ yên đến khi đọc xong.",
                detail = e.toString(),
                cause = e,
            )
        }
        if (sw == 0x6982 || sw == 0x6A86 || msg.contains("incorrect parameters") || msg.contains("security status")) {
            return if (authMode.equals("PACE", ignoreCase = true)) {
                NfcChipException(
                    NfcChipException.CODE_AUTH_FAILED_CAN,
                    "Không xác thực được CAN/PACE. Hãy kiểm tra 6 số CAN trên thẻ và thử lại.",
                    detail = e.toString(),
                    cause = e,
                )
            } else {
                NfcChipException(
                    NfcChipException.CODE_AUTH_FAILED_BAC,
                    "Thông tin mở khóa chip (Số CCCD, Ngày sinh hoặc Ngày hết hạn) chưa khớp với thẻ.",
                    detail = e.toString(),
                    cause = e,
                )
            }
        }
        if (msg.contains("mac") || msg.contains("checksum") || msg.contains("integrity")) {
            return NfcChipException(
                NfcChipException.CODE_INTEGRITY_FAILURE,
                "Dữ liệu chip không toàn vẹn hoặc xác thực MAC thất bại.",
                detail = e.toString(),
                cause = e,
            )
        }
        return NfcChipException(
            NfcChipException.CODE_READ_FAILED,
            e.message ?: "Lỗi đọc chip CCCD",
            detail = e.toString(),
            cause = e,
        )
    }
}
