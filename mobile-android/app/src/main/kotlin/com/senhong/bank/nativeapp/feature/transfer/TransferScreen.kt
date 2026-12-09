package com.senhong.bank.nativeapp.feature.transfer

import android.content.ClipboardManager
import android.graphics.Bitmap
import android.net.Uri
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Bookmark
import androidx.compose.material.icons.rounded.CameraAlt
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Coffee
import androidx.compose.material.icons.rounded.ContentPaste
import androidx.compose.material.icons.rounded.Description
import androidx.compose.material.icons.rounded.Edit
import androidx.compose.material.icons.rounded.Error
import androidx.compose.material.icons.rounded.EventRepeat
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.HowToReg
import androidx.compose.material.icons.rounded.Image
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.Mail
import androidx.compose.material.icons.rounded.NotificationsNone
import androidx.compose.material.icons.rounded.Payments
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.Phone
import androidx.compose.material.icons.rounded.QrCodeScanner
import androidx.compose.material.icons.rounded.Redeem
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Security
import androidx.compose.material.icons.rounded.Speed
import androidx.compose.material.icons.rounded.Store
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material.icons.rounded.Warning
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Checkbox
import androidx.compose.material3.CheckboxDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.material3.pulltorefresh.PullToRefreshDefaults
import androidx.compose.material3.pulltorefresh.rememberPullToRefreshState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.google.mlkit.vision.barcode.BarcodeScanning
import com.google.mlkit.vision.common.InputImage
import com.senhong.bank.core.data.repository.BeneficiaryItem
import com.senhong.bank.core.data.repository.WalletRepository
import com.senhong.bank.core.designsystem.components.AppMotionTokens
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.components.SenInnerTopBar
import com.senhong.bank.core.designsystem.components.softPressScale
import com.senhong.bank.core.designsystem.kits.SenAssetImage
import com.senhong.bank.core.designsystem.theme.BeVietnamProFontFamily
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.MoneyFormatter
import java.math.BigDecimal

private data class TransferModeSpec(
    val id: String,
    val label: String,
    val asset: String,
)

private val TRANSFER_MODES = listOf(
    TransferModeSpec("account", "Số\ntài khoản", "icons/mode_account.png"),
    TransferModeSpec("phone", "Số\nđiện thoại", "icons/mode_phone.png"),
    TransferModeSpec("card", "Số thẻ", "icons/mode_card.png"),
    TransferModeSpec("template", "Mẫu\nchuyển", "icons/mode_template.png"),
    TransferModeSpec("intl", "Thẻ &\nquốc tế", "icons/mode_international.png"),
)

private data class GreetingCardSpec(
    val title: String,
    val icon: ImageVector,
    val defaultNote: String,
)

private val GREETING_CARDS = listOf(
    GreetingCardSpec("Mặc định", Icons.Rounded.Payments, "Chuyen tien"),
    GreetingCardSpec("Sinh Nhật", Icons.Rounded.Redeem, "Chuc mung sinh nhat! Tuoi moi van su nhu y"),
    GreetingCardSpec("Cảm Ơn", Icons.Rounded.Favorite, "Cam on ban rat nhieu vi da giup do"),
    GreetingCardSpec("Cafe / Ăn Trưa", Icons.Rounded.Coffee, "Gui tien cafe an trua hom nay nhe"),
    GreetingCardSpec("Khai Trương", Icons.Rounded.Store, "Chuc mung khai truong hong phat tai loc"),
    GreetingCardSpec("Tiền Nhà / Trọ", Icons.Rounded.Home, "Gui tien thue nha thang nay"),
)

private fun resolveBankLogoAsset(bank: String): String? {
    val b = bank.uppercase()
    return when {
        b.contains("MB") -> "icons/bank_mb.png"
        b.contains("VCB") || b.contains("VIETCOM") -> "icons/bank_vcb.png"
        b.contains("TCB") || b.contains("TECHCOM") -> "icons/bank_tcb.png"
        b.contains("AGRI") -> "icons/bank_agri.png"
        b.contains("VTL") || b.contains("VIETTEL") -> "icons/wallet_viettel.png"
        b.contains("ZALO") -> "icons/wallet_zalopay.png"
        b.contains("MOMO") -> "icons/wallet_momo.png"
        else -> null
    }
}

@Immutable
data class TransferWalletConfig(
    val availableBalance: BigDecimal = BigDecimal.ZERO,
    val dailyLimit: BigDecimal = BigDecimal("50000000"),
    val dailySpent: BigDecimal = BigDecimal.ZERO,
    val sourceAccountNumber: String = "",
    val myPhoneNumber: String = "",
)

@Immutable
data class TransferActions(
    val onInitTransferFlow: () -> Unit = {},
    val onSelectMode: (Int) -> Unit = {},
    val onQueryChange: (String) -> Unit,
    val onLookupRecipient: () -> Unit,
    val onApplyParsedTransfer: (ParsedTransferInfo) -> Unit = {},
    val onSelectBeneficiary: (BeneficiaryItem) -> Unit = {},
    val onContinueToAmount: () -> Unit,
    val onAmountChange: (String) -> Unit,
    val onNoteChange: (String) -> Unit,
    val onSelectGreetingCard: (Int, String) -> Unit = { _, _ -> },
    val onSetSaveBeneficiary: (Boolean) -> Unit = {},
    val onAliasChange: (String) -> Unit = {},
    val onProceedToConfirm: () -> Unit,
    val onProceedToPin: () -> Unit,
    val onDismissPinSheet: () -> Unit = {},
    val onPinDigit: (Char) -> Unit,
    val onPinBackspace: () -> Unit,
    val onBiometricPressed: () -> Unit = {},
    val onDismissLockedDialog: () -> Unit = {},
    val onSaveTemplateFromResult: suspend () -> Result<Unit> = { Result.success(Unit) },
    val onScheduleRecurring: suspend (String, String, String) -> Result<Unit> = { _, _, _ -> Result.success(Unit) },
    val onRefreshWalletAfterTransfer: () -> Unit = {},
    val onStartNewTransfer: () -> Unit = {},
    val onBack: () -> Unit,
    val onDone: () -> Unit,
)

@Immutable
data class TransferRoutes(
    val onOpenScanQr: () -> Unit = {},
    val onOpenBeneficiaries: () -> Unit = {},
    val onOpenNotifications: () -> Unit = {},
    val onOpenInternational: () -> Unit = {},
    val onOpenDeposit: () -> Unit = {},
    val onOpenForgotPin: () -> Unit = {},
    val onOpenSecurity: () -> Unit = {},
    val onOpenHelpCenter: () -> Unit = {},
    val onOpenHistory: () -> Unit = {},
    val onOpenScheduledTransfers: () -> Unit = {},
)

/**
 * Luồng Chuyển tiền P2P đối chiếu 1-1 với Flutter (`choose_recipient_screen.dart`,
 * `enter_amount_screen.dart`, `confirm_transfer_screen.dart`, `pin_auth_bottom_sheet.dart`,
 * `transfer_result_screen.dart`).
 */
@OptIn(ExperimentalLayoutApi::class, ExperimentalMaterial3Api::class)
@Composable
fun TransferScreen(
    state: TransferUiState,
    walletConfig: TransferWalletConfig = TransferWalletConfig(),
    actions: TransferActions,
    routes: TransferRoutes = TransferRoutes(),
    walletRepository: WalletRepository? = null,
    walletId: String = "",
) {
    val availableBalance = walletConfig.availableBalance
    val dailyLimit = walletConfig.dailyLimit
    val dailySpent = walletConfig.dailySpent
    val sourceAccountNumber = walletConfig.sourceAccountNumber
    val myPhoneNumber = walletConfig.myPhoneNumber

    val onInitTransferFlow = actions.onInitTransferFlow
    val onSelectMode = actions.onSelectMode
    val onQueryChange = actions.onQueryChange
    val onLookupRecipient = actions.onLookupRecipient
    val onApplyParsedTransfer = actions.onApplyParsedTransfer
    val onSelectBeneficiary = actions.onSelectBeneficiary
    val onContinueToAmount = actions.onContinueToAmount
    val onAmountChange = actions.onAmountChange
    val onNoteChange = actions.onNoteChange
    val onSelectGreetingCard = actions.onSelectGreetingCard
    val onSetSaveBeneficiary = actions.onSetSaveBeneficiary
    val onAliasChange = actions.onAliasChange
    val onProceedToConfirm = actions.onProceedToConfirm
    val onProceedToPin = actions.onProceedToPin
    val onDismissPinSheet = actions.onDismissPinSheet
    val onPinDigit = actions.onPinDigit
    val onPinBackspace = actions.onPinBackspace
    val onBiometricPressed = actions.onBiometricPressed
    val onDismissLockedDialog = actions.onDismissLockedDialog
    val onSaveTemplateFromResult = actions.onSaveTemplateFromResult
    val onScheduleRecurring = actions.onScheduleRecurring
    val onRefreshWalletAfterTransfer = actions.onRefreshWalletAfterTransfer
    val onStartNewTransfer = actions.onStartNewTransfer
    val onBack = actions.onBack
    val onDone = actions.onDone

    val onOpenScanQr = routes.onOpenScanQr
    val onOpenBeneficiaries = routes.onOpenBeneficiaries
    val onOpenNotifications = routes.onOpenNotifications
    val onOpenInternational = routes.onOpenInternational
    val onOpenDeposit = routes.onOpenDeposit
    val onOpenForgotPin = routes.onOpenForgotPin
    val onOpenSecurity = routes.onOpenSecurity
    val onOpenHelpCenter = routes.onOpenHelpCenter
    val onOpenHistory = routes.onOpenHistory
    val onOpenScheduledTransfers = routes.onOpenScheduledTransfers

    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val haptics = LocalHapticFeedback.current
    val focusManager = LocalFocusManager.current

    LaunchedEffect(myPhoneNumber) {
        onInitTransferFlow()
    }

    // Barcode scanner cho "Chụp ảnh" & "Tải ảnh" từ SenAI Card (khớp _scanFromImage Flutter)
    val scanner = remember { BarcodeScanning.getClient() }
    fun decodeQrFromInputImage(image: InputImage) {
        scanner.process(image)
            .addOnSuccessListener { barcodes ->
                val raw = barcodes.firstNotNullOfOrNull { it.rawValue?.trim()?.takeIf(String::isNotEmpty) }
                if (raw != null) {
                    val parsed = SmartTransferParser.parse(raw)
                    onApplyParsedTransfer(parsed)
                } else {
                    Toast.makeText(context, "Không tìm thấy mã QR trong ảnh được chọn", Toast.LENGTH_SHORT).show()
                }
            }
            .addOnFailureListener {
                Toast.makeText(context, "Không thể đọc ảnh QR đã chọn", Toast.LENGTH_SHORT).show()
            }
    }

    val galleryLauncher = rememberLauncherForActivityResult(ActivityResultContracts.GetContent()) { uri: Uri? ->
        if (uri != null) {
            runCatching { InputImage.fromFilePath(context, uri) }
                .onSuccess { decodeQrFromInputImage(it) }
                .onFailure { Toast.makeText(context, "Lỗi mở ảnh từ thư viện", Toast.LENGTH_SHORT).show() }
        }
    }
    val cameraLauncher = rememberLauncherForActivityResult(ActivityResultContracts.TakePicturePreview()) { bitmap: Bitmap? ->
        if (bitmap != null) {
            decodeQrFromInputImage(InputImage.fromBitmap(bitmap, 0))
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .imePadding(),
    ) {
        when (state.step) {
            TransferStep.RECIPIENT -> {
                // Top Bar khớp choose_recipient_screen.dart
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .statusBarsPadding()
                        .padding(horizontal = 16.dp, vertical = 8.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Box(
                        modifier = Modifier
                            .size(44.dp)
                            .softPressScale(pressedScale = 0.92f)
                            .clip(CircleShape)
                            .background(if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.85f))
                            .border(0.8.dp, Color.White.copy(alpha = 0.8f), CircleShape)
                            .clickable(onClick = onBack),
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(
                            imageVector = Icons.AutoMirrored.Rounded.ArrowBack,
                            contentDescription = "Quay lại",
                            tint = tokens.brandPrimaryText,
                            modifier = Modifier.size(20.dp),
                        )
                    }

                    Row(horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.CenterVertically) {
                        IconButton(onClick = onOpenScheduledTransfers) {
                            Icon(
                                Icons.Rounded.EventRepeat,
                                contentDescription = "Chuyển tiền định kỳ",
                                tint = tokens.brandPrimaryText,
                                modifier = Modifier.size(22.dp),
                            )
                        }
                        IconButton(onClick = onOpenNotifications) {
                            Icon(
                                Icons.Rounded.NotificationsNone,
                                contentDescription = "Thông báo",
                                tint = tokens.brandPrimaryText,
                                modifier = Modifier.size(22.dp),
                            )
                        }
                        IconButton(onClick = onDone) {
                            Icon(
                                Icons.Rounded.Home,
                                contentDescription = "Trang chủ",
                                tint = tokens.brandPrimaryText,
                                modifier = Modifier.size(22.dp),
                            )
                        }
                    }
                }

                val pullState = rememberPullToRefreshState()
                PullToRefreshBox(
                    isRefreshing = state.isLoadingBeneficiaries,
                    onRefresh = onInitTransferFlow,
                    state = pullState,
                    indicator = {
                        PullToRefreshDefaults.Indicator(
                            state = pullState,
                            isRefreshing = state.isLoadingBeneficiaries,
                            color = tokens.brandPrimary,
                            modifier = Modifier.align(Alignment.TopCenter),
                        )
                    },
                    modifier = Modifier.weight(1f),
                ) {
                    Column(
                        modifier = Modifier
                            .fillMaxSize()
                            .verticalScroll(rememberScrollState())
                            .navigationBarsPadding()
                            .padding(start = 16.dp, top = 4.dp, end = 16.dp, bottom = 32.dp),
                    ) {
                        Text(
                            text = "Siêu chuyển tiền",
                            fontFamily = BeVietnamProFontFamily,
                            fontSize = 24.sp,
                            fontWeight = FontWeight.ExtraBold,
                            color = tokens.brandPrimaryText,
                            letterSpacing = (-0.3).sp,
                        )
                        Spacer(modifier = Modifier.height(18.dp))

                        // 5 Mode Tiles
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                        ) {
                            TRANSFER_MODES.forEachIndexed { idx, mode ->
                                val isSelected = idx == state.serviceModeIndex
                                Column(
                                    modifier = Modifier
                                        .weight(1f)
                                        .padding(horizontal = 2.dp)
                                        .softPressScale(pressedScale = 0.94f)
                                        .clip(RoundedCornerShape(18.dp))
                                        .clickable {
                                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                            onSelectMode(idx)
                                            when (mode.id) {
                                                "template" -> onOpenBeneficiaries()
                                                "intl" -> onOpenInternational()
                                            }
                                        },
                                    horizontalAlignment = Alignment.CenterHorizontally,
                                ) {
                                    Box(
                                        modifier = Modifier
                                            .size(56.dp)
                                            .then(
                                                if (isSelected) {
                                                    Modifier.shadow(
                                                        elevation = 8.dp,
                                                        shape = RoundedCornerShape(18.dp),
                                                        ambientColor = tokens.brandPrimary.copy(alpha = 0.16f),
                                                        spotColor = tokens.brandPrimary.copy(alpha = 0.16f),
                                                    )
                                                } else {
                                                    Modifier
                                                },
                                            )
                                            .clip(RoundedCornerShape(18.dp))
                                            .background(if (tokens.isDark) tokens.surfaceGlass else Color(0x70FBFBFF))
                                            .border(
                                                width = if (isSelected) 1.dp else 0.8.dp,
                                                color = if (isSelected) Color.White.copy(alpha = 0.90f) else Color.White.copy(alpha = 0.72f),
                                                shape = RoundedCornerShape(18.dp),
                                            )
                                            .padding(12.dp),
                                        contentAlignment = Alignment.Center,
                                    ) {
                                        AsyncImage(
                                            model = "file:///android_asset/senhong/${mode.asset}",
                                            contentDescription = mode.label,
                                            contentScale = ContentScale.Fit,
                                            colorFilter = ColorFilter.tint(
                                                if (isSelected) tokens.brandPrimary else tokens.brandPrimaryText,
                                            ),
                                            modifier = Modifier.fillMaxSize(),
                                        )
                                    }
                                    Spacer(modifier = Modifier.height(7.dp))
                                    Text(
                                        text = mode.label,
                                        textAlign = TextAlign.Center,
                                        maxLines = 2,
                                        lineHeight = 13.sp,
                                        fontSize = 10.5.sp,
                                        fontWeight = if (isSelected) FontWeight.Bold else FontWeight.Medium,
                                        color = if (isSelected) tokens.brandPrimaryText else tokens.textPrimary,
                                    )
                                }
                            }
                        }

                        Spacer(modifier = Modifier.height(18.dp))

                        // SenAI Smart Transfer Card (4-color gradient border matching choose_recipient_screen.dart)
                        val aiBorderBrush = remember(tokens.brandPrimary) {
                            Brush.linearGradient(
                                colors = listOf(
                                    Color(0xFF00E5FF),
                                    Color(0xFF00E676),
                                    Color(0xFF2979FF),
                                    tokens.brandPrimary,
                                ),
                            )
                        }
                        val aiBadgeBrush = remember(tokens.buttonGradientStart, tokens.buttonGradientEnd) {
                            Brush.horizontalGradient(listOf(tokens.buttonGradientStart, tokens.buttonGradientEnd))
                        }
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(18.dp))
                                .background(if (tokens.isDark) tokens.surfaceGlass else Color(0x88FBFBFF))
                                .border(
                                    width = 1.4.dp,
                                    brush = aiBorderBrush,
                                    shape = RoundedCornerShape(18.dp),
                                ),
                        ) {
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(start = 14.dp, top = 12.dp, end = 14.dp),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Row(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(8.dp))
                                        .background(aiBadgeBrush)
                                        .padding(horizontal = 9.dp, vertical = 4.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Icon(
                                        imageVector = Icons.Rounded.AutoAwesome,
                                        contentDescription = null,
                                        tint = tokens.buttonPrimaryFg,
                                        modifier = Modifier.size(12.dp),
                                    )
                                    Spacer(modifier = Modifier.width(4.dp))
                                    Text(
                                        text = "SenAI",
                                        color = tokens.buttonPrimaryFg,
                                        fontSize = 11.sp,
                                        fontWeight = FontWeight.ExtraBold,
                                    )
                                }

                                Box(
                                    modifier = Modifier
                                        .size(36.dp)
                                        .clip(RoundedCornerShape(11.dp))
                                        .background(Color.White.copy(alpha = if (tokens.isDark) 0.14f else 0.45f))
                                        .border(0.8.dp, Color.White.copy(alpha = 0.65f), RoundedCornerShape(11.dp))
                                        .clickable(onClick = onOpenScanQr),
                                    contentAlignment = Alignment.Center,
                                ) {
                                    Icon(
                                        imageVector = Icons.Rounded.QrCodeScanner,
                                        contentDescription = "Quét mã VietQR",
                                        tint = tokens.brandPrimaryText,
                                        modifier = Modifier.size(20.dp),
                                    )
                                }
                            }

                            Box(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(horizontal = 14.dp, vertical = 8.dp),
                            ) {
                                val hint = when (state.serviceModeIndex) {
                                    0 -> "Nhập, dán thông tin chuyển tiền"
                                    1 -> "Nhập số điện thoại ví Sen Hồng"
                                    2 -> "Nhập số thẻ ngân hàng (16-19 số)"
                                    else -> "Nhập, dán thông tin chuyển tiền"
                                }
                                if (state.recipientQuery.isEmpty()) {
                                    Text(
                                        text = hint,
                                        color = tokens.textPrimary.copy(alpha = 0.65f),
                                        fontSize = 13.5.sp,
                                        fontWeight = FontWeight.Medium,
                                    )
                                }
                                BasicTextField(
                                    value = state.recipientQuery,
                                    onValueChange = onQueryChange,
                                    singleLine = true,
                                    keyboardOptions = KeyboardOptions(
                                        keyboardType = when (state.serviceModeIndex) {
                                            0, 2 -> KeyboardType.Number
                                            1 -> KeyboardType.Phone
                                            else -> KeyboardType.Text
                                        },
                                        imeAction = ImeAction.Search,
                                    ),
                                    keyboardActions = KeyboardActions(
                                        onSearch = {
                                            focusManager.clearFocus()
                                            onContinueToAmount()
                                        },
                                    ),
                                    textStyle = TextStyle(
                                        fontFamily = BeVietnamProFontFamily,
                                        fontSize = 14.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = tokens.brandPrimaryText,
                                    ),
                                    cursorBrush = SolidColor(tokens.brandPrimary),
                                    modifier = Modifier.fillMaxWidth(),
                                )
                            }

                            HorizontalDivider(color = Color.White.copy(alpha = 0.35f), thickness = 1.dp)

                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(vertical = 7.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                SenAiBottomAction(
                                    icon = Icons.Rounded.CameraAlt,
                                    label = "Chụp ảnh",
                                    tint = tokens.brandPrimaryText,
                                    modifier = Modifier.weight(1f),
                                    onClick = { cameraLauncher.launch(null) },
                                )
                                Box(modifier = Modifier.height(16.dp).width(1.dp).background(Color(0xFFE2E8F0)))
                                SenAiBottomAction(
                                    icon = Icons.Rounded.Image,
                                    label = "Tải ảnh",
                                    tint = tokens.brandPrimaryText,
                                    modifier = Modifier.weight(1f),
                                    onClick = { galleryLauncher.launch("image/*") },
                                )
                                Box(modifier = Modifier.height(16.dp).width(1.dp).background(Color(0xFFE2E8F0)))
                                SenAiBottomAction(
                                    icon = Icons.Rounded.ContentPaste,
                                    label = "Dán",
                                    tint = tokens.brandPrimaryText,
                                    modifier = Modifier.weight(1f),
                                    onClick = {
                                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                        val cm = context.getSystemService(ClipboardManager::class.java)
                                        val pasted = cm?.primaryClip?.getItemAt(0)?.coerceToText(context)?.toString().orEmpty().trim()
                                        if (pasted.isEmpty()) {
                                            Toast.makeText(context, "Bộ nhớ tạm đang trống", Toast.LENGTH_SHORT).show()
                                        } else {
                                            val parsed = SmartTransferParser.parse(pasted)
                                            if (parsed.hasTransferInfo) {
                                                onApplyParsedTransfer(parsed)
                                            } else {
                                                onQueryChange(pasted)
                                                onLookupRecipient()
                                            }
                                        }
                                    },
                                )
                            }
                        }

                        Spacer(modifier = Modifier.height(14.dp))

                        // Realtime Lookup Slot (Loading / Verified / Error)
                        if (state.isLookingUp) {
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(tokens.buttonSecondaryBg)
                                    .padding(horizontal = 14.dp, vertical = 8.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                CircularProgressIndicator(
                                    modifier = Modifier.size(14.dp),
                                    strokeWidth = 2.dp,
                                    color = tokens.brandPrimaryText,
                                )
                                Spacer(modifier = Modifier.width(10.dp))
                                Text(
                                    text = "SenAI đang tự động nhận diện tên chủ tài khoản...",
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = tokens.brandPrimaryText,
                                )
                            }
                            Spacer(modifier = Modifier.height(14.dp))
                        } else if (state.recipient != null) {
                            val rec = state.recipient
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(14.dp))
                                    .background(Color(0x1410B981))
                                    .border(1.2.dp, Color(0x4D10B981), RoundedCornerShape(14.dp))
                                    .padding(14.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Box(
                                    modifier = Modifier
                                        .size(44.dp)
                                        .clip(RoundedCornerShape(14.dp))
                                        .background(Color(0x2610B981)),
                                    contentAlignment = Alignment.Center,
                                ) {
                                    Icon(
                                        imageVector = Icons.Rounded.VerifiedUser,
                                        contentDescription = null,
                                        tint = Color(0xFF047857),
                                        modifier = Modifier.size(24.dp),
                                    )
                                }
                                Spacer(modifier = Modifier.width(12.dp))
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(
                                        text = rec.fullName.uppercase(),
                                        fontSize = 14.sp,
                                        fontWeight = FontWeight.Bold,
                                        color = Color(0xFF047857),
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                    )
                                    Spacer(modifier = Modifier.height(2.dp))
                                    Text(
                                        text = "SĐT/STK: ${rec.phoneNumber?.takeIf { it.isNotBlank() } ?: state.recipientQuery} • Ví Sen Hồng",
                                        fontSize = 11.5.sp,
                                        color = tokens.textSecondary,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                    )
                                }
                                Spacer(modifier = Modifier.width(8.dp))
                                Box(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(14.dp))
                                        .background(tokens.buttonPrimaryBg)
                                        .clickable(onClick = onContinueToAmount)
                                        .padding(horizontal = 14.dp, vertical = 9.dp),
                                ) {
                                    Text(
                                        text = "Chuyển ngay",
                                        color = tokens.buttonPrimaryFg,
                                        fontSize = 12.sp,
                                        fontWeight = FontWeight.Bold,
                                    )
                                }
                            }
                            Spacer(modifier = Modifier.height(14.dp))
                        } else if (!state.lookupError.isNullOrBlank()) {
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(Color(0x14EF4444))
                                    .border(1.dp, Color(0x40EF4444), RoundedCornerShape(10.dp))
                                    .padding(horizontal = 14.dp, vertical = 10.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Icon(
                                    imageVector = Icons.Rounded.Error,
                                    contentDescription = null,
                                    tint = Color(0xFFB91C1C),
                                    modifier = Modifier.size(16.dp),
                                )
                                Spacer(modifier = Modifier.width(8.dp))
                                Text(
                                    text = state.lookupError,
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.Medium,
                                    color = Color(0xFFB91C1C),
                                    modifier = Modifier.weight(1f),
                                )
                            }
                            Spacer(modifier = Modifier.height(14.dp))
                        }

                        // 2 Split Shortcut Cards (Gần đây & Ví điện tử & đối tác)
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(12.dp),
                        ) {
                            SplitShortcutCard(
                                title = "Gần đây",
                                badgeIcons = listOf("icons/bank_tcb.png", "icons/bank_agri.png"),
                                overflowCount = "+8",
                                modifier = Modifier.weight(1f),
                                onClick = {
                                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                    onOpenBeneficiaries()
                                },
                            )
                            SplitShortcutCard(
                                title = "Ví điện tử & đối tác",
                                badgeIcons = listOf("icons/wallet_viettel.png", "icons/wallet_zalopay.png", "icons/wallet_momo.png"),
                                overflowCount = "+3",
                                modifier = Modifier.weight(1f),
                                onClick = {
                                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                    Toast.makeText(
                                        context,
                                        "Chuyển tiền liên ví điện tử & đối tác sẵn sàng 24/7",
                                        Toast.LENGTH_SHORT,
                                    ).show()
                                },
                            )
                        }

                        Spacer(modifier = Modifier.height(22.dp))

                        // Money Chat Header
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text(
                                text = "Money Chat",
                                fontFamily = BeVietnamProFontFamily,
                                fontSize = 18.sp,
                                fontWeight = FontWeight.ExtraBold,
                                color = tokens.brandPrimaryText,
                            )
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                IconButton(onClick = onOpenBeneficiaries) {
                                    Icon(
                                        imageVector = Icons.Rounded.Search,
                                        contentDescription = "Tìm kiếm danh bạ",
                                        tint = tokens.brandPrimaryText,
                                        modifier = Modifier.size(20.dp),
                                    )
                                }
                                Row(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(18.dp))
                                        .background(tokens.buttonPrimaryBg)
                                        .clickable(onClick = onOpenBeneficiaries)
                                        .padding(horizontal = 14.dp, vertical = 7.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Text(
                                        text = "+ Chat mới",
                                        color = tokens.buttonPrimaryFg,
                                        fontSize = 12.sp,
                                        fontWeight = FontWeight.Bold,
                                    )
                                }
                            }
                        }

                        Spacer(modifier = Modifier.height(10.dp))

                        // Money Chat Real Beneficiaries List
                        if (state.beneficiaries.isEmpty()) {
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(16.dp))
                                    .background(if (tokens.isDark) tokens.surfaceGlass else Color(0x88FBFBFF))
                                    .border(0.85.dp, Color.White.copy(alpha = 0.80f), RoundedCornerShape(16.dp))
                                    .padding(horizontal = 16.dp, vertical = 18.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Icon(
                                    imageVector = Icons.Rounded.Person,
                                    contentDescription = null,
                                    tint = tokens.textSecondary,
                                    modifier = Modifier.size(22.dp),
                                )
                                Spacer(modifier = Modifier.width(10.dp))
                                Text(
                                    text = if (state.isLoadingBeneficiaries) {
                                        "Đang tải danh bạ người nhận..."
                                    } else {
                                        "Chưa có người nhận gần đây"
                                    },
                                    fontSize = 13.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = tokens.textSecondary,
                                )
                            }
                        } else {
                            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                state.beneficiaries.take(8).forEach { contact ->
                                    val logo = resolveBankLogoAsset(contact.bankCode)
                                    Row(
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .clip(RoundedCornerShape(16.dp))
                                            .background(if (tokens.isDark) tokens.surfaceGlass else Color(0x88FBFBFF))
                                            .border(0.85.dp, Color.White.copy(alpha = 0.80f), RoundedCornerShape(16.dp))
                                            .clickable {
                                                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                                onSelectBeneficiary(contact)
                                            }
                                            .padding(horizontal = 14.dp, vertical = 10.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                    ) {
                                        if (logo != null) {
                                            SenAssetImage(
                                                relativePath = logo,
                                                contentDescription = contact.bankCode,
                                                contentScale = ContentScale.Fit,
                                                modifier = Modifier
                                                    .size(44.dp)
                                                    .clip(RoundedCornerShape(14.dp)),
                                            )
                                        } else {
                                            Box(
                                                modifier = Modifier
                                                    .size(44.dp)
                                                    .clip(RoundedCornerShape(14.dp))
                                                    .background(Color.White)
                                                    .border(1.2.dp, tokens.brandPrimary.copy(alpha = 0.15f), RoundedCornerShape(14.dp)),
                                                contentAlignment = Alignment.Center,
                                            ) {
                                                Box(
                                                    modifier = Modifier
                                                        .size(26.dp)
                                                        .clip(RoundedCornerShape(8.dp))
                                                        .background(tokens.buttonPrimaryBg),
                                                    contentAlignment = Alignment.Center,
                                                ) {
                                                    Text(
                                                        text = contact.bankCode.take(3).uppercase(),
                                                        color = tokens.buttonPrimaryFg,
                                                        fontSize = 7.5.sp,
                                                        fontWeight = FontWeight.Black,
                                                    )
                                                }
                                            }
                                        }
                                        Spacer(modifier = Modifier.width(12.dp))
                                        Column(modifier = Modifier.weight(1f)) {
                                            Text(
                                                text = contact.name,
                                                fontSize = 13.5.sp,
                                                fontWeight = FontWeight.ExtraBold,
                                                color = tokens.brandPrimaryText,
                                                maxLines = 1,
                                                overflow = TextOverflow.Ellipsis,
                                            )
                                            Text(
                                                text = "${contact.accountNumber} | ${contact.bankCode}",
                                                style = MaterialTheme.typography.labelSmall.withTabularFigures(),
                                                color = tokens.textSecondary,
                                                maxLines = 1,
                                                overflow = TextOverflow.Ellipsis,
                                            )
                                        }
                                        Icon(
                                            imageVector = Icons.Rounded.ChevronRight,
                                            contentDescription = null,
                                            tint = tokens.textSecondary,
                                            modifier = Modifier.size(16.dp),
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }

            TransferStep.AMOUNT -> {
                val recipient = state.recipient
                val currentAmount = state.amountInput.toBigDecimalOrNull() ?: BigDecimal.ZERO
                val effectiveDailyLimit = if (dailyLimit > BigDecimal.ZERO) dailyLimit else BigDecimal("50000000")
                val remainingLimit = effectiveDailyLimit.subtract(dailySpent).coerceIn(BigDecimal.ZERO, effectiveDailyLimit)
                val isExceededBalance = currentAmount > availableBalance
                val isExceededLimit = currentAmount > remainingLimit
                val isEnabled = currentAmount >= BigDecimal("1000") && !isExceededBalance && !isExceededLimit && !state.isLoading

                SenInnerTopBar(title = "Nhập Số Tiền Chuyển", onBack = onBack)

                Column(
                    modifier = Modifier
                        .weight(1f)
                        .verticalScroll(rememberScrollState())
                        .navigationBarsPadding()
                        .padding(start = 20.dp, top = 10.dp, end = 20.dp, bottom = 32.dp),
                ) {
                    // 1. Recipient Badge Card
                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(18.dp)) {
                        Row(
                            modifier = Modifier.fillMaxWidth().padding(16.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(44.dp)
                                    .clip(CircleShape)
                                    .background(tokens.buttonSecondaryBg)
                                    .border(1.dp, tokens.brandPrimary.copy(alpha = 0.30f), CircleShape),
                                contentAlignment = Alignment.Center,
                            ) {
                                Icon(
                                    imageVector = Icons.Rounded.HowToReg,
                                    contentDescription = null,
                                    tint = tokens.brandPrimaryText,
                                    modifier = Modifier.size(20.dp),
                                )
                            }
                            Spacer(modifier = Modifier.width(14.dp))
                            Column(modifier = Modifier.weight(1f)) {
                                Text(
                                    text = (recipient?.fullName ?: state.recipientQuery).uppercase(),
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                    fontWeight = FontWeight.Bold,
                                    fontSize = 15.sp,
                                    color = tokens.textPrimary,
                                )
                                Spacer(modifier = Modifier.height(3.dp))
                                val phoneLabel = recipient?.phoneNumber?.takeIf { it.isNotBlank() } ?: state.recipientQuery
                                Text(
                                    text = if (phoneLabel.isNotBlank()) "SĐT: $phoneLabel • Ví Sen Hồng" else "Ví Sen Hồng • Đã xác thực CCCD eKYC",
                                    fontSize = 12.sp,
                                    color = tokens.textSecondary,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                )
                            }
                            Spacer(modifier = Modifier.width(8.dp))
                            Row(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(Color(0xFFD1FAE5))
                                    .border(0.8.dp, Color(0xFF34D399), RoundedCornerShape(10.dp))
                                    .padding(horizontal = 9.dp, vertical = 4.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Icon(Icons.Rounded.VerifiedUser, contentDescription = null, tint = Color(0xFF047857), modifier = Modifier.size(12.dp))
                                Spacer(modifier = Modifier.width(4.dp))
                                Text("ĐÃ XÁC THỰC", color = Color(0xFF047857), fontSize = 10.sp, fontWeight = FontWeight.Bold)
                            }
                        }
                    }

                    Spacer(modifier = Modifier.height(18.dp))

                    // 2. Amount Input Card (matching enter_amount_screen.dart)
                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(20.dp)) {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(vertical = 22.dp, horizontal = 18.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                        ) {
                            Text(
                                text = "Số tiền giao dịch",
                                color = tokens.textSecondary,
                                fontSize = 13.sp,
                            )
                            Spacer(modifier = Modifier.height(8.dp))

                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.Center,
                            ) {
                                Box(
                                    modifier = Modifier.width(IntrinsicSize.Min),
                                    contentAlignment = Alignment.Center,
                                ) {
                                    if (state.amountInput.isEmpty()) {
                                        Text(
                                            text = "0",
                                            fontSize = 34.sp,
                                            fontWeight = FontWeight.Black,
                                            color = tokens.textSecondary.copy(alpha = 0.55f),
                                        )
                                    }
                                    BasicTextField(
                                        value = state.amountInput,
                                        onValueChange = onAmountChange,
                                        singleLine = true,
                                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                                        textStyle = TextStyle(
                                            fontFamily = BeVietnamProFontFamily,
                                            fontSize = 34.sp,
                                            fontWeight = FontWeight.Black,
                                            color = tokens.textPrimary,
                                            textAlign = TextAlign.Center,
                                        ).withTabularFigures(),
                                        cursorBrush = SolidColor(tokens.brandPrimary),
                                    )
                                }
                                Text(
                                    text = " đ",
                                    fontSize = 20.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = tokens.textSecondary,
                                )
                                if (currentAmount > BigDecimal.ZERO) {
                                    Spacer(modifier = Modifier.width(8.dp))
                                    Box(
                                        modifier = Modifier
                                            .size(24.dp)
                                            .clip(CircleShape)
                                            .background(Color.Black.copy(alpha = 0.06f))
                                            .clickable {
                                                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                                onAmountChange("")
                                            },
                                        contentAlignment = Alignment.Center,
                                    ) {
                                        Icon(Icons.Rounded.Close, contentDescription = "Xóa số tiền", tint = tokens.textSecondary, modifier = Modifier.size(14.dp))
                                    }
                                }
                            }

                            if (currentAmount > BigDecimal.ZERO) {
                                Spacer(modifier = Modifier.height(4.dp))
                                Text(
                                    text = MoneyFormatter.formatVnd(currentAmount),
                                    style = TextStyle(
                                        fontFamily = BeVietnamProFontFamily,
                                        color = tokens.brandPrimaryText,
                                        fontWeight = FontWeight.Bold,
                                        fontSize = 14.sp,
                                    ).withTabularFigures(),
                                )
                                val words = toVietnameseWords(currentAmount)
                                if (words.isNotEmpty()) {
                                    Spacer(modifier = Modifier.height(4.dp))
                                    Text(
                                        text = "Bằng chữ: $words",
                                        textAlign = TextAlign.Center,
                                        fontStyle = FontStyle.Italic,
                                        color = tokens.textSecondary,
                                        fontSize = 12.sp,
                                    )
                                }
                            }

                            if (currentAmount >= BigDecimal("10000000")) {
                                Spacer(modifier = Modifier.height(12.dp))
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clip(RoundedCornerShape(10.dp))
                                        .background(tokens.buttonSecondaryBg)
                                        .border(0.8.dp, tokens.brandPrimary.copy(alpha = 0.30f), RoundedCornerShape(10.dp))
                                        .padding(horizontal = 12.dp, vertical = 8.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Icon(Icons.Rounded.VerifiedUser, contentDescription = null, tint = tokens.brandPrimaryText, modifier = Modifier.size(16.dp))
                                    Spacer(modifier = Modifier.width(8.dp))
                                    Text(
                                        text = "Theo QĐ 2345/QĐ-NHNN: Giao dịch từ 10.000.000 đ yêu cầu xác thực khuôn mặt sinh trắc học FaceID.",
                                        fontSize = 11.5.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = tokens.textPrimary,
                                        lineHeight = 15.sp,
                                    )
                                }
                            }

                            Spacer(modifier = Modifier.height(10.dp))
                            Row(
                                horizontalArrangement = Arrangement.Center,
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Text(
                                    text = "Số dư khả dụng: ${MoneyFormatter.formatVnd(availableBalance)}",
                                    style = MaterialTheme.typography.labelSmall.withTabularFigures().copy(fontSize = 12.sp),
                                    color = tokens.textSecondary,
                                )
                                if (isExceededBalance) {
                                    Spacer(modifier = Modifier.width(6.dp))
                                    Text(
                                        text = "Nạp thêm",
                                        color = tokens.brandPrimaryText,
                                        fontWeight = FontWeight.Bold,
                                        fontSize = 12.sp,
                                        modifier = Modifier.clickable(onClick = onOpenDeposit),
                                    )
                                }
                            }
                        }
                    }

                    // Inline warning banners for balance / daily limit
                    if (isExceededBalance) {
                        Spacer(modifier = Modifier.height(12.dp))
                        InlineAlertBanner(
                            title = "Số dư khả dụng không đủ",
                            message = "Số tiền chuyển (${MoneyFormatter.formatVnd(currentAmount)}) vượt quá số dư ví hiện có (${MoneyFormatter.formatVnd(availableBalance)}).",
                            isError = true,
                            actionLabel = "Nạp tiền",
                            onAction = onOpenDeposit,
                        )
                    } else if (isExceededLimit) {
                        Spacer(modifier = Modifier.height(12.dp))
                        InlineAlertBanner(
                            title = "Vượt hạn mức trong ngày",
                            message = "Hạn mức giao dịch còn lại hôm nay là ${MoneyFormatter.formatVnd(remainingLimit)}. Vui lòng điều chỉnh số tiền.",
                            isError = false,
                        )
                    }

                    Spacer(modifier = Modifier.height(16.dp))

                    // 3. Quick Amount Chips
                    FlowRow(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        listOf(
                            50_000L to "+50.000",
                            100_000L to "+100.000",
                            500_000L to "+500.000",
                            1_000_000L to "+1.000.000",
                            2_000_000L to "+2.000.000",
                        ).forEach { (delta, label) ->
                            QuickAmountChip(
                                label = label,
                                isPrimary = false,
                                onClick = {
                                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                    val next = (state.amountInput.toLongOrNull() ?: 0L) + delta
                                    onAmountChange(next.toString())
                                },
                            )
                        }
                        if (availableBalance > BigDecimal.ZERO) {
                            QuickAmountChip(
                                label = "Tất cả số dư",
                                isPrimary = true,
                                onClick = {
                                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                    onAmountChange(availableBalance.toLong().toString())
                                },
                            )
                        }
                    }

                    Spacer(modifier = Modifier.height(22.dp))

                    // 4. Greeting Card Theme Selector (E-Cards)
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Rounded.Mail, contentDescription = null, tint = tokens.brandPrimaryText, modifier = Modifier.size(16.dp))
                        Spacer(modifier = Modifier.width(6.dp))
                        Text(
                            text = "Thiệp Chúc Mừng Điện Tử (E-Cards)",
                            color = tokens.textPrimary,
                            fontWeight = FontWeight.Bold,
                            fontSize = 13.5.sp,
                        )
                    }
                    Spacer(modifier = Modifier.height(4.dp))
                    Text(
                        text = "Chọn mẫu thiệp để người nhận bất ngờ khi mở biên lai chuyển khoản",
                        color = tokens.textSecondary,
                        fontSize = 11.5.sp,
                    )
                    Spacer(modifier = Modifier.height(10.dp))

                    Row(
                        modifier = Modifier.horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        GREETING_CARDS.forEachIndexed { idx, card ->
                            val isSelected = state.selectedGreetingIndex == idx
                            val bg by animateColorAsState(
                                targetValue = if (isSelected) tokens.buttonSecondaryBg else if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.78f),
                                animationSpec = tween(180),
                                label = "ecard_bg_$idx",
                            )
                            Column(
                                modifier = Modifier
                                    .width(104.dp)
                                    .clip(RoundedCornerShape(14.dp))
                                    .background(bg)
                                    .border(
                                        width = if (isSelected) 1.4.dp else 0.8.dp,
                                        color = if (isSelected) tokens.brandPrimaryDark else tokens.surfaceHairlineBorder,
                                        shape = RoundedCornerShape(14.dp),
                                    )
                                    .clickable {
                                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                        onSelectGreetingCard(idx, card.defaultNote)
                                    }
                                    .padding(horizontal = 8.dp, vertical = 10.dp),
                                horizontalAlignment = Alignment.CenterHorizontally,
                                verticalArrangement = Arrangement.Center,
                            ) {
                                Box(
                                    modifier = Modifier
                                        .size(34.dp)
                                        .clip(RoundedCornerShape(10.dp))
                                        .background(
                                            if (isSelected) tokens.brandPrimaryText.copy(alpha = 0.10f)
                                            else if (tokens.isDark) Color(0xFF200A0C)
                                            else Color(0xFFF8FAFC),
                                        )
                                        .border(
                                            0.6.dp,
                                            if (isSelected) tokens.brandPrimary.copy(alpha = 0.35f) else tokens.surfaceHairlineBorder,
                                            RoundedCornerShape(10.dp),
                                        ),
                                    contentAlignment = Alignment.Center,
                                ) {
                                    Icon(
                                        imageVector = card.icon,
                                        contentDescription = null,
                                        tint = if (isSelected) tokens.brandPrimaryText else tokens.textSecondary,
                                        modifier = Modifier.size(17.dp),
                                    )
                                }
                                Spacer(modifier = Modifier.height(7.dp))
                                Text(
                                    text = card.title,
                                    textAlign = TextAlign.Center,
                                    maxLines = 2,
                                    overflow = TextOverflow.Ellipsis,
                                    color = if (isSelected) tokens.brandPrimaryText else tokens.textPrimary,
                                    fontSize = 11.5.sp,
                                    fontWeight = if (isSelected) FontWeight.Bold else FontWeight.Medium,
                                )
                            }
                        }
                    }

                    Spacer(modifier = Modifier.height(22.dp))

                    // 5. Daily Limit Progress Card
                    val progress = (dailySpent.toFloat() / effectiveDailyLimit.toFloat()).coerceIn(0f, 1f)
                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(18.dp)) {
                        Column(modifier = Modifier.padding(16.dp)) {
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.weight(1f)) {
                                    Icon(Icons.Rounded.Speed, contentDescription = null, tint = tokens.brandPrimaryText, modifier = Modifier.size(16.dp))
                                    Spacer(modifier = Modifier.width(8.dp))
                                    Text(
                                        text = "Hạn mức chuyển khoản hôm nay",
                                        color = tokens.textPrimary,
                                        fontWeight = FontWeight.SemiBold,
                                        fontSize = 12.5.sp,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                    )
                                }
                                Text(
                                    text = "${(progress * 100).toInt()}%",
                                    style = MaterialTheme.typography.labelSmall.withTabularFigures().copy(
                                        color = tokens.brandPrimaryText,
                                        fontWeight = FontWeight.Bold,
                                        fontSize = 12.sp,
                                    ),
                                )
                            }
                            Spacer(modifier = Modifier.height(10.dp))
                            LinearProgressIndicator(
                                progress = { progress },
                                color = if (progress >= 0.9f) Color(0xFFF59E0B) else tokens.brandPrimary,
                                trackColor = Color(0xFFE2E8F0),
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .height(5.dp)
                                    .clip(RoundedCornerShape(8.dp)),
                            )
                            Spacer(modifier = Modifier.height(10.dp))
                            Row(modifier = Modifier.fillMaxWidth()) {
                                Text(
                                    text = "Đã dùng: ${MoneyFormatter.formatVnd(dailySpent)}",
                                    style = MaterialTheme.typography.labelSmall.withTabularFigures().copy(fontSize = 12.sp),
                                    color = tokens.textSecondary,
                                    modifier = Modifier.weight(1f),
                                )
                                Text(
                                    text = "Còn lại: ${MoneyFormatter.formatVnd(remainingLimit)}",
                                    textAlign = TextAlign.End,
                                    style = MaterialTheme.typography.labelSmall.withTabularFigures().copy(
                                        fontSize = 12.sp,
                                        fontWeight = FontWeight.Bold,
                                        color = tokens.brandPrimaryText,
                                    ),
                                    modifier = Modifier.weight(1f),
                                )
                            }
                        }
                    }

                    Spacer(modifier = Modifier.height(22.dp))

                    // 6. Note & Save Beneficiary Switch + Alias
                    OutlinedTextField(
                        value = state.note,
                        onValueChange = onNoteChange,
                        label = { Text("Lời nhắn / Nội dung chuyển tiền") },
                        leadingIcon = { Icon(Icons.Rounded.Description, contentDescription = null, modifier = Modifier.size(18.dp)) },
                        singleLine = true,
                        shape = RoundedCornerShape(14.dp),
                        colors = OutlinedTextFieldDefaults.colors(
                            focusedContainerColor = if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.72f),
                            unfocusedContainerColor = if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.72f),
                            focusedBorderColor = tokens.brandPrimaryDark,
                        ),
                        modifier = Modifier.fillMaxWidth(),
                    )
                    Spacer(modifier = Modifier.height(14.dp))

                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(16.dp)) {
                        Column(modifier = Modifier.padding(horizontal = 14.dp, vertical = 10.dp)) {
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.weight(1f)) {
                                    Icon(Icons.Rounded.Bookmark, contentDescription = null, tint = tokens.brandPrimaryText, modifier = Modifier.size(18.dp))
                                    Spacer(modifier = Modifier.width(10.dp))
                                    Column {
                                        Text(
                                            text = "Lưu vào Danh bạ Thụ hưởng",
                                            color = tokens.textPrimary,
                                            fontWeight = FontWeight.SemiBold,
                                            fontSize = 13.sp,
                                        )
                                        Text(
                                            text = "Giúp chuyển nhanh 1-chạm cho các lần sau",
                                            color = tokens.textSecondary,
                                            fontSize = 11.sp,
                                        )
                                    }
                                }
                                Switch(
                                    checked = state.saveBeneficiary,
                                    onCheckedChange = onSetSaveBeneficiary,
                                    colors = SwitchDefaults.colors(
                                        checkedThumbColor = Color.White,
                                        checkedTrackColor = tokens.brandPrimaryDark,
                                    ),
                                )
                            }
                            if (state.saveBeneficiary) {
                                Spacer(modifier = Modifier.height(10.dp))
                                OutlinedTextField(
                                    value = state.beneficiaryAlias,
                                    onValueChange = onAliasChange,
                                    placeholder = { Text("Nhập biệt danh gợi nhớ (ví dụ: Bạn Thân, Chủ Trọ...)", fontSize = 12.sp) },
                                    singleLine = true,
                                    shape = RoundedCornerShape(10.dp),
                                    modifier = Modifier.fillMaxWidth(),
                                )
                            }
                        }
                    }

                    Spacer(modifier = Modifier.height(22.dp))

                    state.errorMessage?.let {
                        Text(it, color = tokens.financialDebit, fontSize = 13.sp)
                        Spacer(modifier = Modifier.height(10.dp))
                    }

                    // 7. Primary Submit CTA
                    val ctaLabel = when {
                        state.isLoading -> "Đang kiểm tra số dư ví..."
                        isExceededBalance -> "Số tiền vượt số dư khả dụng ví"
                        isExceededLimit -> "Vượt hạn mức chuyển tiền ngày"
                        else -> "Tiếp tục xác nhận giao dịch"
                    }
                    SenActionButton(
                        text = ctaLabel,
                        loading = state.isLoading,
                        enabled = isEnabled,
                        onClick = {
                            haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                            onProceedToConfirm()
                        },
                        modifier = Modifier.fillMaxWidth().height(52.dp),
                    )

                    Spacer(modifier = Modifier.height(18.dp))

                    // Guarantee Notice
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(14.dp))
                            .background(if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.72f))
                            .border(0.8.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(14.dp))
                            .padding(14.dp),
                        verticalAlignment = Alignment.Top,
                    ) {
                        Icon(Icons.Rounded.VerifiedUser, contentDescription = null, tint = Color(0xFF047857), modifier = Modifier.size(18.dp))
                        Spacer(modifier = Modifier.width(10.dp))
                        Column {
                            Text(
                                text = "Cam kết chuyển mạch NAPAS 24/7 & Bảo mật đa tầng",
                                fontWeight = FontWeight.Bold,
                                fontSize = 11.5.sp,
                                color = tokens.textPrimary,
                            )
                            Spacer(modifier = Modifier.height(3.dp))
                            Text(
                                text = "Giao dịch được mã hóa chuẩn PCI-DSS Level 1. Tiền về tài khoản người nhận trong 3 giây. Hoàn tiền tức thì 100% nếu có gián đoạn kết nối ngân hàng.",
                                fontSize = 10.5.sp,
                                color = tokens.textSecondary,
                                lineHeight = 14.sp,
                            )
                        }
                    }
                }
            }

            TransferStep.CONFIRM, TransferStep.CONFIRM_PIN -> {
                val amount = state.amountInput.toBigDecimalOrNull() ?: BigDecimal.ZERO
                val totalRequired = amount.add(state.estimatedFee)
                val insufficientBalance = totalRequired > availableBalance
                val recName = state.recipient?.fullName.orEmpty().ifBlank { state.recipientQuery }
                val recPhone = state.recipient?.phoneNumber?.takeIf { it.isNotBlank() } ?: state.recipientQuery

                SenInnerTopBar(title = "Xác Nhận Giao Dịch", onBack = if (state.isSubmitting) ({}) else onBack)

                Column(
                    modifier = Modifier
                        .weight(1f)
                        .verticalScroll(rememberScrollState())
                        .navigationBarsPadding()
                        .padding(start = 20.dp, top = 12.dp, end = 20.dp, bottom = 32.dp),
                ) {
                    Column(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalAlignment = Alignment.CenterHorizontally,
                    ) {
                        Text(
                            text = "Tổng tiền thanh toán",
                            color = tokens.textSecondary,
                            fontSize = 14.sp,
                        )
                        Spacer(modifier = Modifier.height(6.dp))
                        Text(
                            text = MoneyFormatter.formatVnd(amount),
                            style = TextStyle(
                                fontFamily = BeVietnamProFontFamily,
                                color = tokens.brandPrimaryText,
                                fontSize = 32.sp,
                                fontWeight = FontWeight.Bold,
                            ).withTabularFigures(),
                        )
                    }

                    Spacer(modifier = Modifier.height(18.dp))

                    if (insufficientBalance) {
                        InlineAlertBanner(
                            title = "Số dư khả dụng không đủ",
                            message = "Tổng số tiền cần thanh toán (${MoneyFormatter.formatVnd(totalRequired)}) vượt quá số dư ví hiện có (${MoneyFormatter.formatVnd(availableBalance)}). Vui lòng nạp thêm tiền để tiếp tục.",
                            isError = true,
                            actionLabel = "Nạp tiền ngay",
                            onAction = onOpenDeposit,
                        )
                        Spacer(modifier = Modifier.height(16.dp))
                    }

                    // Details Card
                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(20.dp)) {
                        Column(modifier = Modifier.padding(20.dp)) {
                            ConfirmInfoRow("Người nhận", recName.uppercase())
                            if (recPhone.isNotBlank()) {
                                HorizontalDivider(modifier = Modifier.padding(vertical = 10.dp), color = tokens.surfaceHairlineBorder)
                                ConfirmInfoRow("Số tài khoản / SĐT", recPhone)
                            }
                            HorizontalDivider(modifier = Modifier.padding(vertical = 10.dp), color = tokens.surfaceHairlineBorder)
                            ConfirmInfoRow("Phương thức", "Ví Sen Hồng (Nội bộ 24/7)")
                            HorizontalDivider(modifier = Modifier.padding(vertical = 10.dp), color = tokens.surfaceHairlineBorder)
                            ConfirmInfoRow(
                                label = "Phí giao dịch",
                                value = if (state.estimatedFee > BigDecimal.ZERO) {
                                    MoneyFormatter.formatVnd(state.estimatedFee)
                                } else {
                                    "0 đ (Miễn phí 100%)"
                                },
                                valueColor = Color(0xFF047857),
                            )
                            HorizontalDivider(modifier = Modifier.padding(vertical = 10.dp), color = tokens.surfaceHairlineBorder)
                            ConfirmInfoRow("Nội dung", state.note.ifBlank { "Chuyen tien" })
                            HorizontalDivider(modifier = Modifier.padding(vertical = 10.dp), color = tokens.surfaceHairlineBorder)
                            ConfirmInfoRow(
                                label = "Nguồn tiền",
                                value = "Ví chính (Khả dụng: ${MoneyFormatter.formatVnd(availableBalance)})",
                                valueColor = if (insufficientBalance) Color(0xFFDC2626) else tokens.textPrimary,
                            )
                        }
                    }

                    Spacer(modifier = Modifier.height(14.dp))

                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable { onSetSaveBeneficiary(!state.saveBeneficiary) },
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Checkbox(
                            checked = state.saveBeneficiary,
                            onCheckedChange = onSetSaveBeneficiary,
                            colors = CheckboxDefaults.colors(
                                checkedColor = tokens.buttonPrimaryBg,
                                checkmarkColor = tokens.buttonPrimaryFg,
                            ),
                        )
                        Text(
                            text = "Lưu vào danh bạ người thụ hưởng",
                            color = tokens.textSecondary,
                            fontSize = 13.sp,
                        )
                    }

                    Spacer(modifier = Modifier.height(20.dp))

                    if (insufficientBalance) {
                        Button(
                            onClick = onOpenDeposit,
                            colors = ButtonDefaults.buttonColors(
                                containerColor = Color(0xFF64748B),
                                contentColor = Color.White,
                            ),
                            shape = RoundedCornerShape(16.dp),
                            modifier = Modifier.fillMaxWidth().height(50.dp),
                        ) {
                            Icon(Icons.Rounded.Warning, contentDescription = null, modifier = Modifier.size(18.dp))
                            Spacer(modifier = Modifier.width(8.dp))
                            Text("Số dư không đủ để chuyển tiền", fontWeight = FontWeight.Bold)
                        }
                    } else {
                        SenActionButton(
                            text = "Xác nhận & Ký mã PIN",
                            loading = state.isSubmitting,
                            enabled = !state.isSubmitting,
                            onClick = onProceedToPin,
                            modifier = Modifier.fillMaxWidth().height(50.dp),
                        )
                    }

                    Spacer(modifier = Modifier.height(10.dp))

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        SenActionButton(
                            text = "Sửa số tiền",
                            secondary = true,
                            enabled = !state.isSubmitting,
                            onClick = onBack,
                            modifier = Modifier.weight(1f).height(46.dp),
                        )
                        OutlinedButton(
                            onClick = onStartNewTransfer,
                            enabled = !state.isSubmitting,
                            shape = RoundedCornerShape(14.dp),
                            modifier = Modifier.weight(1f).height(46.dp),
                        ) {
                            Text("Hủy giao dịch", color = tokens.textSecondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        }
                    }

                    Spacer(modifier = Modifier.height(20.dp))

                    // Router Hub Card (3 Quick Security/Help Links)
                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(18.dp)) {
                        Column(modifier = Modifier.padding(horizontal = 16.dp, vertical = 8.dp)) {
                            ConfirmHubTile(
                                icon = Icons.Rounded.Lock,
                                label = "Quên hoặc muốn đổi mã PIN thanh toán",
                                onClick = onOpenForgotPin,
                            )
                            HorizontalDivider(modifier = Modifier.padding(start = 40.dp), color = tokens.surfaceHairlineBorder)
                            ConfirmHubTile(
                                icon = Icons.Rounded.Security,
                                label = "Cài đặt an toàn bảo mật & Smart OTP",
                                onClick = onOpenSecurity,
                            )
                            HorizontalDivider(modifier = Modifier.padding(start = 40.dp), color = tokens.surfaceHairlineBorder)
                            ConfirmHubTile(
                                icon = Icons.Rounded.Phone,
                                label = "Trung tâm trợ giúp khẩn cấp CSKH 24/7",
                                onClick = onOpenHelpCenter,
                            )
                        }
                    }
                }

                // Modal PIN Auth Bottom Sheet sliding up over ConfirmTransferScreen
                if (state.isPinSheetOpen || state.step == TransferStep.CONFIRM_PIN) {
                    PinAuthBottomSheet(
                        pin = state.pinInput,
                        isSubmitting = state.isSubmitting,
                        errorMessage = state.pinError,
                        summaryText = "${MoneyFormatter.formatVnd(amount)} → ${recName.uppercase()}",
                        onPinDigit = onPinDigit,
                        onPinBackspace = onPinBackspace,
                        onBiometricPressed = onBiometricPressed,
                        onForgotPin = {
                            onDismissPinSheet()
                            onOpenForgotPin()
                        },
                        onDismiss = onDismissPinSheet,
                    )
                }

                if (state.isAccountLocked) {
                    AlertDialog(
                        onDismissRequest = onDismissLockedDialog,
                        shape = RoundedCornerShape(20.dp),
                        title = {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Icon(Icons.Rounded.Lock, contentDescription = null, tint = Color(0xFFDC2626), modifier = Modifier.size(26.dp))
                                Spacer(modifier = Modifier.width(10.dp))
                                Text("Tài Khoản Tạm Khóa", fontWeight = FontWeight.Bold, fontSize = 18.sp)
                            }
                        },
                        text = {
                            Text(
                                text = "Tài khoản đã bị tạm khóa 15 phút do nhập sai mã xác thực/PIN quá 3 lần liên tiếp.\n\nBạn có thể cấp lại mã PIN mới ngay lập tức qua OTP hoặc liên hệ tổng đài CSKH.",
                                fontSize = 14.sp,
                                lineHeight = 20.sp,
                            )
                        },
                        dismissButton = {
                            TextButton(onClick = {
                                onDismissLockedDialog()
                                onOpenHelpCenter()
                            }) {
                                Text("CSKH 24/7")
                            }
                        },
                        confirmButton = {
                            Button(onClick = {
                                onDismissLockedDialog()
                                onOpenForgotPin()
                            }) {
                                Text("Cấp lại mã PIN")
                            }
                        },
                    )
                }
            }

            TransferStep.RECEIPT -> {
                val receipt = state.receipt
                val transferredAmount = receipt?.amount ?: (state.amountInput.toBigDecimalOrNull() ?: BigDecimal.ZERO)
                val postBalance = remember(receipt?.transactionId) {
                    availableBalance.subtract(transferredAmount).subtract(state.estimatedFee).coerceAtLeast(BigDecimal.ZERO)
                }
                LaunchedEffect(receipt?.transactionId) {
                    onRefreshWalletAfterTransfer()
                }
                TransferResultScreen(
                    recipientName = receipt?.recipientName ?: state.recipient?.fullName.orEmpty(),
                    recipientAccount = state.recipient?.phoneNumber ?: state.recipientQuery,
                    amount = transferredAmount,
                    fee = state.estimatedFee,
                    note = receipt?.note ?: state.note,
                    transactionId = receipt?.transactionId.orEmpty(),
                    status = receipt?.status ?: "SUCCESS",
                    sourceAccountNumber = sourceAccountNumber,
                    postTransferBalance = postBalance,
                    initialSavedTemplate = state.saveBeneficiary,
                    walletRepository = walletRepository,
                    walletId = walletId,
                    onSaveTemplate = onSaveTemplateFromResult,
                    onScheduleRecurring = onScheduleRecurring,
                    onOpenHistory = onOpenHistory,
                    onNewTransfer = onStartNewTransfer,
                    onGoHome = onDone,
                )
            }
        }
    }
}

@Composable
private fun SenAiBottomAction(
    icon: ImageVector,
    label: String,
    tint: Color,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    Row(
        modifier = modifier
            .defaultMinSize(minHeight = 36.dp)
            .clickable(onClick = onClick)
            .padding(vertical = 4.dp),
        horizontalArrangement = Arrangement.Center,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, contentDescription = null, tint = tint, modifier = Modifier.size(16.dp))
        Spacer(modifier = Modifier.width(6.dp))
        Text(
            text = label,
            fontSize = 12.5.sp,
            fontWeight = FontWeight.Bold,
            color = tint,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}

@Composable
private fun SplitShortcutCard(
    title: String,
    badgeIcons: List<String>,
    overflowCount: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val tokens = SenTheme.tokens
    Column(
        modifier = modifier
            .softPressScale(pressedScale = 0.96f, springSpec = AppMotionTokens.SilkSpring)
            .clip(RoundedCornerShape(16.dp))
            .background(if (tokens.isDark) tokens.surfaceGlass else Color(0x88FBFBFF))
            .border(0.85.dp, Color.White.copy(alpha = 0.80f), RoundedCornerShape(16.dp))
            .clickable(onClick = onClick)
            .padding(12.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(
                text = title,
                fontSize = 13.sp,
                fontWeight = FontWeight.Bold,
                color = tokens.brandPrimaryText,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.weight(1f, fill = false),
            )
            Spacer(modifier = Modifier.width(4.dp))
            Icon(
                imageVector = Icons.Rounded.ChevronRight,
                contentDescription = null,
                tint = tokens.brandPrimaryText,
                modifier = Modifier.size(14.dp),
            )
        }
        Spacer(modifier = Modifier.height(10.dp))
        Row(
            horizontalArrangement = Arrangement.spacedBy(5.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            badgeIcons.forEach { asset ->
                SenAssetImage(
                    relativePath = asset,
                    contentDescription = null,
                    contentScale = ContentScale.Crop,
                    modifier = Modifier
                        .size(26.dp)
                        .clip(RoundedCornerShape(8.dp)),
                )
            }
            Box(
                modifier = Modifier
                    .size(26.dp)
                    .clip(RoundedCornerShape(8.dp))
                    .background(Color.White.copy(alpha = if (tokens.isDark) 0.14f else 0.50f)),
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    text = overflowCount,
                    fontSize = 10.sp,
                    fontWeight = FontWeight.ExtraBold,
                    color = tokens.brandPrimaryText,
                )
            }
        }
    }
}

@Composable
private fun QuickAmountChip(
    label: String,
    isPrimary: Boolean,
    onClick: () -> Unit,
) {
    val tokens = SenTheme.tokens
    Box(
        modifier = Modifier
            .defaultMinSize(minHeight = 40.dp)
            .clip(RoundedCornerShape(10.dp))
            .background(
                if (isPrimary) tokens.buttonSecondaryBg
                else if (tokens.isDark) tokens.surfaceGlass
                else Color.White.copy(alpha = 0.84f),
            )
            .border(
                width = 0.8.dp,
                color = if (isPrimary) tokens.buttonOutlinedBorder.copy(alpha = 0.45f) else tokens.surfaceHairlineBorder,
                shape = RoundedCornerShape(10.dp),
            )
            .clickable(onClick = onClick)
            .padding(horizontal = 13.dp, vertical = 9.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            text = label,
            style = MaterialTheme.typography.labelLarge.withTabularFigures().copy(
                fontSize = 12.5.sp,
                fontWeight = FontWeight.SemiBold,
            ),
            color = if (isPrimary) tokens.buttonSecondaryFg else tokens.textPrimary,
        )
    }
}

@Composable
private fun InlineAlertBanner(
    title: String,
    message: String,
    isError: Boolean,
    actionLabel: String? = null,
    onAction: (() -> Unit)? = null,
) {
    val bg = if (isError) Color(0xFFFEF2F2) else Color(0xFFFFFBEB)
    val border = if (isError) Color(0xFFFCA5A5) else Color(0xFFFCD34D)
    val fg = if (isError) Color(0xFFB91C1C) else Color(0xFFB45309)

    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(14.dp))
            .background(bg)
            .border(1.dp, border, RoundedCornerShape(14.dp))
            .padding(12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(
            imageVector = if (isError) Icons.Rounded.Error else Icons.Rounded.Warning,
            contentDescription = null,
            tint = fg,
            modifier = Modifier.size(18.dp),
        )
        Spacer(modifier = Modifier.width(10.dp))
        Column(modifier = Modifier.weight(1f)) {
            Text(text = title, fontWeight = FontWeight.Bold, fontSize = 12.5.sp, color = fg)
            Text(text = message, fontSize = 11.5.sp, color = fg.copy(alpha = 0.90f), lineHeight = 15.sp)
        }
        if (actionLabel != null && onAction != null) {
            TextButton(onClick = onAction) {
                Text(actionLabel, color = fg, fontWeight = FontWeight.Bold, fontSize = 12.sp)
            }
        }
    }
}

@Composable
private fun ConfirmInfoRow(
    label: String,
    value: String,
    valueColor: Color? = null,
) {
    val tokens = SenTheme.tokens
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.Top,
    ) {
        Text(
            text = label,
            color = tokens.textSecondary,
            fontSize = 14.sp,
            modifier = Modifier.weight(0.45f),
        )
        Spacer(modifier = Modifier.width(12.dp))
        Text(
            text = value,
            textAlign = TextAlign.End,
            style = TextStyle(
                fontFamily = BeVietnamProFontFamily,
                color = valueColor ?: tokens.textPrimary,
                fontSize = 15.sp,
                fontWeight = FontWeight.Bold,
            ).withTabularFigures(),
            modifier = Modifier.weight(0.55f),
        )
    }
}

@Composable
private fun ConfirmHubTile(
    icon: ImageVector,
    label: String,
    onClick: () -> Unit,
) {
    val tokens = SenTheme.tokens
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
            .padding(vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, contentDescription = null, tint = tokens.brandPrimaryText, modifier = Modifier.size(18.dp))
        Spacer(modifier = Modifier.width(12.dp))
        Text(
            text = label,
            fontSize = 13.sp,
            fontWeight = FontWeight.SemiBold,
            color = tokens.textPrimary,
            modifier = Modifier.weight(1f),
        )
        Icon(Icons.Rounded.ChevronRight, contentDescription = null, tint = tokens.textSecondary, modifier = Modifier.size(18.dp))
    }
}
