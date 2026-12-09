package com.senhong.bank.core.security

import java.security.KeyFactory
import java.security.SecureRandom
import java.security.interfaces.RSAPublicKey
import java.security.spec.MGF1ParameterSpec
import java.security.spec.X509EncodedKeySpec
import java.util.Base64
import javax.crypto.Cipher
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.OAEPParameterSpec
import javax.crypto.spec.PSource
import javax.crypto.spec.SecretKeySpec

data class HybridEncryptedEnvelope(
    val sessionId: String,
    val nonce: String,
    val wrappedKey: String,
    val nonceB64: String,
    val ciphertext: String,
)

/**
 * Mã hóa lai chuẩn ngân hàng cho eKYC AI Service (QĐ 2345/QĐ-NHNN):
 * - Sinh ngẫu nhiên khóa AES-256 (32B) + nonce GCM (12B) qua SecureRandom.
 * - Mã hóa AES-256-GCM với AAD = "ekyc-session:{sessionId}".
 * - Bọc khóa AES bằng RSA-OAEP-SHA256 (MGF1-SHA256).
 */
object HybridEkycCrypto {
    const val DEFAULT_SERVER_PUBLIC_KEY_PEM = """-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAxd2p+eTxJXfn5lGFuKy0
ju/ViP9meAo6LRGdgFKh/kgLAFNS1unmfe13Ry05suRNuy1Ao9TYFr2aZzqNn7m6
ULkgcuOvPASkWNh4oU7JUVUUWe2MxhJOENSAMTEZXNJ82GXHsTSTLDnbqk71KF5r
bKas7pSkhL+XRQbD5/HVTZyevBlsKvGNdpkWcdytkpqWJzahPNoW0qEjAakADqvZ
Mt5yyb/rXQ//tL2TMWQCfyjSem6anxvTt4qPm1Acu5dDuzeDgluPeablo6qkjQ2Z
injSUSnEpqsTbtBsl8mj8XxuR3Zg1teT/6ouN6oDV0eWnQnDdLRmN7qBPYALO2mf
LQIDAQAB
-----END PUBLIC KEY-----"""

    private val secureRandom = SecureRandom()

    fun parseRsaPublicKey(pem: String = DEFAULT_SERVER_PUBLIC_KEY_PEM): RSAPublicKey {
        val stripped = pem
            .replace("-----BEGIN PUBLIC KEY-----", "")
            .replace("-----END PUBLIC KEY-----", "")
            .replace(Regex("\\s+"), "")
        val der = Base64.getDecoder().decode(stripped)
        val spec = X509EncodedKeySpec(der)
        return KeyFactory.getInstance("RSA").generatePublic(spec) as RSAPublicKey
    }

    fun encryptPayload(
        sessionId: String,
        nonce: String,
        innerJsonUtf8: ByteArray,
        publicKeyPem: String = DEFAULT_SERVER_PUBLIC_KEY_PEM,
    ): HybridEncryptedEnvelope {
        val aesKey = ByteArray(32).also { secureRandom.nextBytes(it) }
        val gcmNonce = ByteArray(12).also { secureRandom.nextBytes(it) }
        val aad = "ekyc-session:$sessionId".toByteArray(Charsets.UTF_8)

        val gcmCipher = Cipher.getInstance("AES/GCM/NoPadding")
        gcmCipher.init(
            Cipher.ENCRYPT_MODE,
            SecretKeySpec(aesKey, "AES"),
            GCMParameterSpec(128, gcmNonce),
        )
        gcmCipher.updateAAD(aad)
        val ciphertextWithTag = gcmCipher.doFinal(innerJsonUtf8)

        val rsaPublicKey = parseRsaPublicKey(publicKeyPem)
        val rsaCipher = Cipher.getInstance("RSA/ECB/OAEPWithSHA-256AndMGF1Padding")
        val oaepParams = OAEPParameterSpec(
            "SHA-256",
            "MGF1",
            MGF1ParameterSpec.SHA256,
            PSource.PSpecified.DEFAULT,
        )
        rsaCipher.init(Cipher.ENCRYPT_MODE, rsaPublicKey, oaepParams)
        val wrappedKey = rsaCipher.doFinal(aesKey)

        val b64 = Base64.getEncoder()
        return HybridEncryptedEnvelope(
            sessionId = sessionId,
            nonce = nonce,
            wrappedKey = b64.encodeToString(wrappedKey),
            nonceB64 = b64.encodeToString(gcmNonce),
            ciphertext = b64.encodeToString(ciphertextWithTag),
        )
    }
}
