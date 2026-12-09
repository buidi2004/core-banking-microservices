package com.senhong.bank.nativeapp.feature.auth

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.tappableElement
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.HelpOutline
import androidx.compose.material.icons.outlined.AddPhotoAlternate
import androidx.compose.material.icons.outlined.Lock
import androidx.compose.material.icons.rounded.AccountCircle
import androidx.compose.material.icons.rounded.CameraAlt
import androidx.compose.material.icons.rounded.CardGiftcard
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Description
import androidx.compose.material.icons.rounded.Email
import androidx.compose.material.icons.rounded.Error
import androidx.compose.material.icons.rounded.Fingerprint
import androidx.compose.material.icons.rounded.HeadsetMic
import androidx.compose.material.icons.rounded.Inventory2
import androidx.compose.material.icons.rounded.KeyboardDoubleArrowUp
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.LockReset
import androidx.compose.material.icons.rounded.NotificationsNone
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.Phone
import androidx.compose.material.icons.rounded.PhotoLibrary
import androidx.compose.material.icons.rounded.QrCodeScanner
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material.icons.rounded.ShoppingBag
import androidx.compose.material.icons.rounded.SupportAgent
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Checkbox
import androidx.compose.material3.CheckboxDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.focus.FocusDirection
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import androidx.fragment.app.FragmentActivity
import coil.compose.AsyncImage
import coil.request.ImageRequest
import coil.size.Precision
import com.senhong.bank.core.data.repository.AuthRepository
import com.senhong.bank.core.designsystem.components.AnimatedServiceIcon
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.MorphEyeButton
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.components.SenInnerTopBar
import com.senhong.bank.core.designsystem.components.ServiceIconMotion
import com.senhong.bank.core.designsystem.components.SoftStaggerEntrance
import com.senhong.bank.core.designsystem.components.softPressScale
import com.senhong.bank.core.designsystem.kits.SenAssetImage
import com.senhong.bank.core.designsystem.kits.SenMediaPaths
import com.senhong.bank.core.designsystem.theme.AppButtonFinish
import com.senhong.bank.core.designsystem.theme.BeVietnamProFontFamily
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.security.BiometricAuthManager
import com.senhong.bank.core.security.BiometricOutcome
import com.senhong.bank.nativeapp.feature.settings.BackdropPresetOption
import com.senhong.bank.nativeapp.feature.settings.SenBackdropCatalog
import com.senhong.bank.nativeapp.feature.settings.saveCustomBackdropImageFromUri
import io.github.itshedimisawi.vitro.Glass
import io.github.itshedimisawi.vitro.GlassBackdrop
import io.github.itshedimisawi.vitro.glassBackdrop
import io.github.itshedimisawi.vitro.glassEffect
import io.github.itshedimisawi.vitro.rememberGlassBackdrop
import io.github.itshedimisawi.vitro.rememberGlassEffectState
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.io.FileOutputStream
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

private val LOGIN_SCRIM_BRUSH = Brush.verticalGradient(
    colors = listOf(
        Color(0xFF1B3664).copy(alpha = 0.24f),
        Color(0xFF0F2244).copy(alpha = 0.44f),
        Color(0xFF081226).copy(alpha = 0.72f),
    ),
)

private val LOGIN_CARD_BORDER_BRUSH = Brush.linearGradient(
    colors = listOf(
        Color.White.copy(alpha = 0.48f),
        Color.White.copy(alpha = 0.14f),
        Color.White.copy(alpha = 0.30f),
    ),
)

private val LOGIN_CARD_FILL_BRUSH = Brush.verticalGradient(
    colors = listOf(
        Color(0xFF0D1D42).copy(alpha = 0.44f),
        Color(0xFF0A1432).copy(alpha = 0.54f),
    ),
)

private val LOGIN_FEATURE_TILE_BRUSH = Brush.linearGradient(
    colors = listOf(Color.White.copy(alpha = 0.22f), Color.White.copy(alpha = 0.10f)),
)

private val LOGIN_HERO_CIRCLE_BRUSH = Brush.linearGradient(
    colors = listOf(Color(0x47FFFFFF), Color(0x2E0B0F5C)),
)

private val VN_PHONE_REGEX = Regex("^(0|\\+84)[35789][0-9]{8}$")
private val EMAIL_REGEX = Regex("^[A-Za-z0-9+_.\\-]+@[A-Za-z0-9.\\-]+\\.[A-Za-z]{2,}\$")

@Immutable
data class AuthLoginBgConfig(
    val loginBgId: String,
    val customLoginBgPath: String?,
    val onSelectLoginBg: (bgId: String, linkedPresetId: String?) -> Unit,
    val onSaveCustomLoginBg: (String) -> Unit,
    val onClearCustomLoginBg: () -> Unit,
)

@Immutable
data class AuthActions(
    val onClearRememberedAccount: () -> Unit,
    val onLogin: (phone: String, password: String, rememberAccount: Boolean) -> Unit,
    val onBiometricLogin: () -> Unit,
    val onStartRegistration: () -> Unit,
    val onAcceptTerms: () -> Unit,
    val onInitiateRegistration: (phone: String, fullName: String, email: String, password: String, referral: String) -> Unit,
    val onVerifyRegistrationOtp: (otp: String, onError: (String) -> Unit) -> Unit,
    val onResendRegistrationOtp: (onResult: (Boolean, String) -> Unit) -> Unit,
    val onSubmitOnboardingPin: (pin: String, onError: (String) -> Unit) -> Unit,
    val onSkipOnboardingToHome: () -> Unit,
    val onSwitchMode: (AuthScreenMode) -> Unit,
    val onOpenTermsGateFromRegistration: (phone: String, fullName: String, email: String, password: String, referral: String) -> Unit = { _, _, _, _, _ ->
        onSwitchMode(AuthScreenMode.TERMS_GATE)
    },
    val onBackFromMode: () -> Unit = { onSwitchMode(AuthScreenMode.LOGIN) },
    val onCancelRegistrationToLogin: () -> Unit = { onSwitchMode(AuthScreenMode.LOGIN) },
)

@Immutable
data class AuthRoutes(
    val onOpenForgotPassword: () -> Unit = {},
    val onOpenForgotPin: () -> Unit = {},
    val onOpenSetPin: () -> Unit = {},
    val onOpenTerms: () -> Unit = {},
    val onOpenPublicOtp: () -> Unit = {},
    val onOpenPublicNotifications: () -> Unit = {},
    val onOpenPublicHelpCenter: () -> Unit = {},
    val onOpenPublicSettings: () -> Unit = {},
)

/**
 * Bộ màn hình Đăng nhập & Đăng ký đối chiếu 1-1 với bản Flutter (`login_screen.dart`,
 * `register_screen.dart`, `terms_of_service_screen.dart`, `otp_verification_screen.dart`,
 * `set_pin_screen.dart`).
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AuthScreen(
    state: AuthUiState,
    rememberedPhone: String?,
    rememberedName: String?,
    bgConfig: AuthLoginBgConfig,
    actions: AuthActions,
    routes: AuthRoutes = AuthRoutes(),
    profileSupportRepository: com.senhong.bank.core.data.repository.ProfileSupportRepository? = null,
    onOpenOnboardingCardScan: @Composable (onContinueNfc: () -> Unit, onBack: () -> Unit) -> Unit = { _, _ -> },
    onOpenOnboardingFaceEkyc: @Composable (onContinuePin: () -> Unit, onBack: () -> Unit) -> Unit = { _, _ -> },
    onOpenOnboardingNfcEkyc: @Composable (onContinueFace: () -> Unit, onBack: () -> Unit) -> Unit = { _, _ -> },
) {
    val loginBgId = bgConfig.loginBgId
    val customLoginBgPath = bgConfig.customLoginBgPath
    val onSelectLoginBg = bgConfig.onSelectLoginBg
    val onSaveCustomLoginBg = bgConfig.onSaveCustomLoginBg
    val onClearCustomLoginBg = bgConfig.onClearCustomLoginBg

    val onClearRememberedAccount = actions.onClearRememberedAccount
    val onLogin = actions.onLogin
    val onBiometricLogin = actions.onBiometricLogin
    val onStartRegistration = actions.onStartRegistration
    val onAcceptTerms = actions.onAcceptTerms
    val onInitiateRegistration = actions.onInitiateRegistration
    val onVerifyRegistrationOtp = actions.onVerifyRegistrationOtp
    val onResendRegistrationOtp = actions.onResendRegistrationOtp
    val onSubmitOnboardingPin = actions.onSubmitOnboardingPin
    val onSkipOnboardingToHome = actions.onSkipOnboardingToHome
    val onSwitchMode = actions.onSwitchMode
    val onOpenTermsGateFromRegistration = actions.onOpenTermsGateFromRegistration
    val onBackFromMode = actions.onBackFromMode
    val onCancelRegistrationToLogin = actions.onCancelRegistrationToLogin

    val onOpenForgotPassword = routes.onOpenForgotPassword
    val onOpenForgotPin = routes.onOpenForgotPin
    val onOpenSetPin = routes.onOpenSetPin
    val onOpenTerms = routes.onOpenTerms
    val onOpenPublicOtp = routes.onOpenPublicOtp
    val onOpenPublicNotifications = routes.onOpenPublicNotifications
    val onOpenPublicHelpCenter = routes.onOpenPublicHelpCenter
    val onOpenPublicSettings = routes.onOpenPublicSettings

    val context = LocalContext.current

    when (state.mode) {
        AuthScreenMode.TERMS_GATE -> {
            TermsOfServiceScreen(
                isRegistrationGate = true,
                onAcceptForRegistration = onAcceptTerms,
                onOpenHelpCenter = onOpenPublicHelpCenter,
                repository = profileSupportRepository,
                onBack = onBackFromMode,
            )
            return
        }

        AuthScreenMode.REGISTER -> {
            RegisterScreen(
                state = state,
                initialTermsAccepted = state.termsAcceptedForRegistration,
                onSubmitRegistration = onInitiateRegistration,
                onBack = onCancelRegistrationToLogin,
                onOpenTermsGate = onOpenTermsGateFromRegistration,
                onOpenForgotPassword = onOpenForgotPassword,
                onOpenForgotPin = onOpenForgotPin,
                onOpenSetPin = onOpenSetPin,
                onOpenTerms = onOpenTerms,
                onOpenHelpCenter = onOpenPublicHelpCenter,
            )
            return
        }

        AuthScreenMode.OTP_VERIFY -> {
            val pending = state.pendingRegistration
            var otpError by remember { mutableStateOf<String?>(null) }
            var errorNonce by remember { mutableIntStateOf(0) }
            OtpVerificationScreen(
                phoneNumber = pending?.phoneNumber.orEmpty(),
                email = pending?.email,
                isRegistration = true,
                isVerifying = state.isLoading,
                isResending = state.isResendingOtp,
                errorMessage = otpError ?: state.errorMessage,
                errorNonce = errorNonce,
                onClearError = { otpError = null },
                onVerifyOtp = { code ->
                    otpError = null
                    onVerifyRegistrationOtp(code) { err ->
                        otpError = err
                        errorNonce++
                        Toast.makeText(context, err, Toast.LENGTH_SHORT).show()
                    }
                },
                onResendOtp = {
                    otpError = null
                    onResendRegistrationOtp { ok, msg ->
                        if (!ok) {
                            otpError = msg
                            errorNonce++
                        }
                        Toast.makeText(context, msg, Toast.LENGTH_SHORT).show()
                    }
                },
                onOpenHelpCenter = onOpenPublicHelpCenter,
                onBack = onBackFromMode,
            )
            return
        }

        AuthScreenMode.ONBOARDING_EKYC_CARD_SCAN -> {
            onOpenOnboardingCardScan(
                { onSwitchMode(AuthScreenMode.ONBOARDING_EKYC_NFC) },
                onBackFromMode,
            )
            return
        }

        AuthScreenMode.ONBOARDING_EKYC_NFC -> {
            onOpenOnboardingNfcEkyc(
                { onSwitchMode(AuthScreenMode.ONBOARDING_EKYC_LIVENESS) },
                onBackFromMode,
            )
            return
        }

        AuthScreenMode.ONBOARDING_EKYC_LIVENESS -> {
            onOpenOnboardingFaceEkyc(
                { onSwitchMode(AuthScreenMode.SET_PIN) },
                onBackFromMode,
            )
            return
        }

        AuthScreenMode.SET_PIN -> {
            SetPinScreen(
                isSubmitting = state.isLoading,
                showOnboardingSteps = true,
                onSubmitPin = { pin, onErr -> onSubmitOnboardingPin(pin, onErr) },
                onSkipToHome = onSkipOnboardingToHome,
                onNavigateAuthRoute = { route ->
                    when (route) {
                        "forgot_pin" -> onOpenForgotPin()
                        "forgot_password" -> onOpenForgotPassword()
                        "register" -> onCancelRegistrationToLogin()
                        "login" -> onCancelRegistrationToLogin()
                        "terms" -> onOpenTerms()
                        "help_center" -> onOpenPublicHelpCenter()
                    }
                },
                onBack = onBackFromMode,
            )
            return
        }

        AuthScreenMode.LOGIN -> Unit
    }

    val tokens = SenTheme.tokens
    val haptics = LocalHapticFeedback.current
    val scope = rememberCoroutineScope()
    val scrollState = rememberScrollState()
    val passwordFocusRequester = remember { FocusRequester() }
    val biometricManager = remember(context) { BiometricAuthManager(context) }

    val effectiveSavedPhone = state.savedPhone?.takeIf { it.isNotBlank() } ?: rememberedPhone
    val effectiveSavedName = state.savedName?.takeIf { it.isNotBlank() } ?: rememberedName

    var useMaskedAccount by rememberSaveable(effectiveSavedPhone) {
        mutableStateOf(!effectiveSavedPhone.isNullOrBlank())
    }
    var phone by rememberSaveable(effectiveSavedPhone) { mutableStateOf(effectiveSavedPhone.orEmpty()) }
    var password by rememberSaveable { mutableStateOf("") }
    var rememberMe by rememberSaveable { mutableStateOf(true) }
    var showPassword by rememberSaveable { mutableStateOf(false) }
    var phoneError by remember { mutableStateOf<String?>(null) }
    var passwordError by remember { mutableStateOf<String?>(null) }
    var showBgPicker by rememberSaveable { mutableStateOf(false) }
    var infoDialogTitle by rememberSaveable { mutableStateOf<String?>(null) }
    var infoDialogBody by rememberSaveable { mutableStateOf<String?>(null) }

    val hasValidCustomBg = remember(customLoginBgPath) {
        !customLoginBgPath.isNullOrBlank() && File(customLoginBgPath).exists()
    }
    val resolvedBgId = when {
        loginBgId == "custom" && hasValidCustomBg -> "custom"
        else -> SenBackdropCatalog.loginBgOptions.firstOrNull { it.id == loginBgId }?.id ?: "tropical_beach"
    }

    fun submitLogin() {
        val targetPhone = (if (useMaskedAccount) effectiveSavedPhone.orEmpty() else phone).trim()
        if (targetPhone.isEmpty() || password.isEmpty()) {
            phoneError = if (!useMaskedAccount && targetPhone.isEmpty()) "Vui lòng nhập số điện thoại" else null
            passwordError = if (password.isEmpty()) "Vui lòng nhập mật khẩu" else null
            return
        }
        phoneError = null
        passwordError = null
        onLogin(targetPhone, password, if (useMaskedAccount) true else rememberMe)
    }

    fun triggerBiometric() {
        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
        if (!biometricManager.canAuthenticateStrong()) {
            infoDialogTitle = "Sinh trắc học"
            infoDialogBody = "Thiết bị chưa cài đặt hoặc không hỗ trợ sinh trắc học vân tay / khuôn mặt."
            return
        }
        if (!state.hasSavedBiometric) {
            infoDialogTitle = "Kích hoạt Sinh trắc học"
            infoDialogBody = "Vui lòng nhập Mật khẩu một lần để kích hoạt và liên kết đăng nhập sinh trắc học."
            return
        }
        val activity = context as? FragmentActivity ?: return
        biometricManager.authenticate(
            activity = activity,
            title = "Đăng nhập SenBank",
            subtitle = "Xác thực sinh trắc học để mở khóa ví Sen Hồng Bank",
            negativeButtonText = "Dùng mật khẩu",
        ) { outcome ->
            when (outcome) {
                is BiometricOutcome.Succeeded -> {
                    haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                    onBiometricLogin()
                }
                is BiometricOutcome.Failed -> {
                    Toast.makeText(context, outcome.message, Toast.LENGTH_SHORT).show()
                }
                BiometricOutcome.Cancelled -> Unit
            }
        }
    }

    val baseViewportHeight = LocalConfiguration.current.screenHeightDp.dp
    val tappableBottomDp = WindowInsets.tappableElement.asPaddingValues().calculateBottomPadding().value
    val navBottomDp = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding().value
    val quickActionsBottomPad = max(
        tappableBottomDp + 8f,
        navBottomDp + 8f,
    ).dp
    val loginBackdrop = rememberGlassBackdrop()
    val loginCardGlassState = rememberGlassEffectState()
    val loginCardGlass = remember {
        Glass.Regular.copy(
            blurRadius = 18.dp,
            refractionHeight = 12.dp,
            refractionAmount = 24.dp,
            saturation = 1.15f,
            brightness = -0.04f,
            highlightIntensity = 0.95f,
        ).tint(Color(0x470B1536))
    }
    val loginTileGlass = remember {
        Glass.Regular.copy(
            blurRadius = 16.dp,
            refractionHeight = 10.dp,
            refractionAmount = 20.dp,
            highlightIntensity = 0.85f,
        ).tint(Color(0x380E1C44)).interactive()
    }

    BoxWithConstraints(modifier = Modifier.fillMaxSize()) {
        val fullViewportHeight = maxHeight
        val headerEstimate = 172.dp
        val targetCardTop = (headerEstimate + 18.dp).coerceAtLeast(
            baseViewportHeight * if (useMaskedAccount) 0.355f else 0.275f,
        )
        val topGap = (targetCardTop - headerEstimate).coerceAtLeast(18.dp)
        val cardMinHeight = if (useMaskedAccount) 330.dp.coerceAtLeast(baseViewportHeight * 0.40f) else 0.dp

        // Fullscreen Backdrop (13 presets + CrimsonAura + Custom Photo) bọc cố định trong Vitro glassBackdrop
        Box(
            modifier = Modifier
                .fillMaxSize()
                .graphicsLayer()
                .glassBackdrop(loginBackdrop),
        ) {
            LoginBackdropRenderer(
                bgId = resolvedBgId,
                customPath = customLoginBgPath,
                modifier = Modifier.fillMaxSize(),
            )
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(LOGIN_SCRIM_BRUSH),
            )
        }

        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(scrollState)
                .imePadding(),
        ) {
            // ── FIRST FOLD (Full Viewport): Header + LoginCard + Scroll Arrow + 3 Bottom-Edge Quick Actions ──
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = fullViewportHeight)
                    .statusBarsPadding(),
                verticalArrangement = Arrangement.SpaceBetween,
            ) {
                Column(modifier = Modifier.fillMaxWidth()) {
                    // Top Bar
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 18.dp, vertical = 14.dp),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.Top,
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            AnimatedServiceIcon(
                                motion = ServiceIconMotion.PULSE_POP,
                                entranceGleam = true,
                                entranceGleamDelayMs = 90,
                            ) {
                                SenAssetImage(
                                    relativePath = SenMediaPaths.LOGO,
                                    contentDescription = "SenBank",
                                    contentScale = ContentScale.Fit,
                                    modifier = Modifier
                                        .size(30.dp)
                                        .clip(CircleShape),
                                )
                            }
                            Text(
                                text = "SenBank",
                                fontFamily = BeVietnamProFontFamily,
                                fontWeight = FontWeight.ExtraBold,
                                fontSize = 25.sp,
                                letterSpacing = 0.3.sp,
                                color = Color.White,
                            )
                        }

                        Column(
                            verticalArrangement = Arrangement.spacedBy(12.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                        ) {
                            GlassHeaderActionButton(
                                onClick = {
                                    Toast.makeText(context, "Ngôn ngữ hiện tại: Tiếng Việt (VI).", Toast.LENGTH_SHORT).show()
                                },
                            ) {
                                VietnamFlagCircle(modifier = Modifier.size(22.dp))
                            }
                            GlassHeaderActionButton(onClick = onOpenPublicNotifications) {
                                AnimatedServiceIcon(motion = ServiceIconMotion.WIGGLE_BELL) {
                                    Icon(
                                        Icons.Rounded.NotificationsNone,
                                        contentDescription = "Thông báo",
                                        tint = Color.White,
                                        modifier = Modifier.size(20.dp),
                                    )
                                }
                            }
                            Box(contentAlignment = Alignment.BottomCenter) {
                                GlassHeaderActionButton(onClick = onOpenPublicHelpCenter) {
                                    AnimatedServiceIcon(motion = ServiceIconMotion.BOUNCE_LIFT) {
                                        Icon(
                                            Icons.Rounded.HeadsetMic,
                                            contentDescription = "Hỗ trợ",
                                            tint = Color.White,
                                            modifier = Modifier
                                                .padding(bottom = 3.dp)
                                                .size(19.dp),
                                        )
                                    }
                                }
                                Box(
                                    modifier = Modifier
                                        .offset(y = 7.dp)
                                        .clip(RoundedCornerShape(999.dp))
                                        .background(tokens.buttonPrimaryBg)
                                        .border(0.7.dp, Color.White.copy(alpha = 0.45f), RoundedCornerShape(999.dp))
                                        .padding(horizontal = 7.dp, vertical = 1.5.dp),
                                ) {
                                    Text(
                                        text = "HỖ TRỢ",
                                        fontSize = 8.sp,
                                        fontWeight = FontWeight.Bold,
                                        color = tokens.buttonPrimaryFg,
                                        letterSpacing = 0.3.sp,
                                    )
                                }
                            }
                        }
                    }

                    Spacer(modifier = Modifier.height(topGap))

                    // Center Frosted Liquid Glass Login Card (Vitro refraction + blur + specular border)
                    val cardShape = RoundedCornerShape(22.dp)
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 24.dp)
                            .heightIn(min = cardMinHeight)
                            .glassEffect(
                                backdrop = loginBackdrop,
                                glass = loginCardGlass,
                                shape = cardShape,
                                state = loginCardGlassState,
                            )
                            .border(1.dp, LOGIN_CARD_BORDER_BRUSH, cardShape),
                        verticalArrangement = Arrangement.SpaceBetween,
                    ) {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 26.dp, vertical = 22.dp),
                        ) {
                            // Teal verified shield badge with entrance gleam
                            AnimatedServiceIcon(
                                motion = ServiceIconMotion.PULSE_POP,
                                entranceGleam = true,
                                entranceGleamDelayMs = 160,
                            ) {
                                Box(
                                    modifier = Modifier
                                        .size(28.dp)
                                        .clip(RoundedCornerShape(8.dp))
                                        .background(Color(0xFF1CC6A0).copy(alpha = 0.20f)),
                                    contentAlignment = Alignment.Center,
                                ) {
                                    Icon(
                                        Icons.Rounded.VerifiedUser,
                                        contentDescription = null,
                                        tint = Color(0xFF47E5BF),
                                        modifier = Modifier.size(19.dp),
                                    )
                                }
                            }

                            Spacer(modifier = Modifier.height(if (useMaskedAccount) 30.dp else 14.dp))

                            // Greeting + Fingerprint Button
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(
                                        text = if (useMaskedAccount) "Xin chào," else "Chào mừng bạn,",
                                        fontFamily = BeVietnamProFontFamily,
                                        fontSize = 16.sp,
                                        color = Color.White,
                                    )
                                    Spacer(modifier = Modifier.height(6.dp))
                                    Text(
                                        text = if (useMaskedAccount) {
                                            effectiveSavedName?.takeIf { it.isNotBlank() } ?: "Quý khách"
                                        } else {
                                            "Quý khách\nSen Hồng"
                                        },
                                        fontFamily = BeVietnamProFontFamily,
                                        fontWeight = FontWeight.Bold,
                                        fontSize = 27.sp,
                                        lineHeight = 33.sp,
                                        color = Color.White,
                                        maxLines = 2,
                                        overflow = TextOverflow.Ellipsis,
                                    )
                                }

                                Spacer(modifier = Modifier.width(12.dp))

                                Box(
                                    modifier = Modifier
                                        .size(46.dp)
                                        .softPressScale(pressedScale = 0.94f)
                                        .clip(CircleShape)
                                        .background(Color.White.copy(alpha = 0.14f))
                                        .border(0.8.dp, Color.White.copy(alpha = 0.28f), CircleShape)
                                        .clickable { triggerBiometric() },
                                    contentAlignment = Alignment.Center,
                                ) {
                                    AnimatedServiceIcon(
                                        motion = ServiceIconMotion.PULSE_POP,
                                        ambientPulse = state.hasSavedBiometric,
                                        ambientPulseScale = 1.07f,
                                    ) {
                                        Icon(
                                            Icons.Rounded.Fingerprint,
                                            contentDescription = if (state.hasSavedBiometric) {
                                                "Đăng nhập bằng vân tay / khuôn mặt"
                                            } else {
                                                "Kích hoạt sinh trắc học"
                                            },
                                            tint = Color.White,
                                            modifier = Modifier.size(27.dp),
                                        )
                                    }
                                }
                            }

                            if (!useMaskedAccount) {
                                Spacer(modifier = Modifier.height(12.dp))
                                UnderlineGlassInput(
                                    value = phone,
                                    onValueChange = {
                                        phone = it
                                        if (phoneError != null) phoneError = null
                                    },
                                    placeholder = "Số điện thoại",
                                    keyboardType = KeyboardType.Phone,
                                    imeAction = ImeAction.Next,
                                    onImeAction = { passwordFocusRequester.requestFocus() },
                                    errorText = phoneError,
                                )
                                Spacer(modifier = Modifier.height(4.dp))
                                Row(
                                    verticalAlignment = Alignment.CenterVertically,
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clickable { rememberMe = !rememberMe },
                                ) {
                                    Checkbox(
                                        checked = rememberMe,
                                        onCheckedChange = { rememberMe = it },
                                        colors = CheckboxDefaults.colors(
                                            checkedColor = tokens.buttonPrimaryBg,
                                            checkmarkColor = tokens.buttonPrimaryFg,
                                            uncheckedColor = Color.White.copy(alpha = 0.65f),
                                        ),
                                        modifier = Modifier.size(32.dp),
                                    )
                                    Spacer(modifier = Modifier.width(6.dp))
                                    Text(
                                        text = "Ghi nhớ tài khoản",
                                        fontSize = 12.5.sp,
                                        color = Color(0xFFE6DEFB),
                                    )
                                }
                            }

                            Spacer(modifier = Modifier.height(if (useMaskedAccount) 22.dp else 10.dp))

                            UnderlineGlassInput(
                                value = password,
                                onValueChange = {
                                    password = it
                                    if (passwordError != null) passwordError = null
                                },
                                placeholder = "Mật khẩu",
                                isPassword = true,
                                showPassword = showPassword,
                                onTogglePassword = { showPassword = !showPassword },
                                imeAction = ImeAction.Done,
                                onImeAction = { submitLogin() },
                                focusRequester = passwordFocusRequester,
                                errorText = passwordError,
                            )

                            state.errorMessage?.let {
                                Spacer(modifier = Modifier.height(8.dp))
                                Text(it, style = MaterialTheme.typography.bodySmall, color = Color(0xFFFFB3C0))
                            }
                            state.infoMessage?.let {
                                Spacer(modifier = Modifier.height(8.dp))
                                Text(it, style = MaterialTheme.typography.bodySmall, color = Color(0xFF6EE7B7))
                            }

                            Spacer(modifier = Modifier.height(16.dp))

                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Text(
                                    text = if (useMaskedAccount) "Tài khoản khác" else "Đăng ký ngay",
                                    fontFamily = BeVietnamProFontFamily,
                                    fontSize = 13.5.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = Color.White,
                                    modifier = Modifier
                                        .clickable {
                                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                            if (useMaskedAccount) {
                                                useMaskedAccount = false
                                                phone = ""
                                                password = ""
                                                phoneError = null
                                                passwordError = null
                                                onClearRememberedAccount()
                                            } else {
                                                onStartRegistration()
                                            }
                                        }
                                        .padding(vertical = 4.dp),
                                )
                                Text(
                                    text = "Quên mật khẩu?",
                                    fontFamily = BeVietnamProFontFamily,
                                    fontSize = 13.5.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = Color.White,
                                    modifier = Modifier
                                        .clickable {
                                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                            onOpenForgotPassword()
                                        }
                                        .padding(vertical = 4.dp),
                                )
                            }
                        }

                        // Flush Bottom CTA complying with AppButtonFinish
                        val ctaShape = RoundedCornerShape(bottomStart = 22.dp, bottomEnd = 22.dp)
                        val ctaGradientBrush = remember(tokens.buttonGradientStart, tokens.buttonGradientEnd) {
                            Brush.horizontalGradient(
                                listOf(tokens.buttonGradientStart, tokens.buttonGradientEnd),
                            )
                        }
                        val ctaBgModifier = when (tokens.buttonFinish) {
                            AppButtonFinish.GRADIENT -> Modifier.background(
                                brush = ctaGradientBrush,
                                shape = ctaShape,
                            )
                            AppButtonFinish.TINTED_GLASS -> Modifier
                                .background(tokens.buttonPrimaryBg.copy(alpha = 0.84f), ctaShape)
                                .border(0.75.dp, Color.White.copy(alpha = 0.35f), ctaShape)
                            AppButtonFinish.SOLID -> Modifier.background(tokens.buttonPrimaryBg, ctaShape)
                        }
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(54.dp)
                                .clip(ctaShape)
                                .then(ctaBgModifier)
                                .clickable(enabled = !state.isLoading) {
                                    haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                                    submitLogin()
                                },
                            contentAlignment = Alignment.Center,
                        ) {
                            if (state.isLoading) {
                                CircularProgressIndicator(
                                    modifier = Modifier.size(20.dp),
                                    strokeWidth = 2.dp,
                                    color = tokens.buttonPrimaryFg,
                                )
                            } else {
                                Text(
                                    text = "Đăng nhập",
                                    fontFamily = BeVietnamProFontFamily,
                                    fontWeight = FontWeight.SemiBold,
                                    fontSize = 16.sp,
                                    color = tokens.buttonPrimaryFg,
                                )
                            }
                        }
                    }
                }

                // Bottom of First Fold: mũi tên cuộn đặt ngay trên để 3 nút sát mép đáy màn hình
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(start = 20.dp, end = 20.dp, top = 4.dp, bottom = quickActionsBottomPad),
                    horizontalAlignment = Alignment.CenterHorizontally,
                ) {
                    Box(
                        modifier = Modifier
                            .softPressScale(pressedScale = 0.94f)
                            .clip(RoundedCornerShape(20.dp))
                            .clickable {
                                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                scope.launch {
                                    scrollState.animateScrollTo(scrollState.maxValue)
                                }
                            }
                            .padding(horizontal = 20.dp, vertical = 2.dp),
                    ) {
                        AnimatedServiceIcon(motion = ServiceIconMotion.BOUNCE_LIFT) {
                            Icon(
                                imageVector = Icons.Rounded.KeyboardDoubleArrowUp,
                                contentDescription = "Vuốt hoặc nhấn để xem tiện ích",
                                tint = Color.White.copy(alpha = 0.85f),
                                modifier = Modifier.size(22.dp),
                            )
                        }
                    }
                    Spacer(modifier = Modifier.height(2.dp))
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.Top,
                    ) {
                        SoftStaggerEntrance(index = 0, slideOffset = 8.dp, modifier = Modifier.weight(1f)) {
                            LoginFooterAction(
                                icon = Icons.Rounded.QrCodeScanner,
                                label = "Quét QR",
                                motion = ServiceIconMotion.PULSE_POP,
                                gleamDelayMs = 110,
                            ) {
                                infoDialogTitle = "Quét QR"
                                infoDialogBody = "Vui lòng đăng nhập để mở Quét QR."
                            }
                        }
                        SoftStaggerEntrance(index = 1, slideOffset = 8.dp, modifier = Modifier.weight(1f)) {
                            LoginFooterAction(
                                icon = Icons.Outlined.Lock,
                                label = "Xác thực D-OTP",
                                motion = ServiceIconMotion.TILT_RIGHT,
                                gleamDelayMs = 180,
                            ) {
                                onOpenPublicOtp()
                            }
                        }
                        SoftStaggerEntrance(index = 2, slideOffset = 8.dp, modifier = Modifier.weight(1f)) {
                            LoginFooterAction(
                                icon = Icons.Outlined.AddPhotoAlternate,
                                label = "Thay ảnh nền",
                                motion = ServiceIconMotion.BOUNCE_LIFT,
                                gleamDelayMs = 250,
                            ) {
                                showBgPicker = true
                            }
                        }
                    }
                }
            }

            // ── SECOND FOLD (Kéo cuộn xuống mới hiện): Bento + Cài đặt + Thẻ QR ──
            Spacer(modifier = Modifier.height(8.dp))
            LoginBentoGrid(
                backdrop = loginBackdrop,
                tileGlass = loginTileGlass,
                onFeatureTap = { title ->
                    infoDialogTitle = title
                    infoDialogBody = "Vui lòng đăng nhập để mở $title."
                },
                modifier = Modifier.padding(horizontal = 18.dp),
            )
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp, vertical = 12.dp),
                contentAlignment = Alignment.CenterEnd,
            ) {
                Box(
                    modifier = Modifier
                        .size(30.dp)
                        .softPressScale(pressedScale = 0.94f)
                        .clip(CircleShape)
                        .background(tokens.balanceCardColors.getOrElse(1) { tokens.brandPrimaryDark }.copy(alpha = 0.72f))
                        .clickable { onOpenPublicSettings() },
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(
                        imageVector = Icons.Rounded.Settings,
                        contentDescription = "Cài đặt",
                        tint = Color.White,
                        modifier = Modifier.size(16.dp),
                    )
                }
            }
            LoginQrCard(
                onSetupTap = {
                    infoDialogTitle = "Mã QR của tôi"
                    infoDialogBody = "Vui lòng đăng nhập để mở Mã QR của tôi."
                },
                modifier = Modifier.padding(horizontal = 18.dp),
            )
            Spacer(modifier = Modifier.height(32.dp))
        }
    }

    // ── Bottom Sheet Đổi hình nền: 13 presets + Thư viện + Camera + Ảnh của bạn ──
    if (showBgPicker) {
        LoginBackgroundPickerSheet(
            resolvedBgId = resolvedBgId,
            customLoginBgPath = customLoginBgPath,
            hasValidCustomBg = hasValidCustomBg,
            onSelectPreset = { option ->
                onSelectLoginBg(option.id, option.linkedThemePresetId)
            },
            onSaveCustomBg = { savedPath ->
                onSaveCustomLoginBg(savedPath)
            },
            onClearCustomBg = onClearCustomLoginBg,
            onDismiss = { showBgPicker = false },
        )
    }

    if (infoDialogTitle != null) {
        AlertDialog(
            onDismissRequest = { infoDialogTitle = null },
            title = { Text(infoDialogTitle.orEmpty(), fontWeight = FontWeight.Bold) },
            text = { Text(infoDialogBody.orEmpty()) },
            confirmButton = {
                TextButton(onClick = { infoDialogTitle = null }) {
                    Text("Đóng", fontWeight = FontWeight.Bold)
                }
            },
        )
    }
}

@Composable
private fun LoginBackdropRenderer(
    bgId: String,
    customPath: String?,
    modifier: Modifier = Modifier,
) {
    val context = LocalContext.current
    val hasCustomBackdrop = remember(customPath) {
        !customPath.isNullOrBlank() && File(customPath).exists()
    }
    when {
        bgId == "custom" && !customPath.isNullOrBlank() && hasCustomBackdrop -> {
            val customReq = remember(customPath, context) {
                ImageRequest.Builder(context)
                    .data(File(customPath))
                    .size(1080, 2200)
                    .precision(Precision.INEXACT)
                    .crossfade(false)
                    .build()
            }
            AsyncImage(
                model = customReq,
                contentDescription = null,
                contentScale = ContentScale.Crop,
                modifier = modifier,
            )
        }
        bgId == "crimson_aura" -> {
            CrimsonAuraLoginBackdrop(modifier = modifier)
        }
        else -> {
            SenAssetImage(
                relativePath = SenMediaPaths.loginBackgroundForPreset(bgId),
                contentDescription = null,
                contentScale = ContentScale.Crop,
                modifier = modifier,
                maxWidthPx = 1080,
                maxHeightPx = 2200,
            )
        }
    }
}

private val CRIMSON_LOGIN_BG_BRUSH = Brush.verticalGradient(
    colorStops = arrayOf(
        0.0f to Color(0xFF000000),
        0.45f to Color(0xFF140000),
        0.82f to Color(0xFF800002),
        1.0f to Color(0xFF280001),
    ),
)

@Composable
private fun CrimsonAuraLoginBackdrop(modifier: Modifier = Modifier) {
    Spacer(
        modifier = modifier.drawWithCache {
            val w = size.width.coerceAtLeast(1f)
            val h = size.height.coerceAtLeast(1f)
            val center = Offset(w * 0.50f, h * 0.28f)
            val radius = (w * 0.72f).coerceAtLeast(1f)
            val orbBrush = Brush.radialGradient(
                colors = listOf(Color(0x88FB0208), Color(0x33800002), Color.Transparent),
                center = center,
                radius = radius,
            )
            onDrawBehind {
                drawRect(brush = CRIMSON_LOGIN_BG_BRUSH)
                drawCircle(brush = orbBrush, radius = radius, center = center)
            }
        },
    )
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun LoginBackgroundPickerSheet(
    resolvedBgId: String,
    customLoginBgPath: String?,
    hasValidCustomBg: Boolean,
    onSelectPreset: (BackdropPresetOption) -> Unit,
    onSaveCustomBg: (String) -> Unit,
    onClearCustomBg: () -> Unit,
    onDismiss: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val haptics = LocalHapticFeedback.current

    var isPicking by remember { mutableStateOf(false) }
    var feedbackMessage by remember { mutableStateOf<String?>(null) }
    var feedbackIsError by remember { mutableStateOf(false) }
    var pendingCameraUri by remember { mutableStateOf<Uri?>(null) }

    val galleryLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.PickVisualMedia(),
    ) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        scope.launch {
            isPicking = true
            val saved = saveCustomBackdropImageFromUri(
                context = context,
                uri = uri,
                outputFileName = "custom_login_bg.jpg",
                maxWidth = 1440,
                maxHeight = 2560,
            )
            isPicking = false
            if (saved != null) {
                onSaveCustomBg(saved)
                feedbackMessage = "Đã cập nhật hình nền Màn Đăng nhập!"
                feedbackIsError = false
            } else {
                feedbackMessage = "Ảnh không hợp lệ hoặc vượt quá kích thước cho phép."
                feedbackIsError = true
            }
        }
    }

    val cameraLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.TakePicture(),
    ) { success ->
        val uri = pendingCameraUri ?: return@rememberLauncherForActivityResult
        if (!success) return@rememberLauncherForActivityResult
        scope.launch {
            isPicking = true
            val saved = saveCustomBackdropImageFromUri(
                context = context,
                uri = uri,
                outputFileName = "custom_login_bg.jpg",
                maxWidth = 1440,
                maxHeight = 2560,
            )
            isPicking = false
            if (saved != null) {
                onSaveCustomBg(saved)
                feedbackMessage = "Đã cập nhật hình nền từ Camera!"
                feedbackIsError = false
            } else {
                feedbackMessage = "Không thể lưu ảnh chụp từ Camera."
                feedbackIsError = true
            }
        }
    }

    fun launchCameraCapture() {
        val tempFile = File(context.cacheDir, "camera_login_bg_${System.currentTimeMillis()}.jpg")
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", tempFile)
        pendingCameraUri = uri
        cameraLauncher.launch(uri)
    }

    val cameraPermLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.RequestPermission(),
    ) { granted ->
        if (granted) {
            launchCameraCapture()
        } else {
            feedbackMessage = "Cần cấp quyền Camera để chụp ảnh nền."
            feedbackIsError = true
        }
    }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        containerColor = tokens.balanceCardColors.getOrElse(1) { tokens.buttonPrimaryBg },
        shape = RoundedCornerShape(topStart = 24.dp, topEnd = 24.dp),
        dragHandle = {
            Box(
                modifier = Modifier
                    .padding(top = 12.dp, bottom = 8.dp)
                    .width(38.dp)
                    .height(4.dp)
                    .clip(CircleShape)
                    .background(Color.White.copy(alpha = 0.30f)),
            )
        },
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
                .padding(start = 20.dp, end = 20.dp, bottom = 20.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Text(
                text = "Thay ảnh nền màn hình đăng nhập",
                fontFamily = BeVietnamProFontFamily,
                fontWeight = FontWeight.Bold,
                fontSize = 17.sp,
                color = Color.White,
            )

            // Gallery + Camera buttons matching Flutter _buildDeviceActionBtn
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Row(
                    modifier = Modifier
                        .weight(1f)
                        .heightIn(min = 44.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(tokens.buttonPrimaryBg)
                        .clickable(enabled = !isPicking) {
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            galleryLauncher.launch(
                                PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly),
                            )
                        }
                        .padding(horizontal = 10.dp, vertical = 10.dp),
                    horizontalArrangement = Arrangement.Center,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    if (isPicking) {
                        CircularProgressIndicator(modifier = Modifier.size(16.dp), strokeWidth = 2.dp, color = tokens.buttonPrimaryFg)
                    } else {
                        Icon(Icons.Rounded.PhotoLibrary, contentDescription = null, tint = tokens.buttonPrimaryFg, modifier = Modifier.size(17.dp))
                    }
                    Spacer(modifier = Modifier.width(6.dp))
                    Text(
                        text = "Tải từ thư viện",
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.Bold,
                        color = tokens.buttonPrimaryFg,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                }

                Row(
                    modifier = Modifier
                        .weight(1f)
                        .heightIn(min = 44.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(Color.White.copy(alpha = 0.14f))
                        .clickable(enabled = !isPicking) {
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            val granted = ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) ==
                                PackageManager.PERMISSION_GRANTED
                            if (granted) {
                                launchCameraCapture()
                            } else {
                                cameraPermLauncher.launch(Manifest.permission.CAMERA)
                            }
                        }
                        .padding(horizontal = 10.dp, vertical = 10.dp),
                    horizontalArrangement = Arrangement.Center,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(Icons.Rounded.CameraAlt, contentDescription = null, tint = Color.White, modifier = Modifier.size(17.dp))
                    Spacer(modifier = Modifier.width(6.dp))
                    Text(
                        text = "Chụp ảnh",
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.Bold,
                        color = Color.White,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
            }

            feedbackMessage?.let { msg ->
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(10.dp))
                        .background(if (feedbackIsError) Color(0xFF991B1B) else Color(0xFF065F46))
                        .border(0.75.dp, Color.White.copy(alpha = 0.22f), RoundedCornerShape(10.dp))
                        .padding(horizontal = 12.dp, vertical = 8.dp),
                ) {
                    Text(msg, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Color.White)
                }
            }

            // 13 Presets + Custom Saved Tile
            LazyRow(
                contentPadding = PaddingValues(end = 4.dp),
                horizontalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                if (hasValidCustomBg && !customLoginBgPath.isNullOrBlank()) {
                    item(key = "custom_saved") {
                        val selected = resolvedBgId == "custom"
                        Box(
                            modifier = Modifier
                                .width(96.dp)
                                .height(112.dp)
                                .clip(RoundedCornerShape(14.dp))
                                .border(
                                    width = if (selected) 2.dp else 1.dp,
                                    color = if (selected) tokens.accentGlow else Color.White.copy(alpha = 0.35f),
                                    shape = RoundedCornerShape(14.dp),
                                )
                                .clickable {
                                    onSaveCustomBg(customLoginBgPath)
                                    feedbackMessage = "Đã áp dụng lại ảnh nền tùy chỉnh!"
                                    feedbackIsError = false
                                },
                        ) {
                            AsyncImage(
                                model = File(customLoginBgPath),
                                contentDescription = "Ảnh của bạn",
                                contentScale = ContentScale.Crop,
                                modifier = Modifier.fillMaxSize(),
                            )
                            Box(
                                modifier = Modifier
                                    .align(Alignment.TopEnd)
                                    .padding(4.dp)
                                    .size(24.dp)
                                    .clip(CircleShape)
                                    .background(Color(0xB8000000))
                                    .clickable {
                                        onClearCustomBg()
                                        feedbackMessage = "Đã xóa ảnh tùy chỉnh."
                                        feedbackIsError = false
                                    },
                                contentAlignment = Alignment.Center,
                            ) {
                                Icon(Icons.Rounded.Close, contentDescription = "Xóa", tint = Color.White, modifier = Modifier.size(14.dp))
                            }
                            Box(
                                modifier = Modifier
                                    .align(Alignment.BottomCenter)
                                    .fillMaxWidth()
                                    .background(Color(0xCC060C18))
                                    .padding(horizontal = 6.dp, vertical = 5.dp),
                            ) {
                                Text(
                                    text = "Ảnh của bạn",
                                    fontSize = 11.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = Color.White,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                )
                            }
                        }
                    }
                }

                items(
                    items = SenBackdropCatalog.loginBgOptions,
                    key = { it.id },
                    contentType = { option -> if (option.id == "crimson_aura") "bg_crimson" else "bg_preset" },
                ) { option ->
                    val selected = option.id == resolvedBgId
                    Box(
                        modifier = Modifier
                            .width(92.dp)
                            .height(112.dp)
                            .clip(RoundedCornerShape(14.dp))
                            .border(
                                width = if (selected) 2.dp else 1.dp,
                                color = if (selected) tokens.accentGlow else Color.White.copy(alpha = 0.22f),
                                shape = RoundedCornerShape(14.dp),
                            )
                            .clickable {
                                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                onSelectPreset(option)
                                feedbackMessage = null
                            },
                    ) {
                        when (option.id) {
                            "crimson_aura" -> CrimsonAuraLoginBackdrop(modifier = Modifier.fillMaxSize())
                            "glass_liquid" -> Box(
                                modifier = Modifier
                                    .fillMaxSize()
                                    .background(
                                        Brush.verticalGradient(
                                            listOf(
                                                tokens.balanceCardColors.first(),
                                                tokens.balanceCardColors.getOrElse(1) { tokens.brandPrimary },
                                            ),
                                        ),
                                    ),
                            )
                            else -> SenAssetImage(
                                relativePath = SenMediaPaths.loginBackgroundForPreset(option.id),
                                contentDescription = option.title,
                                contentScale = ContentScale.Crop,
                                modifier = Modifier.fillMaxSize(),
                            )
                        }
                        if (selected) {
                            Box(
                                modifier = Modifier
                                    .align(Alignment.TopEnd)
                                    .padding(5.dp)
                                    .size(20.dp)
                                    .clip(CircleShape)
                                    .background(Color.White),
                                contentAlignment = Alignment.Center,
                            ) {
                                Icon(Icons.Rounded.Check, contentDescription = null, tint = tokens.brandPrimary, modifier = Modifier.size(13.dp))
                            }
                        }
                        Box(
                            modifier = Modifier
                                .align(Alignment.BottomCenter)
                                .fillMaxWidth()
                                .background(Color.Black.copy(alpha = 0.64f))
                                .padding(horizontal = 6.dp, vertical = 5.dp),
                        ) {
                            Text(
                                text = option.title,
                                fontFamily = BeVietnamProFontFamily,
                                fontSize = 11.sp,
                                fontWeight = FontWeight.SemiBold,
                                color = Color.White,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                            )
                        }
                    }
                }
            }
        }
    }
}

// ── Second Fold Components (Bento Grid + QR Card) ──

@Composable
private fun LoginBentoGrid(
    backdrop: GlassBackdrop,
    tileGlass: Glass,
    onFeatureTap: (String) -> Unit,
    modifier: Modifier = Modifier,
) {
    Row(
        modifier = modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        verticalAlignment = Alignment.Top,
    ) {
        Column(
            modifier = Modifier.weight(1f),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            BentoFeatureCard(
                backdrop = backdrop,
                tileGlass = tileGlass,
                height = 145.dp,
                title = "Trả góp 0%",
                onClick = { onFeatureTap("Trả góp 0%") },
            ) {
                Box(
                    modifier = Modifier
                        .align(Alignment.BottomStart)
                        .padding(start = 14.dp, bottom = 14.dp)
                        .width(34.dp)
                        .height(42.dp)
                        .clip(RoundedCornerShape(7.dp))
                        .background(Color(0xFF3D4FD6)),
                )
                Text(
                    text = "0%",
                    fontSize = 54.sp,
                    fontWeight = FontWeight.Bold,
                    color = Color(0xFFFF7CCF),
                    modifier = Modifier
                        .align(Alignment.BottomEnd)
                        .padding(end = 8.dp, bottom = 4.dp),
                )
            }
            BentoFeatureCard(
                backdrop = backdrop,
                tileGlass = tileGlass,
                height = 134.dp,
                title = "Mua sắm & hoàn tiền",
                onClick = { onFeatureTap("Mua sắm & hoàn tiền") },
            ) {
                Icon(
                    imageVector = Icons.Rounded.Person,
                    contentDescription = null,
                    tint = Color(0xFFF3A5D6),
                    modifier = Modifier
                        .align(Alignment.BottomEnd)
                        .padding(end = 4.dp)
                        .size(80.dp),
                )
                BentoPercentBadge(
                    modifier = Modifier
                        .align(Alignment.BottomStart)
                        .padding(start = 12.dp, bottom = 18.dp),
                )
            }
        }

        Column(
            modifier = Modifier.weight(1f),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            BentoFeatureCard(
                backdrop = backdrop,
                tileGlass = tileGlass,
                height = 103.dp,
                title = "Khuyến mại\nhấp dẫn",
                onClick = { onFeatureTap("Khuyến mại hấp dẫn") },
            ) {
                Icon(
                    imageVector = Icons.Rounded.ShoppingBag,
                    contentDescription = null,
                    tint = Color(0xFF8C98FF),
                    modifier = Modifier
                        .align(Alignment.BottomEnd)
                        .padding(end = 8.dp, bottom = 6.dp)
                        .size(48.dp),
                )
                BentoPercentBadge(
                    modifier = Modifier
                        .align(Alignment.BottomEnd)
                        .padding(end = 4.dp, bottom = 4.dp),
                )
            }
            BentoFeatureCard(
                backdrop = backdrop,
                tileGlass = tileGlass,
                height = 172.dp,
                title = "Vận số",
                onClick = { onFeatureTap("Vận số") },
            ) {
                Column(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(top = 34.dp, bottom = 10.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.SpaceBetween,
                ) {
                    Text(
                        text = "9",
                        fontSize = 64.sp,
                        fontWeight = FontWeight.Bold,
                        color = Color(0xFF4FE3D2),
                    )
                    Text(
                        text = "Thần số học",
                        fontSize = 13.sp,
                        color = Color.White,
                    )
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        repeat(5) { idx ->
                            Box(
                                modifier = Modifier
                                    .width(if (idx == 3) 7.dp else 5.dp)
                                    .height(5.dp)
                                    .clip(RoundedCornerShape(3.dp))
                                    .background(if (idx == 3) Color.White else Color.White.copy(alpha = 0.40f)),
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun BentoFeatureCard(
    backdrop: GlassBackdrop,
    tileGlass: Glass,
    height: Dp,
    title: String,
    onClick: () -> Unit,
    content: @Composable androidx.compose.foundation.layout.BoxScope.() -> Unit,
) {
    val shape = RoundedCornerShape(18.dp)
    val glassState = rememberGlassEffectState()
    Box(
        modifier = Modifier
            .fillMaxWidth()
            .height(height)
            .softPressScale(pressedScale = 0.96f)
            .glassEffect(
                backdrop = backdrop,
                glass = tileGlass,
                shape = shape,
                state = glassState,
            )
            .border(1.dp, Color.White.copy(alpha = 0.24f), shape)
            .clickable(onClick = onClick),
    ) {
        Text(
            text = title,
            color = Color.White,
            fontSize = 15.sp,
            fontWeight = FontWeight.SemiBold,
            lineHeight = 19.sp,
            modifier = Modifier.padding(14.dp),
        )
        content()
    }
}

@Composable
private fun BentoPercentBadge(modifier: Modifier = Modifier) {
    Box(
        modifier = modifier
            .width(26.dp)
            .height(22.dp)
            .clip(RoundedCornerShape(5.dp))
            .background(Color(0xFFFF9A3C)),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            text = "%",
            color = Color(0xFF0B0F5C),
            fontWeight = FontWeight.Bold,
            fontSize = 14.sp,
        )
    }
}

@Composable
private fun LoginQrCard(
    onSetupTap: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val tokens = SenTheme.tokens
    val shape = RoundedCornerShape(20.dp)
    Box(
        modifier = modifier
            .fillMaxWidth()
            .height(120.dp)
            .clip(shape)
            .background(Color.White.copy(alpha = 0.16f))
            .border(1.dp, Color.White.copy(alpha = 0.24f), shape)
            .padding(horizontal = 20.dp, vertical = 14.dp),
    ) {
        Row(
            modifier = Modifier.fillMaxSize(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(18.dp),
        ) {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Icon(Icons.Rounded.Error, contentDescription = null, tint = tokens.accentGlow, modifier = Modifier.size(20.dp))
                Icon(Icons.Rounded.Inventory2, contentDescription = null, tint = Color.White.copy(alpha = 0.72f), modifier = Modifier.size(56.dp))
            }
            Column(
                modifier = Modifier.weight(1f),
                verticalArrangement = Arrangement.SpaceBetween,
            ) {
                Text(
                    text = "Chưa thiết lập mã QR",
                    fontSize = 14.sp,
                    color = Color.White.copy(alpha = 0.78f),
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis,
                )
                Spacer(modifier = Modifier.height(10.dp))
                Box(modifier = Modifier.fillMaxWidth(), contentAlignment = Alignment.BottomEnd) {
                    FilledTonalButton(
                        onClick = onSetupTap,
                        colors = ButtonDefaults.filledTonalButtonColors(
                            containerColor = tokens.buttonSecondaryBg,
                            contentColor = tokens.buttonSecondaryFg,
                        ),
                        contentPadding = PaddingValues(horizontal = 18.dp, vertical = 6.dp),
                        modifier = Modifier.defaultMinSize(minHeight = 32.dp),
                    ) {
                        Text("Cài đặt", fontSize = 13.sp, fontWeight = FontWeight.Bold)
                    }
                }
            }
        }
    }
}

/**
 * Màn Đăng ký tài khoản khớp 1-1 `register_screen.dart` của bản Flutter:
 * - Stepper 4 bước có thanh nối: (1) Thông tin — (2) Quét CCCD — (3) Khuôn mặt — (4) Tạo mã PIN.
 * - Validate SĐT VN, Họ tên, Email regex, Mật khẩu >= 6 ký tự.
 * - Gửi OTP trước khi tạo tài khoản -> OtpVerificationScreen -> eKYC -> SetPin.
 * - Auth Navigation Hub Card 5 mục ở đáy màn.
 */
@Composable
private fun RegisterScreen(
    state: AuthUiState,
    initialTermsAccepted: Boolean,
    onSubmitRegistration: (phone: String, fullName: String, email: String, password: String, referral: String) -> Unit,
    onBack: () -> Unit,
    onOpenTermsGate: (phone: String, fullName: String, email: String, password: String, referral: String) -> Unit,
    onOpenForgotPassword: () -> Unit,
    onOpenForgotPin: () -> Unit,
    onOpenSetPin: () -> Unit,
    onOpenTerms: () -> Unit,
    onOpenHelpCenter: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val focusManager = LocalFocusManager.current
    val haptics = LocalHapticFeedback.current

    var phone by rememberSaveable { mutableStateOf(state.pendingRegistration?.phoneNumber.orEmpty()) }
    var fullName by rememberSaveable { mutableStateOf(state.pendingRegistration?.fullName.orEmpty()) }
    var email by rememberSaveable { mutableStateOf(state.pendingRegistration?.email.orEmpty()) }
    var password by rememberSaveable { mutableStateOf(state.pendingRegistration?.password.orEmpty()) }
    var referralCode by rememberSaveable { mutableStateOf(state.pendingRegistration?.referralCode.orEmpty()) }
    var showPassword by rememberSaveable { mutableStateOf(false) }
    var acceptedTerms by rememberSaveable(initialTermsAccepted) { mutableStateOf(initialTermsAccepted) }
    var localError by remember { mutableStateOf<String?>(null) }

    // Khớp 1-1 _calculatePassStrength bản Flutter
    val strengthScore = remember(password) {
        if (password.isEmpty()) 0
        else {
            var score = 0
            if (password.length >= 6) score++
            if (password.any { it.isDigit() }) score++
            if (password.any { it.isLetter() }) score++
            if (password.length >= 8 && password.any { !it.isLetterOrDigit() }) score++
            score
        }
    }
    val (strengthLabel, strengthColor) = when {
        strengthScore == 0 -> "Chưa nhập" to tokens.textSecondary
        strengthScore == 1 -> "Yếu" to Color(0xFFDC2626)
        strengthScore == 2 -> "Trung bình" to Color(0xFFD97706)
        else -> "Mạnh" to Color(0xFF059669)
    }

    fun validateAndSubmit() {
        if (state.isLoading) return
        val cleanPhone = AuthRepository.normalizeVnPhone(phone.trim())
        val cleanName = fullName.trim()
        val cleanEmail = email.trim()
        when {
            !acceptedTerms -> {
                haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                localError = "Vui lòng đánh dấu đồng ý Điều khoản dịch vụ để tiếp tục đăng ký."
            }
            cleanPhone.isEmpty() -> {
                haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                localError = "Vui lòng nhập số điện thoại"
            }
            !VN_PHONE_REGEX.matches(cleanPhone) -> {
                haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                localError = "Số điện thoại không đúng định dạng Việt Nam (10 chữ số bắt đầu bằng 03, 05, 07, 08, 09)."
            }
            cleanName.isEmpty() -> {
                haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                localError = "Vui lòng nhập họ và tên"
            }
            cleanEmail.isEmpty() -> {
                haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                localError = "Vui lòng nhập địa chỉ Gmail để nhận mã xác thực OTP kích hoạt ví và bảo mật."
            }
            !EMAIL_REGEX.matches(cleanEmail) -> {
                haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                localError = "Địa chỉ Email không đúng định dạng (ví dụ: tenban@gmail.com)."
            }
            password.length < 6 -> {
                haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                localError = "Mật khẩu phải có tối thiểu 6 ký tự để đảm bảo an toàn."
            }
            else -> {
                localError = null
                onSubmitRegistration(cleanPhone, cleanName, cleanEmail, password, referralCode.trim().uppercase())
            }
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .imePadding(),
    ) {
        SenInnerTopBar(title = "Đăng Ký Tài Khoản", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .navigationBarsPadding()
                .padding(horizontal = 20.dp, vertical = 10.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            LiquidGlassSurface(
                modifier = Modifier.fillMaxWidth(),
                shape = RoundedCornerShape(24.dp),
                borderWidth = 1.dp,
            ) {
                Column(
                    modifier = Modifier.padding(20.dp),
                    verticalArrangement = Arrangement.spacedBy(14.dp),
                ) {
                    // 4-Step Stepper with Auto-Scale Fit (khớp Flutter FittedBox)
                    AuthFourStepTracker(currentStep = 1)

                    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text(
                            text = "Mở ví Sen Hồng",
                            fontFamily = BeVietnamProFontFamily,
                            fontSize = 24.sp,
                            fontWeight = FontWeight.ExtraBold,
                            color = tokens.textPrimary,
                        )
                        Text(
                            text = "Đăng ký tài khoản tài chính số miễn phí chỉ trong 2 phút",
                            style = MaterialTheme.typography.bodyMedium,
                            color = tokens.textSecondary,
                        )
                    }

                    RegisterPillInput(
                        value = phone,
                        onValueChange = {
                            phone = it
                            localError = null
                        },
                        placeholder = "Số điện thoại đăng ký (Chính chủ)",
                        icon = Icons.Rounded.Phone,
                        keyboardType = KeyboardType.Phone,
                        imeAction = ImeAction.Next,
                        onImeAction = { focusManager.moveFocus(FocusDirection.Down) },
                    )
                    RegisterPillInput(
                        value = fullName,
                        onValueChange = {
                            fullName = it
                            localError = null
                        },
                        placeholder = "Họ và tên (như trên CCCD)",
                        icon = Icons.Rounded.Person,
                        capitalization = KeyboardCapitalization.Characters,
                        imeAction = ImeAction.Next,
                        onImeAction = { focusManager.moveFocus(FocusDirection.Down) },
                    )
                    RegisterPillInput(
                        value = email,
                        onValueChange = {
                            email = it
                            localError = null
                        },
                        placeholder = "Địa chỉ Gmail (nhận mã OTP & bảo mật)",
                        hint = "vidu@gmail.com",
                        icon = Icons.Rounded.Email,
                        keyboardType = KeyboardType.Email,
                        imeAction = ImeAction.Next,
                        onImeAction = { focusManager.moveFocus(FocusDirection.Down) },
                    )
                    RegisterPillInput(
                        value = password,
                        onValueChange = {
                            password = it
                            localError = null
                        },
                        placeholder = "Mật khẩu (tối thiểu 6 ký tự)",
                        icon = Icons.Rounded.Lock,
                        isPassword = true,
                        showPassword = showPassword,
                        onTogglePassword = { showPassword = !showPassword },
                        imeAction = ImeAction.Next,
                        onImeAction = { focusManager.moveFocus(FocusDirection.Down) },
                    )

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        LinearProgressIndicator(
                            progress = { (strengthScore / 4f).coerceIn(0f, 1f) },
                            modifier = Modifier
                                .weight(1f)
                                .height(5.dp)
                                .clip(CircleShape),
                            color = strengthColor,
                            trackColor = tokens.surfaceHairlineBorder,
                        )
                        Text(
                            text = "Độ bảo mật: $strengthLabel",
                            fontSize = 11.sp,
                            fontWeight = FontWeight.Bold,
                            color = strengthColor,
                        )
                    }

                    RegisterPillInput(
                        value = referralCode,
                        onValueChange = { referralCode = it },
                        placeholder = "Mã người giới thiệu (Tùy chọn nhận 50.000đ)",
                        icon = Icons.Rounded.CardGiftcard,
                        capitalization = KeyboardCapitalization.Characters,
                        imeAction = ImeAction.Done,
                        onImeAction = {
                            focusManager.clearFocus()
                            if (acceptedTerms) validateAndSubmit()
                        },
                    )

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Checkbox(
                            checked = acceptedTerms,
                            onCheckedChange = { acceptedTerms = it },
                            colors = CheckboxDefaults.colors(
                                checkedColor = tokens.buttonPrimaryBg,
                                checkmarkColor = tokens.buttonPrimaryFg,
                            ),
                        )
                        Text(
                            text = buildAnnotatedString {
                                withStyle(SpanStyle(color = tokens.textSecondary, fontSize = 12.sp)) {
                                    append("Đã chấp thuận ")
                                }
                                withStyle(
                                    SpanStyle(
                                        color = tokens.brandPrimaryText,
                                        fontWeight = FontWeight.Bold,
                                        textDecoration = TextDecoration.Underline,
                                        fontSize = 12.sp,
                                    ),
                                ) {
                                    append("Điều khoản dịch vụ & Chính sách bảo mật sinh trắc học")
                                }
                            },
                            modifier = Modifier
                                .weight(1f)
                                .clickable {
                                    onOpenTermsGate(phone, fullName, email, password, referralCode)
                                },
                        )
                    }

                    (localError ?: state.errorMessage)?.let {
                        AuthInlineErrorBanner(message = it)
                    }

                    SenActionButton(
                        text = "Đăng ký tài khoản ví",
                        loading = state.isLoading,
                        enabled = acceptedTerms,
                        onClick = { validateAndSubmit() },
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(52.dp),
                    )
                }
            }

            // "Đã có tài khoản ví? Đăng nhập ngay"
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.Center,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    text = "Đã có tài khoản ví?",
                    style = MaterialTheme.typography.bodyMedium,
                    color = tokens.textSecondary,
                )
                TextButton(onClick = onBack) {
                    Text(
                        text = "Đăng nhập ngay",
                        color = tokens.brandPrimaryText,
                        fontWeight = FontWeight.Bold,
                    )
                }
            }

            // Auth Navigation Hub Card (5 items matching register_screen.dart)
            LiquidGlassSurface(
                modifier = Modifier.fillMaxWidth(),
                shape = RoundedCornerShape(20.dp),
            ) {
                Column(modifier = Modifier.padding(horizontal = 16.dp, vertical = 10.dp)) {
                    AuthRouterTile(Icons.Rounded.Lock, "Đã có tài khoản nhưng chưa tạo PIN? Thiết lập PIN") {
                        onOpenSetPin()
                    }
                    HorizontalDivider(color = tokens.surfaceHairlineBorder)
                    AuthRouterTile(Icons.Rounded.LockReset, "Quên mật khẩu đăng nhập? Khôi phục mật khẩu") {
                        onOpenForgotPassword()
                    }
                    HorizontalDivider(color = tokens.surfaceHairlineBorder)
                    AuthRouterTile(Icons.AutoMirrored.Rounded.HelpOutline, "Quên mã PIN thanh toán? Cấp lại mã PIN") {
                        onOpenForgotPin()
                    }
                    HorizontalDivider(color = tokens.surfaceHairlineBorder)
                    AuthRouterTile(Icons.Rounded.Description, "Xem Điều khoản dịch vụ & Chính sách quyền riêng tư") {
                        onOpenTerms()
                    }
                    HorizontalDivider(color = tokens.surfaceHairlineBorder)
                    AuthRouterTile(Icons.Rounded.SupportAgent, "Cần hỗ trợ đăng ký? Hotline CSKH 1900 6868") {
                        onOpenHelpCenter()
                    }
                }
            }
            Spacer(modifier = Modifier.height(16.dp))
        }
    }
}

@Composable
private fun RegisterPillInput(
    value: String,
    onValueChange: (String) -> Unit,
    placeholder: String,
    icon: ImageVector,
    hint: String? = null,
    keyboardType: KeyboardType = KeyboardType.Text,
    capitalization: KeyboardCapitalization = KeyboardCapitalization.None,
    imeAction: ImeAction = ImeAction.Next,
    onImeAction: () -> Unit = {},
    isPassword: Boolean = false,
    showPassword: Boolean = false,
    onTogglePassword: (() -> Unit)? = null,
) {
    val tokens = SenTheme.tokens
    val containerColor = if (tokens.isDark) tokens.surfaceGlass else Color.White
    OutlinedTextField(
        value = value,
        onValueChange = onValueChange,
        singleLine = true,
        label = {
            Text(
                text = placeholder,
                fontFamily = BeVietnamProFontFamily,
                fontSize = 13.5.sp,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
        },
        placeholder = hint?.let { h ->
            {
                Text(
                    text = h,
                    fontFamily = BeVietnamProFontFamily,
                    fontSize = 14.sp,
                    color = tokens.textSecondary.copy(alpha = 0.65f),
                )
            }
        },
        leadingIcon = {
            Icon(icon, contentDescription = null, tint = tokens.brandPrimary, modifier = Modifier.size(20.dp))
        },
        trailingIcon = if (isPassword && onTogglePassword != null) {
            {
                MorphEyeButton(
                    isHidden = !showPassword,
                    onTap = onTogglePassword,
                    tint = tokens.textSecondary,
                    size = 20.dp,
                )
            }
        } else {
            null
        },
        textStyle = TextStyle(
            fontFamily = BeVietnamProFontFamily,
            fontSize = 14.5.sp,
            fontWeight = FontWeight.SemiBold,
            color = tokens.textPrimary,
        ),
        keyboardOptions = KeyboardOptions(
            keyboardType = keyboardType,
            capitalization = capitalization,
            imeAction = imeAction,
        ),
        keyboardActions = KeyboardActions(
            onNext = { onImeAction() },
            onDone = { onImeAction() },
        ),
        visualTransformation = if (isPassword && !showPassword) {
            PasswordVisualTransformation()
        } else {
            VisualTransformation.None
        },
        shape = RoundedCornerShape(14.dp),
        colors = OutlinedTextFieldDefaults.colors(
            focusedBorderColor = tokens.brandPrimary,
            unfocusedBorderColor = tokens.surfaceHairlineBorder,
            focusedContainerColor = containerColor,
            unfocusedContainerColor = containerColor,
            focusedLabelColor = tokens.brandPrimaryText,
            unfocusedLabelColor = tokens.textSecondary,
            cursorColor = tokens.brandPrimary,
            focusedTextColor = tokens.textPrimary,
            unfocusedTextColor = tokens.textPrimary,
        ),
        modifier = Modifier.fillMaxWidth(),
    )
}

@Composable
private fun GlassHeaderActionButton(
    onClick: () -> Unit,
    content: @Composable () -> Unit,
) {
    Box(
        modifier = Modifier
            .size(44.dp)
            .softPressScale(pressedScale = 0.94f)
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Box(
            modifier = Modifier
                .size(40.dp)
                .clip(CircleShape)
                .background(LOGIN_HERO_CIRCLE_BRUSH)
                .border(0.8.dp, Color.White.copy(alpha = 0.38f), CircleShape),
            contentAlignment = Alignment.Center,
        ) {
            content()
        }
    }
}

@Composable
private fun VietnamFlagCircle(modifier: Modifier = Modifier) {
    Spacer(
        modifier = modifier
            .clip(CircleShape)
            .drawWithCache {
                val cx = size.width / 2f
                val cy = size.height / 2f
                val outerR = size.minDimension * 0.36f
                val innerR = outerR * 0.382f
                val star = Path().apply {
                    for (i in 0 until 10) {
                        val angle = -PI / 2.0 + i * PI / 5.0
                        val r = if (i % 2 == 0) outerR else innerR
                        val x = cx + (r * cos(angle)).toFloat()
                        val y = cy + (r * sin(angle)).toFloat()
                        if (i == 0) moveTo(x, y) else lineTo(x, y)
                    }
                    close()
                }
                val bgColor = Color(0xFFDA251D)
                val starColor = Color(0xFFFFD83B)
                onDrawBehind {
                    drawCircle(color = bgColor)
                    drawPath(star, color = starColor)
                }
            },
    )
}

@Composable
private fun UnderlineGlassInput(
    value: String,
    onValueChange: (String) -> Unit,
    placeholder: String,
    keyboardType: KeyboardType = KeyboardType.Text,
    imeAction: ImeAction = ImeAction.Done,
    onImeAction: () -> Unit = {},
    focusRequester: FocusRequester? = null,
    isPassword: Boolean = false,
    showPassword: Boolean = false,
    onTogglePassword: (() -> Unit)? = null,
    errorText: String? = null,
) {
    Column(modifier = Modifier.fillMaxWidth()) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(modifier = Modifier.weight(1f)) {
                if (value.isEmpty()) {
                    Text(
                        text = placeholder,
                        fontFamily = BeVietnamProFontFamily,
                        fontSize = 15.sp,
                        color = if (isPassword) Color(0xFFD7CCF8) else Color.White.copy(alpha = 0.72f),
                    )
                }
                BasicTextField(
                    value = value,
                    onValueChange = onValueChange,
                    singleLine = true,
                    textStyle = TextStyle(
                        fontFamily = BeVietnamProFontFamily,
                        fontSize = 15.sp,
                        color = Color.White,
                    ),
                    cursorBrush = SolidColor(Color.White),
                    keyboardOptions = KeyboardOptions(
                        keyboardType = keyboardType,
                        imeAction = imeAction,
                    ),
                    keyboardActions = KeyboardActions(
                        onNext = { onImeAction() },
                        onDone = { onImeAction() },
                    ),
                    visualTransformation = if (isPassword && !showPassword) {
                        PasswordVisualTransformation()
                    } else {
                        VisualTransformation.None
                    },
                    modifier = Modifier
                        .fillMaxWidth()
                        .then(if (focusRequester != null) Modifier.focusRequester(focusRequester) else Modifier),
                )
            }
            if (isPassword && onTogglePassword != null) {
                MorphEyeButton(
                    isHidden = !showPassword,
                    onTap = onTogglePassword,
                    tint = Color(0xFFE6DEFB),
                    size = 18.dp,
                )
            }
        }
        HorizontalDivider(
            thickness = 1.dp,
            color = if (errorText != null) Color(0xFFFFB3C0) else Color.White.copy(alpha = 0.35f),
        )
        errorText?.let {
            Spacer(modifier = Modifier.height(4.dp))
            Text(text = it, fontSize = 12.sp, color = Color(0xFFFFB3C0))
        }
    }
}

@Composable
private fun LoginFooterAction(
    icon: ImageVector,
    label: String,
    motion: ServiceIconMotion,
    gleamDelayMs: Int,
    onClick: () -> Unit,
) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .softPressScale(pressedScale = 0.95f)
            .clip(RoundedCornerShape(12.dp))
            .clickable(onClick = onClick)
            .padding(start = 4.dp, top = 6.dp, end = 4.dp, bottom = 2.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        AnimatedServiceIcon(
            motion = motion,
            entranceGleam = true,
            entranceGleamDelayMs = gleamDelayMs,
        ) {
            Icon(icon, contentDescription = label, tint = Color.White, modifier = Modifier.size(28.dp))
        }
        Text(
            text = label,
            fontFamily = BeVietnamProFontFamily,
            fontSize = 12.5.sp,
            fontWeight = FontWeight.Medium,
            color = Color.White,
            textAlign = TextAlign.Center,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}
