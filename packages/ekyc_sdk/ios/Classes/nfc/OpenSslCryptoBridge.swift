import CommonCrypto
import CryptoKit
import Foundation

#if canImport(OpenSSL)
import OpenSSL
#endif

/// Cryptographic primitives for ICAO 9303 BAC (3DES + Retail MAC) and PACE
/// (Brainpool ECC / NIST ECC + AES-CMAC + AES-CBC Secure Messaging) on iOS.
///
/// Uses Apple CommonCrypto / CryptoKit for symmetric primitives and OpenSSL
/// (linked via macOS Gate CocoaPods `OpenSSL-Universal`) for Brainpool ECC curves
/// not exposed natively by Security.framework.
enum OpenSslCryptoBridge {

    enum CryptoError: Error {
        case invalidKeyLength
        case commonCryptoFailure(CCCryptorStatus)
        case openSslUnavailable(String)
        case ecPointOperationFailed(String)
        case invalidPadding
    }

    enum CipherKind {
        case desEde
        case aes128
        case aes192
        case aes256

        var blockSize: Int {
            switch self {
            case .desEde: return 8
            case .aes128, .aes192, .aes256: return 16
            }
        }

        var keyLength: Int {
            switch self {
            case .desEde: return 16
            case .aes128: return 16
            case .aes192: return 24
            case .aes256: return 32
            }
        }
    }

    static func sha1(_ data: Data) -> Data {
        var digest = [UInt8](repeating: 0, count: Int(CC_SHA1_DIGEST_LENGTH))
        data.withUnsafeBytes { ptr in
            _ = CC_SHA1(ptr.baseAddress, CC_LONG(data.count), &digest)
        }
        return Data(digest)
    }

    static func sha256(_ data: Data) -> Data {
        Data(SHA256.hash(data: data))
    }

    static func padIso9797Method2(_ data: Data, blockSize: Int) -> Data {
        var padded = Data(data)
        padded.append(0x80)
        while padded.count % blockSize != 0 {
            padded.append(0x00)
        }
        return padded
    }

    static func unpadIso9797Method2(_ data: Data) throws -> Data {
        guard let idx = data.lastIndex(of: 0x80) else {
            throw CryptoError.invalidPadding
        }
        for i in (idx + 1)..<data.count {
            if data[i] != 0x00 {
                throw CryptoError.invalidPadding
            }
        }
        return data.prefix(idx)
    }

    /// Key derivation per ICAO 9303 Part 11 (KDF with 4-byte counter `00000001` / `00000002` / `00000003`).
    static func deriveKey(keySeed: Data, cipher: CipherKind, mode: UInt32) -> Data {
        var input = Data(keySeed)
        var counter = mode.bigEndian
        withUnsafeBytes(of: &counter) { input.append(contentsOf: $0) }

        switch cipher {
        case .desEde:
            let hash = sha1(input)
            var ka = adjustDesParity(hash.subdata(in: 0..<8))
            let kb = adjustDesParity(hash.subdata(in: 8..<16))
            ka.append(kb)
            return ka
        case .aes128:
            return sha1(input).subdata(in: 0..<16)
        case .aes192:
            return sha256(input).subdata(in: 0..<24)
        case .aes256:
            return sha256(input).subdata(in: 0..<32)
        }
    }

    static func adjustDesParity(_ bytes: Data) -> Data {
        Data(bytes.map { byte in
            var b = byte & 0xFE
            var ones = 0
            for bit in 1..<8 {
                if ((b >> bit) & 1) == 1 { ones += 1 }
            }
            if ones % 2 == 0 { b |= 0x01 }
            return b
        })
    }

    static func encrypt3DesCbc(key16: Data, iv: Data = Data(repeating: 0, count: 8), plaintext: Data) throws -> Data {
        guard key16.count == 16 else { throw CryptoError.invalidKeyLength }
        var key24 = Data(key16)
        key24.append(key16.prefix(8))
        return try cryptCommon(
            operation: CCOperation(kCCEncrypt),
            algorithm: CCAlgorithm(kCCAlgorithm3DES),
            key: key24,
            iv: iv,
            input: plaintext
        )
    }

    static func decrypt3DesCbc(key16: Data, iv: Data = Data(repeating: 0, count: 8), ciphertext: Data) throws -> Data {
        guard key16.count == 16 else { throw CryptoError.invalidKeyLength }
        var key24 = Data(key16)
        key24.append(key16.prefix(8))
        return try cryptCommon(
            operation: CCOperation(kCCDecrypt),
            algorithm: CCAlgorithm(kCCAlgorithm3DES),
            key: key24,
            iv: iv,
            input: ciphertext
        )
    }

    static func encryptAesCbc(key: Data, iv: Data, plaintext: Data) throws -> Data {
        try cryptCommon(
            operation: CCOperation(kCCEncrypt),
            algorithm: CCAlgorithm(kCCAlgorithmAES),
            key: key,
            iv: iv,
            input: plaintext
        )
    }

    static func decryptAesCbc(key: Data, iv: Data, ciphertext: Data) throws -> Data {
        try cryptCommon(
            operation: CCOperation(kCCDecrypt),
            algorithm: CCAlgorithm(kCCAlgorithmAES),
            key: key,
            iv: iv,
            input: ciphertext
        )
    }

    /// ISO 9797-1 MAC Algorithm 3 (DES-CBC with Ka, final block DES-decrypt Kb, DES-encrypt Ka).
    static func retailMacDes(key16: Data, message: Data) throws -> Data {
        guard key16.count == 16 else { throw CryptoError.invalidKeyLength }
        let ka = key16.subdata(in: 0..<8)
        let kb = key16.subdata(in: 8..<16)
        let padded = padIso9797Method2(message, blockSize: 8)

        var state = Data(repeating: 0, count: 8)
        for offset in stride(from: 0, to: padded.count, by: 8) {
            let block = padded.subdata(in: offset..<(offset + 8))
            let xored = Data(zip(state, block).map { $0 ^ $1 })
            state = try cryptCommon(
                operation: CCOperation(kCCEncrypt),
                algorithm: CCAlgorithm(kCCAlgorithmDES),
                key: ka,
                iv: nil,
                input: xored,
                ecb: true
            )
        }
        let dec = try cryptCommon(
            operation: CCOperation(kCCDecrypt),
            algorithm: CCAlgorithm(kCCAlgorithmDES),
            key: kb,
            iv: nil,
            input: state,
            ecb: true
        )
        return try cryptCommon(
            operation: CCOperation(kCCEncrypt),
            algorithm: CCAlgorithm(kCCAlgorithmDES),
            key: ka,
            iv: nil,
            input: dec,
            ecb: true
        )
    }

    /// AES-CMAC per RFC 4493 (truncated to 8 bytes for ICAO 9303 Secure Messaging / PACE).
    static func aesCmac(key: Data, message: Data, outputLength: Int = 8) throws -> Data {
        let zeroBlock = Data(repeating: 0, count: 16)
        let l = try cryptCommon(
            operation: CCOperation(kCCEncrypt),
            algorithm: CCAlgorithm(kCCAlgorithmAES),
            key: key,
            iv: nil,
            input: zeroBlock,
            ecb: true
        )
        let k1 = generateSubkey(l)
        let k2 = generateSubkey(k1)

        let n = max(1, (message.count + 15) / 16)
        let complete = !message.isEmpty && (message.count % 16 == 0)

        var lastBlock: Data
        if complete {
            let tail = message.subdata(in: ((n - 1) * 16)..<message.count)
            lastBlock = Data(zip(tail, k1).map { $0 ^ $1 })
        } else {
            let start = (n - 1) * 16
            var tail = start < message.count ? message.subdata(in: start..<message.count) : Data()
            tail.append(0x80)
            while tail.count < 16 { tail.append(0x00) }
            lastBlock = Data(zip(tail, k2).map { $0 ^ $1 })
        }

        var x = Data(repeating: 0, count: 16)
        if n > 1 {
            for i in 0..<(n - 1) {
                let block = message.subdata(in: (i * 16)..<((i + 1) * 16))
                let y = Data(zip(x, block).map { $0 ^ $1 })
                x = try cryptCommon(
                    operation: CCOperation(kCCEncrypt),
                    algorithm: CCAlgorithm(kCCAlgorithmAES),
                    key: key,
                    iv: nil,
                    input: y,
                    ecb: true
                )
            }
        }
        let yLast = Data(zip(x, lastBlock).map { $0 ^ $1 })
        let mac = try cryptCommon(
            operation: CCOperation(kCCEncrypt),
            algorithm: CCAlgorithm(kCCAlgorithmAES),
            key: key,
            iv: nil,
            input: yLast,
            ecb: true
        )
        return mac.prefix(outputLength)
    }

    private static func generateSubkey(_ block: Data) -> Data {
        var out = Data(repeating: 0, count: 16)
        var carry: UInt8 = 0
        for i in stride(from: 15, through: 0, by: -1) {
            let b = block[i]
            out[i] = (b << 1) | carry
            carry = (b & 0x80) != 0 ? 1 : 0
        }
        if (block[0] & 0x80) != 0 {
            out[15] ^= 0x87
        }
        return out
    }

    /// PACE Generic Mapping & Ephemeral ECDH over Brainpool / NIST ECC curves via OpenSSL.
    /// Step 1 generates terminal mapping pubkey (`0x81`). Step 2 receives card mapping pubkey
    /// (`0x82`) and nonce `s`, computes `G' = s*G + H`, then generates terminal ephemeral pubkey (`0x83`).
    static func paceEcdhGenericMapping(
        parameterId: Int
    ) throws -> (
        terminalMappingPubKey: Data,
        mapGeneratorAndCreateEphemeral: (Data, Data) throws -> (
            terminalEphemeralPub: Data,
            computeSharedSecret: (Data) throws -> Data
        )
    ) {
        #if canImport(OpenSSL)
        let nid: Int32
        switch parameterId {
        case 12: nid = NID_X9_62_prime256v1
        case 13: nid = NID_brainpoolP256r1
        case 14: nid = NID_brainpoolP320r1
        case 15: nid = NID_secp384r1
        case 16: nid = NID_brainpoolP384r1
        case 17: nid = NID_brainpoolP512r1
        case 18: nid = NID_secp521r1
        default: nid = NID_brainpoolP256r1
        }
        guard let group = EC_GROUP_new_by_curve_name(nid),
              let ctx = BN_CTX_new(),
              let order = BN_new(),
              let privMap = BN_new(),
              let termMapPt = EC_POINT_new(group) else {
            throw CryptoError.ecPointOperationFailed("Failed to initialize EC_GROUP nid=\(nid)")
        }
        defer {
            EC_GROUP_free(group)
            BN_CTX_free(ctx)
            BN_free(order)
            BN_free(privMap)
            EC_POINT_free(termMapPt)
        }

        EC_GROUP_get_order(group, order, ctx)
        BN_rand_range(privMap, order)
        EC_POINT_mul(group, termMapPt, privMap, nil, nil, ctx)

        let termMapBytes = try encodePointUncompressed(group: group, point: termMapPt, ctx: ctx)
        var privMapLen = Int(BN_num_bytes(privMap))
        var privMapBytes = Data(count: max(1, privMapLen))
        privMapBytes.withUnsafeMutableBytes { ptr in
            if let base = ptr.baseAddress?.assumingMemoryBound(to: UInt8.self) {
                BN_bn2bin(privMap, base)
            }
        }
        privMapLen = privMapBytes.count
        _ = privMapLen

        let step2: (Data, Data) throws -> (Data, (Data) throws -> Data) = { cardMappingPubKey, nonceS in
            guard let grp2 = EC_GROUP_new_by_curve_name(nid),
                  let ctx2 = BN_CTX_new(),
                  let pMapBn = BN_new(),
                  let sBn = BN_new(),
                  let ord2 = BN_new(),
                  let privEph = BN_new(),
                  let cardMapPt = EC_POINT_new(grp2),
                  let sharedH = EC_POINT_new(grp2),
                  let gMapped = EC_POINT_new(grp2),
                  let termEphPt = EC_POINT_new(grp2) else {
                throw CryptoError.ecPointOperationFailed("Failed to allocate mapped EC structs")
            }
            defer {
                EC_GROUP_free(grp2)
                BN_CTX_free(ctx2)
                BN_free(pMapBn)
                BN_free(sBn)
                BN_free(ord2)
                BN_free(privEph)
                EC_POINT_free(cardMapPt)
                EC_POINT_free(sharedH)
                EC_POINT_free(gMapped)
                EC_POINT_free(termEphPt)
            }

            _ = privMapBytes.withUnsafeBytes { ptr in
                BN_bin2bn(ptr.baseAddress!.assumingMemoryBound(to: UInt8.self), Int32(privMapBytes.count), pMapBn)
            }
            let okCardMap = cardMappingPubKey.withUnsafeBytes { ptr -> Int32 in
                guard let base = ptr.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return 0 }
                return EC_POINT_oct2point(grp2, cardMapPt, base, cardMappingPubKey.count, ctx2)
            }
            guard okCardMap == 1 else {
                throw CryptoError.ecPointOperationFailed("Invalid card mapping public point")
            }

            EC_POINT_mul(grp2, sharedH, nil, cardMapPt, pMapBn, ctx2)
            nonceS.withUnsafeBytes { ptr in
                if let base = ptr.baseAddress?.assumingMemoryBound(to: UInt8.self) {
                    BN_bin2bn(base, Int32(nonceS.count), sBn)
                }
            }
            EC_POINT_mul(grp2, gMapped, sBn, sharedH, BN_value_one(), ctx2)

            EC_GROUP_get_order(grp2, ord2, ctx2)
            BN_rand_range(privEph, ord2)
            EC_POINT_mul(grp2, termEphPt, nil, gMapped, privEph, ctx2)

            let termEphOut = try encodePointUncompressed(group: grp2, point: termEphPt, ctx: ctx2)
            var privEphBytes = Data(count: max(1, Int(BN_num_bytes(privEph))))
            privEphBytes.withUnsafeMutableBytes { ptr in
                if let base = ptr.baseAddress?.assumingMemoryBound(to: UInt8.self) {
                    BN_bn2bin(privEph, base)
                }
            }

            let step3: (Data) throws -> Data = { cardEphPub in
                guard let grp3 = EC_GROUP_new_by_curve_name(nid),
                      let ctx3 = BN_CTX_new(),
                      let pEphBn = BN_new(),
                      let cardEphPt = EC_POINT_new(grp3),
                      let sharedPt = EC_POINT_new(grp3) else {
                    throw CryptoError.ecPointOperationFailed("Failed to allocate ECDH secret structs")
                }
                defer {
                    EC_GROUP_free(grp3)
                    BN_CTX_free(ctx3)
                    BN_free(pEphBn)
                    EC_POINT_free(cardEphPt)
                    EC_POINT_free(sharedPt)
                }
                _ = privEphBytes.withUnsafeBytes { ptr in
                    BN_bin2bn(ptr.baseAddress!.assumingMemoryBound(to: UInt8.self), Int32(privEphBytes.count), pEphBn)
                }
                let okCardEph = cardEphPub.withUnsafeBytes { ptr -> Int32 in
                    guard let base = ptr.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return 0 }
                    return EC_POINT_oct2point(grp3, cardEphPt, base, cardEphPub.count, ctx3)
                }
                guard okCardEph == 1 else {
                    throw CryptoError.ecPointOperationFailed("Invalid card ephemeral public point")
                }
                EC_POINT_mul(grp3, sharedPt, nil, cardEphPt, pEphBn, ctx3)
                let sharedFull = try encodePointUncompressed(group: grp3, point: sharedPt, ctx: ctx3)
                let coordLen = (sharedFull.count - 1) / 2
                return sharedFull.subdata(in: 1..<(1 + coordLen))
            }
            return (termEphOut, step3)
        }
        return (termMapBytes, step2)
        #else
        throw CryptoError.openSslUnavailable(
            "OpenSSL-Universal pod is required at macOS Gate for Brainpool ECC PACE."
        )
        #endif
    }

    #if canImport(OpenSSL)
    private static func encodePointUncompressed(group: OpaquePointer, point: OpaquePointer, ctx: OpaquePointer) throws -> Data {
        let len = EC_POINT_point2oct(group, point, POINT_CONVERSION_UNCOMPRESSED, nil, 0, ctx)
        guard len > 0 else {
            throw CryptoError.ecPointOperationFailed("EC_POINT_point2oct length=0")
        }
        var out = Data(count: len)
        out.withUnsafeMutableBytes { ptr in
            let buf = ptr.baseAddress!.assumingMemoryBound(to: UInt8.self)
            EC_POINT_point2oct(group, point, POINT_CONVERSION_UNCOMPRESSED, buf, len, ctx)
        }
        return out
    }
    #endif

    private static func cryptCommon(
        operation: CCOperation,
        algorithm: CCAlgorithm,
        key: Data,
        iv: Data?,
        input: Data,
        ecb: Bool = false
    ) throws -> Data {
        let outLength = input.count + 32
        var outData = Data(count: outLength)
        var numBytesMoved = 0
        let options = CCOptions(ecb ? kCCOptionECBMode : 0)

        let status = outData.withUnsafeMutableBytes { outPtr in
            input.withUnsafeBytes { inPtr in
                key.withUnsafeBytes { keyPtr in
                    if let iv = iv {
                        return iv.withUnsafeBytes { ivPtr in
                            CCCrypt(
                                operation,
                                algorithm,
                                options,
                                keyPtr.baseAddress,
                                key.count,
                                ivPtr.baseAddress,
                                inPtr.baseAddress,
                                input.count,
                                outPtr.baseAddress,
                                outLength,
                                &numBytesMoved
                            )
                        }
                    } else {
                        return CCCrypt(
                            operation,
                            algorithm,
                            options,
                            keyPtr.baseAddress,
                            key.count,
                            nil,
                            inPtr.baseAddress,
                            input.count,
                            outPtr.baseAddress,
                            outLength,
                            &numBytesMoved
                        )
                    }
                }
            }
        }
        guard status == kCCSuccess else {
            throw CryptoError.commonCryptoFailure(status)
        }
        outData.count = numBytesMoved
        return outData
    }
}
