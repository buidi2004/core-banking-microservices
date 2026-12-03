import Flutter
import Foundation

#if canImport(CoreNFC)
import CoreNFC
#endif

/// Native CoreNFC ICAO 9303 CCCD reader matching the Android [CccdJmrtdSession] schema.
///
/// Supports EF.CardAccess, PACE (CAN) / BAC (MRZ) with automatic fallback,
/// raw BER-TLV EF.DG1, EF.COM, EF.DG2 (JPEG/JP2), EF.DG13 (UTF-8),
/// best-effort EF.DG11 / EF.DG12, and full EF.SOD for backend Passive Authentication.
///
/// Note (macOS Gate): compiles against CoreNFC + OpenSSL-Universal on macOS/Xcode.
final class CoreNfcPassportReader: NSObject {

    private let stateLock = NSLock()
    private var onProgress: ((Double, String, String) -> Void)?
    private var completion: ((Result<[String: Any?], NfcChipFailure>) -> Void)?
    private var requestParams: ReadParams?
    private var timeoutWorkItem: DispatchWorkItem?

    #if canImport(CoreNFC)
    private var session: NFCTagReaderSession?
    #endif

    struct ReadParams {
        let authMode: String
        let documentNumber: String?
        let dateOfBirth: String?
        let dateOfExpiry: String?
        let can: String?
        let fallbackCan: String?
        let fallbackExpiryDates: [String]
        let includeSod: Bool
        let timeoutMs: Int
    }

    struct NfcChipFailure: Error {
        let code: String
        let message: String
        let detail: String?
    }

    static var isNfcAvailable: Bool {
        #if canImport(CoreNFC)
        if #available(iOS 13.0, *) {
            return NFCTagReaderSession.readingAvailable
        }
        return false
        #else
        return false
        #endif
    }

    func start(
        params: ReadParams,
        onProgress: @escaping (Double, String, String) -> Void,
        completion: @escaping (Result<[String: Any?], NfcChipFailure>) -> Void
    ) {
        cancelPreviousSessionOnly()

        stateLock.lock()
        self.requestParams = params
        self.onProgress = onProgress
        self.completion = completion
        stateLock.unlock()

        #if canImport(CoreNFC)
        guard #available(iOS 13.0, *), NFCTagReaderSession.readingAvailable else {
            finish(.failure(NfcChipFailure(
                code: "NFC_UNAVAILABLE",
                message: "Thiết bị iPhone không hỗ trợ CoreNFC hoặc đã tắt NFC.",
                detail: nil
            )))
            return
        }

        emitProgress(0.05, "Đang chờ áp thẻ CCCD vào đỉnh mặt lưng iPhone...", "WAITING")
        let readerSession = NFCTagReaderSession(
            pollingOption: [.iso14443],
            delegate: self,
            queue: DispatchQueue(label: "com.senhong.ekyc.corenfc", qos: .userInitiated)
        )
        readerSession?.alertMessage = "Đưa đỉnh iPhone áp sát mặt sau thẻ CCCD gắn chip và giữ yên..."
        stateLock.lock()
        self.session = readerSession
        let timeoutMs = max(3_000, min(60_000, params.timeoutMs))
        let work = DispatchWorkItem { [weak self, weak readerSession] in
            guard let self = self else { return }
            self.stateLock.lock()
            let matchesCurrent = (self.session === readerSession)
            if matchesCurrent {
                self.session = nil
            }
            self.stateLock.unlock()
            guard matchesCurrent else { return }
            readerSession?.invalidate(errorMessage: "Hết thời gian chờ thẻ CCCD.")
            self.finish(.failure(NfcChipFailure(
                code: "TIMEOUT",
                message: "Hết thời gian chờ kết nối thẻ CCCD. Vui lòng áp thẻ sát đỉnh iPhone và thử lại.",
                detail: nil
            )))
        }
        self.timeoutWorkItem = work
        stateLock.unlock()

        DispatchQueue.global(qos: .userInitiated).asyncAfter(
            deadline: .now() + .milliseconds(timeoutMs),
            execute: work
        )
        readerSession?.begin()
        #else
        finish(.failure(NfcChipFailure(
            code: "NFC_UNAVAILABLE",
            message: "CoreNFC không khả dụng trên nền tảng này.",
            detail: nil
        )))
        #endif
    }

    func cancel() {
        cancelPreviousSessionOnly()
        finish(.failure(NfcChipFailure(
            code: "CANCELLED",
            message: "Phiên đọc NFC đã bị hủy.",
            detail: nil
        )))
    }

    private func cancelPreviousSessionOnly() {
        stateLock.lock()
        timeoutWorkItem?.cancel()
        timeoutWorkItem = nil
        #if canImport(CoreNFC)
        let oldSession = session
        session = nil
        #endif
        stateLock.unlock()
        #if canImport(CoreNFC)
        oldSession?.invalidate()
        #endif
    }

    private func finish(_ result: Result<[String: Any?], NfcChipFailure>, forSession targetSession: AnyObject? = nil) {
        stateLock.lock()
        if let target = targetSession, let current = session as AnyObject?, target !== current {
            stateLock.unlock()
            return
        }
        timeoutWorkItem?.cancel()
        timeoutWorkItem = nil
        #if canImport(CoreNFC)
        session = nil
        #endif
        guard let cb = completion else {
            stateLock.unlock()
            return
        }
        completion = nil
        onProgress = nil
        stateLock.unlock()
        DispatchQueue.main.async {
            cb(result)
        }
    }

    private func emitProgress(_ value: Double, _ message: String, _ stage: String) {
        stateLock.lock()
        let cb = onProgress
        stateLock.unlock()
        DispatchQueue.main.async {
            cb?(value, message, stage)
        }
    }
}

#if canImport(CoreNFC)
@available(iOS 13.0, *)
extension CoreNfcPassportReader: NFCTagReaderSessionDelegate {
    func tagReaderSessionDidBecomeActive(_ session: NFCTagReaderSession) {
        emitProgress(0.08, "Đã bật sóng CoreNFC — áp sát thẻ CCCD vào đỉnh iPhone...", "WAITING")
    }

    func tagReaderSession(_ session: NFCTagReaderSession, didInvalidateWithError error: Error) {
        stateLock.lock()
        let isCurrent = (self.session === session)
        stateLock.unlock()
        guard isCurrent else { return }

        let nsErr = error as NSError
        if nsErr.domain == NFCErrorDomain &&
            nsErr.code == NFCReaderError.readerSessionInvalidationErrorUserCanceled.rawValue {
            finish(.failure(NfcChipFailure(
                code: "CANCELLED",
                message: "Bạn đã hủy quét thẻ NFC.",
                detail: error.localizedDescription
            )), forSession: session)
            return
        }
        finish(.failure(NfcChipFailure(
            code: "READ_FAILED",
            message: "Phiên NFC đã đóng: \(error.localizedDescription)",
            detail: error.localizedDescription
        )), forSession: session)
    }

    func tagReaderSession(_ session: NFCTagReaderSession, didDetect tags: [NFCTag]) {
        stateLock.lock()
        let isCurrent = (self.session === session)
        stateLock.unlock()
        guard isCurrent else { return }

        guard let first = tags.first else { return }
        guard case let .iso7816(isoTag) = first else {
            session.invalidate(errorMessage: "Thẻ không phải thẻ CCCD chuẩn ISO 7816.")
            finish(.failure(NfcChipFailure(
                code: "NOT_ISODEP",
                message: "Thẻ không phải thẻ CCCD gắn chip (ISO 7816).",
                detail: nil
            )), forSession: session)
            return
        }

        emitProgress(0.15, "Đã nhận chip CCCD — giữ yên vị trí thẻ...", "TAG_DETECTED")
        session.alertMessage = "Đang đọc chip CCCD... Vui lòng giữ yên thẻ!"

        session.connect(to: first) { [weak self] error in
            guard let self = self else { return }
            self.stateLock.lock()
            let params = self.requestParams
            let stillCurrent = (self.session === session)
            self.stateLock.unlock()
            guard stillCurrent, let params = params else { return }
            if let error = error {
                session.invalidate(errorMessage: "Mất kết nối với thẻ CCCD.")
                self.finish(.failure(NfcChipFailure(
                    code: "TAG_LOST",
                    message: "Kết nối với thẻ bị ngắt. Hãy đặt lại thẻ sát đỉnh iPhone.",
                    detail: error.localizedDescription
                )), forSession: session)
                return
            }

            Task {
                do {
                    let payload = try await self.executeReadPipeline(
                        isoTag: isoTag,
                        session: session,
                        params: params
                    )
                    session.alertMessage = "Đọc chip CCCD thành công!"
                    session.invalidate()
                    self.finish(.success(payload), forSession: session)
                } catch let failure as NfcChipFailure {
                    session.invalidate(errorMessage: failure.message)
                    self.finish(.failure(failure), forSession: session)
                } catch {
                    session.invalidate(errorMessage: "Lỗi đọc chip CCCD.")
                    self.finish(.failure(NfcChipFailure(
                        code: "READ_FAILED",
                        message: error.localizedDescription,
                        detail: "\(error)"
                    )), forSession: session)
                }
            }
        }
    }

    private func executeReadPipeline(
        isoTag: NFCISO7816Tag,
        session: NFCTagReaderSession,
        params: ReadParams
    ) async throws -> [String: Any?] {
        let sessionStartNs = DispatchTime.now().uptimeNanoseconds
        let transport = Iso7816CoreNfcTransport(tag: isoTag)
        let preferPace = params.authMode.uppercased() == "PACE"
        let hasBacCreds = (params.documentNumber?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false) &&
            (params.dateOfBirth?.trimmingCharacters(in: .whitespacesAndNewlines).count == 6) &&
            (params.dateOfExpiry?.trimmingCharacters(in: .whitespacesAndNewlines).count == 6)

        var cardAccessPresent = false
        var paceParams: PaceOidAndParam? = nil
        var cardAccessChecked = false

        func resolvePaceInfo() async -> PaceOidAndParam? {
            if !cardAccessChecked {
                cardAccessChecked = true
                emitProgress(0.20, "Đang đọc EF.CardAccess từ chip...", "CARD_ACCESS")
                let cardAccessBytes = try? await transport.readElementaryFile(fid: [0x01, 0x1C], sfi: 28, sm: nil)
                cardAccessPresent = (cardAccessBytes?.isEmpty == false)
                paceParams = cardAccessBytes.flatMap { parseFirstPaceOidAndParam($0) }
            }
            return paceParams
        }

        if preferPace || !hasBacCreds {
            _ = await resolvePaceInfo()
        }

        var sm: SecureMessagingContext? = nil
        var authMethod = "BAC (MRZ)"

        if preferPace {
            guard let can = params.can?.trimmingCharacters(in: .whitespacesAndNewlines),
                  can.count == 6, can.allSatisfy(\.isNumber) else {
                throw NfcChipFailure(code: "AUTH_FAILED_CAN", message: "Số CAN phải gồm đúng 6 chữ số", detail: nil)
            }
            if let pace = await resolvePaceInfo() {
                emitProgress(0.26, "Đang thiết lập kênh bảo mật PACE (CAN)...", "AUTH")
                do {
                    sm = try await performPaceCan(transport: transport, can: can, paceInfo: pace)
                    try await selectMrtdApplet(transport: transport, sm: sm)
                    authMethod = "PACE (CAN)"
                } catch {
                    if let bac = try await tryBacFallbackIfAvailable(transport: transport, params: params) {
                        sm = bac
                        authMethod = "BAC (MRZ)"
                    } else {
                        throw NfcChipFailure(
                            code: "AUTH_FAILED_CAN",
                            message: "Không xác thực được CAN/PACE. Hãy kiểm tra 6 số CAN trên thẻ.",
                            detail: "\(error)"
                        )
                    }
                }
            } else if let bac = try await tryBacFallbackIfAvailable(transport: transport, params: params) {
                sm = bac
                authMethod = "BAC (MRZ)"
            } else {
                throw NfcChipFailure(code: "UNSUPPORTED_CARD", message: "Thẻ không hỗ trợ PACE.", detail: nil)
            }
        } else {
            try await selectMrtdApplet(transport: transport, sm: nil)
            emitProgress(0.26, "Đang thiết lập kênh bảo mật BAC (MRZ)...", "AUTH")
            if let bac = try await tryBacOnly(transport: transport, params: params) {
                sm = bac
                authMethod = "BAC (MRZ)"
            } else {
                try? await selectMasterFile(transport: transport)
                let resolvedPace = await resolvePaceInfo()
                if let fbCan = params.fallbackCan?.trimmingCharacters(in: .whitespacesAndNewlines),
                   fbCan.count == 6,
                   let pace = resolvedPace {
                    emitProgress(0.30, "BAC từ chối — chuyển sang PACE (CAN)...", "AUTH")
                    do {
                        sm = try await performPaceCan(transport: transport, can: fbCan, paceInfo: pace)
                        try await selectMrtdApplet(transport: transport, sm: sm)
                        authMethod = "PACE (CAN)"
                    } catch let failure as NfcChipFailure {
                        if failure.code == "TAG_LOST" || failure.code == "TIMEOUT" || failure.code == "CANCELLED" {
                            throw failure
                        }
                        throw NfcChipFailure(
                            code: "AUTH_FAILED_CAN",
                            message: "BAC từ chối và xác thực PACE (CAN dự phòng) cũng thất bại.",
                            detail: failure.detail ?? failure.message
                        )
                    } catch {
                        throw NfcChipFailure(
                            code: "AUTH_FAILED_CAN",
                            message: "BAC từ chối và xác thực PACE (CAN dự phòng) cũng thất bại.",
                            detail: "\(error)"
                        )
                    }
                } else if resolvedPace != nil {
                    throw NfcChipFailure(
                        code: "PACE_REQUIRED",
                        message: "Thẻ yêu cầu xác thực PACE — cần nhập 6 số CAN in trên thẻ.",
                        detail: nil
                    )
                } else {
                    throw NfcChipFailure(
                        code: "AUTH_FAILED_BAC",
                        message: "Thông tin mở khóa chip (CCCD, Ngày sinh, Hạn thẻ) chưa khớp.",
                        detail: nil
                    )
                }
            }
        }

        var dataGroups: [String: String] = [:]
        var dataGroupsRead: [String] = []

        emitProgress(0.32, "Đang đọc dữ liệu nhân thân (EF.DG1)...", "DG1")
        let dg1Bytes = try await transport.readElementaryFile(fid: [0x01, 0x01], sfi: 1, sm: sm)
        guard !dg1Bytes.isEmpty else {
            throw NfcChipFailure(code: "READ_FAILED", message: "Không đọc được dữ liệu nhân thân EF.DG1 từ chip.", detail: nil)
        }

        emitProgress(0.42, "Đang tải ảnh chân dung chip (EF.DG2)...", "DG2")
        var lastDg2Bucket = -1
        let dg2Bytes = try? await transport.readElementaryFile(fid: [0x01, 0x02], sfi: 2, sm: sm) { bytesRead, totalExpected in
            guard totalExpected > 0 else { return }
            let frac = min(1.0, max(0.0, Double(bytesRead) / Double(totalExpected)))
            let bucket = Int(frac * 8.0)
            if bucket > lastDg2Bucket && frac < 1.0 {
                lastDg2Bucket = bucket
                self.emitProgress(
                    0.42 + (0.40 * frac),
                    "Đang tải ảnh chân dung chip (\(Int(frac * 100))%)...",
                    "DG2"
                )
            }
        }

        emitProgress(0.84, "Đang đọc thông tin cư trú & chi tiết (EF.DG13)...", "DG13")
        let dg13Bytes = try? await transport.readElementaryFile(fid: [0x01, 0x0D], sfi: 13, sm: sm)

        var comBytes: Data? = nil
        var dg11Bytes: Data? = nil
        var dg12Bytes: Data? = nil
        if dg13Bytes == nil || dg13Bytes?.isEmpty == true {
            comBytes = try? await transport.readElementaryFile(fid: [0x01, 0x1E], sfi: 30, sm: sm)
            let comTags = comBytes.map(parseComTagList) ?? []
            if comTags.isEmpty || comTags.contains(0x6B) {
                dg11Bytes = try? await transport.readElementaryFile(fid: [0x01, 0x0B], sfi: 11, sm: sm)
            }
            if comTags.isEmpty || comTags.contains(0x6C) {
                dg12Bytes = try? await transport.readElementaryFile(fid: [0x01, 0x0C], sfi: 12, sm: sm)
            }
        }

        var sodBytes: Data? = nil
        if params.includeSod {
            emitProgress(0.92, "Đang đọc chữ ký số xác thực EF.SOD...", "SOD")
            if let bytes = try? await transport.readElementaryFile(fid: [0x01, 0x1D], sfi: 29, sm: sm), !bytes.isEmpty {
                sodBytes = bytes
                dataGroupsRead.append("SOD")
            }
        }

        // Giải phóng CoreNFC sheet & RF ngay lập tức trước khi Base64 + giải mã ảnh chân dung
        emitProgress(0.97, "Đã đọc xong chip — đang hoàn tất dữ liệu...", "PROCESSING")
        session.alertMessage = "Đọc chip CCCD thành công!"
        session.invalidate()

        dataGroups["DG1"] = dg1Bytes.base64EncodedString()
        dataGroupsRead.append("DG1")
        let parsedMrz = parseDg1Mrz(dg1Bytes)

        var facePhotoBytes: Data? = nil
        var facePhotoMime: String? = nil
        if let dg2 = dg2Bytes, !dg2.isEmpty {
            dataGroups["DG2"] = dg2.base64EncodedString()
            dataGroupsRead.append("DG2")
            let extracted = extractPortraitFromDg2(dg2)
            facePhotoBytes = extracted?.0
            facePhotoMime = extracted?.1
        }
        if let dg13 = dg13Bytes, !dg13.isEmpty {
            dataGroups["DG13"] = dg13.base64EncodedString()
            dataGroupsRead.append("DG13")
        }
        if let dg11 = dg11Bytes, !dg11.isEmpty {
            dataGroups["DG11"] = dg11.base64EncodedString()
            dataGroupsRead.append("DG11")
        }
        if let dg12 = dg12Bytes, !dg12.isEmpty {
            dataGroups["DG12"] = dg12.base64EncodedString()
            dataGroupsRead.append("DG12")
        }

        let totalMs = Int((DispatchTime.now().uptimeNanoseconds - sessionStartNs) / 1_000_000)
        emitProgress(1.0, "Đọc chip thành công", "DONE")

        var paEvidence: [String: Any?] = [
            "format": "ICAO_9303_PA_V1",
            "authMethod": authMethod,
            "cardAccessPresent": cardAccessPresent,
            "dataGroups": dataGroups,
        ]
        if let sod = sodBytes {
            paEvidence["sodBytes"] = sod.base64EncodedString()
        }
        if let com = comBytes, !com.isEmpty {
            paEvidence["comBytes"] = com.base64EncodedString()
        }

        return [
            "authMethod": authMethod,
            "dataGroupsRead": dataGroupsRead,
            "dg1Present": true,
            "dg2Present": facePhotoBytes != nil,
            "dg11Present": dataGroups["DG11"] != nil,
            "dg12Present": dataGroups["DG12"] != nil,
            "dg13Present": dg13Bytes != nil,
            "sodPresent": sodBytes != nil,
            "mrzDocumentNumber": parsedMrz.documentNumber,
            "cccdNumber": parsedMrz.cccd12,
            "fullName": parsedMrz.fullName,
            "dateOfBirth": parsedMrz.dateOfBirth,
            "expiryDate": parsedMrz.expiryDate,
            "gender": parsedMrz.gender,
            "nationality": parsedMrz.nationality,
            "mrzRawLines": parsedMrz.mrzLines,
            "facePhotoBytes": facePhotoBytes.map { FlutterStandardTypedData(bytes: $0) },
            "facePhotoMime": facePhotoMime,
            "dg11": nil,
            "dg12": nil,
            "dg13Bytes": dg13Bytes.map { FlutterStandardTypedData(bytes: $0) },
            "paEvidence": paEvidence,
            "readDurationMs": totalMs,
        ]
    }

    // MARK: - ISO 7816 / BAC / PACE Transport Helpers

    private struct PaceOidAndParam {
        let oidBytes: Data
        let paramId: Int
        let cipher: OpenSslCryptoBridge.CipherKind
    }

    private final class SecureMessagingContext {
        let cipher: OpenSslCryptoBridge.CipherKind
        let ksEnc: Data
        let ksMac: Data
        var ssc: UInt64

        init(cipher: OpenSslCryptoBridge.CipherKind, ksEnc: Data, ksMac: Data, ssc: UInt64) {
            self.cipher = cipher
            self.ksEnc = ksEnc
            self.ksMac = ksMac
            self.ssc = ssc
        }

        func wrap(cla: UInt8, ins: UInt8, p1: UInt8, p2: UInt8, data: Data?, le: UInt8?) throws -> NFCISO7816APDU {
            ssc &+= 1
            let sscBytes = sscData(ssc, blockSize: cipher.blockSize)
            let maskedCla = cla | 0x0C
            let cmdHeader = OpenSslCryptoBridge.padIso9797Method2(Data([maskedCla, ins, p1, p2]), blockSize: cipher.blockSize)

            var macInput = Data(sscBytes)
            macInput.append(cmdHeader)

            var do87 = Data()
            if let data = data, !data.isEmpty {
                let padded = OpenSslCryptoBridge.padIso9797Method2(data, blockSize: cipher.blockSize)
                let enc: Data
                switch cipher {
                case .desEde:
                    enc = try OpenSslCryptoBridge.encrypt3DesCbc(key16: ksEnc, plaintext: padded)
                case .aes128, .aes192, .aes256:
                    let iv = try OpenSslCryptoBridge.encryptAesCbc(key: ksEnc, iv: Data(repeating: 0, count: 16), plaintext: sscBytes)
                    enc = try OpenSslCryptoBridge.encryptAesCbc(key: ksEnc, iv: iv, plaintext: padded)
                }
                var inner = Data([0x01])
                inner.append(enc)
                do87 = CoreNfcPassportReader.buildTlvStatic(tag: 0x87, value: inner)
                macInput.append(do87)
            }

            var do97 = Data()
            if let le = le {
                do97 = Data([0x97, 0x01, le])
                macInput.append(do97)
            }

            let mac: Data
            switch cipher {
            case .desEde:
                mac = try OpenSslCryptoBridge.retailMacDes(key16: ksMac, message: macInput)
            case .aes128, .aes192, .aes256:
                mac = try OpenSslCryptoBridge.aesCmac(key: ksMac, message: macInput, outputLength: 8)
            }
            let do8E = CoreNfcPassportReader.buildTlvStatic(tag: 0x8E, value: mac)

            var body = Data()
            body.append(do87)
            body.append(do97)
            body.append(do8E)
            return NFCISO7816APDU(instructionClass: maskedCla, instructionCode: ins, p1Parameter: p1, p2Parameter: p2, data: body, expectedResponseLength: 256)
        }

        func unwrap(response: Data) throws -> Data {
            ssc &+= 1
            let sscBytes = sscData(ssc, blockSize: cipher.blockSize)
            let tlvs = CoreNfcPassportReader.parseTopLevelTlvsStatic(response)
            let encNode = tlvs.first(where: { $0.tag == 0x87 })
            guard let swNode = tlvs.first(where: { $0.tag == 0x99 }), swNode.value.count >= 2 else {
                throw NfcChipFailure(
                    code: "INTEGRITY_FAILURE",
                    message: "Phản hồi Secure Messaging thiếu DO 0x99 (Status Word).",
                    detail: nil
                )
            }
            guard let macNode = tlvs.first(where: { $0.tag == 0x8E }), !macNode.value.isEmpty else {
                throw NfcChipFailure(
                    code: "INTEGRITY_FAILURE",
                    message: "Phản hồi Secure Messaging thiếu DO 0x8E (Response MAC).",
                    detail: nil
                )
            }

            // Xác minh Response MAC theo chuẩn ICAO 9303: MAC(SSC || [DO87] || DO99)
            var macInput = Data(sscBytes)
            if let encRaw = encNode?.raw {
                macInput.append(encRaw)
            }
            macInput.append(swNode.raw)
            let expectedMac: Data
            switch cipher {
            case .desEde:
                expectedMac = try OpenSslCryptoBridge.retailMacDes(key16: ksMac, message: macInput)
            case .aes128, .aes192, .aes256:
                expectedMac = try OpenSslCryptoBridge.aesCmac(key: ksMac, message: macInput, outputLength: 8)
            }
            guard expectedMac == macNode.value else {
                throw NfcChipFailure(
                    code: "INTEGRITY_FAILURE",
                    message: "Response MAC Secure Messaging không khớp — phiên đọc chip không toàn vẹn.",
                    detail: nil
                )
            }

            let sw1 = swNode.value[0]
            let sw2 = swNode.value[1]
            let swOk = (sw1 == 0x90) || (sw1 == 0x62 && sw2 == 0x82)
            if !swOk {
                let swHex = String(format: "%02X%02X", sw1, sw2)
                throw NfcChipFailure(
                    code: (sw1 == 0x69 && (sw2 == 0x82 || sw2 == 0x88)) ? "INTEGRITY_FAILURE" : "READ_FAILED",
                    message: "Chip trả mã lỗi dưới Secure Messaging: SW=\(swHex)",
                    detail: swHex
                )
            }

            guard let enc = encNode, enc.value.count > 1 else {
                return Data()
            }
            let encryptedPayload = enc.value.dropFirst()
            let decrypted: Data
            switch cipher {
            case .desEde:
                decrypted = try OpenSslCryptoBridge.decrypt3DesCbc(key16: ksEnc, ciphertext: Data(encryptedPayload))
            case .aes128, .aes192, .aes256:
                let iv = try OpenSslCryptoBridge.encryptAesCbc(key: ksEnc, iv: Data(repeating: 0, count: 16), plaintext: sscBytes)
                decrypted = try OpenSslCryptoBridge.decryptAesCbc(key: ksEnc, iv: iv, ciphertext: Data(encryptedPayload))
            }
            return try OpenSslCryptoBridge.unpadIso9797Method2(decrypted)
        }

        private func sscData(_ val: UInt64, blockSize: Int) -> Data {
            var out = Data(repeating: 0, count: blockSize)
            var big = val.bigEndian
            withUnsafeBytes(of: &big) { src in
                out.replaceSubrange((blockSize - 8)..<blockSize, with: src)
            }
            return out
        }
    }

    private final class Iso7816CoreNfcTransport {
        let tag: NFCISO7816Tag
        init(tag: NFCISO7816Tag) { self.tag = tag }

        func transceive(apdu: NFCISO7816APDU) async throws -> (data: Data, sw1: UInt8, sw2: UInt8) {
            try await withCheckedThrowingContinuation { cont in
                tag.sendCommand(apdu: apdu) { data, sw1, sw2, err in
                    if let err = err {
                        cont.resume(throwing: err)
                    } else {
                        cont.resume(returning: (data, sw1, sw2))
                    }
                }
            }
        }

        func readElementaryFile(
            fid: [UInt8],
            sfi: UInt8? = nil,
            sm: SecureMessagingContext?,
            onChunkProgress: ((Int, Int) -> Void)? = nil
        ) async throws -> Data {
            let maxChunk = (sm?.cipher == .desEde) ? 231 : (sm != nil ? 223 : 256)
            var out = Data()
            var usedSfi = false

            if let sfiVal = sfi, sfiVal >= 1, sfiVal <= 30 {
                do {
                    let firstChunk = try await readBinarySfi(sfi: sfiVal, length: maxChunk, sm: sm)
                    if !firstChunk.isEmpty {
                        out = firstChunk
                        usedSfi = true
                    }
                } catch let failure as NfcChipFailure where failure.code == "READ_FAILED" {
                    // Only fall back on clean card SW rejection (e.g., SFI unsupported); never swallow INTEGRITY_FAILURE or TAG_LOST.
                }
            }

            if !usedSfi {
                try await selectElementaryFile(fid: fid, sm: sm)
                out = try await readBinary(offset: 0, length: maxChunk, sm: sm)
            }

            let totalLen = CoreNfcPassportReader.parseBerTlvTotalLengthStatic(out)
            onChunkProgress?(min(totalLen, out.count), totalLen)
            out.reserveCapacity(totalLen)
            var selectedFallback = !usedSfi
            while out.count < totalLen && out.count <= 32767 {
                let remaining = totalLen - out.count
                let toRead = min(maxChunk, remaining)
                do {
                    let chunk = try await readBinary(offset: out.count, length: toRead, sm: sm)
                    if chunk.isEmpty { break }
                    out.append(chunk)
                    onChunkProgress?(min(totalLen, out.count), totalLen)
                } catch let failure as NfcChipFailure where failure.code == "READ_FAILED" {
                    if !selectedFallback {
                        try await selectElementaryFile(fid: fid, sm: sm)
                        selectedFallback = true
                        let retryChunk = try await readBinary(offset: out.count, length: toRead, sm: sm)
                        if retryChunk.isEmpty { break }
                        out.append(retryChunk)
                        onChunkProgress?(min(totalLen, out.count), totalLen)
                    } else {
                        throw failure
                    }
                }
            }
            return out.prefix(totalLen)
        }

        private func selectElementaryFile(fid: [UInt8], sm: SecureMessagingContext?) async throws {
            let selApdu: NFCISO7816APDU
            if let ctx = sm {
                selApdu = try ctx.wrap(cla: 0x00, ins: 0xA4, p1: 0x02, p2: 0x0C, data: Data(fid), le: nil)
            } else {
                selApdu = NFCISO7816APDU(instructionClass: 0x00, instructionCode: 0xA4, p1Parameter: 0x02, p2Parameter: 0x0C, data: Data(fid), expectedResponseLength: -1)
            }
            let selRes = try await transceive(apdu: selApdu)
            if let ctx = sm {
                _ = try ctx.unwrap(response: selRes.data)
            } else if selRes.sw1 != 0x90 {
                throw NfcChipFailure(code: "READ_FAILED", message: "SELECT FILE failed SW=\(String(format: "%02X%02X", selRes.sw1, selRes.sw2))", detail: nil)
            }
        }

        private func readBinarySfi(sfi: UInt8, length: Int, sm: SecureMessagingContext?) async throws -> Data {
            let p1 = UInt8(0x80 | (sfi & 0x1F))
            let le = UInt8(min(255, max(1, length)))
            if let ctx = sm {
                let apdu = try ctx.wrap(cla: 0x00, ins: 0xB0, p1: p1, p2: 0x00, data: nil, le: le)
                let res = try await transceive(apdu: apdu)
                return try ctx.unwrap(response: res.data)
            } else {
                let apdu = NFCISO7816APDU(instructionClass: 0x00, instructionCode: 0xB0, p1Parameter: p1, p2Parameter: 0x00, data: Data(), expectedResponseLength: length)
                let res = try await transceive(apdu: apdu)
                guard res.sw1 == 0x90 || (res.sw1 == 0x62 && res.sw2 == 0x82) else {
                    throw NfcChipFailure(
                        code: "READ_FAILED",
                        message: "READ BINARY SFI failed SW=\(String(format: "%02X%02X", res.sw1, res.sw2))",
                        detail: nil
                    )
                }
                return res.data
            }
        }

        private func readBinary(offset: Int, length: Int, sm: SecureMessagingContext?) async throws -> Data {
            let p1 = UInt8((offset >> 8) & 0x7F)
            let p2 = UInt8(offset & 0xFF)
            let le = UInt8(min(255, max(1, length)))
            if let ctx = sm {
                let apdu = try ctx.wrap(cla: 0x00, ins: 0xB0, p1: p1, p2: p2, data: nil, le: le)
                let res = try await transceive(apdu: apdu)
                return try ctx.unwrap(response: res.data)
            } else {
                let apdu = NFCISO7816APDU(instructionClass: 0x00, instructionCode: 0xB0, p1Parameter: p1, p2Parameter: p2, data: Data(), expectedResponseLength: length)
                let res = try await transceive(apdu: apdu)
                guard res.sw1 == 0x90 || (res.sw1 == 0x62 && res.sw2 == 0x82) else {
                    throw NfcChipFailure(
                        code: "READ_FAILED",
                        message: "READ BINARY failed SW=\(String(format: "%02X%02X", res.sw1, res.sw2))",
                        detail: nil
                    )
                }
                return res.data
            }
        }
    }

    private func selectMasterFile(transport: Iso7816CoreNfcTransport) async throws {
        let apdu = NFCISO7816APDU(instructionClass: 0x00, instructionCode: 0xA4, p1Parameter: 0x00, p2Parameter: 0x0C, data: Data([0x3F, 0x00]), expectedResponseLength: -1)
        _ = try await transport.transceive(apdu: apdu)
    }

    private func selectMrtdApplet(transport: Iso7816CoreNfcTransport, sm: SecureMessagingContext?) async throws {
        let aid = Data([0xA0, 0x00, 0x00, 0x02, 0x47, 0x10, 0x01])
        if let ctx = sm {
            let apdu = try ctx.wrap(cla: 0x00, ins: 0xA4, p1: 0x04, p2: 0x0C, data: aid, le: nil)
            let res = try await transport.transceive(apdu: apdu)
            _ = try ctx.unwrap(response: res.data)
        } else {
            let apdu = NFCISO7816APDU(instructionClass: 0x00, instructionCode: 0xA4, p1Parameter: 0x04, p2Parameter: 0x0C, data: aid, expectedResponseLength: -1)
            let res = try await transport.transceive(apdu: apdu)
            guard res.sw1 == 0x90 else {
                throw NfcChipFailure(code: "UNSUPPORTED_CARD", message: "Không tìm thấy ứng dụng ePassport/CCCD trên thẻ.", detail: nil)
            }
        }
    }

    private func tryBacFallbackIfAvailable(transport: Iso7816CoreNfcTransport, params: ReadParams) async throws -> SecureMessagingContext? {
        guard let doc = params.documentNumber, !doc.isEmpty,
              let dob = params.dateOfBirth, dob.count == 6,
              let exp = params.dateOfExpiry, exp.count == 6 else {
            return nil
        }
        try await selectMrtdApplet(transport: transport, sm: nil)
        return try await tryBacOnly(transport: transport, params: params)
    }

    private func tryBacOnly(transport: Iso7816CoreNfcTransport, params: ReadParams) async throws -> SecureMessagingContext? {
        guard let rawDocInput = params.documentNumber?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
              !rawDocInput.isEmpty,
              let dob = params.dateOfBirth?.trimmingCharacters(in: .whitespacesAndNewlines), dob.count == 6,
              let primaryExp = params.dateOfBirth?.count == 6 ? params.dateOfExpiry?.trimmingCharacters(in: .whitespacesAndNewlines) : nil,
              let validExp = primaryExp, validExp.count == 6 else {
            return nil
        }
        let bacDoc: String
        if rawDocInput.count == 12 {
            bacDoc = String(rawDocInput.suffix(9))
        } else if rawDocInput.count < 9 {
            bacDoc = rawDocInput.padding(toLength: 9, withPad: "<", startingAt: 0)
        } else {
            bacDoc = rawDocInput
        }
        var expCandidates = [validExp]
        for fb in params.fallbackExpiryDates where fb.count == 6 && !expCandidates.contains(fb) {
            expCandidates.append(fb)
        }

        for exp in expCandidates {
            do {
                return try await performBac(transport: transport, doc9: bacDoc, dob: dob, exp: exp)
            } catch let failure as NfcChipFailure where failure.code == "AUTH_FAILED_BAC" {
                continue
            }
        }
        return nil
    }

    private func performBac(transport: Iso7816CoreNfcTransport, doc9: String, dob: String, exp: String) async throws -> SecureMessagingContext {
        let mrzInfo = "\(doc9)\(mrzCheckDigit(doc9))\(dob)\(mrzCheckDigit(dob))\(exp)\(mrzCheckDigit(exp))"
        let kSeed = OpenSslCryptoBridge.sha1(Data(mrzInfo.utf8)).prefix(16)
        let kEnc = OpenSslCryptoBridge.deriveKey(keySeed: kSeed, cipher: .desEde, mode: 1)
        let kMac = OpenSslCryptoBridge.deriveKey(keySeed: kSeed, cipher: .desEde, mode: 2)

        let getChallenge = NFCISO7816APDU(instructionClass: 0x00, instructionCode: 0x84, p1Parameter: 0x00, p2Parameter: 0x00, data: Data(), expectedResponseLength: 8)
        let challengeRes = try await transport.transceive(apdu: getChallenge)
        guard challengeRes.sw1 == 0x90, challengeRes.data.count == 8 else {
            throw NfcChipFailure(code: "AUTH_FAILED_BAC", message: "GET CHALLENGE thất bại.", detail: nil)
        }
        let rndIc = challengeRes.data
        let rndIfd = randomBytes(8)
        let kIfd = randomBytes(16)
        var s = Data(rndIfd)
        s.append(rndIc)
        s.append(kIfd)

        let eIfd = try OpenSslCryptoBridge.encrypt3DesCbc(key16: kEnc, plaintext: s)
        let mIfd = try OpenSslCryptoBridge.retailMacDes(key16: kMac, message: eIfd)
        var cmdData = Data(eIfd)
        cmdData.append(mIfd)

        let extAuth = NFCISO7816APDU(instructionClass: 0x00, instructionCode: 0x82, p1Parameter: 0x00, p2Parameter: 0x00, data: cmdData, expectedResponseLength: 40)
        let authRes = try await transport.transceive(apdu: extAuth)
        guard authRes.sw1 == 0x90, authRes.data.count == 40 else {
            throw NfcChipFailure(code: "AUTH_FAILED_BAC", message: "EXTERNAL AUTHENTICATE BAC bị từ chối.", detail: nil)
        }

        let eIc = authRes.data.prefix(32)
        let rIc = try OpenSslCryptoBridge.decrypt3DesCbc(key16: kEnc, ciphertext: Data(eIc))
        let kIc = rIc.subdata(in: 16..<32)
        let kSessionSeed = Data(zip(kIfd, kIc).map { $0 ^ $1 })
        let ksEnc = OpenSslCryptoBridge.deriveKey(keySeed: kSessionSeed, cipher: .desEde, mode: 1)
        let ksMac = OpenSslCryptoBridge.deriveKey(keySeed: kSessionSeed, cipher: .desEde, mode: 2)

        var ssc: UInt64 = 0
        for b in rndIc.suffix(4) + rndIfd.suffix(4) {
            ssc = (ssc << 8) | UInt64(b)
        }
        return SecureMessagingContext(cipher: .desEde, ksEnc: ksEnc, ksMac: ksMac, ssc: ssc)
    }

    private func performPaceCan(transport: Iso7816CoreNfcTransport, can: String, paceInfo: PaceOidAndParam) async throws -> SecureMessagingContext {
        let kPi = OpenSslCryptoBridge.deriveKey(keySeed: Data(can.utf8), cipher: paceInfo.cipher, mode: 3)

        // MSE:Set AT (INS=0x22, P1=0xC1, P2=0xA4)
        var mseData = Data()
        mseData.append(buildTlv(tag: 0x80, value: paceInfo.oidBytes))
        mseData.append(Data([0x83, 0x01, 0x02])) // CAN key reference = 0x02
        let mseApdu = NFCISO7816APDU(instructionClass: 0x00, instructionCode: 0x22, p1Parameter: 0xC1, p2Parameter: 0xA4, data: mseData, expectedResponseLength: -1)
        let mseRes = try await transport.transceive(apdu: mseApdu)
        guard mseRes.sw1 == 0x90 else {
            throw NfcChipFailure(code: "AUTH_FAILED_CAN", message: "MSE:Set AT PACE thất bại.", detail: nil)
        }

        // Step 1: General Authenticate - Get encrypted nonce z
        let ga1Body = Data([0x7C, 0x00])
        let ga1 = NFCISO7816APDU(instructionClass: 0x10, instructionCode: 0x86, p1Parameter: 0x00, p2Parameter: 0x00, data: ga1Body, expectedResponseLength: 256)
        let ga1Res = try await transport.transceive(apdu: ga1)
        guard ga1Res.sw1 == 0x90 else { throw NfcChipFailure(code: "AUTH_FAILED_CAN", message: "PACE GA1 thất bại.", detail: nil) }
        guard let encNonce = extractDynamicAuthTag(ga1Res.data, innerTag: 0x80) else {
            throw NfcChipFailure(code: "AUTH_FAILED_CAN", message: "Thiếu encrypted nonce PACE.", detail: nil)
        }
        let nonceS = try OpenSslCryptoBridge.decryptAesCbc(key: kPi, iv: Data(repeating: 0, count: 16), ciphertext: encNonce)

        // Step 2: General Authenticate - Map nonce (ECDH Generic Mapping over Brainpool / NIST)
        let mapping = try OpenSslCryptoBridge.paceEcdhGenericMapping(parameterId: paceInfo.paramId)
        let ga2Body = buildTlv(tag: 0x7C, value: buildTlv(tag: 0x81, value: mapping.terminalMappingPubKey))
        let ga2 = NFCISO7816APDU(instructionClass: 0x10, instructionCode: 0x86, p1Parameter: 0x00, p2Parameter: 0x00, data: ga2Body, expectedResponseLength: 256)
        let ga2Res = try await transport.transceive(apdu: ga2)
        guard ga2Res.sw1 == 0x90, let cardMapPub = extractDynamicAuthTag(ga2Res.data, innerTag: 0x82) else {
            throw NfcChipFailure(code: "AUTH_FAILED_CAN", message: "PACE GA2 thất bại.", detail: nil)
        }

        // Step 3: Key Agreement on mapped generator G' = s*G + H
        let ephStep = try mapping.mapGeneratorAndCreateEphemeral(cardMapPub, nonceS)
        let ga3Body = buildTlv(tag: 0x7C, value: buildTlv(tag: 0x83, value: ephStep.terminalEphemeralPub))
        let ga3 = NFCISO7816APDU(instructionClass: 0x10, instructionCode: 0x86, p1Parameter: 0x00, p2Parameter: 0x00, data: ga3Body, expectedResponseLength: 256)
        let ga3Res = try await transport.transceive(apdu: ga3)
        guard ga3Res.sw1 == 0x90, let cardEph = extractDynamicAuthTag(ga3Res.data, innerTag: 0x84) else {
            throw NfcChipFailure(code: "AUTH_FAILED_CAN", message: "PACE GA3 thất bại.", detail: nil)
        }

        let sharedSecret = try ephStep.computeSharedSecret(cardEph)
        let ksEnc = OpenSslCryptoBridge.deriveKey(keySeed: sharedSecret, cipher: paceInfo.cipher, mode: 1)
        let ksMac = OpenSslCryptoBridge.deriveKey(keySeed: sharedSecret, cipher: paceInfo.cipher, mode: 2)

        // Step 4: Mutual Authentication Token (0x85 / 0x86)
        let tokenInput = buildTlv(tag: 0x7F49, value: buildTlv(tag: 0x06, value: paceInfo.oidBytes) + buildTlv(tag: 0x86, value: cardEph))
        let tIfd = try OpenSslCryptoBridge.aesCmac(key: ksMac, message: tokenInput, outputLength: 8)
        let ga4Body = buildTlv(tag: 0x7C, value: buildTlv(tag: 0x85, value: tIfd))
        let ga4 = NFCISO7816APDU(instructionClass: 0x00, instructionCode: 0x86, p1Parameter: 0x00, p2Parameter: 0x00, data: ga4Body, expectedResponseLength: 256)
        let ga4Res = try await transport.transceive(apdu: ga4)
        guard ga4Res.sw1 == 0x90 else {
            throw NfcChipFailure(code: "AUTH_FAILED_CAN", message: "Sai 6 số CAN — xác thực PACE thất bại.", detail: nil)
        }
        return SecureMessagingContext(cipher: paceInfo.cipher, ksEnc: ksEnc, ksMac: ksMac, ssc: 0)
    }

    // MARK: - Minimal BER-TLV & LDS Parsers

    private struct BerTlvNode {
        let tag: Int
        let value: Data
        let raw: Data
    }

    private func buildTlv(tag: Int, value: Data) -> Data {
        CoreNfcPassportReader.buildTlvStatic(tag: tag, value: value)
    }

    private static func buildTlvStatic(tag: Int, value: Data) -> Data {
        var out = Data()
        if tag > 0xFF {
            out.append(UInt8((tag >> 8) & 0xFF))
            out.append(UInt8(tag & 0xFF))
        } else {
            out.append(UInt8(tag & 0xFF))
        }
        let len = value.count
        if len < 0x80 {
            out.append(UInt8(len))
        } else if len <= 0xFF {
            out.append(0x81)
            out.append(UInt8(len))
        } else {
            out.append(0x82)
            out.append(UInt8((len >> 8) & 0xFF))
            out.append(UInt8(len & 0xFF))
        }
        out.append(value)
        return out
    }

    private static func parseBerTlvTotalLengthStatic(_ header: Data) -> Int {
        guard header.count >= 2 else { return header.count }
        var idx = 1
        if (header[0] & 0x1F) == 0x1F {
            while idx < header.count && (header[idx] & 0x80) != 0 { idx += 1 }
            idx += 1
        }
        guard idx < header.count else { return header.count }
        let lenByte = header[idx]
        idx += 1
        if (lenByte & 0x80) == 0 {
            return idx + Int(lenByte)
        }
        let numLenBytes = Int(lenByte & 0x7F)
        guard idx + numLenBytes <= header.count else { return header.count }
        var len = 0
        for i in 0..<numLenBytes {
            len = (len << 8) | Int(header[idx + i])
        }
        return idx + numLenBytes + len
    }

    private func parseTopLevelTlvs(_ data: Data) -> [BerTlvNode] {
        CoreNfcPassportReader.parseTopLevelTlvsStatic(data)
    }

    private static func parseTopLevelTlvsStatic(_ data: Data) -> [BerTlvNode] {
        var nodes: [BerTlvNode] = []
        var idx = 0
        while idx < data.count {
            let nodeStart = idx
            var tag = Int(data[idx])
            idx += 1
            if (tag & 0x1F) == 0x1F && idx < data.count {
                tag = (tag << 8) | Int(data[idx])
                idx += 1
            }
            guard idx < data.count else { break }
            let lb = data[idx]
            idx += 1
            let len: Int
            if (lb & 0x80) == 0 {
                len = Int(lb)
            } else {
                let cnt = Int(lb & 0x7F)
                guard idx + cnt <= data.count else { break }
                var v = 0
                for i in 0..<cnt { v = (v << 8) | Int(data[idx + i]) }
                idx += cnt
                len = v
            }
            guard idx + len <= data.count else { break }
            nodes.append(
                BerTlvNode(
                    tag: tag,
                    value: data.subdata(in: idx..<(idx + len)),
                    raw: data.subdata(in: nodeStart..<(idx + len))
                )
            )
            idx += len
        }
        return nodes
    }

    private func extractDynamicAuthTag(_ response: Data, innerTag: Int) -> Data? {
        guard let outer = parseTopLevelTlvs(response).first(where: { $0.tag == 0x7C }) else {
            return nil
        }
        return parseTopLevelTlvs(outer.value).first(where: { $0.tag == innerTag })?.value
    }

    private func parseFirstPaceOidAndParam(_ cardAccess: Data) -> PaceOidAndParam? {
        // Parse EF.CardAccess (tag 0x31 SET OF SecurityInfos -> 0x30 SEQUENCE { 0x06 OID, 0x02 version, 0x02 paramId })
        let prefix: [UInt8] = [0x04, 0x00, 0x7F, 0x00, 0x07, 0x02, 0x02, 0x04]
        let setTlvs = parseTopLevelTlvs(cardAccess)
        let securityInfosData = setTlvs.first(where: { $0.tag == 0x31 })?.value ?? cardAccess
        for seq in parseTopLevelTlvs(securityInfosData) where seq.tag == 0x30 {
            let children = parseTopLevelTlvs(seq.value)
            if let oidNode = children.first(where: { $0.tag == 0x06 }),
               oidNode.value.count >= prefix.count + 2,
               Array(oidNode.value.prefix(prefix.count)) == prefix {
                let suffix = oidNode.value.last ?? 0x04
                let cipher: OpenSslCryptoBridge.CipherKind
                switch suffix {
                case 0x01: cipher = .desEde
                case 0x02: cipher = .aes128
                case 0x03: cipher = .aes192
                default: cipher = .aes256
                }
                let ints = children.filter { $0.tag == 0x02 }
                let parsedParam = ints.count >= 2 ? Int(ints[1].value.last ?? 13) : 13
                return PaceOidAndParam(oidBytes: oidNode.value, paramId: parsedParam, cipher: cipher)
            }
        }
        // Raw prefix fallback if BER container framing is non-standard
        let bytes = [UInt8](cardAccess)
        guard bytes.count > prefix.count + 4 else { return nil }
        for i in 0..<(bytes.count - prefix.count - 2) {
            if Array(bytes[i..<(i + prefix.count)]) == prefix {
                let oidEnd = min(bytes.count, i + 10)
                let oid = Data(bytes[i..<oidEnd])
                let suffix = oid.last ?? 0x04
                let cipher: OpenSslCryptoBridge.CipherKind = (suffix == 0x01) ? .desEde : ((suffix == 0x02) ? .aes128 : ((suffix == 0x03) ? .aes192 : .aes256))
                return PaceOidAndParam(oidBytes: oid, paramId: 13, cipher: cipher)
            }
        }
        return nil
    }

    private func parseComTagList(_ comBytes: Data) -> Set<Int> {
        let outer = parseTopLevelTlvs(comBytes).first(where: { $0.tag == 0x60 })?.value ?? comBytes
        let inner = parseTopLevelTlvs(outer)
        guard let tagList = inner.first(where: { $0.tag == 0x5C })?.value else { return [] }
        return Set(tagList.map { Int($0) })
    }

    private func parseDg1Mrz(_ dg1Bytes: Data) -> (documentNumber: String?, cccd12: String?, fullName: String?, dateOfBirth: String?, expiryDate: String?, gender: String?, nationality: String?, mrzLines: [String]) {
        let outer = parseTopLevelTlvs(dg1Bytes).first(where: { $0.tag == 0x61 })?.value ?? dg1Bytes
        let mrzData = parseTopLevelTlvs(outer).first(where: { $0.tag == 0x5F1F })?.value ?? outer
        let raw = String(data: mrzData, encoding: .utf8)?
            .replacingOccurrences(of: "\r", with: "")
            .replacingOccurrences(of: "\n", with: "") ?? ""
        guard raw.count >= 90 else {
            return (nil, nil, nil, nil, nil, nil, nil, [])
        }
        let l1 = String(raw.prefix(30))
        let l2 = String(raw.dropFirst(30).prefix(30))
        let l3 = String(raw.dropFirst(60).prefix(30))
        let doc9 = String(l1.dropFirst(5).prefix(9)).replacingOccurrences(of: "<", with: "")
        let opt1 = String(l1.dropFirst(15).prefix(15))
        let digitsOnly = opt1.filter(\.isNumber)
        let cccd12 = digitsOnly.count >= 12 ? String(digitsOnly.prefix(12)) : nil
        let dobRaw = String(l2.prefix(6))
        let genderRaw = String(l2.dropFirst(7).prefix(1))
        let expRaw = String(l2.dropFirst(8).prefix(6))
        let natRaw = String(l2.dropFirst(15).prefix(3))
        let fullName = l3.replacingOccurrences(of: "<", with: " ")
            .split(separator: " ")
            .joined(separator: " ")

        return (
            doc9.isEmpty ? nil : doc9,
            cccd12,
            fullName.isEmpty ? nil : fullName,
            formatMrzDate(dobRaw, isBirth: true),
            formatMrzDate(expRaw, isBirth: false),
            genderRaw == "M" ? "Nam" : (genderRaw == "F" ? "Nữ" : nil),
            natRaw == "VNM" ? "Việt Nam" : natRaw,
            [l1, l2, l3]
        )
    }

    private func extractPortraitFromDg2(_ bytes: Data) -> (Data, String)? {
        let arr = [UInt8](bytes)
        if let idx = findSignature(arr, [0xFF, 0xD8, 0xFF]) {
            var end = arr.count
            for j in stride(from: arr.count - 2, through: idx + 3, by: -1) {
                if arr[j] == 0xFF && arr[j + 1] == 0xD9 {
                    end = j + 2
                    break
                }
            }
            return (Data(arr[idx..<end]), "image/jpeg")
        }
        if let idx = findSignature(arr, [0x00, 0x00, 0x00, 0x0C, 0x6A, 0x50, 0x20, 0x20]) {
            return (Data(arr[idx..<arr.count]), "image/jp2")
        }
        if let idx = findSignature(arr, [0xFF, 0x4F, 0xFF, 0x51]) {
            return (Data(arr[idx..<arr.count]), "image/jp2")
        }
        return nil
    }

    private func findSignature(_ bytes: [UInt8], _ sig: [UInt8]) -> Int? {
        guard bytes.count >= sig.count else { return nil }
        for i in 0...(bytes.count - sig.count) {
            if Array(bytes[i..<(i + sig.count)]) == sig { return i }
        }
        return nil
    }

    private func formatMrzDate(_ yymmdd: String, isBirth: Bool) -> String? {
        guard yymmdd.count == 6, let yy = Int(yymmdd.prefix(2)) else { return nil }
        let mm = String(yymmdd.dropFirst(2).prefix(2))
        let dd = String(yymmdd.dropFirst(4).prefix(2))
        let currentYy = Calendar.current.component(.year, from: Date()) % 100
        let year = (isBirth && yy > currentYy) ? (1900 + yy) : (2000 + yy)
        return "\(dd)/\(mm)/\(year)"
    }

    private func mrzCheckDigit(_ input: String) -> Int {
        let weights = [7, 3, 1]
        var sum = 0
        for (idx, ch) in input.enumerated() {
            let val: Int
            if ch == "<" { val = 0 }
            else if let d = ch.wholeNumberValue { val = d }
            else if let ascii = ch.asciiValue, ascii >= 65 && ascii <= 90 { val = Int(ascii - 55) }
            else { val = 0 }
            sum += val * weights[idx % 3]
        }
        return sum % 10
    }

    private func randomBytes(_ count: Int) -> Data {
        var bytes = Data(count: count)
        bytes.withUnsafeMutableBytes { ptr in
            if let base = ptr.baseAddress {
                _ = SecRandomCopyBytes(kSecRandomDefault, count, base)
            }
        }
        return bytes
    }
}
#endif
