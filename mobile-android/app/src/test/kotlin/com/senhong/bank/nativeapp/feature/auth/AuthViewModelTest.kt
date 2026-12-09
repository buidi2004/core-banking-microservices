package com.senhong.bank.nativeapp.feature.auth

import com.senhong.bank.core.data.api.AuthApi
import com.senhong.bank.core.data.repository.AuthRepository
import com.senhong.bank.core.network.NetworkClientFactory
import com.senhong.bank.core.network.NetworkConfig
import com.senhong.bank.core.security.InMemoryTokenStore
import com.senhong.bank.core.security.SessionKeys
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.asCoroutineDispatcher
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.setMain
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import java.util.Base64
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicReference

@OptIn(ExperimentalCoroutinesApi::class)
class AuthViewModelTest {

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

    private fun createViewModel(store: InMemoryTokenStore = InMemoryTokenStore()): AuthViewModel {
        val stack = NetworkClientFactory.create(
            config = NetworkConfig(
                baseUrl = server.url("/api/v1/").toString(),
                wsUrl = "ws://localhost/ws-native",
            ),
            tokenStore = store,
        )
        val repo = AuthRepository(stack.retrofit.create(AuthApi::class.java), store)
        val vm = AuthViewModel(
            authRepository = repo,
            deviceId = "test-device-1",
            sessionExpiredEvents = MutableSharedFlow(),
        )
        awaitCondition { !vm.uiState.value.isCheckingSession }
        return vm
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
    fun registrationFlow_preservesDraftAndOrdersNfcBeforeFaceBeforePin() {
        server.enqueue(MockResponse().setResponseCode(200).setBody("""{"success":true,"data":{}}"""))
        server.enqueue(
            MockResponse().setResponseCode(200).setBody(
                """{"success":true,"data":{"phoneNumber":"0987654321","verified":true,"otpToken":"otp-jwt-1"}}""",
            ),
        )
        server.enqueue(
            MockResponse().setResponseCode(201).setBody(
                """{"success":true,"data":{"accessToken":"acc-new","refreshToken":"ref-new","userId":"u-new","phoneNumber":"0987654321","fullName":"Nguyễn Văn A"}}""",
            ),
        )

        val vm = createViewModel()
        vm.startRegistrationFlow()
        assertEquals(AuthScreenMode.TERMS_GATE, vm.uiState.value.mode)

        vm.acceptTermsForRegistration()
        assertEquals(AuthScreenMode.REGISTER, vm.uiState.value.mode)
        assertTrue(vm.uiState.value.termsAcceptedForRegistration)

        vm.openTermsGateFromRegistration(
            phoneNumber = "0987 654 321",
            fullName = "Nguyễn Văn A",
            email = "a@gmail.com",
            password = "Secret@123",
            referralCode = "SEN10",
        )
        assertEquals(AuthScreenMode.TERMS_GATE, vm.uiState.value.mode)

        vm.navigateBackFromCurrentMode()
        assertEquals(AuthScreenMode.REGISTER, vm.uiState.value.mode)
        assertEquals("Nguyễn Văn A", vm.uiState.value.pendingRegistration?.fullName)

        vm.initiateRegistration(
            phoneNumber = "0987 654 321",
            fullName = "Nguyễn Văn A",
            email = "a@gmail.com",
            password = "Secret@123",
            referralCode = "sen10",
        )
        awaitCondition { !vm.uiState.value.isLoading && vm.uiState.value.mode == AuthScreenMode.OTP_VERIFY }
        assertEquals("0987654321", vm.uiState.value.pendingRegistration?.phoneNumber)
        assertEquals("SEN10", vm.uiState.value.pendingRegistration?.referralCode)

        // Back from OTP_VERIFY returns to REGISTER preserving draft
        vm.navigateBackFromCurrentMode()
        assertEquals(AuthScreenMode.REGISTER, vm.uiState.value.mode)
        assertEquals("0987654321", vm.uiState.value.pendingRegistration?.phoneNumber)

        vm.switchMode(AuthScreenMode.OTP_VERIFY)
        val verifyErr = AtomicReference<String?>(null)
        vm.verifyRegistrationOtpAndCreateAccount("123456") { verifyErr.set(it) }
        awaitCondition { !vm.uiState.value.isLoading && vm.uiState.value.mode == AuthScreenMode.ONBOARDING_EKYC_CARD_SCAN }
        assertNull(verifyErr.get())
        assertNotNull(vm.uiState.value.pendingSession)
        assertNull(vm.uiState.value.pendingRegistration)

        // Verify NFC Back returns to Card Scan (never jumps forward)
        vm.switchMode(AuthScreenMode.ONBOARDING_EKYC_NFC)
        vm.navigateBackFromCurrentMode()
        assertEquals(AuthScreenMode.ONBOARDING_EKYC_CARD_SCAN, vm.uiState.value.mode)

        // Verify Face Liveness Back returns to NFC (never jumps forward to SET_PIN)
        vm.switchMode(AuthScreenMode.ONBOARDING_EKYC_LIVENESS)
        vm.navigateBackFromCurrentMode()
        assertEquals(AuthScreenMode.ONBOARDING_EKYC_NFC, vm.uiState.value.mode)

        // Verify SET_PIN Back returns to Face Liveness (never bypasses into Home)
        vm.switchMode(AuthScreenMode.SET_PIN)
        vm.navigateBackFromCurrentMode()
        assertEquals(AuthScreenMode.ONBOARDING_EKYC_LIVENESS, vm.uiState.value.mode)
        assertNull(vm.uiState.value.session)
    }

    @Test
    fun verifyRegistrationOtp_skipsReVerifyAfterTransientRegisterFailure() {
        server.enqueue(MockResponse().setResponseCode(200).setBody("""{"success":true,"data":{}}"""))
        server.enqueue(
            MockResponse().setResponseCode(200).setBody(
                """{"success":true,"data":{"phoneNumber":"0987654321","verified":true,"otpToken":"otp-jwt-1"}}""",
            ),
        )
        server.enqueue(
            MockResponse().setResponseCode(500).setBody("""{"success":false,"message":"Tạm thời gián đoạn"}"""),
        )
        server.enqueue(
            MockResponse().setResponseCode(201).setBody(
                """{"success":true,"data":{"accessToken":"acc-retry","refreshToken":"ref-retry","userId":"u-2","phoneNumber":"0987654321","fullName":"Tran B"}}""",
            ),
        )

        val vm = createViewModel()
        vm.startRegistrationFlow()
        vm.acceptTermsForRegistration()
        vm.initiateRegistration("0987654321", "Tran B", "b@gmail.com", "Secret@123")
        awaitCondition { !vm.uiState.value.isLoading && vm.uiState.value.mode == AuthScreenMode.OTP_VERIFY }

        val firstErr = AtomicReference<String?>(null)
        vm.verifyRegistrationOtpAndCreateAccount("654321") { firstErr.set(it) }
        awaitCondition { !vm.uiState.value.isLoading && firstErr.get() != null }
        assertEquals(AuthScreenMode.OTP_VERIFY, vm.uiState.value.mode)
        assertTrue(vm.uiState.value.pendingRegistration?.otpVerified == true)

        val retryErr = AtomicReference<String?>(null)
        vm.verifyRegistrationOtpAndCreateAccount("654321") { retryErr.set(it) }
        awaitCondition { !vm.uiState.value.isLoading && vm.uiState.value.mode == AuthScreenMode.ONBOARDING_EKYC_CARD_SCAN }
        assertNull(retryErr.get())

        // Exact 4 HTTP calls: sendOtp -> verifyOtp -> register(500) -> register(201)
        assertEquals(4, server.requestCount)
        assertEquals("/api/v1/auth/otp/send", server.takeRequest().path)
        assertEquals("/api/v1/auth/otp/verify", server.takeRequest().path)
        assertEquals("/api/v1/auth/register", server.takeRequest().path)
        assertEquals("/api/v1/auth/register", server.takeRequest().path)
    }

    @Test
    fun resendRegistrationOtp_resetsOtpVerifiedFlag() {
        server.enqueue(MockResponse().setResponseCode(200).setBody("""{"success":true,"data":{}}"""))
        server.enqueue(
            MockResponse().setResponseCode(200).setBody(
                """{"success":true,"data":{"phoneNumber":"0987654321","verified":true,"otpToken":"otp-jwt-1"}}""",
            ),
        )
        server.enqueue(MockResponse().setResponseCode(500).setBody("""{"success":false,"message":"Err"}"""))
        server.enqueue(MockResponse().setResponseCode(200).setBody("""{"success":true,"data":{}}"""))

        val vm = createViewModel()
        vm.initiateRegistration("0987654321", "Tran B", "b@gmail.com", "Secret@123")
        awaitCondition { !vm.uiState.value.isLoading && vm.uiState.value.mode == AuthScreenMode.OTP_VERIFY }

        val verifyErr = AtomicReference<String?>(null)
        vm.verifyRegistrationOtpAndCreateAccount("654321") { verifyErr.set(it) }
        awaitCondition { !vm.uiState.value.isLoading && verifyErr.get() != null }
        assertTrue(vm.uiState.value.pendingRegistration?.otpVerified == true)

        val resendDone = AtomicBoolean(false)
        val resendOk = AtomicBoolean(false)
        vm.resendRegistrationOtp { ok, _ ->
            resendOk.set(ok)
            resendDone.set(true)
        }
        awaitCondition { !vm.uiState.value.isResendingOtp && resendDone.get() }
        assertTrue(resendOk.get())
        assertFalse(vm.uiState.value.pendingRegistration?.otpVerified == true)
    }

    @Test
    fun submitOnboardingPin_appliesReferralCodeAfterPinCreation() {
        server.enqueue(MockResponse().setResponseCode(200).setBody("""{"success":true,"data":{}}"""))
        server.enqueue(
            MockResponse().setResponseCode(200).setBody(
                """{"success":true,"data":{"phoneNumber":"0987654321","verified":true,"otpToken":"otp-jwt-1"}}""",
            ),
        )
        server.enqueue(
            MockResponse().setResponseCode(201).setBody(
                """{"success":true,"data":{"accessToken":"acc-pin","refreshToken":"ref-pin","userId":"u-pin","phoneNumber":"0987654321","fullName":"Nguyen Van Pin"}}""",
            ),
        )
        server.enqueue(MockResponse().setResponseCode(200).setBody("""{"success":true,"data":{}}"""))
        server.enqueue(MockResponse().setResponseCode(200).setBody("""{"success":true,"data":{}}"""))

        val vm = createViewModel()
        vm.initiateRegistration(
            phoneNumber = "0987654321",
            fullName = "Nguyen Van Pin",
            email = "pin@gmail.com",
            password = "Secret@123",
            referralCode = "sen10",
        )
        awaitCondition { !vm.uiState.value.isLoading && vm.uiState.value.mode == AuthScreenMode.OTP_VERIFY }

        val verifyErr = AtomicReference<String?>(null)
        vm.verifyRegistrationOtpAndCreateAccount("654321") { verifyErr.set(it) }
        awaitCondition { !vm.uiState.value.isLoading && vm.uiState.value.mode == AuthScreenMode.ONBOARDING_EKYC_CARD_SCAN }
        assertNull(verifyErr.get())
        assertEquals("SEN10", vm.uiState.value.postRegisterReferralCode)

        var pinError: String? = null
        var pinSucceeded = false
        vm.submitOnboardingPin(
            pin = "258014",
            onError = { pinError = it },
            onSuccess = { pinSucceeded = true },
        )
        awaitCondition { pinSucceeded && !vm.uiState.value.isLoading }

        assertNull(pinError)
        assertNotNull(vm.uiState.value.session)
        assertNull(vm.uiState.value.postRegisterReferralCode)
        assertEquals(5, server.requestCount)
        assertEquals("/api/v1/auth/otp/send", server.takeRequest().path)
        assertEquals("/api/v1/auth/otp/verify", server.takeRequest().path)
        assertEquals("/api/v1/auth/register", server.takeRequest().path)
        assertEquals("/api/v1/users/pin/set", server.takeRequest().path)
        assertEquals("/api/v1/referrals/apply", server.takeRequest().path)
    }

    @Test
    fun completeOnboardingAndSubmitPin_blockAuthBypassWhenPendingSessionNull() = runBlocking {
        val futurePayload = Base64.getUrlEncoder().withoutPadding()
            .encodeToString("""{"sub":"u-locked","exp":4102444800}""".toByteArray())
        val validLockedJwt = "eyJhbGciOiJIUzI1NiJ9.$futurePayload.sig"

        val store = InMemoryTokenStore(
            initialAccessToken = validLockedJwt,
            initialRefreshToken = "ref-locked",
        ).apply {
            putValue(SessionKeys.PHONE_NUMBER, "0987654321")
            putValue(SessionKeys.FULL_NAME, "Locked User")
        }

        val vm = createViewModel(store)
        assertNull(vm.uiState.value.session)

        vm.completeOnboardingToHome()
        assertNull(vm.uiState.value.session)
        assertEquals(AuthScreenMode.LOGIN, vm.uiState.value.mode)

        var pinError: String? = null
        var pinSucceeded = false
        vm.submitOnboardingPin(
            pin = "258014",
            onError = { pinError = it },
            onSuccess = { pinSucceeded = true },
        )
        assertFalse(pinSucceeded)
        assertNotNull(pinError)
        assertEquals(0, server.requestCount)
    }
}
