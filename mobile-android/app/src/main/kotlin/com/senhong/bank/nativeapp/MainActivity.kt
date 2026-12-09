package com.senhong.bank.nativeapp

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import android.widget.Toast
import androidx.activity.compose.BackHandler
import androidx.activity.compose.ReportDrawnWhen
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.content.ContextCompat
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.EnterTransition
import androidx.compose.animation.ExitTransition
import androidx.compose.animation.SizeTransform
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.SaveableStateHolder
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.zIndex
import androidx.fragment.app.FragmentActivity
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.senhong.bank.core.data.repository.UserSession
import com.senhong.bank.core.model.AppResult
import kotlinx.coroutines.launch
import com.senhong.bank.core.designsystem.components.AppMotionTokens
import com.senhong.bank.core.designsystem.components.LiquidGlassBottomBar
import com.senhong.bank.core.designsystem.components.SenMainTab
import com.senhong.bank.core.designsystem.components.ThemeMeshBackground
import com.senhong.bank.core.designsystem.theme.AppButtonFinish
import com.senhong.bank.core.designsystem.theme.SenHongTheme
import com.senhong.bank.core.designsystem.theme.SenThemePresets
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.model.TransactionEntity
import com.senhong.bank.nativeapp.feature.auth.AuthActions
import com.senhong.bank.nativeapp.feature.auth.AuthLoginBgConfig
import com.senhong.bank.nativeapp.feature.auth.AuthRoutes
import com.senhong.bank.nativeapp.feature.auth.AuthScreen
import com.senhong.bank.nativeapp.feature.auth.AuthScreenMode
import com.senhong.bank.nativeapp.feature.auth.AuthViewModel
import com.senhong.bank.nativeapp.feature.auth.ForgotPasswordScreen
import com.senhong.bank.nativeapp.feature.auth.ForgotPinScreen
import com.senhong.bank.nativeapp.feature.auth.OtpVerificationScreen
import com.senhong.bank.nativeapp.feature.auth.ResetPasswordScreen
import com.senhong.bank.nativeapp.feature.auth.SetPinScreen
import com.senhong.bank.nativeapp.feature.auth.TermsOfServiceScreen
import com.senhong.bank.nativeapp.feature.cards.CardsScreen
import com.senhong.bank.nativeapp.feature.ekyc.CccdCardScannerScreen
import com.senhong.bank.nativeapp.feature.ekyc.FaceLivenessScreen
import com.senhong.bank.nativeapp.feature.ekyc.NfcCccdScreen
import com.senhong.bank.nativeapp.feature.ekyc.Qd2345FaceVerifyDialog
import com.senhong.ekyc_sdk.card.CardScanMode
import com.senhong.bank.nativeapp.feature.finance.BillPaymentScreen
import com.senhong.bank.nativeapp.feature.finance.LoanScheduleScreen
import com.senhong.bank.nativeapp.feature.finance.QuickLoanScreen
import com.senhong.bank.nativeapp.feature.finance.SavingsDetailScreen
import com.senhong.bank.nativeapp.feature.finance.SavingsScreen
import com.senhong.bank.nativeapp.feature.flows.DepositWithdrawScreen
import com.senhong.bank.nativeapp.feature.flows.InternationalFxSwiftScreen
import com.senhong.bank.nativeapp.feature.flows.MyQrScreen
import com.senhong.bank.nativeapp.feature.flows.PhoneTopupScreen
import com.senhong.bank.nativeapp.feature.history.DisputesScreen
import com.senhong.bank.nativeapp.feature.history.NotificationsScreen
import com.senhong.bank.nativeapp.feature.history.TransactionDetailScreen
import com.senhong.bank.nativeapp.feature.history.TransactionHistoryScreen
import com.senhong.bank.nativeapp.feature.history.toFallbackTransactionEntity
import com.senhong.bank.nativeapp.feature.home.HomeScreen
import com.senhong.bank.nativeapp.feature.home.HomeViewModel
import com.senhong.bank.nativeapp.feature.lifestyle.AllServicesScreen
import com.senhong.bank.nativeapp.feature.lifestyle.LifestyleOrdersScreen
import com.senhong.bank.nativeapp.feature.lifestyle.DataTopupScreen
import com.senhong.bank.nativeapp.feature.lifestyle.DigitalFlightTicketScreen
import com.senhong.bank.nativeapp.feature.lifestyle.FlightBookingScreen
import com.senhong.bank.nativeapp.feature.lifestyle.GameCardDataScreen
import com.senhong.bank.nativeapp.feature.lifestyle.ImediaFlightScreen
import com.senhong.bank.nativeapp.feature.lifestyle.SocialInsuranceScreen
import com.senhong.bank.nativeapp.feature.lifestyle.VanSoScreen
import com.senhong.bank.nativeapp.feature.lifestyle.VietlottScreen
import com.senhong.bank.nativeapp.feature.lifestyle.VuaXoSoScreen
import com.senhong.bank.nativeapp.feature.more.BankCardsScreen
import com.senhong.bank.nativeapp.feature.more.BeneficiariesScreen
import com.senhong.bank.nativeapp.feature.more.NotificationSettingsScreen
import com.senhong.bank.nativeapp.feature.more.PaymentMethodsScreen
import com.senhong.bank.nativeapp.feature.more.ReferralScreen
import com.senhong.bank.nativeapp.feature.promotions.PromoEventItem
import com.senhong.bank.nativeapp.feature.promotions.PromoFlashDealItem
import com.senhong.bank.nativeapp.feature.promotions.PromoInstallmentDealItem
import com.senhong.bank.nativeapp.feature.promotions.PromoVoucherItem
import com.senhong.bank.nativeapp.feature.promotions.PromotionCategoryScreen
import com.senhong.bank.nativeapp.feature.promotions.PromotionsScreen
import com.senhong.bank.nativeapp.feature.qr.ScanQrScreen
import com.senhong.bank.nativeapp.feature.settings.ChangePinScreen
import com.senhong.bank.nativeapp.feature.settings.DigitalSignatureScreen
import com.senhong.bank.nativeapp.feature.settings.EmailSettingsScreen
import com.senhong.bank.nativeapp.feature.settings.IdentityDocumentScreen
import com.senhong.bank.nativeapp.feature.settings.KycLevelScreen
import com.senhong.bank.nativeapp.feature.settings.MoreScreen
import com.senhong.bank.nativeapp.feature.settings.ProfileAndSecuritySubScreen
import com.senhong.bank.nativeapp.feature.settings.SecuritySettingsScreen
import com.senhong.bank.nativeapp.feature.settings.ThemeCustomizationActions
import com.senhong.bank.nativeapp.feature.settings.ThemeCustomizationState
import com.senhong.bank.nativeapp.feature.settings.ThemeSettingsScreen
import com.senhong.bank.nativeapp.feature.settings.UserProfileScreen
import com.senhong.bank.nativeapp.feature.support.AiChatScreen
import com.senhong.bank.nativeapp.feature.transfer.MoneyRequestsScreen
import com.senhong.bank.nativeapp.feature.transfer.ScheduledTransfersScreen
import com.senhong.bank.nativeapp.feature.transfer.TransferActions
import com.senhong.bank.nativeapp.feature.transfer.TransferRoutes
import com.senhong.bank.nativeapp.feature.transfer.TransferScreen
import com.senhong.bank.nativeapp.feature.transfer.TransferStep
import com.senhong.bank.nativeapp.feature.transfer.TransferViewModel
import com.senhong.bank.nativeapp.feature.transfer.TransferWalletConfig
import io.github.itshedimisawi.vitro.glassBackdrop
import io.github.itshedimisawi.vitro.rememberGlassBackdrop
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.map
import java.io.File
import java.math.BigDecimal

class MainActivity : FragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        val app = application as SenHongApplication
        setContent {
            SenHongNativeRoot(app = app)
        }
    }
}

@Composable
private fun SenHongNativeRoot(app: SenHongApplication) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val appPrefs = remember(context) { AppPreferences(context) }

    var selectedPresetId by rememberSaveable { mutableStateOf(appPrefs.selectedPresetId) }
    var isDarkMode by rememberSaveable { mutableStateOf(appPrefs.isDarkMode) }
    var buttonFinishId by rememberSaveable { mutableStateOf(appPrefs.buttonFinishId) }
    var loginBgId by rememberSaveable { mutableStateOf(appPrefs.loginBackgroundId) }
    var customLoginBgPath by rememberSaveable { mutableStateOf(appPrefs.customLoginBackgroundPath) }
    var heroBannerId by rememberSaveable { mutableStateOf(appPrefs.heroBannerId) }
    var customHeroBannerPath by rememberSaveable { mutableStateOf(appPrefs.customHeroBannerPath) }
    var syncHeroWithTheme by rememberSaveable { mutableStateOf(appPrefs.syncHeroWithTheme) }
    var hideBalance by rememberSaveable { mutableStateOf(appPrefs.hideBalance) }
    var rememberedPhone by rememberSaveable { mutableStateOf(appPrefs.lastLoginPhone) }
    var rememberedName by rememberSaveable { mutableStateOf(appPrefs.lastLoginName) }

    var selectedTabName by rememberSaveable { mutableStateOf(SenMainTab.HOME.name) }
    var activeRoute by rememberSaveable { mutableStateOf<String?>(null) }
    var routeBackStack by rememberSaveable { mutableStateOf("") }
    var overlayForward by remember { mutableStateOf(true) }
    var authSubRoute by rememberSaveable { mutableStateOf<String?>(null) }
    var forgotResetPhone by rememberSaveable { mutableStateOf("") }
    var selectedSavingsId by rememberSaveable { mutableStateOf("") }
    var selectedLoanId by rememberSaveable { mutableStateOf("") }
    var selectedTx by remember { mutableStateOf<TransactionEntity?>(null) }
    var promoCatKey by rememberSaveable { mutableStateOf<String?>(null) }
    var promoCatPromos by remember { mutableStateOf<List<PromoVoucherItem>>(emptyList()) }
    var promoCatFlash by remember { mutableStateOf<List<PromoFlashDealItem>>(emptyList()) }
    var promoCatInstallments by remember { mutableStateOf<List<PromoInstallmentDealItem>>(emptyList()) }
    var promoCatEvents by remember { mutableStateOf<List<PromoEventItem>>(emptyList()) }

    val themeState = ThemeCustomizationState(
        selectedPresetId = selectedPresetId,
        isDarkMode = isDarkMode,
        buttonFinish = AppButtonFinish.fromId(buttonFinishId),
        heroBannerId = heroBannerId,
        customHeroBannerPath = customHeroBannerPath,
        loginBgId = loginBgId,
        customLoginBgPath = customLoginBgPath,
        syncHeroWithTheme = syncHeroWithTheme,
    )
    val themeActions = ThemeCustomizationActions(
        onSelectPreset = { presetId ->
            selectedPresetId = presetId
            appPrefs.selectedPresetId = presetId
            if (isDarkMode) {
                isDarkMode = false
                appPrefs.isDarkMode = false
            }
            if (syncHeroWithTheme) {
                val linked = SenThemePresets.byId(presetId).linkedHeroBannerId
                heroBannerId = linked
                appPrefs.heroBannerId = linked
                loginBgId = linked
                appPrefs.loginBackgroundId = linked
            }
        },
        onToggleDarkMode = { dark ->
            isDarkMode = dark
            appPrefs.isDarkMode = dark
            if (syncHeroWithTheme) {
                val targetBackdrop = if (dark) {
                    "crimson_aura"
                } else {
                    SenThemePresets.byId(selectedPresetId).linkedHeroBannerId
                }
                heroBannerId = targetBackdrop
                appPrefs.heroBannerId = targetBackdrop
                loginBgId = targetBackdrop
                appPrefs.loginBackgroundId = targetBackdrop
            }
        },
        onSelectButtonFinish = { finish ->
            buttonFinishId = finish.id
            appPrefs.buttonFinishId = finish.id
        },
        onToggleSyncHeroWithTheme = { sync ->
            syncHeroWithTheme = sync
            appPrefs.syncHeroWithTheme = sync
            if (sync) {
                val targetBackdrop = if (isDarkMode) {
                    "crimson_aura"
                } else {
                    SenThemePresets.byId(selectedPresetId).linkedHeroBannerId
                }
                heroBannerId = targetBackdrop
                appPrefs.heroBannerId = targetBackdrop
                loginBgId = targetBackdrop
                appPrefs.loginBackgroundId = targetBackdrop
            }
        },
        onSelectHeroPreset = { option ->
            heroBannerId = option.id
            appPrefs.heroBannerId = option.id
            if (syncHeroWithTheme) {
                if (option.id == "crimson_aura") {
                    isDarkMode = true
                    appPrefs.isDarkMode = true
                    loginBgId = "crimson_aura"
                    appPrefs.loginBackgroundId = "crimson_aura"
                } else if (!option.linkedThemePresetId.isNullOrBlank()) {
                    selectedPresetId = option.linkedThemePresetId
                    appPrefs.selectedPresetId = option.linkedThemePresetId
                    if (isDarkMode) {
                        isDarkMode = false
                        appPrefs.isDarkMode = false
                    }
                    loginBgId = option.id
                    appPrefs.loginBackgroundId = option.id
                }
            }
        },
        onSaveCustomHeroPath = { path ->
            customHeroBannerPath = path
            appPrefs.customHeroBannerPath = path
            heroBannerId = "custom"
            appPrefs.heroBannerId = "custom"
        },
        onClearCustomHeroPath = {
            customHeroBannerPath?.let { runCatching { File(it).delete() } }
            customHeroBannerPath = null
            appPrefs.customHeroBannerPath = null
            val fallbackId = if (isDarkMode) {
                "crimson_aura"
            } else {
                SenThemePresets.byId(selectedPresetId).linkedHeroBannerId
            }
            heroBannerId = fallbackId
            appPrefs.heroBannerId = fallbackId
        },
        onResetHeroDefault = {
            heroBannerId = "tropical_beach"
            appPrefs.heroBannerId = "tropical_beach"
            if (syncHeroWithTheme) {
                selectedPresetId = SenThemePresets.DEFAULT_PRESET_ID
                appPrefs.selectedPresetId = SenThemePresets.DEFAULT_PRESET_ID
                isDarkMode = false
                appPrefs.isDarkMode = false
                loginBgId = "tropical_beach"
                appPrefs.loginBackgroundId = "tropical_beach"
            }
        },
        onSelectLoginPreset = { option ->
            loginBgId = option.id
            appPrefs.loginBackgroundId = option.id
            if (syncHeroWithTheme) {
                if (option.id == "crimson_aura") {
                    isDarkMode = true
                    appPrefs.isDarkMode = true
                    heroBannerId = "crimson_aura"
                    appPrefs.heroBannerId = "crimson_aura"
                } else if (!option.linkedThemePresetId.isNullOrBlank()) {
                    selectedPresetId = option.linkedThemePresetId
                    appPrefs.selectedPresetId = option.linkedThemePresetId
                    if (isDarkMode) {
                        isDarkMode = false
                        appPrefs.isDarkMode = false
                    }
                    heroBannerId = option.id
                    appPrefs.heroBannerId = option.id
                }
            }
        },
        onSaveCustomLoginPath = { path ->
            customLoginBgPath = path
            appPrefs.customLoginBackgroundPath = path
            loginBgId = "custom"
            appPrefs.loginBackgroundId = "custom"
        },
        onClearCustomLoginPath = {
            customLoginBgPath?.let { runCatching { File(it).delete() } }
            customLoginBgPath = null
            appPrefs.customLoginBackgroundPath = null
            val fallbackId = if (isDarkMode) {
                "crimson_aura"
            } else {
                SenThemePresets.byId(selectedPresetId).linkedHeroBannerId
            }
            loginBgId = fallbackId
            appPrefs.loginBackgroundId = fallbackId
        },
        onResetLoginDefault = {
            loginBgId = "tropical_beach"
            appPrefs.loginBackgroundId = "tropical_beach"
            if (syncHeroWithTheme) {
                selectedPresetId = SenThemePresets.DEFAULT_PRESET_ID
                appPrefs.selectedPresetId = SenThemePresets.DEFAULT_PRESET_ID
                isDarkMode = false
                appPrefs.isDarkMode = false
                heroBannerId = "tropical_beach"
                appPrefs.heroBannerId = "tropical_beach"
            }
        },
    )

    fun pushRoute(route: String) {
        val current = activeRoute
        if (current != null && current != route) {
            val prev = if (routeBackStack.isBlank()) emptyList() else routeBackStack.split("|")
            routeBackStack = (prev + current).joinToString("|")
        }
        overlayForward = true
        activeRoute = route
    }

    fun popRoute() {
        overlayForward = false
        val stack = if (routeBackStack.isBlank()) emptyList() else routeBackStack.split("|")
        if (stack.isNotEmpty()) {
            activeRoute = stack.last()
            routeBackStack = stack.dropLast(1).joinToString("|")
        } else {
            activeRoute = null
        }
    }

    fun goHome() {
        overlayForward = false
        selectedTx = null
        routeBackStack = ""
        activeRoute = null
        selectedTabName = SenMainTab.HOME.name
    }

    val authViewModel: AuthViewModel = viewModel(
        factory = AuthViewModel.Factory(
            authRepository = app.authRepository,
            deviceId = app.deviceId,
            sessionExpiredEvents = app.networkStack.refreshCoordinator.sessionExpiredEvents,
        ),
    )
    val homeViewModel: HomeViewModel = viewModel(
        factory = HomeViewModel.Factory(
            walletRepository = app.walletRepository,
            realtimeClient = app.realtimeClient,
            promotionRepository = app.promotionRepository,
            notificationRepository = app.notificationRepository,
            profileSupportRepository = app.profileSupportRepository,
        ),
    )
    val transferViewModel: TransferViewModel = viewModel(
        factory = TransferViewModel.Factory(
            transferRepository = app.transferRepository,
            ekycAiRepository = app.ekycAiRepository,
        ),
    )

    val authState by authViewModel.uiState.collectAsStateWithLifecycle()
    val homeState by homeViewModel.uiState.collectAsStateWithLifecycle()

    ReportDrawnWhen { !authState.isCheckingSession }

    val notificationPermissionLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.RequestPermission(),
    ) { _ -> }

    LaunchedEffect(authState.session?.accessToken) {
        val activeSession = authState.session ?: return@LaunchedEffect
        if (activeSession.accessToken.isNotBlank()) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED
            ) {
                notificationPermissionLauncher.launch(Manifest.permission.POST_NOTIFICATIONS)
            }
            app.authRepository.syncPushDevice(app.deviceId)
        }
    }

    // Lưu tên & SĐT phiên đăng nhập thành công gần nhất cho màn Login Masked (khi người dùng bật Ghi nhớ)
    LaunchedEffect(authState.session, authState.savedPhone) {
        val s = authState.session
        if (s != null && s.phoneNumber.isNotBlank() && !authState.savedPhone.isNullOrBlank()) {
            appPrefs.saveRememberedAccount(s.phoneNumber, s.fullName)
            rememberedPhone = s.phoneNumber
            rememberedName = s.fullName
        }
    }

    val selectedTab = SenMainTab.valueOf(selectedTabName)

    fun normalizeRoute(raw: String): String = when (raw.trim()) {
        "/promotions" -> "tab:promotions"
        "/more" -> "tab:more"
        "/cards" -> "tab:cards"
        "/transfer" -> "transfer"
        "/transfer/request", "/money-requests" -> "money_requests"
        "/bills/phone-recharge" -> "topup"
        "/bills" -> "bills"
        "/bills/savings", "/savings", "/savings/detail", "/lucky-account" -> "savings"
        "/bills/quick-loan", "/loan/schedule" -> "loans"
        "/bills/lottery", "/vietlott" -> "vietlott"
        "/vua-xo-so" -> "vua_xo_so"
        "/data-topup" -> "data_4g"
        "/digital-flight" -> "digital_flight"
        "/imedia-flight" -> "flight"
        "/flight-booking" -> "flight_booking"
        "/game-cards" -> "game_card"
        "/van-so" -> "van_so"
        "/all-services" -> "all_services"
        "/atm-withdrawal", "/withdraw" -> "withdraw"
        "/deposit" -> "deposit"
        "/international-transfer" -> "fx_swift"
        "/social-insurance" -> "insurance"
        "/notifications" -> "notifications"
        "/notifications/settings" -> "notification_settings"
        "/support/live-chat" -> "ai_chat"
        "/support/help-center" -> "help_center"
        "/history" -> "history"
        "/my-qr" -> "my_qr"
        "/scan-qr" -> "scan_qr"
        "/beneficiaries" -> "beneficiaries"
        "/referral" -> "referral"
        "/profile" -> "profile"
        "/profile/identity" -> "identity_document"
        "/profile/kyc-level" -> "kyc_level"
        "/profile/ekyc" -> "face_liveness"
        "/profile/digital-signature" -> "digital_signature"
        "/profile/email-settings" -> "email_settings"
        "/profile/nfc-reader" -> "nfc_cccd"
        "/settings" -> "settings_theme"
        "/settings/security" -> "security_settings"
        "/settings/devices" -> "devices"
        "/settings/change-pin" -> "change_pin"
        "/auth/terms" -> "terms"
        "/auth/forgot-pin" -> "forgot_pin"
        "/auth/forgot-password" -> "change_password"
        "/auth/login", "/auth/register" -> "security_settings"
        "/payment-methods", "/funding-sources" -> "payment_methods"
        "/bank-cards" -> "bank_cards"
        "/scheduled-transfers" -> "scheduled_transfers"
        "/disputes" -> "disputes"
        "/lifestyle-orders" -> "lifestyle_orders"
        else -> when {
            raw.startsWith("/promotions/category/") -> {
                promoCatKey = raw.removePrefix("/promotions/category/")
                "promo_category"
            }
            raw.startsWith("/bills/") -> "bills"
            else -> raw
        }
    }

    fun navigateTo(route: String) {
        val normalized = normalizeRoute(route)
        when (normalized) {
            "tab:cards" -> {
                routeBackStack = ""
                activeRoute = null
                selectedTabName = SenMainTab.CARDS.name
            }
            "tab:promotions" -> {
                routeBackStack = ""
                activeRoute = null
                selectedTabName = SenMainTab.PROMOTIONS.name
            }
            "tab:more" -> {
                routeBackStack = ""
                activeRoute = null
                selectedTabName = SenMainTab.MORE.name
            }
            else -> {
                if (normalized == "transfer") transferViewModel.reset()
                pushRoute(normalized)
            }
        }
    }

    // Xử lý nút Back hệ thống Android trên mọi màn hình con & tab
    BackHandler(
        enabled = selectedTx != null ||
            activeRoute != null ||
            authSubRoute != null ||
            (authState.session == null && authState.mode != AuthScreenMode.LOGIN) ||
            (authState.session != null && selectedTab != SenMainTab.HOME),
    ) {
        when {
            selectedTx != null -> selectedTx = null
            activeRoute == "transfer" -> {
                if (!transferViewModel.goBack()) {
                    transferViewModel.reset()
                    popRoute()
                }
            }
            activeRoute != null -> popRoute()
            authSubRoute == "reset_password" -> authSubRoute = "forgot_password"
            authSubRoute != null -> authSubRoute = null
            authState.session == null && authState.mode != AuthScreenMode.LOGIN -> {
                authViewModel.navigateBackFromCurrentMode()
            }
            selectedTab != SenMainTab.HOME -> selectedTabName = SenMainTab.HOME.name
        }
    }

    // Tự động bật FLAG_SECURE (chống chụp/quay màn hình) tại các màn nhạy cảm, tách scope đọc state để không recompose Root.
    SensitiveScreenWindowEffect(
        isSessionMissing = authState.session == null,
        activeRoute = activeRoute,
        transferViewModel = transferViewModel,
    )

    val isCameraRouteActive = activeRoute == "scan_qr" ||
        activeRoute == "cccd_scan" ||
        activeRoute == "face_liveness" ||
        (authState.session == null && authSubRoute == null && (
            authState.mode == AuthScreenMode.ONBOARDING_EKYC_CARD_SCAN ||
                authState.mode == AuthScreenMode.ONBOARDING_EKYC_LIVENESS
            ))

    CameraWindowBackgroundEffect(isCameraActive = isCameraRouteActive)

    SenHongTheme(
        presetId = selectedPresetId,
        isDarkMode = isDarkMode,
        buttonFinish = AppButtonFinish.fromId(buttonFinishId),
    ) {
        val glassBackdrop = rememberGlassBackdrop()
        val tabStateHolder = rememberSaveableStateHolder()
        val activeTx = selectedTx

        val isCameraScreen = activeRoute == "scan_qr" ||
            activeRoute == "cccd_scan" ||
            activeRoute == "face_liveness" ||
            (authState.session == null && authSubRoute == null && (
                authState.mode == AuthScreenMode.ONBOARDING_EKYC_CARD_SCAN ||
                    authState.mode == AuthScreenMode.ONBOARDING_EKYC_LIVENESS
                ))

        val topStage = if (authState.isCheckingSession || authState.session == null) {
            "auth"
        } else {
            "session"
        }

        AnimatedContent(
            targetState = topStage,
            transitionSpec = {
                fadeIn(tween(260, easing = AppMotionTokens.SilkCubic)) togetherWith
                    fadeOut(tween(200, easing = AppMotionTokens.ExitCubic))
            },
            label = "senhong_top_stage",
        ) { stage ->
            if (stage == "auth") {
                val authStageKey = if (authState.isCheckingSession) {
                    "splash"
                } else {
                    "auth:${authSubRoute ?: authState.mode.name}"
                }
                Box(modifier = Modifier.fillMaxSize()) {
                    if (!isCameraScreen && authStageKey != "auth:notifications") {
                        ThemeMeshBackground(animate = false)
                    }
                    AnimatedContent(
                        targetState = authStageKey,
                        transitionSpec = {
                            val initCam = isCameraRouteKey(initialState)
                            val targetCam = isCameraRouteKey(targetState)
                            if (isCameraScreen || initCam || targetCam) {
                                EnterTransition.None togetherWith ExitTransition.None
                            } else {
                                val isAuthBack = targetState == "auth:LOGIN" ||
                                    (initialState == "auth:reset_password" && targetState == "auth:forgot_password")
                                val dir = if (isAuthBack) -1 else 1
                                (slideInHorizontally(tween(250, easing = AppMotionTokens.SilkCubic)) { (it / 5) * dir } +
                                    fadeIn(tween(210, easing = AppMotionTokens.SilkCubic))) togetherWith
                                    (slideOutHorizontally(tween(220, easing = AppMotionTokens.ExitCubic)) { -(it / 8) * dir } +
                                        fadeOut(tween(180, easing = AppMotionTokens.ExitCubic)))
                            }
                        },
                        label = "senhong_auth_transition",
                    ) { targetKey ->
                        when {
                            targetKey == "splash" -> {
                                Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                                    CircularProgressIndicator(color = SenTheme.tokens.brandPrimary)
                                }
                            }

                        targetKey.startsWith("auth:") -> {
                            fun navigateAuthSubRoute(target: String) {
                                when (target) {
                                    "login" -> {
                                        authSubRoute = null
                                        authViewModel.switchMode(AuthScreenMode.LOGIN)
                                    }
                                    "register" -> {
                                        authSubRoute = null
                                        authViewModel.startRegistrationFlow()
                                    }
                                    "ekyc" -> {
                                        Toast.makeText(
                                            context,
                                            "Vui lòng đăng nhập để thực hiện xác thực khuôn mặt eKYC.",
                                            Toast.LENGTH_SHORT,
                                        ).show()
                                    }
                                    else -> authSubRoute = target
                                }
                            }

                            when (targetKey.removePrefix("auth:")) {
                                "forgot_password" -> ForgotPasswordScreen(
                                    authRepository = app.authRepository,
                                    defaultPhone = rememberedPhone.orEmpty(),
                                    onOtpSent = { sentPhone ->
                                        forgotResetPhone = sentPhone
                                        authSubRoute = "reset_password"
                                    },
                                    onNavigateAuthRoute = ::navigateAuthSubRoute,
                                    onBack = { authSubRoute = null },
                                )
                                "reset_password" -> ResetPasswordScreen(
                                    phoneNumber = forgotResetPhone,
                                    authRepository = app.authRepository,
                                    onResetSuccess = {
                                        authSubRoute = null
                                        authViewModel.switchMode(AuthScreenMode.LOGIN)
                                    },
                                    onNavigateAuthRoute = ::navigateAuthSubRoute,
                                    onBack = { authSubRoute = "forgot_password" },
                                )
                                "forgot_pin" -> ForgotPinScreen(
                                    defaultPhone = rememberedPhone,
                                    authRepository = app.authRepository,
                                    onPinResetSuccess = { authSubRoute = null },
                                    onNavigateAuthRoute = ::navigateAuthSubRoute,
                                    onBack = { authSubRoute = null },
                                )
                                "set_pin" -> SetPinScreen(
                                    isSubmitting = authState.isLoading,
                                    showOnboardingSteps = false,
                                    onSubmitPin = { pin, onErr ->
                                        authViewModel.submitOnboardingPin(pin, onErr) {
                                            authSubRoute = null
                                            Toast.makeText(context, "Thiết lập mã PIN giao dịch thành công!", Toast.LENGTH_SHORT).show()
                                        }
                                    },
                                    onSkipToHome = {
                                        authSubRoute = null
                                        if (authState.pendingSession != null) {
                                            authViewModel.completeOnboardingToHome()
                                        } else {
                                            Toast.makeText(
                                                context,
                                                "Vui lòng đăng nhập để truy cập trang chủ.",
                                                Toast.LENGTH_SHORT,
                                            ).show()
                                            authViewModel.switchMode(AuthScreenMode.LOGIN)
                                        }
                                    },
                                    onNavigateAuthRoute = ::navigateAuthSubRoute,
                                    onBack = { authSubRoute = null },
                                )
                                "otp" -> {
                                    var publicOtpLoading by remember { mutableStateOf(false) }
                                    var publicOtpError by remember { mutableStateOf<String?>(null) }
                                    val targetPhone = rememberedPhone.orEmpty()
                                    LaunchedEffect(targetPhone) {
                                        if (targetPhone.isNotBlank()) {
                                            app.authRepository.sendOtp(phoneNumber = targetPhone, purpose = "LOGIN", skipAuth = true)
                                        }
                                    }
                                    OtpVerificationScreen(
                                        phoneNumber = targetPhone,
                                        email = null,
                                        isRegistration = false,
                                        isVerifying = publicOtpLoading,
                                        errorMessage = publicOtpError,
                                        onVerifyOtp = { code ->
                                            if (targetPhone.isBlank()) {
                                                Toast.makeText(context, "Vui lòng nhập SĐT và đăng nhập trước khi xác thực OTP.", Toast.LENGTH_SHORT).show()
                                                return@OtpVerificationScreen
                                            }
                                            scope.launch {
                                                publicOtpLoading = true
                                                publicOtpError = null
                                                when (val res = app.authRepository.verifyOtp(targetPhone, code, purpose = "LOGIN", skipAuth = true)) {
                                                    is AppResult.Success -> if (res.data.verified) {
                                                        Toast.makeText(context, "Xác thực OTP thành công!", Toast.LENGTH_SHORT).show()
                                                        authSubRoute = null
                                                    } else {
                                                        publicOtpError = "Mã OTP không hợp lệ hoặc đã hết hạn."
                                                    }
                                                    is AppResult.Failure -> publicOtpError = res.error.message
                                                }
                                                publicOtpLoading = false
                                            }
                                        },
                                        onResendOtp = {
                                            if (targetPhone.isBlank()) {
                                                Toast.makeText(context, "Vui lòng đăng nhập để đồng bộ Smart D-OTP.", Toast.LENGTH_SHORT).show()
                                            } else {
                                                scope.launch {
                                                    when (val r = app.authRepository.sendOtp(targetPhone, purpose = "LOGIN", skipAuth = true)) {
                                                        is AppResult.Success -> Toast.makeText(context, "Đã gửi lại mã OTP tới $targetPhone", Toast.LENGTH_SHORT).show()
                                                        is AppResult.Failure -> publicOtpError = r.error.message
                                                    }
                                                }
                                            }
                                        },
                                        onOpenHelpCenter = { authSubRoute = "help_center" },
                                        onBack = { authSubRoute = null },
                                    )
                                }
                                "terms" -> TermsOfServiceScreen(
                                    isRegistrationGate = false,
                                    onOpenHelpCenter = { authSubRoute = "help_center" },
                                    repository = app.profileSupportRepository,
                                    onBack = { authSubRoute = null },
                                )
                                "notifications" -> NotificationsScreen(
                                    notificationRepository = app.notificationRepository,
                                    realtimeNotifications = null,
                                    isSessionUnlocked = false,
                                    onNavigateToLogin = { authSubRoute = null },
                                    onBack = { authSubRoute = null },
                                )
                                "help_center" -> ProfileAndSecuritySubScreen(
                                    section = "help_center",
                                    repository = app.profileSupportRepository,
                                    onOpenAiChat = {
                                        Toast.makeText(context, "Vui lòng đăng nhập để trò chuyện với SenAI.", Toast.LENGTH_SHORT).show()
                                    },
                                    isAuthenticated = false,
                                    onBack = { authSubRoute = null },
                                )
                                "settings" -> ThemeSettingsScreen(
                                    state = themeState,
                                    actions = themeActions,
                                    onBack = { authSubRoute = null },
                                )
                                else -> AuthScreen(
                                    state = authState,
                                    rememberedPhone = rememberedPhone,
                                    rememberedName = rememberedName,
                                    bgConfig = AuthLoginBgConfig(
                                        loginBgId = loginBgId,
                                        customLoginBgPath = customLoginBgPath,
                                        onSelectLoginBg = { id, linkedPresetId ->
                                            loginBgId = id
                                            appPrefs.loginBackgroundId = id
                                            if (syncHeroWithTheme) {
                                                if (id == "crimson_aura") {
                                                    isDarkMode = true
                                                    appPrefs.isDarkMode = true
                                                    heroBannerId = "crimson_aura"
                                                    appPrefs.heroBannerId = "crimson_aura"
                                                } else if (!linkedPresetId.isNullOrBlank()) {
                                                    selectedPresetId = linkedPresetId
                                                    appPrefs.selectedPresetId = linkedPresetId
                                                    if (isDarkMode) {
                                                        isDarkMode = false
                                                        appPrefs.isDarkMode = false
                                                    }
                                                    heroBannerId = id
                                                    appPrefs.heroBannerId = id
                                                }
                                            }
                                        },
                                        onSaveCustomLoginBg = { path ->
                                            customLoginBgPath = path
                                            appPrefs.customLoginBackgroundPath = path
                                            loginBgId = "custom"
                                            appPrefs.loginBackgroundId = "custom"
                                        },
                                        onClearCustomLoginBg = {
                                            customLoginBgPath?.let { runCatching { File(it).delete() } }
                                            customLoginBgPath = null
                                            appPrefs.customLoginBackgroundPath = null
                                            loginBgId = "tropical_beach"
                                            appPrefs.loginBackgroundId = "tropical_beach"
                                        },
                                    ),
                                    actions = AuthActions(
                                        onClearRememberedAccount = {
                                            appPrefs.clearRememberedAccount()
                                            rememberedPhone = null
                                            rememberedName = null
                                            authViewModel.clearRememberedAccount()
                                        },
                                        onLogin = { phone, pwd, remember ->
                                            if (!remember) {
                                                appPrefs.clearRememberedAccount()
                                                rememberedPhone = null
                                                rememberedName = null
                                            }
                                            authViewModel.login(phone, pwd, remember)
                                        },
                                        onBiometricLogin = authViewModel::unlockWithBiometric,
                                        onStartRegistration = authViewModel::startRegistrationFlow,
                                        onAcceptTerms = authViewModel::acceptTermsForRegistration,
                                        onInitiateRegistration = authViewModel::initiateRegistration,
                                        onVerifyRegistrationOtp = authViewModel::verifyRegistrationOtpAndCreateAccount,
                                        onResendRegistrationOtp = authViewModel::resendRegistrationOtp,
                                        onSubmitOnboardingPin = { pin, onErr ->
                                            authViewModel.submitOnboardingPin(pin, onErr) {
                                                Toast.makeText(context, "Thiết lập mã PIN giao dịch thành công!", Toast.LENGTH_SHORT).show()
                                            }
                                        },
                                        onSkipOnboardingToHome = authViewModel::completeOnboardingToHome,
                                        onSwitchMode = authViewModel::switchMode,
                                        onOpenTermsGateFromRegistration = authViewModel::openTermsGateFromRegistration,
                                        onBackFromMode = authViewModel::navigateBackFromCurrentMode,
                                        onCancelRegistrationToLogin = authViewModel::cancelRegistrationToLogin,
                                    ),
                                    routes = AuthRoutes(
                                        onOpenForgotPassword = { authSubRoute = "forgot_password" },
                                        onOpenForgotPin = { authSubRoute = "forgot_pin" },
                                        onOpenSetPin = { authSubRoute = "set_pin" },
                                        onOpenTerms = { authSubRoute = "terms" },
                                        onOpenPublicOtp = { authSubRoute = "otp" },
                                        onOpenPublicNotifications = { authSubRoute = "notifications" },
                                        onOpenPublicHelpCenter = { authSubRoute = "help_center" },
                                        onOpenPublicSettings = { authSubRoute = "settings" },
                                    ),
                                    profileSupportRepository = app.profileSupportRepository,
                                    onOpenOnboardingCardScan = { onContinueNfc, onBack ->
                                        CccdCardScannerScreen(
                                            mode = CardScanMode.FRONT_THEN_BACK,
                                            onCompleted = { onContinueNfc() },
                                            onBack = onBack,
                                            tokenStore = app.tokenStore,
                                            isOnboarding = true,
                                            onSkipToNfc = onContinueNfc,
                                        )
                                    },
                                    onOpenOnboardingFaceEkyc = { onContinuePin, onBack ->
                                        FaceLivenessScreen(
                                            onOpenNfcCccd = { authViewModel.switchMode(AuthScreenMode.ONBOARDING_EKYC_NFC) },
                                            onBack = onBack,
                                            ekycAiRepository = app.ekycAiRepository,
                                            tokenStore = app.tokenStore,
                                            isOnboarding = true,
                                            onSkipOnboardingStep = onContinuePin,
                                        )
                                    },
                                    onOpenOnboardingNfcEkyc = { onContinueFace, onBack ->
                                        NfcCccdScreen(
                                            onBack = onBack,
                                            repository = app.profileSupportRepository,
                                            tokenStore = app.tokenStore,
                                            isOnboarding = true,
                                            onContinueOnboarding = onContinueFace,
                                            onChipPhotoRead = { photo ->
                                                appPrefs.profileAvatarLocalDataUri = photo
                                                homeViewModel.updateAvatarUrl(photo)
                                            },
                                        )
                                    },
                                )
                            }
                        }
                    }
                }
            }
            } else {
                val session = authState.session
                if (session != null) {
                    LaunchedEffect(session.accessToken) {
                        homeViewModel.bindSession(session)
                        app.authRepository.syncPushDevice(app.deviceId)
                    }
                    val overlayKey: String? = when {
                        activeTx != null -> "tx:${activeTx.id}"
                        activeRoute != null -> "route:$activeRoute"
                        else -> null
                    }
                    val isTabsVisible = overlayKey == null

                    Box(modifier = Modifier.fillMaxSize()) {
                        // Layer 1: Backdrop Liquid Glass cố định + Tab Host giữ trạng thái ấm (không detach backdrop khi chuyển màn)
                        Box(
                            modifier = Modifier
                                .fillMaxSize()
                                .glassBackdrop(glassBackdrop),
                        ) {
                            if (!isCameraScreen) {
                                ThemeMeshBackground(animate = false)
                            }
                            Box(
                                modifier = Modifier
                                    .fillMaxSize()
                                    .layout { measurable, constraints ->
                                        if (isCameraScreen) {
                                            layout(0, 0) {}
                                        } else {
                                            val placeable = measurable.measure(constraints)
                                            layout(placeable.width, placeable.height) {
                                                placeable.placeRelative(0, 0)
                                            }
                                        }
                                    },
                            ) {
                                KeepAliveTabContent(
                                    selectedTab = selectedTab,
                                    tabStateHolder = tabStateHolder,
                                ) { tab ->
                                    when (tab) {
                                        SenMainTab.HOME -> HomeScreen(
                                            session = session,
                                            state = homeState,
                                            localAvatarDataUri = appPrefs.profileAvatarLocalDataUri,
                                            hideBalance = hideBalance,
                                            heroBannerId = heroBannerId,
                                            customHeroBannerPath = customHeroBannerPath,
                                            onToggleHideBalance = {
                                                hideBalance = !hideBalance
                                                appPrefs.hideBalance = hideBalance
                                            },
                                            onRefresh = { homeViewModel.refresh(isPullToRefresh = true) },
                                            onNavigateRoute = { navigateTo(it) },
                                            onOpenMoreTab = { selectedTabName = SenMainTab.MORE.name },
                                            onMarkPromoPopupShown = homeViewModel::markPromoPopupShown,
                                            onSelectTransaction = {
                                                overlayForward = true
                                                selectedTx = it
                                            },
                                            onDismissBanner = homeViewModel::dismissBanner,
                                            autoScrollActive = isTabsVisible && selectedTab == SenMainTab.HOME,
                                        )

                                        SenMainTab.CARDS -> CardsScreen(
                                            cardRepository = app.cardRepository,
                                            onNavigateRoute = { navigateTo(it) },
                                            onOpenPromotionsTab = { selectedTabName = SenMainTab.PROMOTIONS.name },
                                            onOpenMoreTab = { selectedTabName = SenMainTab.MORE.name },
                                        )

                                        SenMainTab.PROMOTIONS -> PromotionsScreen(
                                            promotionRepository = app.promotionRepository,
                                            onNavigateRoute = { navigateTo(it) },
                                            onOpenCategory = { key, promos, flash, installments, evs ->
                                                promoCatKey = key
                                                promoCatPromos = promos
                                                promoCatFlash = flash
                                                promoCatInstallments = installments
                                                promoCatEvents = evs
                                                pushRoute("promo_category")
                                            },
                                            autoScrollActive = isTabsVisible && selectedTab == SenMainTab.PROMOTIONS,
                                        )

                                        SenMainTab.MORE -> MoreScreen(
                                            onOpenRoute = { navigateTo(it) },
                                            onLogout = {
                                                activeRoute = null
                                                selectedTx = null
                                                authViewModel.logout()
                                            },
                                        )
                                    }
                                }
                            }
                        }

                        // Layer 1b: Thanh đáy Liquid Glass giữ nguyên khúc xạ/thấu kính, trượt mượt khi mở màn con
                        AnimatedVisibility(
                            visible = isTabsVisible && !isCameraScreen,
                            enter = slideInVertically(tween(240, easing = AppMotionTokens.SilkCubic)) { it / 2 } +
                                fadeIn(tween(200, easing = AppMotionTokens.SilkCubic)),
                            exit = if (isCameraScreen) {
                                ExitTransition.None
                            } else {
                                slideOutVertically(tween(170, easing = AppMotionTokens.ExitCubic)) { it / 2 } +
                                    fadeOut(tween(140, easing = AppMotionTokens.ExitCubic))
                            },
                            modifier = Modifier.align(Alignment.BottomCenter),
                        ) {
                            LiquidGlassBottomBar(
                                selectedTab = selectedTab,
                                onTabSelected = { selectedTabName = it.name },
                                onQrScanClick = {
                                    overlayForward = true
                                    activeRoute = "scan_qr"
                                },
                                backdrop = glassBackdrop,
                            )
                        }

                        // Layer 2: Màn chức năng & chi tiết giao dịch trượt mượt đè trên Tab ấm (giữ 0ms recompose khi Back)
                        AnimatedContent(
                            targetState = overlayKey,
                            transitionSpec = {
                                val initCam = initialState?.let(::isCameraRouteKey) == true
                                val targetCam = targetState?.let(::isCameraRouteKey) == true
                                when {
                                    isCameraScreen || initCam || targetCam ->
                                        EnterTransition.None togetherWith ExitTransition.None
                                    initialState == null && targetState != null ->
                                        (slideInHorizontally(tween(280, easing = AppMotionTokens.SilkCubic)) { it / 3 } +
                                            fadeIn(tween(230, easing = AppMotionTokens.SilkCubic))) togetherWith
                                            ExitTransition.None using SizeTransform(clip = false)
                                    initialState != null && targetState == null ->
                                        EnterTransition.None togetherWith
                                            (slideOutHorizontally(tween(250, easing = AppMotionTokens.SilkCubic)) { it / 3 } +
                                                fadeOut(tween(200, easing = AppMotionTokens.ExitCubic))) using SizeTransform(clip = false)
                                    else ->
                                        (if (overlayForward) {
                                            (slideInHorizontally(tween(260, easing = AppMotionTokens.SilkCubic)) { it / 3 } +
                                                fadeIn(tween(220, easing = AppMotionTokens.SilkCubic))) togetherWith
                                                (slideOutHorizontally(tween(240, easing = AppMotionTokens.ExitCubic)) { -it / 6 } +
                                                    fadeOut(tween(180, easing = AppMotionTokens.ExitCubic)))
                                        } else {
                                            (slideInHorizontally(tween(260, easing = AppMotionTokens.SilkCubic)) { -it / 5 } +
                                                fadeIn(tween(220, easing = AppMotionTokens.SilkCubic))) togetherWith
                                                (slideOutHorizontally(tween(250, easing = AppMotionTokens.SilkCubic)) { it / 3 } +
                                                    fadeOut(tween(200, easing = AppMotionTokens.ExitCubic)))
                                        }).apply { targetContentZIndex = if (overlayForward) 1f else -1f }
                                }
                            },
                            label = "senhong_overlay_transition",
                        ) { targetKey ->
                            if (targetKey != null) {
                                val overlayIsCamera = isCameraRouteKey(targetKey)
                                Box(
                                    modifier = Modifier
                                        .fillMaxSize()
                                        .then(
                                            if (!overlayIsCamera) {
                                                Modifier.clickable(
                                                    interactionSource = remember { MutableInteractionSource() },
                                                    indication = null,
                                                    onClick = {},
                                                )
                                            } else {
                                                Modifier
                                            },
                                        ),
                                ) {
                                    if (!overlayIsCamera && targetKey != "route:ai_chat" && targetKey != "route:notifications") {
                                        ThemeMeshBackground(animate = false)
                                    }
                                    when {
                        targetKey.startsWith("tx:") -> {
                            val tx = selectedTx
                            if (tx != null) {
                                TransactionDetailScreen(
                                    transaction = tx,
                                    supportRepository = app.profileSupportRepository,
                                    walletId = homeState.wallet?.id.orEmpty(),
                                    walletRepository = app.walletRepository,
                                    transferRepository = app.transferRepository,
                                    onOpenDisputes = {
                                        selectedTx = null
                                        pushRoute("disputes")
                                    },
                                    onBack = {
                                        overlayForward = false
                                        selectedTx = null
                                    },
                                )
                            }
                        }

                        targetKey.startsWith("route:") -> {
                            val session = authState.session
                            if (session != null) {
                                val routeName = targetKey.removePrefix("route:")
                                val walletAccountNo = homeState.wallet?.accountNumber ?: session.phoneNumber
                                val walletBalance = homeState.wallet?.availableBalance ?: homeState.wallet?.balance ?: BigDecimal.ZERO
                                val dailySpentVnd = homeState.wallet?.dailySpent?.toLong() ?: 0L
                                val walletId = homeState.wallet?.id.orEmpty()

                                when (routeName) {
                                    "scan_qr" -> ScanQrScreen(
                                        transferRepository = app.transferRepository,
                                        onQrParsed = { parsed ->
                                            transferViewModel.reset()
                                            transferViewModel.updateRecipientQuery(parsed.recipientIdentifier)
                                            parsed.amount?.let { transferViewModel.updateAmount(it.toLong().toString()) }
                                            parsed.note?.let { transferViewModel.updateNote(it) }
                                            activeRoute = "transfer"
                                            transferViewModel.lookupRecipient()
                                        },
                                        onOpenManualTransfer = {
                                            transferViewModel.reset()
                                            activeRoute = "transfer"
                                        },
                                        onOpenMyQr = { activeRoute = "my_qr" },
                                        onOpenRequestTransfer = { pushRoute("money_requests") },
                                        onClose = { activeRoute = null },
                                    )

                                    "money_requests" -> MoneyRequestsScreen(
                                        transferRepository = app.transferRepository,
                                        onBack = { popRoute() },
                                        onBalanceChanged = homeViewModel::refresh,
                                        onAcceptRequest = { request ->
                                            transferViewModel.reset()
                                            transferViewModel.updateRecipientQuery(request.requesterId, autoLookup = false)
                                            transferViewModel.updateAmount(request.amount.toString())
                                            request.note?.takeIf { it.isNotBlank() }?.let { transferViewModel.updateNote(it) }
                                            pushRoute("transfer")
                                            // recipient-info của wallet-service tra cứu được cả ownerId (userId).
                                            transferViewModel.lookupRecipient(advanceWhenAmountPresent = true)
                                        },
                                    )

                                    "scheduled_transfers" -> ScheduledTransfersScreen(
                                        transferRepository = app.transferRepository,
                                        onBack = { popRoute() },
                                    )

                                    "beneficiaries" -> BeneficiariesScreen(
                                        transferRepository = app.transferRepository,
                                        onSelectRecipientPhone = { phone ->
                                            transferViewModel.updateRecipientQuery(phone)
                                            activeRoute = "transfer"
                                            transferViewModel.lookupRecipient()
                                        },
                                        onBack = { popRoute() },
                                    )

                                    "transfer" -> TransferRouteContent(
                                        session = session,
                                        walletId = walletId,
                                        walletRepository = app.walletRepository,
                                        ekycAiRepository = app.ekycAiRepository,
                                        deviceId = app.deviceId,
                                        transferViewModel = transferViewModel,
                                        homeViewModel = homeViewModel,
                                        onPushRoute = ::pushRoute,
                                        onResetActiveRoute = { activeRoute = null },
                                    )

                                    "bills" -> BillPaymentScreen(
                                        walletId = walletId,
                                        billRepository = app.billRepository,
                                        dailySpentVnd = dailySpentVnd,
                                        profileSupportRepository = app.profileSupportRepository,
                                        promotionRepository = app.promotionRepository,
                                        transferRepository = app.transferRepository,
                                        ekycAiRepository = app.ekycAiRepository,
                                        deviceId = app.deviceId,
                                        onForgotPin = { pushRoute("forgot_pin") },
                                        onBack = { activeRoute = null },
                                        onPaidSuccess = homeViewModel::refresh,
                                    )

                                    "topup" -> PhoneTopupScreen(
                                        walletId = walletId,
                                        defaultPhone = session.phoneNumber,
                                        billRepository = app.billRepository,
                                        dailySpentVnd = dailySpentVnd,
                                        transferRepository = app.transferRepository,
                                        walletRepository = app.walletRepository,
                                        ekycAiRepository = app.ekycAiRepository,
                                        deviceId = app.deviceId,
                                        onOpenDataTopup = { activeRoute = "data_4g" },
                                        onForgotPin = { pushRoute("forgot_pin") },
                                        onBack = { activeRoute = null },
                                        onSuccess = homeViewModel::refresh,
                                    )

                                    "savings" -> SavingsScreen(
                                        walletId = walletId,
                                        savingsRepository = app.savingsRepository,
                                        dailySpentVnd = dailySpentVnd,
                                        transferRepository = app.transferRepository,
                                        ekycAiRepository = app.ekycAiRepository,
                                        deviceId = app.deviceId,
                                        onOpenSavingsDetail = { id ->
                                            selectedSavingsId = id
                                            pushRoute("savings_detail")
                                        },
                                        onForgotPin = { pushRoute("forgot_pin") },
                                        onBack = { activeRoute = null },
                                        onBalanceChanged = homeViewModel::refresh,
                                    )

                                    "savings_detail" -> SavingsDetailScreen(
                                        accountId = selectedSavingsId,
                                        dailySpentVnd = dailySpentVnd,
                                        savingsRepository = app.savingsRepository,
                                        transferRepository = app.transferRepository,
                                        ekycAiRepository = app.ekycAiRepository,
                                        deviceId = app.deviceId,
                                        onForgotPin = { pushRoute("forgot_pin") },
                                        onBack = { popRoute() },
                                        onBalanceChanged = homeViewModel::refresh,
                                    )

                                    "loans" -> QuickLoanScreen(
                                        walletId = walletId,
                                        loanRepository = app.loanRepository,
                                        dailySpentVnd = dailySpentVnd,
                                        transferRepository = app.transferRepository,
                                        ekycAiRepository = app.ekycAiRepository,
                                        deviceId = app.deviceId,
                                        onOpenLoanSchedule = { id ->
                                            selectedLoanId = id
                                            pushRoute("loan_schedule")
                                        },
                                        onForgotPin = { pushRoute("forgot_pin") },
                                        onBack = { activeRoute = null },
                                        onBalanceChanged = homeViewModel::refresh,
                                    )

                                    "loan_schedule" -> LoanScheduleScreen(
                                        loanId = selectedLoanId,
                                        dailySpentVnd = dailySpentVnd,
                                        loanRepository = app.loanRepository,
                                        transferRepository = app.transferRepository,
                                        ekycAiRepository = app.ekycAiRepository,
                                        deviceId = app.deviceId,
                                        onForgotPin = { pushRoute("forgot_pin") },
                                        onBack = { popRoute() },
                                        onBalanceChanged = homeViewModel::refresh,
                                    )

                                    "deposit" -> DepositWithdrawScreen(
                                        isDeposit = true,
                                        walletAccountNumber = walletAccountNo,
                                        walletId = walletId,
                                        walletBalance = walletBalance,
                                        dailySpentVnd = dailySpentVnd,
                                        walletRepository = app.walletRepository,
                                        profileSupportRepository = app.profileSupportRepository,
                                        transferRepository = app.transferRepository,
                                        ekycAiRepository = app.ekycAiRepository,
                                        deviceId = app.deviceId,
                                        onOpenBankAccounts = { pushRoute("bank_cards") },
                                        onForgotPin = { pushRoute("forgot_pin") },
                                        onBalanceChanged = homeViewModel::refresh,
                                        onBack = { activeRoute = null },
                                    )

                                    "withdraw" -> DepositWithdrawScreen(
                                        isDeposit = false,
                                        walletAccountNumber = walletAccountNo,
                                        walletId = walletId,
                                        walletBalance = walletBalance,
                                        dailySpentVnd = dailySpentVnd,
                                        walletRepository = app.walletRepository,
                                        profileSupportRepository = app.profileSupportRepository,
                                        transferRepository = app.transferRepository,
                                        ekycAiRepository = app.ekycAiRepository,
                                        deviceId = app.deviceId,
                                        onOpenBankAccounts = { pushRoute("bank_cards") },
                                        onForgotPin = { pushRoute("forgot_pin") },
                                        onBalanceChanged = homeViewModel::refresh,
                                        onBack = { activeRoute = null },
                                    )

                                    "fx_swift" -> InternationalFxSwiftScreen(
                                        walletId = walletId,
                                        lifestyleRepository = app.lifestyleRepository,
                                        onBack = { activeRoute = null },
                                    )

                                    "my_qr" -> MyQrScreen(
                                        session = session,
                                        walletAccountNumber = walletAccountNo,
                                        walletId = walletId,
                                        transferRepository = app.transferRepository,
                                        walletRepository = app.walletRepository,
                                        onOpenScanQr = { activeRoute = "scan_qr" },
                                        onBack = { activeRoute = null },
                                    )

                                    "history" -> TransactionHistoryScreen(
                                        transactions = homeState.transactions,
                                        walletId = walletId,
                                        walletRepository = app.walletRepository,
                                        onSelectTransaction = { selectedTx = it },
                                        onOpenDisputes = { pushRoute("disputes") },
                                        onBack = { activeRoute = null },
                                    )

                                    "disputes" -> DisputesScreen(
                                        supportRepository = app.profileSupportRepository,
                                        onBack = { popRoute() },
                                    )

                                    "notifications" -> NotificationsScreen(
                                        notificationRepository = app.notificationRepository,
                                        realtimeNotifications = app.realtimeClient.notifications,
                                        isSessionUnlocked = true,
                                        transferRepository = app.transferRepository,
                                        onOpenRequestTransfer = { pushRoute("money_requests") },
                                        onOpenTransactionDetail = { item ->
                                            selectedTx = item.toFallbackTransactionEntity(walletId)
                                        },
                                        onNavigateRoute = { navigateTo(it) },
                                        onUnreadCountMayChanged = { homeViewModel.refreshUnreadCount() },
                                        onBack = { popRoute() },
                                    )

                                    "all_services" -> AllServicesScreen(
                                        onOpenRoute = { next ->
                                            when (next) {
                                                "tab_cards" -> {
                                                    activeRoute = null
                                                    selectedTabName = SenMainTab.CARDS.name
                                                }
                                                "lucky_account" -> activeRoute = "savings"
                                                else -> navigateTo(next)
                                            }
                                        },
                                        onBack = { activeRoute = null },
                                    )

                                    "lifestyle_orders" -> LifestyleOrdersScreen(
                                        lifestyleRepository = app.lifestyleRepository,
                                        onOpenServiceCategory = { next -> pushRoute(next) },
                                        onBack = { popRoute() },
                                    )

                                    "vua_xo_so" -> VuaXoSoScreen(onBack = { activeRoute = null })

                                    "vietlott" -> VietlottScreen(
                                        onBack = { activeRoute = null },
                                        lifestyleRepository = app.lifestyleRepository,
                                        transferRepository = app.transferRepository,
                                        onBalanceChanged = homeViewModel::refresh,
                                        onForgotPin = { pushRoute("forgot_pin") },
                                    )

                                    "data_4g" -> DataTopupScreen(
                                        walletId = walletId,
                                        defaultPhone = session.phoneNumber,
                                        lifestyleRepository = app.lifestyleRepository,
                                        onBack = { activeRoute = null },
                                        onBalanceChanged = homeViewModel::refresh,
                                        transferRepository = app.transferRepository,
                                    )

                                    "digital_flight" -> DigitalFlightTicketScreen(
                                        passengerName = session.fullName.ifBlank { "NGUYEN VAN AN" },
                                        onBack = { activeRoute = null },
                                    )

                                    "flight" -> ImediaFlightScreen(
                                        walletId = walletId,
                                        lifestyleRepository = app.lifestyleRepository,
                                        onBack = { activeRoute = null },
                                        onBalanceChanged = homeViewModel::refresh,
                                    )

                                    "flight_booking" -> FlightBookingScreen(
                                        walletId = walletId,
                                        deviceId = app.deviceId,
                                        walletRepository = app.walletRepository,
                                        billRepository = app.billRepository,
                                        transferRepository = app.transferRepository,
                                        ekycAiRepository = app.ekycAiRepository,
                                        onBack = { activeRoute = null },
                                        onBalanceChanged = homeViewModel::refresh,
                                        onForgotPin = { pushRoute("forgot_pin") },
                                    )

                                    "game_card" -> GameCardDataScreen(
                                        walletId = walletId,
                                        lifestyleRepository = app.lifestyleRepository,
                                        onBack = { activeRoute = null },
                                        onBalanceChanged = homeViewModel::refresh,
                                        defaultPhone = session.phoneNumber,
                                    )

                                    "van_so" -> VanSoScreen(
                                        onOpenLuckyAccount = { activeRoute = "savings" },
                                        onBack = { activeRoute = null },
                                    )

                                    "insurance" -> SocialInsuranceScreen(
                                        defaultFullName = session.fullName,
                                        defaultCccd = "",
                                        lifestyleRepository = app.lifestyleRepository,
                                        onBack = { activeRoute = null },
                                        onBalanceChanged = homeViewModel::refresh,
                                    )

                                    "cccd_scan" -> CccdCardScannerScreen(
                                        mode = CardScanMode.FRONT_THEN_BACK,
                                        onCompleted = {
                                            popRoute()
                                            pushRoute("nfc_cccd")
                                        },
                                        onBack = { popRoute() },
                                        tokenStore = app.tokenStore,
                                        isOnboarding = false,
                                        onSkipToNfc = {
                                            popRoute()
                                            pushRoute("nfc_cccd")
                                        },
                                    )

                                    "nfc_cccd" -> NfcCccdScreen(
                                        onBack = { popRoute() },
                                        repository = app.profileSupportRepository,
                                        tokenStore = app.tokenStore,
                                        onChipPhotoRead = { photo ->
                                            appPrefs.profileAvatarLocalDataUri = photo
                                            homeViewModel.updateAvatarUrl(photo)
                                        },
                                    )

                                    "face_liveness" -> FaceLivenessScreen(
                                        onOpenNfcCccd = { pushRoute("nfc_cccd") },
                                        onBack = { popRoute() },
                                        ekycAiRepository = app.ekycAiRepository,
                                        tokenStore = app.tokenStore,
                                        onKycApproved = homeViewModel::refresh,
                                    )

                                    "ai_chat" -> AiChatScreen(
                                        chatRepository = app.chatRepository,
                                        onBack = { popRoute() },
                                        onNavigateRoute = ::navigateTo,
                                        realtimeClient = app.realtimeClient,
                                        transferRepository = app.transferRepository,
                                        ekycAiRepository = app.ekycAiRepository,
                                        walletRepository = app.walletRepository,
                                        deviceId = app.deviceId,
                                        onBalanceChanged = homeViewModel::refresh,
                                    )

                                    "terms" -> TermsOfServiceScreen(
                                        isRegistrationGate = false,
                                        onOpenHelpCenter = { pushRoute("help_center") },
                                        repository = app.profileSupportRepository,
                                        onBack = { popRoute() },
                                    )

                                    "forgot_pin" -> ForgotPinScreen(
                                        defaultPhone = session.phoneNumber,
                                        authRepository = app.authRepository,
                                        onPinResetSuccess = { popRoute() },
                                        onNavigateAuthRoute = { route ->
                                            when (route) {
                                                "ekyc" -> pushRoute("face_liveness")
                                                "terms" -> pushRoute("terms")
                                                "help_center" -> pushRoute("help_center")
                                                "set_pin" -> pushRoute("change_pin")
                                                else -> Unit
                                            }
                                        },
                                        onBack = { popRoute() },
                                    )

                                    "bank_cards" -> BankCardsScreen(
                                        repository = app.profileSupportRepository,
                                        session = session,
                                        onBack = { popRoute() },
                                    )

                                    "payment_methods" -> PaymentMethodsScreen(
                                        repository = app.profileSupportRepository,
                                        session = session,
                                        onBack = { popRoute() },
                                    )

                                    "notification_settings" -> NotificationSettingsScreen(
                                        appPrefs = appPrefs,
                                        notificationRepository = app.notificationRepository,
                                        onBack = { popRoute() },
                                    )

                                    "settings_theme" -> ThemeSettingsScreen(
                                        state = themeState,
                                        actions = themeActions,
                                        onBack = { popRoute() },
                                    )

                                    "profile" -> UserProfileScreen(
                                        session = session,
                                        repository = app.profileSupportRepository,
                                        appPrefs = appPrefs,
                                        onNavigate = { navigateTo(it) },
                                        onBack = { popRoute() },
                                        onHome = { goHome() },
                                        onAvatarUpdated = homeViewModel::updateAvatarUrl,
                                    )

                                    "kyc_level" -> KycLevelScreen(
                                        session = session,
                                        repository = app.profileSupportRepository,
                                        onNavigate = { navigateTo(it) },
                                        onBack = { popRoute() },
                                        onHome = { goHome() },
                                    )

                                    "identity_document" -> IdentityDocumentScreen(
                                        session = session,
                                        repository = app.profileSupportRepository,
                                        onNavigate = { navigateTo(it) },
                                        onBack = { popRoute() },
                                        onHome = { goHome() },
                                        tokenStore = app.tokenStore,
                                    )

                                    "digital_signature", "smart_otp" -> DigitalSignatureScreen(
                                        session = session,
                                        repository = app.profileSupportRepository,
                                        onNavigate = { navigateTo(it) },
                                        onBack = { popRoute() },
                                        onHome = { goHome() },
                                    )

                                    "email_settings" -> EmailSettingsScreen(
                                        session = session,
                                        repository = app.profileSupportRepository,
                                        appPrefs = appPrefs,
                                        onBack = { popRoute() },
                                        onHome = { goHome() },
                                    )

                                    "change_pin" -> ChangePinScreen(
                                        repository = app.profileSupportRepository,
                                        onBack = { popRoute() },
                                        onHome = { goHome() },
                                    )

                                    "security_settings", "change_password" -> SecuritySettingsScreen(
                                        appPrefs = appPrefs,
                                        onNavigate = { navigateTo(it) },
                                        onBack = { popRoute() },
                                        onHome = { goHome() },
                                        session = session,
                                        repository = app.profileSupportRepository,
                                        ekycAiRepository = app.ekycAiRepository,
                                        initialOpenChangePassword = routeName == "change_password",
                                        onForceRelogin = {
                                            activeRoute = null
                                            selectedTx = null
                                            authViewModel.logout()
                                        },
                                    )

                                    "devices", "help_center" -> ProfileAndSecuritySubScreen(
                                        section = routeName,
                                        repository = app.profileSupportRepository,
                                        onOpenAiChat = { pushRoute("ai_chat") },
                                        onBack = { popRoute() },
                                    )

                                    "referral" -> ReferralScreen(
                                        session = session,
                                        repository = app.profileSupportRepository,
                                        onBack = { popRoute() },
                                    )

                                    "promo_category" -> PromotionCategoryScreen(
                                        categoryKey = promoCatKey ?: "car",
                                        promotions = promoCatPromos,
                                        flashDeals = promoCatFlash,
                                        installmentDeals = promoCatInstallments,
                                        events = promoCatEvents,
                                        onNavigateRoute = { navigateTo(it) },
                                        onBack = { popRoute() },
                                    )

                                    else -> popRoute()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
            }
        }
    }
}
}

@Composable
private fun KeepAliveTabContent(
    selectedTab: SenMainTab,
    tabStateHolder: SaveableStateHolder,
    tabContent: @Composable (SenMainTab) -> Unit,
) {
    val visitedTabs = remember { mutableStateListOf(selectedTab) }
    if (!visitedTabs.contains(selectedTab)) {
        visitedTabs.add(selectedTab)
    }
    var currentActiveTab by remember { mutableStateOf(selectedTab) }
    var outgoingTab by remember { mutableStateOf<SenMainTab?>(null) }
    var tabDir by remember { mutableIntStateOf(1) }
    val tabProgress = remember { Animatable(1f) }
    val isTransitionStarting = currentActiveTab != selectedTab

    LaunchedEffect(selectedTab) {
        if (currentActiveTab != selectedTab) {
            outgoingTab = currentActiveTab
            tabDir = if (selectedTab.ordinal >= currentActiveTab.ordinal) 1 else -1
            currentActiveTab = selectedTab
            tabProgress.snapTo(0f)
            tabProgress.animateTo(
                targetValue = 1f,
                animationSpec = tween(durationMillis = 220, easing = AppMotionTokens.SilkCubic),
            )
            outgoingTab = null
        }
    }

    Box(modifier = Modifier.fillMaxSize()) {
        visitedTabs.forEach { tab ->
            key(tab) {
                val isTarget = tab == selectedTab
                val isCurrentRendered = tab == currentActiveTab
                val isOutgoing = tab == outgoingTab
                val shouldPlace = isTarget || isOutgoing || (isTransitionStarting && isCurrentRendered)
                val zOrder = if (isTarget) 1f else 0f

                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .zIndex(zOrder)
                        .layout { measurable, constraints ->
                            if (!shouldPlace) {
                                layout(0, 0) {}
                            } else {
                                val placeable = measurable.measure(constraints)
                                layout(placeable.width, placeable.height) {
                                    placeable.placeRelative(0, 0)
                                }
                            }
                        }
                        .graphicsLayer {
                            if (isTransitionStarting) {
                                alpha = if (isTarget) 0f else 1f
                            } else if (outgoingTab != null) {
                                val p = tabProgress.value.coerceIn(0f, 1f)
                                if (isTarget) {
                                    alpha = p
                                    translationX = size.width * 0.055f * tabDir * (1f - p)
                                } else if (isOutgoing) {
                                    alpha = 1f - p
                                    translationX = -size.width * 0.04f * tabDir * p
                                }
                            }
                        },
                ) {
                    tabStateHolder.SaveableStateProvider(tab.name) {
                        tabContent(tab)
                    }
                }
            }
        }
    }
}

private fun isCameraRouteKey(key: String): Boolean =
    key == "route:scan_qr" ||
        key == "route:cccd_scan" ||
        key == "route:face_liveness" ||
        key == "auth:${AuthScreenMode.ONBOARDING_EKYC_CARD_SCAN.name}" ||
        key == "auth:${AuthScreenMode.ONBOARDING_EKYC_LIVENESS.name}"

@Composable
private fun CameraWindowBackgroundEffect(isCameraActive: Boolean) {
    val context = LocalContext.current
    val activity = context as? Activity
    androidx.compose.runtime.DisposableEffect(isCameraActive, activity) {
        val window = activity?.window
        val previousBackground = window?.decorView?.background
        if (window != null && isCameraActive) {
            window.setBackgroundDrawable(
                android.graphics.drawable.ColorDrawable(android.graphics.Color.TRANSPARENT),
            )
        }
        onDispose {
            if (window != null && isCameraActive) {
                window.setBackgroundDrawable(previousBackground)
            }
        }
    }
}

@Composable
private fun SensitiveScreenWindowEffect(
    isSessionMissing: Boolean,
    activeRoute: String?,
    transferViewModel: TransferViewModel,
) {
    val context = LocalContext.current
    val isSensitiveTransfer by remember(transferViewModel) {
        transferViewModel.uiState
            .map { it.step == TransferStep.CONFIRM_PIN || it.isPinSheetOpen }
            .distinctUntilChanged()
    }.collectAsStateWithLifecycle(initialValue = false)

    val isSensitiveScreen = isSessionMissing ||
        activeRoute == "nfc_cccd" ||
        activeRoute == "face_liveness" ||
        activeRoute == "smart_otp" ||
        activeRoute == "digital_signature" ||
        activeRoute == "change_pin" ||
        (activeRoute == "transfer" && isSensitiveTransfer)

    LaunchedEffect(isSensitiveScreen) {
        val window = (context as? Activity)?.window ?: return@LaunchedEffect
        if (isSensitiveScreen) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }
}

@Composable
private fun TransferRouteContent(
    session: UserSession,
    walletId: String,
    walletRepository: com.senhong.bank.core.data.repository.WalletRepository,
    ekycAiRepository: com.senhong.bank.core.data.repository.EkycAiRepository,
    deviceId: String,
    transferViewModel: TransferViewModel,
    homeViewModel: HomeViewModel,
    onPushRoute: (String) -> Unit,
    onResetActiveRoute: () -> Unit,
) {
    val transferState by transferViewModel.uiState.collectAsStateWithLifecycle()
    val homeState by homeViewModel.uiState.collectAsStateWithLifecycle()
    val walletAccountNo = homeState.wallet?.accountNumber ?: session.phoneNumber

    TransferScreen(
        state = transferState,
        walletConfig = TransferWalletConfig(
            availableBalance = homeState.wallet?.availableBalance ?: BigDecimal.ZERO,
            dailyLimit = homeState.wallet?.dailyLimit ?: BigDecimal("50000000"),
            dailySpent = homeState.wallet?.dailySpent ?: BigDecimal.ZERO,
            sourceAccountNumber = walletAccountNo,
            myPhoneNumber = session.phoneNumber,
        ),
        walletRepository = walletRepository,
        walletId = walletId,
        actions = TransferActions(
            onInitTransferFlow = {
                transferViewModel.setMyPhoneNumber(session.phoneNumber)
                transferViewModel.loadBeneficiaries()
            },
            onSelectMode = transferViewModel::selectServiceMode,
            onQueryChange = transferViewModel::updateRecipientQuery,
            onLookupRecipient = { transferViewModel.lookupRecipient() },
            onApplyParsedTransfer = transferViewModel::applyParsedTransfer,
            onSelectBeneficiary = transferViewModel::selectBeneficiaryAndContinue,
            onContinueToAmount = transferViewModel::continueToAmount,
            onAmountChange = transferViewModel::updateAmount,
            onNoteChange = transferViewModel::updateNote,
            onSelectGreetingCard = transferViewModel::selectGreetingCard,
            onSetSaveBeneficiary = transferViewModel::setSaveBeneficiary,
            onAliasChange = transferViewModel::updateBeneficiaryAlias,
            onProceedToConfirm = transferViewModel::proceedToConfirm,
            onProceedToPin = {
                transferViewModel.requestPinConfirmWithQd2345(
                    dailySpent = homeState.wallet?.dailySpent ?: BigDecimal.ZERO,
                )
            },
            onDismissPinSheet = transferViewModel::closePinSheet,
            onPinDigit = transferViewModel::appendPinDigit,
            onPinBackspace = transferViewModel::backspacePin,
            onBiometricPressed = {
                val amt = transferViewModel.uiState.value.amountInput.toBigDecimalOrNull() ?: BigDecimal.ZERO
                transferViewModel.showBiometricHint(amt)
            },
            onDismissLockedDialog = transferViewModel::dismissAccountLockedDialog,
            onSaveTemplateFromResult = transferViewModel::saveTemplateFromResult,
            onScheduleRecurring = transferViewModel::scheduleRecurringTransfer,
            onRefreshWalletAfterTransfer = { homeViewModel.refresh() },
            onStartNewTransfer = { transferViewModel.reset() },
            onBack = {
                if (!transferViewModel.goBack()) {
                    transferViewModel.reset()
                    onResetActiveRoute()
                }
            },
            onDone = {
                transferViewModel.reset()
                onResetActiveRoute()
                homeViewModel.refresh()
            },
        ),
        routes = TransferRoutes(
            onOpenScanQr = { onPushRoute("scan_qr") },
            onOpenBeneficiaries = { onPushRoute("beneficiaries") },
            onOpenNotifications = { onPushRoute("notifications") },
            onOpenInternational = { onPushRoute("fx_swift") },
            onOpenDeposit = { onPushRoute("deposit") },
            onOpenForgotPin = { onPushRoute("forgot_pin") },
            onOpenSecurity = { onPushRoute("security_settings") },
            onOpenHelpCenter = { onPushRoute("help_center") },
            onOpenHistory = { onPushRoute("history") },
            onOpenScheduledTransfers = { onPushRoute("scheduled_transfers") },
        ),
    )

    if (transferState.showQd2345FaceDialog) {
        Qd2345FaceVerifyDialog(
            ekycAiRepository = ekycAiRepository,
            deviceId = deviceId,
            subtitle = "Giao dịch chuyển tiền tuân thủ xác thực khuôn mặt QĐ 2345",
            onVerified = transferViewModel::onQd2345Verified,
            onDismiss = transferViewModel::dismissQd2345Dialog,
        )
    }
}
