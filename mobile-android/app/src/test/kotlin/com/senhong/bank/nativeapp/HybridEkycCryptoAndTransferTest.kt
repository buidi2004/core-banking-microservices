package com.senhong.bank.nativeapp

import com.senhong.bank.core.data.api.EkycAiApi
import com.senhong.bank.core.data.api.TransferApi
import com.senhong.bank.core.data.repository.EkycAiRepository
import com.senhong.bank.core.data.repository.TransferRepository
import com.senhong.bank.core.network.NetworkClientFactory
import com.senhong.bank.core.network.NetworkConfig
import com.senhong.bank.core.security.HybridEkycCrypto
import com.senhong.bank.core.security.InMemoryTokenStore
import com.senhong.bank.core.security.SessionKeys
import com.senhong.bank.nativeapp.feature.ekyc.decodeBase64Flexible
import com.senhong.bank.nativeapp.feature.transfer.TransferStep
import com.senhong.bank.nativeapp.feature.transfer.TransferViewModel
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.asCoroutineDispatcher
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.setMain
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import org.junit.After
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import java.security.KeyPairGenerator
import java.security.spec.MGF1ParameterSpec
import java.util.Base64
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import javax.crypto.Cipher
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.OAEPParameterSpec
import javax.crypto.spec.PSource
import javax.crypto.spec.SecretKeySpec

@OptIn(ExperimentalCoroutinesApi::class)
class HybridEkycCryptoAndTransferTest {

    private val mainDispatcher = Executors.newSingleThreadExecutor().asCoroutineDispatcher()
    private lateinit var server: MockWebServer

    @Before
    fun setUp() {
        Dispatchers.setMain(mainDispatcher)
        server = MockWebServer()
        server.start()
    }

    @After
    fun tearDown() {
        server.shutdown()
        Dispatchers.resetMain()
        mainDispatcher.close()
    }

    private fun awaitCondition(timeoutMs: Long = 3_000L, predicate: () -> Boolean) {
        val deadline = System.currentTimeMillis() + timeoutMs
        while (System.currentTimeMillis() < deadline) {
            if (predicate()) return
            Thread.sleep(10)
        }
        assertTrue("Timed out waiting for async ViewModel state transition", predicate())
    }

    @Test
    fun hybridEkycCrypto_encryptsWithRsaOaepSha256AndAesGcmAad() {
        val gen = KeyPairGenerator.getInstance("RSA")
        gen.initialize(2048)
        val kp = gen.generateKeyPair()
        val pem = "-----BEGIN PUBLIC KEY-----\n" +
            Base64.getMimeEncoder(64, "\n".toByteArray()).encodeToString(kp.public.encoded) +
            "\n-----END PUBLIC KEY-----"

        val samplePayload = """{"nonce":"n-42","selfieB64":"AQID"}""".toByteArray(Charsets.UTF_8)
        val envelope = HybridEkycCrypto.encryptPayload(
            sessionId = "sess-42",
            nonce = "n-42",
            innerJsonUtf8 = samplePayload,
            publicKeyPem = pem,
        )

        val rsaCipher = Cipher.getInstance("RSA/ECB/OAEPWithSHA-256AndMGF1Padding")
        rsaCipher.init(
            Cipher.DECRYPT_MODE,
            kp.private,
            OAEPParameterSpec("SHA-256", "MGF1", MGF1ParameterSpec.SHA256, PSource.PSpecified.DEFAULT),
        )
        val aesKey = rsaCipher.doFinal(Base64.getDecoder().decode(envelope.wrappedKey))
        val gcmCipher = Cipher.getInstance("AES/GCM/NoPadding")
        gcmCipher.init(
            Cipher.DECRYPT_MODE,
            SecretKeySpec(aesKey, "AES"),
            GCMParameterSpec(128, Base64.getDecoder().decode(envelope.nonceB64)),
        )
        gcmCipher.updateAAD("ekyc-session:sess-42".toByteArray(Charsets.UTF_8))
        val decrypted = gcmCipher.doFinal(Base64.getDecoder().decode(envelope.ciphertext))
        assertEquals(String(samplePayload, Charsets.UTF_8), String(decrypted, Charsets.UTF_8))
    }

    @Test
    fun transferViewModel_requiresQd2345At10M_attachesBiometricToken_andSchedulesWithTargetUserId() = runBlocking {
        server.enqueue(
            MockResponse().setResponseCode(200).setBody(
                """{"success":true,"data":{"userId":"target-user-9","walletId":"w-9","fullName":"TRAN VAN C","phoneNumber":"0911223344"}}""",
            ),
        )
        server.enqueue(
            MockResponse().setResponseCode(200).setBody("""{"success":true,"data":{}}"""),
        )

        val store = InMemoryTokenStore(initialAccessToken = "acc-1").apply {
            putValue(SessionKeys.USER_ID, "source-user-1")
        }
        val stack = NetworkClientFactory.create(
            config = NetworkConfig(baseUrl = server.url("/api/v1/").toString(), wsUrl = "ws://localhost/ws-native"),
            tokenStore = store,
        )
        val transferRepo = TransferRepository(stack.retrofit.create(TransferApi::class.java), store)
        val ekycRepo = EkycAiRepository(
            api = stack.retrofit.create(EkycAiApi::class.java),
            tokenStore = store,
            json = stack.json,
        )
        val vm = TransferViewModel(transferRepo, ekycRepo)

        vm.updateRecipientQuery("0911223344", autoLookup = false)
        vm.lookupRecipient()
        awaitCondition { vm.uiState.value.recipient?.userId == "target-user-9" }

        vm.updateAmount("10000000")
        vm.requestPinConfirmWithQd2345()
        awaitCondition { vm.uiState.value.showQd2345FaceDialog }
        assertFalse(vm.uiState.value.isPinSheetOpen)

        vm.onQd2345Verified("bio-tok-qd2345")
        assertFalse(vm.uiState.value.showQd2345FaceDialog)
        assertEquals("bio-tok-qd2345", vm.uiState.value.biometricToken)
        assertTrue(vm.uiState.value.isPinSheetOpen)

        val schedRes = vm.scheduleRecurringTransfer("MONTHLY", "2026-12-20T09:00:00Z", "Ngày 20 hàng tháng")
        assertTrue(schedRes.isSuccess)

        server.takeRequest(2, TimeUnit.SECONDS) // recipient lookup
        val schedReq = server.takeRequest(2, TimeUnit.SECONDS)
        val schedBody = schedReq?.body?.readUtf8().orEmpty()
        assertTrue(schedBody.contains("\"targetUserId\":\"target-user-9\""))
        assertTrue(schedBody.contains("\"executeAt\":\"2026-12-20T09:00:00Z\""))
    }

    @Test
    fun decodeBase64Flexible_stripsDataUriPrefixWhitespaceAndUrlSafe() {
        val raw = byteArrayOf(1, 2, 3, 4)
        val mime = "data:image/jpeg;base64, AQID\r\nBA== "
        assertArrayEquals(raw, decodeBase64Flexible(mime))
        assertNull(decodeBase64Flexible("   "))
        assertNull(decodeBase64Flexible("not-valid-base64!!!"))
    }

    @Test
    fun transferViewModel_resetsIdempotencyKeyOnFailure_andSavesAliasBeneficiary() = runBlocking {
        // 1. Lookup alias recipient without phoneNumber
        server.enqueue(
            MockResponse().setResponseCode(200).setBody(
                """{"success":true,"data":{"userId":"u-alias","walletId":"w-alias","fullName":"NGUYEN VAN D","phoneNumber":null,"alias":"nguyenvand"}}""",
            ),
        )
        // 2. First verifyPin + failed executeTransfer (BIOMETRIC_AUTH_REQUIRED)
        server.enqueue(MockResponse().setResponseCode(200).setBody("""{"success":true,"data":{"pinToken":"pin-1"}}"""))
        server.enqueue(
            MockResponse().setResponseCode(403).setBody(
                """{"success":false,"errorCode":"BIOMETRIC_AUTH_REQUIRED","message":"Yeu cau QD 2345"}""",
            ),
        )
        // 3. Second verifyPin + succeeded executeTransfer + saveBeneficiary fallback to alias
        server.enqueue(MockResponse().setResponseCode(200).setBody("""{"success":true,"data":{"pinToken":"pin-2"}}"""))
        server.enqueue(
            MockResponse().setResponseCode(200).setBody(
                """{"success":true,"data":{"transactionId":"tx-alias-1","status":"COMPLETED"}}""",
            ),
        )
        server.enqueue(MockResponse().setResponseCode(200).setBody("""{"success":true,"data":{}}"""))

        val store = InMemoryTokenStore(initialAccessToken = "acc-1").apply {
            putValue(SessionKeys.USER_ID, "source-user-1")
        }
        val stack = NetworkClientFactory.create(
            config = NetworkConfig(baseUrl = server.url("/api/v1/").toString(), wsUrl = "ws://localhost/ws-native"),
            tokenStore = store,
        )
        val vm = TransferViewModel(
            transferRepository = TransferRepository(stack.retrofit.create(TransferApi::class.java), store),
            ekycAiRepository = null,
        )

        vm.updateRecipientQuery("nguyenvand", autoLookup = false)
        vm.lookupRecipient()
        awaitCondition { vm.uiState.value.recipient?.walletId == "w-alias" }

        vm.updateAmount("500000")
        vm.requestPinConfirmWithQd2345()
        awaitCondition { vm.uiState.value.isPinSheetOpen }
        "123456".forEach { vm.appendPinDigit(it) }
        awaitCondition { vm.uiState.value.showQd2345FaceDialog }
        assertNull(vm.uiState.value.idempotencyKey)

        vm.onQd2345Verified("bio-2345")
        "123456".forEach { vm.appendPinDigit(it) }
        awaitCondition { vm.uiState.value.step == TransferStep.RECEIPT }

        server.takeRequest(2, TimeUnit.SECONDS) // lookup
        server.takeRequest(2, TimeUnit.SECONDS) // verifyPin 1
        val firstExec = server.takeRequest(2, TimeUnit.SECONDS)
        server.takeRequest(2, TimeUnit.SECONDS) // verifyPin 2
        val secondExec = server.takeRequest(2, TimeUnit.SECONDS)
        val benefReq = server.takeRequest(2, TimeUnit.SECONDS)

        val key1 = firstExec?.getHeader("X-Idempotency-Key")
        val key2 = secondExec?.getHeader("X-Idempotency-Key")
        assertFalse(key1.isNullOrBlank())
        assertFalse(key2.isNullOrBlank())
        assertTrue("Expected fresh idempotencyKey after failure", key1 != key2)
        assertTrue(benefReq?.body?.readUtf8().orEmpty().contains("\"accountNumber\":\"nguyenvand\""))
    }
}
