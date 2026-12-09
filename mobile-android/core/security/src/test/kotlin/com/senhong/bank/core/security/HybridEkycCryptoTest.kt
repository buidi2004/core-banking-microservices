package com.senhong.bank.core.security

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.security.KeyPairGenerator
import java.security.spec.MGF1ParameterSpec
import java.util.Base64
import javax.crypto.AEADBadTagException
import javax.crypto.Cipher
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.OAEPParameterSpec
import javax.crypto.spec.PSource
import javax.crypto.spec.SecretKeySpec

class HybridEkycCryptoTest {

    @Test
    fun parseDefaultServerPublicKey_returns2048BitRsaKey() {
        val rsaKey = HybridEkycCrypto.parseRsaPublicKey()
        assertEquals(2048, rsaKey.modulus.bitLength())
    }

    @Test
    fun encryptPayload_roundTripsRsaOaepAndAesGcmWithSessionAad() {
        val gen = KeyPairGenerator.getInstance("RSA").apply { initialize(2048) }
        val keyPair = gen.generateKeyPair()
        val pubB64 = Base64.getMimeEncoder(64, "\n".toByteArray()).encodeToString(keyPair.public.encoded)
        val pem = "-----BEGIN PUBLIC KEY-----\n$pubB64\n-----END PUBLIC KEY-----"

        val plaintext = """{"nonce":"n-99","selfieB64":"abcd"}""".toByteArray(Charsets.UTF_8)
        val envelope = HybridEkycCrypto.encryptPayload(
            sessionId = "sess-42",
            nonce = "n-99",
            innerJsonUtf8 = plaintext,
            publicKeyPem = pem,
        )

        val rsaCipher = Cipher.getInstance("RSA/ECB/OAEPWithSHA-256AndMGF1Padding")
        rsaCipher.init(
            Cipher.DECRYPT_MODE,
            keyPair.private,
            OAEPParameterSpec("SHA-256", "MGF1", MGF1ParameterSpec.SHA256, PSource.PSpecified.DEFAULT),
        )
        val aesKey = rsaCipher.doFinal(Base64.getDecoder().decode(envelope.wrappedKey))
        assertEquals(32, aesKey.size)

        val gcmCipher = Cipher.getInstance("AES/GCM/NoPadding")
        gcmCipher.init(
            Cipher.DECRYPT_MODE,
            SecretKeySpec(aesKey, "AES"),
            GCMParameterSpec(128, Base64.getDecoder().decode(envelope.nonceB64)),
        )
        gcmCipher.updateAAD("ekyc-session:sess-42".toByteArray(Charsets.UTF_8))
        val recovered = String(gcmCipher.doFinal(Base64.getDecoder().decode(envelope.ciphertext)), Charsets.UTF_8)
        assertTrue(recovered.contains("\"nonce\":\"n-99\""))

        // Mismatched AAD must be rejected
        var failedWithTagError = false
        try {
            val badGcm = Cipher.getInstance("AES/GCM/NoPadding")
            badGcm.init(
                Cipher.DECRYPT_MODE,
                SecretKeySpec(aesKey, "AES"),
                GCMParameterSpec(128, Base64.getDecoder().decode(envelope.nonceB64)),
            )
            badGcm.updateAAD("ekyc-session:wrong-session".toByteArray(Charsets.UTF_8))
            badGcm.doFinal(Base64.getDecoder().decode(envelope.ciphertext))
        } catch (_: AEADBadTagException) {
            failedWithTagError = true
        }
        assertTrue(failedWithTagError)
    }
}
