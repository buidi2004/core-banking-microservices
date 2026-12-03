package com.senhong.ekyc_sdk.nfc

import android.util.Base64
import net.sf.scuba.smartcards.CardService
import net.sf.scuba.smartcards.CardServiceException
import org.bouncycastle.jce.provider.BouncyCastleProvider
import org.jmrtd.BACKey
import org.jmrtd.PACEKeySpec
import org.jmrtd.PassportService
import org.jmrtd.lds.CardAccessFile
import org.jmrtd.lds.PACEInfo
import org.jmrtd.lds.SODFile
import org.jmrtd.lds.icao.COMFile
import org.jmrtd.lds.icao.DG11File
import org.jmrtd.lds.icao.DG12File
import org.jmrtd.lds.icao.DG1File
import org.jmrtd.lds.icao.DG2File
import org.jmrtd.lds.iso19794.FaceImageInfo
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.security.Security
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone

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
) {
    companion object {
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
            if (existing == null || existing.javaClass.name != BouncyCastleProvider::class.java.name) {
                Security.removeProvider(BouncyCastleProvider.PROVIDER_NAME)
                Security.addProvider(BouncyCastleProvider())
            }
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

    fun read(
        cardService: CardService,
        request: NfcReadRequest,
        onProgress: (Double, String, String) -> Unit,
    ): Map<String, Any?> {
        ensureBouncyCastleRegistered()
        val service = PassportService(
            cardService,
            PassportService.NORMAL_MAX_TRANCEIVE_LENGTH,
            PassportService.DEFAULT_MAX_BLOCKSIZE,
            false,
            true,
        )

        try {
            service.open()
            onProgress(0.15, "Đang đọc EF.CardAccess từ chip...", "CARD_ACCESS")

            val paceInfo = readFirstPaceInfo(service)
            val cardAccessPresent = paceInfo != null

            val authMethod = authenticateWithFallback(
                service = service,
                request = request,
                paceInfo = paceInfo,
                onProgress = onProgress,
            )

            val dataGroupsMap = linkedMapOf<String, String>()
            val dataGroupsRead = mutableListOf<String>()

            // 1. EF.DG1 (bắt buộc)
            onProgress(0.35, "Đang đọc dữ liệu nhân thân (EF.DG1)...", "DG1")
            val dg1Bytes = readRawFile(service, PassportService.EF_DG1)
            dataGroupsMap["DG1"] = base64Encoder(dg1Bytes)
            dataGroupsRead.add("DG1")
            val dg1File = DG1File(ByteArrayInputStream(dg1Bytes))
            val mrz = dg1File.mrzInfo
            val mrzRawString = mrz.toString().replace("\r", "").replace("\n", "")
            val mrzLines = formatMrzLines(mrzRawString)
            val dg1Cccd12 = extractCccd12FromOptionalData(mrz.optionalData1)

            // 2. EF.COM (mục lục Data Groups có trên thẻ)
            onProgress(0.45, "Đang đọc mục lục dữ liệu (EF.COM)...", "COM")
            var comBytes: ByteArray? = null
            val comTags = mutableSetOf<Int>()
            try {
                comBytes = readRawFile(service, PassportService.EF_COM)
                val comFile = COMFile(ByteArrayInputStream(comBytes))
                comFile.tagList?.forEach { comTags.add(it) }
            } catch (_: Exception) {
                // Một số phôi thẻ có thể thiếu hoặc lỗi EF.COM — fallback đọc trực tiếp từng DG
            }

            // 3. EF.DG2 (ảnh chân dung JPEG / JP2)
            var dg2Bytes: ByteArray? = null
            var facePhotoBytes: ByteArray? = null
            var facePhotoMime: String? = null
            if (comTags.isEmpty() || comTags.contains(0x75)) {
                onProgress(0.58, "Đang đọc ảnh chân dung chip (EF.DG2)...", "DG2")
                try {
                    dg2Bytes = readRawFile(service, PassportService.EF_DG2)
                    if (dg2Bytes.isNotEmpty()) {
                        dataGroupsMap["DG2"] = base64Encoder(dg2Bytes)
                        dataGroupsRead.add("DG2")
                        val extracted = extractDg2Portrait(dg2Bytes)
                        facePhotoBytes = extracted?.first
                        facePhotoMime = extracted?.second
                    }
                } catch (e: CardServiceException) {
                    if (isConnectionOrTimeoutError(e)) throw e
                }
            }

            // 4. EF.DG13 (UTF-8 dữ liệu công dân C06 Việt Nam)
            var dg13Bytes: ByteArray? = null
            if (comTags.isEmpty() || comTags.contains(0x6D)) {
                onProgress(0.75, "Đang đọc dữ liệu chi tiết công dân (EF.DG13)...", "DG13")
                try {
                    dg13Bytes = readRawFile(service, PassportService.EF_DG13)
                    if (dg13Bytes.isNotEmpty()) {
                        dataGroupsMap["DG13"] = base64Encoder(dg13Bytes)
                        dataGroupsRead.add("DG13")
                    }
                } catch (e: CardServiceException) {
                    if (isConnectionOrTimeoutError(e)) throw e
                }
            }

            // 5. Best-effort EF.DG11 & EF.DG12
            var dg11Map: Map<String, Any?>? = null
            if (comTags.contains(0x6B)) {
                onProgress(0.82, "Đang đọc dữ liệu cư trú (EF.DG11)...", "DG11")
                try {
                    val dg11Bytes = readRawFile(service, PassportService.EF_DG11)
                    if (dg11Bytes.isNotEmpty()) {
                        dataGroupsMap["DG11"] = base64Encoder(dg11Bytes)
                        dataGroupsRead.add("DG11")
                        val dg11 = DG11File(ByteArrayInputStream(dg11Bytes))
                        dg11Map = mapOf(
                            "nameOfHolder" to dg11.nameOfHolder?.trim(),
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
                    }
                } catch (e: CardServiceException) {
                    if (isConnectionOrTimeoutError(e)) throw e
                } catch (_: Exception) {
                    // Best-effort
                }
            }

            var dg12Map: Map<String, Any?>? = null
            if (comTags.contains(0x6C)) {
                onProgress(0.86, "Đang đọc thông tin cấp thẻ (EF.DG12)...", "DG12")
                try {
                    val dg12Bytes = readRawFile(service, PassportService.EF_DG12)
                    if (dg12Bytes.isNotEmpty()) {
                        dataGroupsMap["DG12"] = base64Encoder(dg12Bytes)
                        dataGroupsRead.add("DG12")
                        val dg12 = DG12File(ByteArrayInputStream(dg12Bytes))
                        dg12Map = mapOf(
                            "issueDate" to dg12.dateOfIssue?.trim(),
                            "issuingAuthority" to dg12.issuingAuthority?.trim(),
                        )
                    }
                } catch (e: CardServiceException) {
                    if (isConnectionOrTimeoutError(e)) throw e
                } catch (_: Exception) {
                    // Best-effort
                }
            }

            // 6. Full EF.SOD cho Passive Authentication trên backend
            var sodBytes: ByteArray? = null
            if (request.includeSod) {
                onProgress(0.92, "Đang đọc chứng thư số EF.SOD cho Passive Authentication...", "SOD")
                try {
                    sodBytes = readRawFile(service, PassportService.EF_SOD)
                    if (sodBytes.isNotEmpty()) {
                        // Sanity parse để bảo đảm EF.SOD nguyên vẹn đường truyền
                        SODFile(ByteArrayInputStream(sodBytes))
                        dataGroupsRead.add("SOD")
                    }
                } catch (e: CardServiceException) {
                    if (isConnectionOrTimeoutError(e)) throw e
                } catch (_: Exception) {
                    // Giữ raw sodBytes nếu vẫn đọc được để backend kiểm định & báo lỗi chính xác
                }
            }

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
                "paEvidence" to paEvidence,
            )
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
        paceInfo: PACEInfo?,
        onProgress: (Double, String, String) -> Unit,
    ): String {
        val preferPace = request.authMode.equals("PACE", ignoreCase = true)
        val bacDoc = normalizeBacDocumentNumber(request.documentNumber)
        val dob = request.dateOfBirth?.trim()
        val exp = request.dateOfExpiry?.trim()
        val can = request.can?.trim()?.takeIf { Regex("^\\d{6}$").matches(it) }
        val fallbackCan = request.fallbackCan?.trim()?.takeIf { Regex("^\\d{6}$").matches(it) }
        val hasBacCreds = !bacDoc.isNullOrEmpty() &&
            !dob.isNullOrEmpty() && Regex("^\\d{6}$").matches(dob) &&
            !exp.isNullOrEmpty() && Regex("^\\d{6}$").matches(exp)

        if (preferPace) {
            if (can == null) {
                throw NfcChipException(
                    NfcChipException.CODE_AUTH_FAILED_CAN,
                    "Số CAN phải gồm đúng 6 chữ số",
                )
            }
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
                    if (hasBacCreds) {
                        onProgress(0.28, "PACE thất bại — chuyển sang BAC (MRZ)...", "AUTH")
                        service.sendSelectApplet(false)
                        return performBacWithExpiryFallbacks(service, bacDoc!!, dob!!, exp!!, request.fallbackExpiryDates)
                    }
                    throw NfcChipException(
                        NfcChipException.CODE_AUTH_FAILED_CAN,
                        "Không xác thực được CAN/PACE. Hãy kiểm tra 6 số CAN trên thẻ và thử lại.",
                        detail = e.toString(),
                        cause = e,
                    )
                }
            } else if (hasBacCreds) {
                onProgress(0.26, "Thẻ không dùng PACE — chuyển sang BAC (MRZ)...", "AUTH")
                service.sendSelectApplet(false)
                return performBacWithExpiryFallbacks(service, bacDoc!!, dob!!, exp!!, request.fallbackExpiryDates)
            } else {
                throw NfcChipException(
                    NfcChipException.CODE_UNSUPPORTED_CARD,
                    "Thẻ CCCD không quảng bá EF.CardAccess PACEInfo.",
                )
            }
        }

        // BAC primary path
        if (!hasBacCreds) {
            if (fallbackCan != null && paceInfo != null) {
                onProgress(0.24, "Đang thiết lập kênh bảo mật PACE (CAN)...", "AUTH")
                val paramSpec = PACEInfo.toParameterSpec(paceInfo.parameterId)
                service.doPACE(
                    PACEKeySpec.createCANKey(fallbackCan),
                    paceInfo.objectIdentifier,
                    paramSpec,
                    null,
                )
                service.sendSelectApplet(true)
                return "PACE (CAN)"
            }
            throw NfcChipException(
                NfcChipException.CODE_AUTH_FAILED_BAC,
                "Thiếu thông tin BAC hợp lệ (Số thẻ / Ngày sinh / Ngày hết hạn YYMMDD).",
            )
        }

        onProgress(0.24, "Đang thiết lập kênh bảo mật BAC (MRZ)...", "AUTH")
        service.sendSelectApplet(false)
        return try {
            performBacWithExpiryFallbacks(service, bacDoc!!, dob!!, exp!!, request.fallbackExpiryDates)
        } catch (bacEx: NfcChipException) {
            if (bacEx.errorCode == NfcChipException.CODE_TAG_LOST ||
                bacEx.errorCode == NfcChipException.CODE_TIMEOUT
            ) {
                throw bacEx
            }
            if (fallbackCan != null && paceInfo != null) {
                onProgress(0.28, "BAC từ chối — tự động chuyển sang PACE (CAN)...", "AUTH")
                try {
                    try {
                        service.sendSelectMF()
                    } catch (_: Exception) {
                    }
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

    private fun readRawFile(service: PassportService, fid: Short): ByteArray {
        val stream = service.getInputStream(fid, PassportService.DEFAULT_MAX_BLOCKSIZE)
        stream.use { input ->
            val out = ByteArrayOutputStream()
            val buf = ByteArray(1024)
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
