package com.senhong.bank.nativeapp.feature.settings

import android.content.ClipData
import android.content.ClipboardManager
import android.graphics.BitmapFactory
import android.util.Base64
import android.widget.Toast
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AccountBalance
import androidx.compose.material.icons.rounded.Badge
import androidx.compose.material.icons.rounded.CalendarMonth
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Contactless
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.FaceRetouchingNatural
import androidx.compose.material.icons.rounded.FlipCameraAndroid
import androidx.compose.material.icons.rounded.History
import androidx.compose.material.icons.rounded.Info
import androidx.compose.material.icons.rounded.Memory
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.Security
import androidx.compose.material.icons.rounded.Shield
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material.icons.rounded.WorkspacePremium
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.senhong.bank.core.data.repository.ProfileSupportRepository
import com.senhong.bank.core.data.repository.UserSession
import com.senhong.bank.core.data.repository.arrOrNull
import com.senhong.bank.core.data.repository.doubleOrNull
import com.senhong.bank.core.data.repository.longOrNull
import com.senhong.bank.core.data.repository.strOrNull
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.kits.ProfileActionMenuCard
import com.senhong.bank.core.designsystem.kits.ProfileActionMenuItemSpec
import com.senhong.bank.core.designsystem.kits.ProfileHeroEmblemBadge
import com.senhong.bank.core.designsystem.kits.ProfileHeroOverlapCard
import com.senhong.bank.core.designsystem.kits.ProfileHighlightActionBox
import com.senhong.bank.core.designsystem.kits.ProfileScaffoldAppBar
import com.senhong.bank.core.designsystem.kits.ProfileSectionLabel
import com.senhong.bank.core.designsystem.kits.ProfileStatusMiniTile
import com.senhong.bank.core.designsystem.kits.ProfileSurfaceCard
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.core.model.MoneyFormatter
import com.senhong.bank.core.security.SessionKeys
import com.senhong.bank.core.security.TokenStore
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.doubleOrNull
import java.math.BigDecimal
import java.text.Normalizer
import kotlin.math.roundToLong

/**
 * Màn Mức định danh (`kyc_level_screen.dart` 1-1):
 * - Hero Overlap Card + biểu tượng khuôn mặt + 2 mini tiles (`Đã đối soát C06`, `Đã dùng hôm nay`)
 *   + Highlight box `HẠN MỨC NGÀY HIỆN TẠI` kèm thanh tiến độ sử dụng.
 * - Quick Menu 4 mục (`Quét chip CCCD NFC`, `Sinh trắc khuôn mặt QĐ 2345`, `Giấy tờ tùy thân`, `Bảo mật & Xác thực`).
 * - Thanh trượt tùy chỉnh hạn mức ngày (5tr .. 500tr) gọi thật `PUT /wallets/me/limits`.
 * - Bảng `CHI TIẾT HẠN MỨC TỪNG LOẠI GIAO DỊCH` + 3 thẻ cấp độ định danh + Banner `SEN PREMIER BANKING`.
 */
@Composable
fun KycLevelScreen(
    session: UserSession,
    repository: ProfileSupportRepository,
    onNavigate: (String) -> Unit,
    onBack: () -> Unit,
    onHome: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var kycLevel by rememberSaveable { mutableIntStateOf(0) }
    var kycVerified by rememberSaveable { mutableStateOf(false) }
    var dailyLimit by rememberSaveable { mutableLongStateOf(50_000_000L) }
    var ecomDailyLimit by rememberSaveable { mutableLongStateOf(50_000_000L) }
    var atmDailyLimit by rememberSaveable { mutableLongStateOf(50_000_000L) }
    var usedToday by rememberSaveable { mutableLongStateOf(0L) }
    var sliderMillions by rememberSaveable { mutableFloatStateOf(50f) }
    var ecomSliderMillions by rememberSaveable { mutableFloatStateOf(50f) }
    var atmSliderMillions by rememberSaveable { mutableFloatStateOf(50f) }
    var showLimitAdjuster by rememberSaveable { mutableStateOf(false) }
    var savingLimit by remember { mutableStateOf(false) }
    var showQdInfoDialog by remember { mutableStateOf(false) }
    var serverLimitStatus by remember { mutableStateOf<JsonObject?>(null) }
    var serverLimitTiers by remember { mutableStateOf<List<JsonObject>>(emptyList()) }

    LaunchedEffect(Unit) {
        coroutineScope {
            val walletDeferred = async { repository.getMyWallet() }
            val kycDeferred = async { repository.getKycStatus(includeChipPhoto = false) }
            val limitsCfgDeferred = async { repository.getConfigLimits() }
            val limitStatusDeferred = async { repository.getConfigLimitStatus() }
            when (val wRes = walletDeferred.await()) {
                is AppResult.Success -> {
                    val w = wRes.data
                    val wLimit = w.dailyLimit.roundToLong().coerceAtLeast(1L)
                    val wEcom = (w.ecomDailyLimit ?: 50_000_000.0).roundToLong().coerceAtLeast(1L)
                    val wAtm = (w.atmDailyLimit ?: 50_000_000.0).roundToLong().coerceAtLeast(1L)
                    dailyLimit = wLimit
                    ecomDailyLimit = wEcom
                    atmDailyLimit = wAtm
                    usedToday = w.dailySpent.roundToLong().coerceAtLeast(0L)
                    sliderMillions = (wLimit / 1_000_000L).toFloat().coerceIn(5f, 500f)
                    ecomSliderMillions = (wEcom / 1_000_000L).toFloat().coerceIn(1f, 500f)
                    atmSliderMillions = (wAtm / 1_000_000L).toFloat().coerceIn(1f, 500f)
                }
                is AppResult.Failure -> Unit
            }
            when (val res = kycDeferred.await()) {
                is AppResult.Success -> {
                    val obj = res.data
                    if (obj != null) {
                        parseKycTier(obj.str("currentKycTier") ?: obj.str("kycTier"), obj.intVal("kycLevel"))?.let {
                            kycLevel = it
                        }
                        val st = obj.str("verificationStatus") ?: obj.str("status") ?: obj.str("kycStatus")
                        if (st != null) {
                            kycVerified = st.equals("VERIFIED", ignoreCase = true) || st.equals("APPROVED", ignoreCase = true)
                        }
                    }
                }
                is AppResult.Failure -> Unit
            }
            when (val cfgRes = limitsCfgDeferred.await()) {
                is AppResult.Success -> {
                    val root = cfgRes.data
                    val tierArr = (root as? JsonArray)
                        ?: (root as? JsonObject)?.arrOrNull("tiers")
                        ?: (root as? JsonObject)?.arrOrNull("items")
                    serverLimitTiers = tierArr?.mapNotNull { it as? JsonObject }.orEmpty()
                }
                is AppResult.Failure -> Unit
            }
            when (val stRes = limitStatusDeferred.await()) {
                is AppResult.Success -> {
                    val obj = stRes.data as? JsonObject
                    serverLimitStatus = obj
                    if (usedToday == 0L) {
                        obj?.safeLimitVnd("usedDaily")?.let { usedToday = it.coerceAtLeast(0L) }
                    }
                }
                is AppResult.Failure -> Unit
            }
        }
    }

    val remaining = (dailyLimit - usedToday).coerceAtLeast(0L)
    val usedPercent = if (dailyLimit > 0L) ((usedToday.toFloat() / dailyLimit.toFloat()).coerceIn(0f, 1f)) else 0f

    Column(modifier = Modifier.fillMaxSize()) {
        ProfileScaffoldAppBar(
            title = "Mức định danh",
            onBack = onBack,
            onHome = onHome,
            actions = {
                IconButton(onClick = { showQdInfoDialog = true }) {
                    Icon(Icons.Rounded.Info, contentDescription = "Thông tin QĐ 2345", tint = tokens.textPrimary, modifier = Modifier.size(20.dp))
                }
            },
        )

        LazyColumn(
            modifier = Modifier.weight(1f),
            contentPadding = PaddingValues(start = 16.dp, top = 8.dp, end = 16.dp, bottom = 36.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            // Hero Overlap Card
            item {
                ProfileHeroOverlapCard(
                    badgeSize = 86.dp,
                    topBadge = {
                        ProfileHeroEmblemBadge(
                            icon = Icons.Rounded.FaceRetouchingNatural,
                            size = 86.dp,
                            trailingBadge = {
                                Box(
                                    modifier = Modifier
                                        .size(26.dp)
                                        .clip(CircleShape)
                                        .background(if (kycVerified) Color(0xFF10B981) else Color(0xFFF59E0B))
                                        .border(2.dp, Color.White, CircleShape),
                                    contentAlignment = Alignment.Center,
                                ) {
                                    Icon(Icons.Rounded.CheckCircle, contentDescription = null, tint = Color.White, modifier = Modifier.size(16.dp))
                                }
                            },
                        )
                    },
                ) {
                    Column(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalAlignment = Alignment.CenterHorizontally,
                    ) {
                        Text(
                            text = "ĐỊNH DANH CẤP ĐỘ $kycLevel",
                            fontSize = 18.5.sp,
                            fontWeight = FontWeight.ExtraBold,
                            color = tokens.textPrimary,
                        )
                        Spacer(modifier = Modifier.height(3.dp))
                        Text(
                            text = if (kycVerified) {
                                "Trạng thái: Đã xác thực eKYC C06 • ${session.fullName.uppercase()}"
                            } else {
                                "Trạng thái: Chưa hoàn tất đối soát chip CCCD"
                            },
                            fontSize = 12.5.sp,
                            color = if (kycVerified) Color(0xFF059669) else Color(0xFFD97706),
                            fontWeight = FontWeight.SemiBold,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                        Spacer(modifier = Modifier.height(14.dp))

                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(10.dp),
                        ) {
                            ProfileStatusMiniTile(
                                icon = Icons.Rounded.VerifiedUser,
                                title = if (kycVerified) "Đã đối soát C06" else "Chưa quét NFC",
                                subtitle = "Chuẩn QĐ 2345",
                                iconColor = if (kycVerified) Color(0xFF10B981) else Color(0xFFF59E0B),
                                onClick = { onNavigate("nfc_cccd") },
                                modifier = Modifier.weight(1f),
                            )
                            ProfileStatusMiniTile(
                                icon = Icons.Rounded.Tune,
                                title = "Đã dùng hôm nay",
                                subtitle = MoneyFormatter.formatVnd(BigDecimal.valueOf(usedToday)),
                                iconColor = tokens.brandPrimaryText,
                                onClick = { showLimitAdjuster = !showLimitAdjuster },
                                modifier = Modifier.weight(1f),
                            )
                        }

                        Spacer(modifier = Modifier.height(12.dp))

                        ProfileHighlightActionBox(
                            label = "HẠN MỨC NGÀY HIỆN TẠI",
                            value = MoneyFormatter.formatVnd(BigDecimal.valueOf(dailyLimit)),
                            linkText = "Chi tiết hạn mức",
                            onLinkClick = { showLimitAdjuster = !showLimitAdjuster },
                            ctaLabel = if (kycLevel >= 2) "Điều chỉnh" else "Nâng cấp",
                            onCtaClick = {
                                if (kycLevel >= 2) {
                                    showLimitAdjuster = !showLimitAdjuster
                                } else {
                                    onNavigate("cccd_scan")
                                }
                            },
                            bottomExtra = {
                                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                    LinearProgressIndicator(
                                        progress = { usedPercent },
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .height(7.dp)
                                            .clip(CircleShape),
                                        color = tokens.brandPrimary,
                                        trackColor = tokens.brandPrimary.copy(alpha = 0.14f),
                                    )
                                    Row(
                                        modifier = Modifier.fillMaxWidth(),
                                        horizontalArrangement = Arrangement.SpaceBetween,
                                    ) {
                                        Text(
                                            text = "Còn lại: ${MoneyFormatter.formatVnd(BigDecimal.valueOf(remaining))}",
                                            style = MaterialTheme.typography.bodySmall.withTabularFigures(),
                                            color = tokens.textSecondary,
                                        )
                                        Text(
                                            text = "${(usedPercent * 100).toInt()}% đã dùng",
                                            style = MaterialTheme.typography.bodySmall.withTabularFigures().copy(fontWeight = FontWeight.Bold),
                                            color = tokens.brandPrimaryText,
                                        )
                                    }
                                }
                            },
                        )
                    }
                }
            }

            // Quick Actions Menu (4 items)
            item {
                ProfileActionMenuCard(
                    items = listOf(
                        ProfileActionMenuItemSpec(
                            icon = Icons.Rounded.Contactless,
                            title = "Quét chip CCCD gắn chip (NFC)",
                            subtitle = "Đối soát trực tiếp Bộ Công An C06",
                            trailingText = if (kycVerified) "Đã quét" else "Quét ngay",
                            trailingColor = if (kycVerified) Color(0xFF059669) else tokens.brandPrimaryText,
                            onClick = { onNavigate("nfc_cccd") },
                        ),
                        ProfileActionMenuItemSpec(
                            icon = Icons.Rounded.FaceRetouchingNatural,
                            title = "Xác thực sinh trắc khuôn mặt",
                            subtitle = "Active Liveness chống giả mạo 3D",
                            onClick = { onNavigate("face_liveness") },
                        ),
                        ProfileActionMenuItemSpec(
                            icon = Icons.Rounded.Badge,
                            title = "Xem giấy tờ tùy thân đã lưu",
                            subtitle = "Bản mô phỏng CCCD chip & thông tin ICAO",
                            onClick = { onNavigate("identity_document") },
                        ),
                        ProfileActionMenuItemSpec(
                            icon = Icons.Rounded.Security,
                            title = "Cài đặt bảo mật & Ngưỡng QĐ 2345",
                            subtitle = "Bật sinh trắc học cho giao dịch > 10 triệu",
                            onClick = { onNavigate("security_settings") },
                        ),
                    ),
                )
            }

            // Daily Limit Slider Adjuster
            item {
                Column {
                    ProfileSectionLabel("TÙY CHỈNH HẠN MỨC GIAO DỊCH NGÀY")
                    ProfileSurfaceCard(contentPadding = PaddingValues(16.dp)) {
                        val targetLimit = (sliderMillions.roundToLong() * 1_000_000L).coerceIn(5_000_000L, 500_000_000L)
                        val targetEcom = (ecomSliderMillions.roundToLong() * 1_000_000L).coerceIn(1_000_000L, 500_000_000L)
                        val targetAtm = (atmSliderMillions.roundToLong() * 1_000_000L).coerceIn(1_000_000L, 500_000_000L)
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text("Hạn mức chuyển tiền/ngày", fontSize = 13.5.sp, color = tokens.textSecondary)
                            Text(
                                text = MoneyFormatter.formatVnd(BigDecimal.valueOf(targetLimit)),
                                style = MaterialTheme.typography.titleMedium.withTabularFigures().copy(fontWeight = FontWeight.ExtraBold),
                                color = tokens.brandPrimaryText,
                            )
                        }
                        Spacer(modifier = Modifier.height(6.dp))
                        Slider(
                            value = sliderMillions,
                            onValueChange = { sliderMillions = it },
                            valueRange = 5f..500f,
                            steps = 98,
                            colors = SliderDefaults.colors(
                                thumbColor = tokens.brandPrimary,
                                activeTrackColor = tokens.brandPrimary,
                            ),
                        )
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                        ) {
                            Text("5 triệu", fontSize = 11.5.sp, color = tokens.textSecondary)
                            Text("100 triệu", fontSize = 11.5.sp, color = tokens.textSecondary)
                            Text("500 triệu", fontSize = 11.5.sp, color = tokens.textSecondary)
                        }
                        Spacer(modifier = Modifier.height(10.dp))
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text("Thanh toán trực tuyến (E-Com)", fontSize = 13.sp, color = tokens.textSecondary)
                            Text(
                                text = MoneyFormatter.formatVnd(BigDecimal.valueOf(targetEcom)),
                                style = MaterialTheme.typography.bodyMedium.withTabularFigures().copy(fontWeight = FontWeight.Bold),
                                color = tokens.brandPrimaryText,
                            )
                        }
                        Slider(
                            value = ecomSliderMillions,
                            onValueChange = { ecomSliderMillions = it },
                            valueRange = 1f..500f,
                            colors = SliderDefaults.colors(
                                thumbColor = tokens.brandPrimary,
                                activeTrackColor = tokens.brandPrimary,
                            ),
                        )
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                        ) {
                            Text("1 triệu", fontSize = 11.sp, color = tokens.textSecondary)
                            Text("500 triệu", fontSize = 11.sp, color = tokens.textSecondary)
                        }
                        Spacer(modifier = Modifier.height(8.dp))
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text("Rút tiền ATM / ngày", fontSize = 13.sp, color = tokens.textSecondary)
                            Text(
                                text = MoneyFormatter.formatVnd(BigDecimal.valueOf(targetAtm)),
                                style = MaterialTheme.typography.bodyMedium.withTabularFigures().copy(fontWeight = FontWeight.Bold),
                                color = tokens.brandPrimaryText,
                            )
                        }
                        Slider(
                            value = atmSliderMillions,
                            onValueChange = { atmSliderMillions = it },
                            valueRange = 1f..500f,
                            colors = SliderDefaults.colors(
                                thumbColor = tokens.brandPrimary,
                                activeTrackColor = tokens.brandPrimary,
                            ),
                        )
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                        ) {
                            Text("1 triệu", fontSize = 11.sp, color = tokens.textSecondary)
                            Text("500 triệu", fontSize = 11.sp, color = tokens.textSecondary)
                        }
                        Spacer(modifier = Modifier.height(12.dp))
                        SenActionButton(
                            text = "Lưu Tất Cả Hạn Mức",
                            loading = savingLimit,
                            onClick = {
                                scope.launch {
                                    savingLimit = true
                                    when (
                                        val res = repository.updateWalletLimits(
                                            dailyLimit = targetLimit,
                                            maxPerTransaction = targetLimit,
                                            ecomDailyLimit = targetEcom,
                                            atmDailyLimit = targetAtm,
                                        )
                                    ) {
                                        is AppResult.Success -> {
                                            dailyLimit = targetLimit
                                            ecomDailyLimit = targetEcom
                                            atmDailyLimit = targetAtm
                                            Toast.makeText(
                                                context,
                                                "Đã cập nhật hạn mức ngày: ${MoneyFormatter.formatVnd(BigDecimal.valueOf(targetLimit))}",
                                                Toast.LENGTH_SHORT,
                                            ).show()
                                        }
                                        is AppResult.Failure -> {
                                            Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                                        }
                                    }
                                    savingLimit = false
                                }
                            },
                            modifier = Modifier.fillMaxWidth(),
                        )
                    }
                }
            }

            // Breakdown Table
            item {
                Column {
                    ProfileSectionLabel("CHI TIẾT HẠN MỨC TỪNG LOẠI GIAO DỊCH")
                    ProfileSurfaceCard(contentPadding = PaddingValues(horizontal = 16.dp, vertical = 6.dp)) {
                        ProfileInfoRow("Chuyển tiền nhanh 24/7 (lần)", MoneyFormatter.formatVnd(BigDecimal.valueOf(dailyLimit)), tabular = true)
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow("Tổng chuyển khoản / ngày", MoneyFormatter.formatVnd(BigDecimal.valueOf(dailyLimit)), tabular = true)
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow("Thanh toán trực tuyến (E-Com / ngày)", MoneyFormatter.formatVnd(BigDecimal.valueOf(ecomDailyLimit)), tabular = true)
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow("Rút tiền ATM / ngày", MoneyFormatter.formatVnd(BigDecimal.valueOf(atmDailyLimit)), tabular = true)
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow("Ngưỡng bắt buộc Sinh trắc (QĐ 2345)", "> 10.000.000 VND", tabular = true, valueColor = tokens.brandPrimaryText)
                        serverLimitStatus?.let { stObj ->
                            val remDaily = stObj.safeLimitVnd("remainingDaily", "dailyRemaining")
                            val monthlyCap = stObj.safeLimitVnd("monthlyLimit", "maxMonthly")
                            val remMonthly = stObj.safeLimitVnd("remainingMonthly", "monthlyRemaining")
                            val tierLabel = stObj.strOrNull("kycTier") ?: stObj.strOrNull("tier")
                            if (remDaily != null) {
                                HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                                ProfileInfoRow("Hạn mức ngày còn lại (máy chủ)", MoneyFormatter.formatVnd(BigDecimal.valueOf(remDaily)), tabular = true)
                            }
                            if (monthlyCap != null) {
                                HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                                ProfileInfoRow("Tổng hạn mức tháng", MoneyFormatter.formatVnd(BigDecimal.valueOf(monthlyCap)), tabular = true)
                            }
                            if (remMonthly != null) {
                                HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                                ProfileInfoRow("Hạn mức tháng còn lại", MoneyFormatter.formatVnd(BigDecimal.valueOf(remMonthly)), tabular = true)
                            }
                            if (!tierLabel.isNullOrBlank()) {
                                HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                                ProfileInfoRow("Hạng định danh máy chủ", tierLabel)
                            }
                        }
                    }
                }
            }

            if (serverLimitTiers.isNotEmpty()) {
                item {
                    Column {
                        ProfileSectionLabel("ĐỊNH MỨC QĐ 2345 THEO HẠNG (MÁY CHỦ)")
                        ProfileSurfaceCard(contentPadding = PaddingValues(horizontal = 16.dp, vertical = 6.dp)) {
                            serverLimitTiers.forEachIndexed { idx, tierObj ->
                                val tName = tierObj.strOrNull("tier") ?: tierObj.strOrNull("name") ?: "Hạng ${idx + 1}"
                                val tDaily = tierObj.safeLimitVnd("dailyLimit", "maxDaily", "dailyTransferLimit")
                                val tSingle = tierObj.safeLimitVnd("perTransactionLimit", "maxPerTransaction", "singleTxLimit")
                                val summary = buildList {
                                    if (tDaily != null) add("Ngày: ${MoneyFormatter.formatVnd(BigDecimal.valueOf(tDaily))}")
                                    if (tSingle != null) add("Lần: ${MoneyFormatter.formatVnd(BigDecimal.valueOf(tSingle))}")
                                }.joinToString(" · ").ifBlank {
                                    tierObj.strOrNull("description") ?: "Theo chuẩn NHNN"
                                }
                                ProfileInfoRow(tName, summary, tabular = true)
                                if (idx < serverLimitTiers.lastIndex) {
                                    HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                                }
                            }
                        }
                    }
                }
            }

            // 3 Tier Cards
            item {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    ProfileSectionLabel("SO SÁNH 3 CẤP ĐỘ ĐỊNH DANH")
                    KycTierCard(
                        tierTitle = "Cấp 1 — Tài khoản Cơ bản",
                        limitText = "Tối đa 5.000.000 VND / ngày",
                        desc = "Đăng ký bằng SĐT & OTP. Phù hợp thanh toán hóa đơn nhỏ, nạp điện thoại.",
                        isCurrent = kycLevel == 1,
                    )
                    KycTierCard(
                        tierTitle = "Cấp 2 — eKYC Chip CCCD (QĐ 2345)",
                        limitText = "Tối đa 100.000.000 VND / ngày",
                        desc = "Đã quét chip NFC CCCD đối soát C06 + xác thực khuôn mặt 3D Liveness.",
                        isCurrent = kycLevel == 2,
                    )
                    KycTierCard(
                        tierTitle = "Cấp 3 — Sen Premier / Quầy giao dịch",
                        limitText = "Tối đa 500.000.000+ VND / ngày",
                        desc = "Định danh trực tiếp tại chi nhánh Sen Hồng Bank, mở khóa FX/SWIFT hạn mức cao.",
                        isCurrent = kycLevel >= 3,
                    )
                }
            }

            // VIP Banner
            item {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(20.dp))
                        .background(
                            Brush.linearGradient(
                                listOf(Color(0xFF1E1B4B), Color(0xFF312E81), Color(0xFF4C1D95)),
                            ),
                        )
                        .border(1.dp, Color(0xFFF59E0B).copy(alpha = 0.55f), RoundedCornerShape(20.dp))
                        .padding(18.dp),
                ) {
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            Icon(Icons.Rounded.WorkspacePremium, contentDescription = null, tint = Color(0xFFFBBF24), modifier = Modifier.size(20.dp))
                            Text(
                                text = "SEN PREMIER BANKING",
                                fontSize = 12.sp,
                                fontWeight = FontWeight.ExtraBold,
                                letterSpacing = 1.sp,
                                color = Color(0xFFFDE68A),
                            )
                        }
                        Text(
                            text = "Nâng hạn mức lên tới 2 Tỷ VND/ngày & Miễn phí chuyển tiền quốc tế",
                            fontSize = 15.sp,
                            fontWeight = FontWeight.Bold,
                            color = Color.White,
                        )
                        Text(
                            text = "Đặc quyền hội viên Sen V-Gold có số dư bình quân từ 200 triệu hoặc định danh Cấp 3 tại quầy.",
                            fontSize = 12.5.sp,
                            color = Color.White.copy(alpha = 0.82f),
                            lineHeight = 18.sp,
                        )
                    }
                }
            }
        }
    }

    if (showQdInfoDialog) {
        AlertDialog(
            onDismissRequest = { showQdInfoDialog = false },
            title = { Text("Quyết định 2345/QĐ-NHNN", fontWeight = FontWeight.Bold) },
            text = {
                Text(
                    "Theo quy định của Ngân hàng Nhà nước Việt Nam, giao dịch chuyển tiền trên 10 triệu đồng/lần hoặc tổng trên 20 triệu đồng/ngày bắt buộc xác thực sinh trắc học khớp dữ liệu chip CCCD (C06).",
                )
            },
            confirmButton = {
                TextButton(onClick = { showQdInfoDialog = false }) {
                    Text("Đã hiểu", fontWeight = FontWeight.Bold)
                }
            },
        )
    }
}

private fun JsonObject?.safeLimitVnd(vararg keys: String): Long? {
    for (k in keys) {
        val v = this.longOrNull(k)
            ?: this.doubleOrNull(k)?.roundToLong()
            ?: this.strOrNull(k)?.toBigDecimalOrNull()?.toLong()
        if (v != null) return v
    }
    return null
}

@Composable
private fun KycTierCard(
    tierTitle: String,
    limitText: String,
    desc: String,
    isCurrent: Boolean,
) {
    val tokens = SenTheme.tokens
    ProfileSurfaceCard(
        borderColor = if (isCurrent) tokens.brandPrimary else null,
        contentPadding = PaddingValues(14.dp),
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(tierTitle, fontSize = 14.5.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary, modifier = Modifier.weight(1f))
            if (isCurrent) {
                Box(
                    modifier = Modifier
                        .clip(CircleShape)
                        .background(tokens.brandPrimary.copy(alpha = 0.14f))
                        .padding(horizontal = 10.dp, vertical = 4.dp),
                ) {
                    Text("HIỆN TẠI", fontSize = 10.5.sp, fontWeight = FontWeight.ExtraBold, color = tokens.brandPrimaryText)
                }
            }
        }
        Spacer(modifier = Modifier.height(4.dp))
        Text(
            text = limitText,
            style = MaterialTheme.typography.bodyMedium.withTabularFigures().copy(fontWeight = FontWeight.Bold),
            color = tokens.brandPrimaryText,
        )
        Spacer(modifier = Modifier.height(4.dp))
        Text(desc, fontSize = 12.5.sp, color = tokens.textSecondary, lineHeight = 18.sp)
    }
}

/**
 * Màn Giấy tờ tùy thân (`identity_document_screen.dart` 1-1):
 * - Hero Overlap Card hiển thị ảnh chip DG2 (nếu backend trả về Base64) hoặc huy hiệu Badge + tên + Số CCCD +
 *   2 mini-tile (`Đã đối soát C06`, `Hiệu lực đến`) + khối `ĐỐI SOÁT CHIP NFC & QĐ 2345` (`Xem mặt sau`/`Quét NFC`).
 * - Menu nhanh 5 mục.
 * - Thẻ `BẢN MÔ PHỎNG CCCD GẮN CHIP` có nút lật Mặt trước ↔ Mặt sau (hiển thị MRZ ICAO 9303 TD1 3 dòng chuẩn với check digit Modulo-10 [7,3,1] thật).
 * - Khối `THÔNG TIN ĐỊNH DANH ĐIỆN TỬ` chi tiết từ `GET /kyc/status`.
 */
@Composable
fun IdentityDocumentScreen(
    session: UserSession,
    repository: ProfileSupportRepository,
    onNavigate: (String) -> Unit,
    onBack: () -> Unit,
    onHome: () -> Unit,
    tokenStore: TokenStore? = null,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var showBackSide by rememberSaveable { mutableStateOf(false) }
    var fullName by rememberSaveable { mutableStateOf(session.fullName.uppercase()) }
    var idNumber by rememberSaveable { mutableStateOf("Chưa cập nhật") }
    var dob by rememberSaveable { mutableStateOf("—") }
    var gender by rememberSaveable { mutableStateOf("—") }
    var nationality by rememberSaveable { mutableStateOf("Việt Nam") }
    var placeOfOrigin by rememberSaveable { mutableStateOf("Chưa cập nhật") }
    var placeOfResidence by rememberSaveable { mutableStateOf("Chưa cập nhật") }
    var issueDate by rememberSaveable { mutableStateOf("—") }
    var expiryDate by rememberSaveable { mutableStateOf("—") }
    var issuePlace by rememberSaveable { mutableStateOf("Cục Cảnh sát QLHC về TTXH (C06 - BCA)") }
    var personalIdFeature by rememberSaveable { mutableStateOf("Chưa đối soát chip NFC") }
    var oldIdNumber by rememberSaveable { mutableStateOf("") }
    var ethnicity by rememberSaveable { mutableStateOf("") }
    var religion by rememberSaveable { mutableStateOf("") }
    var fatherName by rememberSaveable { mutableStateOf("") }
    var motherName by rememberSaveable { mutableStateOf("") }
    var spouseName by rememberSaveable { mutableStateOf("") }
    var dataGroupsRead by rememberSaveable { mutableStateOf("") }
    var chipReadAt by rememberSaveable { mutableStateOf("") }
    var statusLabel by rememberSaveable { mutableStateOf("CHƯA XÁC THỰC") }
    var chipVerified by rememberSaveable { mutableStateOf(false) }
    var chipPhotoBase64 by remember { mutableStateOf<String?>(null) }
    var mrzRaw by rememberSaveable { mutableStateOf<String?>(null) }
    var showHistoryDialog by remember { mutableStateOf(false) }
    var showKycImagesDialog by remember { mutableStateOf(false) }
    var loadingKycImages by remember { mutableStateOf(false) }
    var frontCardPhoto by remember { mutableStateOf<String?>(null) }
    var backCardPhoto by remember { mutableStateOf<String?>(null) }
    var verificationDecision by rememberSaveable { mutableStateOf("") }
    var verificationReason by rememberSaveable { mutableStateOf("") }
    var verificationTier by rememberSaveable { mutableStateOf("") }
    var livenessScore by rememberSaveable { mutableStateOf("") }
    var faceSimilarity by rememberSaveable { mutableStateOf("") }

    LaunchedEffect(Unit) {
        coroutineScope {
            val localChipData = mutableMapOf<String, String>()
            var currentUserId = ""
            var chipOwner = ""
            var ownerConfirmed = false
            // 1. Đọc dữ liệu đã xác thực từ chip NFC / OCR trong bộ nhớ cục bộ trước (giống Flutter)
            if (tokenStore != null) {
                suspend fun local(key: String): String? =
                    runCatching { tokenStore.getValue(key) }.getOrNull()?.trim()?.takeIf { it.isNotEmpty() }
                suspend fun localChip(key: String): String? = local(key)?.also { localChipData[key] = it }
                currentUserId = local(SessionKeys.USER_ID).orEmpty()
                chipOwner = local("chip_owner_user_id").orEmpty()
                val savedName = local(SessionKeys.FULL_NAME).orEmpty()
                val normalizedSavedName = savedName.trim().uppercase().replace(Regex("\\s+"), " ")
                val normalizedSessionName = session.fullName.trim().uppercase().replace(Regex("\\s+"), " ")
                val isDifferentOwner = currentUserId.isNotEmpty() &&
                    chipOwner.isNotEmpty() && chipOwner != currentUserId
                ownerConfirmed = !isDifferentOwner && (chipOwner == currentUserId && currentUserId.isNotEmpty() ||
                    chipOwner.isBlank() && normalizedSavedName.isNotEmpty() && normalizedSavedName == normalizedSessionName)
                if (!isDifferentOwner) {
                    localChip(SessionKeys.FULL_NAME)?.let { fullName = it.uppercase() }
                    localChip("citizen_id")?.let { idNumber = it }
                    localChip("old_id_number")?.let { oldIdNumber = it }
                    localChip("date_of_birth")?.let { dob = formatIsoDateDisplay(it) }
                    localChip("gender")?.let { gender = it }
                    localChip("nationality")?.let { nationality = it }
                    localChip("ethnicity")?.let { ethnicity = it }
                    localChip("religion")?.let { religion = it }
                    localChip("place_of_origin")?.let { placeOfOrigin = it }
                    localChip("place_of_residence")?.let { placeOfResidence = it }
                    localChip("personal_identification")?.let { personalIdFeature = it }
                    localChip("issue_date")?.let { issueDate = formatIsoDateDisplay(it) }
                    localChip("expiry_date")?.let { expiryDate = formatIsoDateDisplay(it) }
                    localChip("issuing_authority")?.let { issuePlace = it }
                    localChip("father_name")?.let { fatherName = it }
                    localChip("mother_name")?.let { motherName = it }
                    localChip("spouse_name")?.let { spouseName = it }
                    localChip("data_groups_read")?.let { dataGroupsRead = it }
                    localChip("chip_read_at")?.let { chipReadAt = it }
                    localChip("mrz_raw_lines")?.let { mrzRaw = it }
                    localChip("chip_photo_base64")?.let { chipPhotoBase64 = it }
                    val st = localChip("profile_kyc_status") ?: localChip("verification_status")
                    if (st != null) {
                        statusLabel = st
                        chipVerified = st.equals("ĐÃ XÁC THỰC", ignoreCase = true) ||
                            st.equals("VERIFIED", ignoreCase = true) ||
                            st.equals("APPROVED", ignoreCase = true)
                    }
                }
            }

            val kycDeferred = async { repository.getKycStatus(includeChipPhoto = chipPhotoBase64 == null) }
            val userDeferred = async { repository.getUserProfile() }
            when (val res = kycDeferred.await()) {
                is AppResult.Success -> {
                    val obj = res.data
                    if (obj != null) {
                        val ocr = obj["ocrExtractedData"] as? JsonObject
                        fun kycField(vararg keys: String): String? {
                            for (k in keys) {
                                ocr?.str(k)?.takeIf { it.isNotBlank() }?.let { return it }
                                obj.str(k)?.takeIf { it.isNotBlank() }?.let { return it }
                            }
                            return null
                        }
                        kycField("fullName")?.let { fullName = it.uppercase() }
                        kycField("documentNumber", "idNumber", "cccdNumber")?.let { idNumber = it }
                        kycField("dateOfBirth", "dob")?.let { dob = formatIsoDateDisplay(it) }
                        kycField("gender")?.let { gender = it }
                        kycField("nationality")?.let { nationality = it }
                        kycField("placeOfOrigin", "homeTown")?.let { placeOfOrigin = it }
                        kycField("placeOfResidence", "address")?.let { placeOfResidence = it }
                        kycField("issueDate", "issuedDate")?.let { issueDate = formatIsoDateDisplay(it) }
                        kycField("expiryDate")?.let { expiryDate = formatIsoDateDisplay(it) }
                        kycField("issuingAuthority", "issuePlace")?.let { issuePlace = it }
                        kycField("personalIdentification")?.let { personalIdFeature = it }
                        kycField("oldDocumentNumber", "oldIdNumber")?.let { oldIdNumber = it }
                        kycField("ethnicity")?.let { ethnicity = it }
                        kycField("religion")?.let { religion = it }
                        kycField("fatherName")?.let { fatherName = it }
                        kycField("motherName")?.let { motherName = it }
                        kycField("spouseName")?.let { spouseName = it }
                        (ocr?.get("dataGroupsRead") as? JsonArray)
                            ?.mapNotNull { (it as? JsonPrimitive)?.contentOrNull }
                            ?.takeIf { it.isNotEmpty() }
                            ?.joinToString(", ")
                            ?.let { dataGroupsRead = it }
                        (ocr?.str("chipReadAt") ?: obj.str("chipReadAt") ?: obj.str("verifiedAt") ?: obj.str("createdAt"))
                            ?.takeIf { it.isNotBlank() }?.let { chipReadAt = it }
                        val mrzFromArray = (ocr?.get("mrzRawLines") as? JsonArray)
                            ?.mapNotNull { (it as? JsonPrimitive)?.contentOrNull }
                            ?.takeIf { it.isNotEmpty() }
                            ?.joinToString("\n")
                        (mrzFromArray ?: kycField("mrz", "mrzRaw"))?.let { mrzRaw = it }
                        (obj.str("chipPhotoBase64") ?: obj.str("dg2PhotoBase64") ?: ocr?.str("chipPhotoBase64"))
                            ?.takeIf { it.isNotBlank() }?.let { chipPhotoBase64 = it }
                        obj.str("decision")?.let { verificationDecision = it }
                        obj.str("rejectReason")?.let { verificationReason = it }
                        (obj.str("currentKycTier") ?: obj.str("kycTier"))?.let { verificationTier = it }
                        (obj["livenessScore"] as? JsonPrimitive)?.doubleOrNull?.let { livenessScore = "${(it * 100).toInt()}%" }
                        (obj["faceSimilarity"] as? JsonPrimitive)?.doubleOrNull?.let { faceSimilarity = "${(it * 100).toInt()}%" }
                        val st = obj.str("verificationStatus") ?: obj.str("status") ?: obj.str("kycStatus")
                        if (st != null) {
                            chipVerified = st.equals("VERIFIED", ignoreCase = true) ||
                                st.equals("APPROVED", ignoreCase = true)
                            statusLabel = when (st.uppercase()) {
                                "APPROVED", "VERIFIED" -> "ĐÃ XÁC THỰC"
                                "PENDING", "MANUAL_REVIEW" -> "CHỜ DUYỆT"
                                "REJECTED" -> "BỊ TỪ CHỐI"
                                "CHIP_CAPTURED" -> "CHỜ XÁC THỰC MẶT"
                                else -> "CHƯA XÁC THỰC"
                            }
                        } else if (chipPhotoBase64 != null && idNumber != "Chưa cập nhật") {
                            statusLabel = "CHỜ XÁC THỰC MẶT"
                        }
                    }
                }
                is AppResult.Failure -> Unit
            }
            if (chipPhotoBase64.isNullOrBlank()) {
                when (val chipImgRes = repository.getKycImageBase64("chip")) {
                    is AppResult.Success -> chipImgRes.data?.takeIf { it.isNotBlank() }?.let { chipPhotoBase64 = it }
                    is AppResult.Failure -> Unit
                }
                if (chipPhotoBase64.isNullOrBlank()) {
                    when (val portraitRes = repository.getKycImageBase64("portrait")) {
                        is AppResult.Success -> portraitRes.data?.takeIf { it.isNotBlank() }?.let { chipPhotoBase64 = it }
                        is AppResult.Failure -> Unit
                    }
                }
            }
            when (val meRes = userDeferred.await()) {
                is AppResult.Success -> {
                    val u = meRes.data
                    u.str("fullName")?.takeIf { it.isNotBlank() && fullName.isBlank() }?.let { fullName = it.uppercase() }
                    (u.str("identityCardNumber") ?: u.str("citizenId") ?: u.str("nationalId") ?: u.str("documentNumber") ?: u.str("idNumber"))
                        ?.takeIf { it.isNotBlank() && idNumber == "Chưa cập nhật" }?.let { idNumber = it }
                    u.str("dateOfBirth")?.takeIf { it.isNotBlank() && dob == "—" }?.let { dob = formatIsoDateDisplay(it) }
                    u.str("gender")?.takeIf { it.isNotBlank() && gender == "—" }?.let { gender = it }
                    u.str("address")?.takeIf { it.isNotBlank() && placeOfResidence == "Chưa cập nhật" }?.let { placeOfResidence = it }
                    u.str("identityCardIssuedDate")?.takeIf { it.isNotBlank() && issueDate == "—" }?.let { issueDate = formatIsoDateDisplay(it) }
                    u.str("identityCardIssuedPlace")?.takeIf { it.isNotBlank() }?.let { issuePlace = it }
                }
                is AppResult.Failure -> Unit
            }

            val localDocument = localChipData["citizen_id"]?.takeIf { it.filter(Char::isDigit).length == 12 }
            val kycStatus = localChipData["profile_kyc_status"] ?: localChipData["verification_status"]
            val hasRemoteDocument = idNumber != "Chưa cập nhật" && idNumber.isNotBlank()
            if (ownerConfirmed && localDocument != null &&
                (!hasRemoteDocument || kycStatus.isNullOrBlank() || kycStatus.equals("NOT_SUBMITTED", true))
            ) {
                val localName = localChipData[SessionKeys.FULL_NAME].orEmpty()
                val nfcData = buildMap<String, Any?> {
                    put("source", "NFC_CHIP")
                    put("documentNumber", localDocument)
                    put("fullName", localName)
                    mapOf(
                        "date_of_birth" to "dateOfBirth",
                        "gender" to "gender",
                        "nationality" to "nationality",
                        "place_of_origin" to "placeOfOrigin",
                        "place_of_residence" to "placeOfResidence",
                        "personal_identification" to "personalIdentification",
                        "expiry_date" to "expiryDate",
                        "issue_date" to "issueDate",
                        "issuing_authority" to "issuingAuthority",
                        "old_id_number" to "oldDocumentNumber",
                        "ethnicity" to "ethnicity",
                        "religion" to "religion",
                        "father_name" to "fatherName",
                        "mother_name" to "motherName",
                        "spouse_name" to "spouseName",
                        "chip_read_at" to "chipReadAt",
                        "chip_auth_method" to "chipAuthMethod",
                    ).forEach { (localKey, remoteKey) -> localChipData[localKey]?.let { put(remoteKey, it) } }
                    localChipData["mrz_raw_lines"]?.let { put("mrzRawLines", it.lines().filter(String::isNotBlank)) }
                    localChipData["data_groups_read"]?.let { put("dataGroupsRead", it.split(',').map(String::trim).filter(String::isNotBlank)) }
                }
                when (val sync = repository.syncKycNfc(
                    documentNumber = localDocument,
                    nfcData = nfcData,
                    chipPhotoBase64 = localChipData["chip_photo_base64"],
                )) {
                    is AppResult.Success -> {
                        sync.data?.str("verificationStatus")?.let { syncedStatus ->
                            tokenStore?.putValue("profile_kyc_status", syncedStatus)
                            tokenStore?.putValue(
                                SessionKeys.KYC_VERIFIED,
                                (syncedStatus.equals("APPROVED", true) || syncedStatus.equals("VERIFIED", true)).toString(),
                            )
                            statusLabel = when (syncedStatus.uppercase()) {
                                "APPROVED", "VERIFIED" -> "ĐÃ XÁC THỰC"
                                "PENDING", "MANUAL_REVIEW" -> "CHỜ DUYỆT"
                                "REJECTED" -> "BỊ TỪ CHỐI"
                                else -> "CHỜ XÁC THỰC MẶT"
                            }
                        }
                    }
                    is AppResult.Failure -> Unit
                }
            }
        }
    }

    val chipBitmap = remember(chipPhotoBase64) {
        chipPhotoBase64?.let { raw ->
            runCatching {
                val clean = raw.substringAfter("base64,", raw)
                val bytes = Base64.decode(clean, Base64.DEFAULT)
                BitmapFactory.decodeByteArray(bytes, 0, bytes.size)?.asImageBitmap()
            }.getOrNull()
        }
    }

    val mrzLines = remember(idNumber, dob, gender, expiryDate, fullName, mrzRaw) {
        val raw = mrzRaw
        if (!raw.isNullOrBlank() && raw.contains("\n")) {
            raw.lines().filter { it.isNotBlank() }.take(3)
        } else {
            buildIcaoTd1Mrz(
                idNumber = idNumber,
                dobDisplay = dob,
                gender = gender,
                expiryDisplay = expiryDate,
                fullName = fullName,
            )
        }
    }

    Column(modifier = Modifier.fillMaxSize()) {
        ProfileScaffoldAppBar(
            title = "Giấy tờ tùy thân",
            onBack = onBack,
            onHome = onHome,
            actions = {
                IconButton(onClick = { showHistoryDialog = true }) {
                    Icon(Icons.Rounded.History, contentDescription = "Lịch sử đối soát", tint = tokens.textPrimary, modifier = Modifier.size(20.dp))
                }
            },
        )

        LazyColumn(
            modifier = Modifier.weight(1f),
            contentPadding = PaddingValues(start = 16.dp, top = 8.dp, end = 16.dp, bottom = 36.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            // Hero Overlap Card
            item {
                ProfileHeroOverlapCard(
                    badgeSize = 86.dp,
                    topBadge = {
                        if (chipBitmap != null) {
                            Box(
                                modifier = Modifier
                                    .size(86.dp)
                                    .shadow(8.dp, CircleShape)
                                    .clip(CircleShape)
                                    .border(3.5.dp, Color.White, CircleShape),
                            ) {
                                Image(
                                    bitmap = chipBitmap,
                                    contentDescription = "Ảnh chip DG2",
                                    contentScale = ContentScale.Crop,
                                    modifier = Modifier.fillMaxSize(),
                                )
                            }
                        } else {
                            ProfileHeroEmblemBadge(
                                icon = Icons.Rounded.Badge,
                                size = 86.dp,
                                trailingBadge = {
                                    Box(
                                        modifier = Modifier
                                            .size(26.dp)
                                            .clip(CircleShape)
                                            .background(if (chipVerified) Color(0xFF10B981) else Color(0xFFF59E0B))
                                            .border(2.dp, Color.White, CircleShape),
                                        contentAlignment = Alignment.Center,
                                    ) {
                                        Icon(Icons.Rounded.VerifiedUser, contentDescription = null, tint = Color.White, modifier = Modifier.size(15.dp))
                                    }
                                },
                            )
                        }
                    },
                ) {
                    Column(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalAlignment = Alignment.CenterHorizontally,
                    ) {
                        Text(fullName, fontSize = 18.sp, fontWeight = FontWeight.ExtraBold, color = tokens.textPrimary)
                        Spacer(modifier = Modifier.height(3.dp))
                        Row(
                            modifier = Modifier
                                .clip(RoundedCornerShape(8.dp))
                                .clickable {
                                    val cm = context.getSystemService(ClipboardManager::class.java)
                                    cm?.setPrimaryClip(ClipData.newPlainText("CCCD", idNumber))
                                    Toast.makeText(context, "Đã sao chép số CCCD: $idNumber", Toast.LENGTH_SHORT).show()
                                }
                                .padding(horizontal = 8.dp, vertical = 3.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(5.dp),
                        ) {
                            Text(
                                text = "Số CCCD: $idNumber",
                                style = MaterialTheme.typography.bodyMedium.withTabularFigures().copy(fontWeight = FontWeight.SemiBold),
                                color = tokens.brandPrimaryText,
                            )
                            Icon(Icons.Rounded.ContentCopy, contentDescription = null, tint = tokens.brandPrimaryText, modifier = Modifier.size(14.dp))
                        }

                        Spacer(modifier = Modifier.height(14.dp))

                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(10.dp),
                        ) {
                            ProfileStatusMiniTile(
                                icon = Icons.Rounded.Shield,
                                title = if (chipVerified) "Đã đối soát C06" else "Chưa đối soát",
                                subtitle = "Chip NFC ICAO",
                                iconColor = if (chipVerified) Color(0xFF10B981) else Color(0xFFD97706),
                                modifier = Modifier.weight(1f),
                            )
                            ProfileStatusMiniTile(
                                icon = Icons.Rounded.CalendarMonth,
                                title = "Hiệu lực đến",
                                subtitle = expiryDate,
                                iconColor = tokens.brandPrimaryText,
                                modifier = Modifier.weight(1f),
                            )
                        }

                        Spacer(modifier = Modifier.height(12.dp))

                        ProfileHighlightActionBox(
                            label = "ĐỐI SOÁT CHIP NFC & QĐ 2345",
                            value = if (chipVerified) "Hợp lệ • C06" else "Cần quét chip",
                            linkText = if (showBackSide) "Xem mặt trước" else "Xem mặt sau",
                            onLinkClick = { showBackSide = !showBackSide },
                            ctaLabel = "Quét NFC",
                            onCtaClick = { onNavigate("nfc_cccd") },
                        )
                    }
                }
            }

            // Quick Actions Menu (5 items)
            item {
                ProfileActionMenuCard(
                    items = listOf(
                        ProfileActionMenuItemSpec(
                            icon = Icons.Rounded.Contactless,
                            title = "Cập nhật bằng quét chip NFC CCCD",
                            subtitle = "Đọc trực tiếp nhóm dữ liệu DG1, DG2, SOD",
                            onClick = { onNavigate("nfc_cccd") },
                        ),
                        ProfileActionMenuItemSpec(
                            icon = Icons.Rounded.FaceRetouchingNatural,
                            title = "Đối chiếu khuôn mặt với ảnh chip DG2",
                            subtitle = "Xác thực sinh trắc học theo QĐ 2345/NHNN",
                            onClick = { onNavigate("face_liveness") },
                        ),
                        ProfileActionMenuItemSpec(
                            icon = Icons.Rounded.FlipCameraAndroid,
                            title = if (showBackSide) "Lật sang Mặt trước thẻ CCCD" else "Lật sang Mặt sau & Mã MRZ ICAO",
                            onClick = { showBackSide = !showBackSide },
                        ),
                        ProfileActionMenuItemSpec(
                            icon = Icons.Rounded.Badge,
                            title = "Xem ảnh CCCD lưu trữ trên máy chủ",
                            subtitle = "Tải ảnh mặt trước & mặt sau từ hồ sơ eKYC",
                            onClick = {
                                showKycImagesDialog = true
                                scope.launch {
                                    loadingKycImages = true
                                    coroutineScope {
                                        val fDef = async { repository.getKycImageBase64("front") }
                                        val bDef = async { repository.getKycImageBase64("back") }
                                        when (val fRes = fDef.await()) {
                                            is AppResult.Success -> frontCardPhoto = fRes.data
                                            is AppResult.Failure -> Unit
                                        }
                                        when (val bRes = bDef.await()) {
                                            is AppResult.Success -> backCardPhoto = bRes.data
                                            is AppResult.Failure -> Unit
                                        }
                                    }
                                    loadingKycImages = false
                                }
                            },
                        ),
                        ProfileActionMenuItemSpec(
                            icon = Icons.Rounded.VerifiedUser,
                            title = "Xem hạn mức & Cấp độ eKYC",
                            onClick = { onNavigate("kyc_level") },
                        ),
                        ProfileActionMenuItemSpec(
                            icon = Icons.Rounded.ContentCopy,
                            title = "Sao chép số CCCD 12 chữ số",
                            trailingText = idNumber.takeLast(4).let { "•••$it" },
                            onClick = {
                                val cm = context.getSystemService(ClipboardManager::class.java)
                                cm?.setPrimaryClip(ClipData.newPlainText("CCCD", idNumber))
                                Toast.makeText(context, "Đã sao chép số CCCD", Toast.LENGTH_SHORT).show()
                            },
                        ),
                    ),
                )
            }

            // Interactive CCCD Chip Card Simulation
            item {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        ProfileSectionLabel("BẢN MÔ PHỎNG CCCD GẮN CHIP")
                        Text(
                            text = if (showBackSide) "Mặt sau (MRZ)" else "Mặt trước",
                            fontSize = 12.sp,
                            fontWeight = FontWeight.Bold,
                            color = tokens.brandPrimaryText,
                            modifier = Modifier
                                .clip(CircleShape)
                                .background(tokens.brandPrimary.copy(alpha = 0.10f))
                                .clickable { showBackSide = !showBackSide }
                                .padding(horizontal = 10.dp, vertical = 4.dp),
                        )
                    }

                    AnimatedContent(
                        targetState = showBackSide,
                        transitionSpec = { fadeIn() togetherWith fadeOut() },
                        label = "cccd_flip",
                    ) { isBack ->
                        if (!isBack) {
                            CccdFrontCard(
                                idNumber = idNumber,
                                fullName = fullName,
                                dob = dob,
                                gender = gender,
                                nationality = nationality,
                                placeOfOrigin = placeOfOrigin,
                                expiryDate = expiryDate,
                                chipBitmap = chipBitmap,
                                onFlip = { showBackSide = true },
                            )
                        } else {
                            CccdBackCard(
                                personalIdFeature = personalIdFeature,
                                issueDate = issueDate,
                                issuePlace = issuePlace,
                                mrzLines = mrzLines,
                                hasRealMrz = !mrzRaw.isNullOrBlank(),
                                onFlip = { showBackSide = false },
                            )
                        }
                    }
                }
            }

            // Detailed Electronic Identity Card
            item {
                Column {
                    ProfileSectionLabel("THÔNG TIN ĐỊNH DANH ĐIỆN TỬ")
                    ProfileSurfaceCard(contentPadding = PaddingValues(horizontal = 16.dp, vertical = 6.dp)) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(top = 8.dp, bottom = 6.dp),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text(
                                "Thông Tin Định Danh Điện Tử",
                                fontSize = 13.5.sp,
                                fontWeight = FontWeight.Bold,
                                color = tokens.brandPrimaryText,
                            )
                            Text(
                                statusLabel,
                                fontSize = 10.5.sp,
                                fontWeight = FontWeight.Bold,
                                color = if (chipVerified) Color(0xFF047857) else Color(0xFF92400E),
                                modifier = Modifier
                                    .clip(RoundedCornerShape(12.dp))
                                    .background(if (chipVerified) Color(0xFFD1FAE5) else Color(0xFFFEF3C7))
                                    .padding(horizontal = 8.dp, vertical = 3.dp),
                            )
                        }
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow("Số định danh cá nhân", idNumber, tabular = true)
                        if (oldIdNumber.isNotBlank()) {
                            HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                            ProfileInfoRow("Số CMND cũ", oldIdNumber, tabular = true)
                        }
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow("Họ và tên khai sinh", fullName.uppercase())
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow("Ngày sinh", dob, tabular = true)
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow("Giới tính", gender)
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow("Quốc tịch", nationality)
                        if (ethnicity.isNotBlank()) {
                            HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                            ProfileInfoRow("Dân tộc", ethnicity)
                        }
                        if (religion.isNotBlank()) {
                            HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                            ProfileInfoRow("Tôn giáo", religion)
                        }
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow("Quê quán", placeOfOrigin)
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow("Nơi thường trú", placeOfResidence)
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow("Ngày cấp", issueDate, tabular = true)
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow("Có giá trị đến", expiryDate, tabular = true)
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow("Nơi cấp", issuePlace)
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow("Đặc điểm nhận dạng", personalIdFeature)
                        if (fatherName.isNotBlank()) {
                            HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                            ProfileInfoRow("Họ tên cha", fatherName)
                        }
                        if (motherName.isNotBlank()) {
                            HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                            ProfileInfoRow("Họ tên mẹ", motherName)
                        }
                        if (spouseName.isNotBlank()) {
                            HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                            ProfileInfoRow("Họ tên vợ/chồng", spouseName)
                        }
                        if (chipReadAt.isNotBlank()) {
                            HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                            ProfileInfoRow("Ngày đọc chip", formatIsoDateDisplay(chipReadAt), tabular = true)
                        }
                        if (dataGroupsRead.isNotBlank()) {
                            HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                            ProfileInfoRow("Nhóm dữ liệu chip", dataGroupsRead)
                        }
                    }
                }
            }
        }
    }

    if (showHistoryDialog) {
        val historyRows = buildList {
            add("Trạng thái hồ sơ: $statusLabel")
            if (verificationDecision.isNotBlank()) add("Kết quả quyết định: $verificationDecision")
            if (verificationTier.isNotBlank()) add("Cấp eKYC: $verificationTier")
            if (chipReadAt.isNotBlank()) add("Thời điểm đọc chip: $chipReadAt")
            if (dataGroupsRead.isNotBlank()) add("Nhóm dữ liệu đã đọc: $dataGroupsRead")
            if (livenessScore.isNotBlank()) add("Điểm liveness: $livenessScore")
            if (faceSimilarity.isNotBlank()) add("Độ tương đồng khuôn mặt: $faceSimilarity")
            if (verificationReason.isNotBlank()) add("Lý do cần xử lý: $verificationReason")
            if (size == 1) add("Chưa có thêm kết quả đối soát từ máy chủ.")
        }
        AlertDialog(
            onDismissRequest = { showHistoryDialog = false },
            title = { Text("Nhật ký đối soát C06", fontWeight = FontWeight.Bold) },
            text = {
                Text(historyRows.joinToString("\n"))
            },
            confirmButton = {
                TextButton(onClick = { showHistoryDialog = false }) {
                    Text("Đóng", fontWeight = FontWeight.Bold)
                }
            },
        )
    }

    if (showKycImagesDialog) {
        val frontBmp = remember(frontCardPhoto) {
            frontCardPhoto?.let { raw ->
                runCatching {
                    val bytes = Base64.decode(raw.substringAfter("base64,", raw), Base64.DEFAULT)
                    BitmapFactory.decodeByteArray(bytes, 0, bytes.size)?.asImageBitmap()
                }.getOrNull()
            }
        }
        val backBmp = remember(backCardPhoto) {
            backCardPhoto?.let { raw ->
                runCatching {
                    val bytes = Base64.decode(raw.substringAfter("base64,", raw), Base64.DEFAULT)
                    BitmapFactory.decodeByteArray(bytes, 0, bytes.size)?.asImageBitmap()
                }.getOrNull()
            }
        }
        AlertDialog(
            onDismissRequest = { if (!loadingKycImages) showKycImagesDialog = false },
            title = { Text("Ảnh hồ sơ CCCD trên máy chủ", fontWeight = FontWeight.Bold) },
            text = {
                Column(
                    modifier = Modifier.verticalScroll(rememberScrollState()),
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    if (loadingKycImages) {
                        LinearProgressIndicator(modifier = Modifier.fillMaxWidth())
                    }
                    if (frontBmp != null) {
                        Text("Mặt trước CCCD", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                        Image(
                            bitmap = frontBmp,
                            contentDescription = "Ảnh mặt trước CCCD",
                            contentScale = ContentScale.Fit,
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(160.dp)
                                .clip(RoundedCornerShape(12.dp)),
                        )
                    }
                    if (backBmp != null) {
                        Text("Mặt sau CCCD", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                        Image(
                            bitmap = backBmp,
                            contentDescription = "Ảnh mặt sau CCCD",
                            contentScale = ContentScale.Fit,
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(160.dp)
                                .clip(RoundedCornerShape(12.dp)),
                        )
                    }
                    if (!loadingKycImages && frontBmp == null && backBmp == null) {
                        Text(
                            "Chưa có ảnh chụp mặt trước/mặt sau CCCD lưu trên máy chủ.",
                            fontSize = 13.sp,
                            color = tokens.textSecondary,
                        )
                    }
                }
            },
            confirmButton = {
                TextButton(enabled = !loadingKycImages, onClick = { showKycImagesDialog = false }) {
                    Text("Đóng", fontWeight = FontWeight.Bold)
                }
            },
        )
    }
}

@Composable
private fun CccdFrontCard(
    idNumber: String,
    fullName: String,
    dob: String,
    gender: String,
    nationality: String,
    placeOfOrigin: String,
    expiryDate: String,
    chipBitmap: androidx.compose.ui.graphics.ImageBitmap?,
    onFlip: () -> Unit,
) {
    val tokens = SenTheme.tokens
    Box(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(20.dp))
            .background(
                Brush.linearGradient(
                    listOf(
                        Color(0xFFE0F2FE),
                        Color(0xFFF0FDF4),
                        Color(0xFFFEF3C7).copy(alpha = 0.72f),
                    ),
                ),
            )
            .border(1.dp, tokens.brandPrimary.copy(alpha = 0.25f), RoundedCornerShape(20.dp))
            .clickable(onClick = onFlip)
            .padding(16.dp),
    ) {
        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Box(
                        modifier = Modifier
                            .size(28.dp)
                            .clip(CircleShape)
                            .background(Color(0xFFDC2626)),
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(Icons.Rounded.AccountBalance, contentDescription = null, tint = Color(0xFFFDE047), modifier = Modifier.size(16.dp))
                    }
                    Column {
                        Text("CỘNG HÒA XÃ HỘI CHỦ NGHĨA VIỆT NAM", fontSize = 9.5.sp, fontWeight = FontWeight.ExtraBold, color = Color(0xFF991B1B))
                        Text("CĂN CƯỚC CÔNG DÂN • Citizen Identity Card", fontSize = 10.sp, fontWeight = FontWeight.Bold, color = Color(0xFF0F172A))
                    }
                }
                Row(
                    modifier = Modifier
                        .clip(CircleShape)
                        .background(Color(0xFF047857))
                        .padding(horizontal = 8.dp, vertical = 3.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(4.dp),
                ) {
                    Icon(Icons.Rounded.Memory, contentDescription = null, tint = Color(0xFFFDE68A), modifier = Modifier.size(12.dp))
                    Text("C06 CHIP", fontSize = 9.5.sp, fontWeight = FontWeight.ExtraBold, color = Color.White)
                }
            }

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(12.dp),
                verticalAlignment = Alignment.Top,
            ) {
                Box(
                    modifier = Modifier
                        .size(width = 76.dp, height = 98.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(Color(0xFFE2E8F0))
                        .border(1.dp, Color.White, RoundedCornerShape(12.dp)),
                    contentAlignment = Alignment.Center,
                ) {
                    if (chipBitmap != null) {
                        Image(
                            bitmap = chipBitmap,
                            contentDescription = "Ảnh chân dung DG2",
                            contentScale = ContentScale.Crop,
                            modifier = Modifier.fillMaxSize(),
                        )
                    } else {
                        Icon(Icons.Rounded.Person, contentDescription = null, tint = Color(0xFF64748B), modifier = Modifier.size(42.dp))
                    }
                    Box(
                        modifier = Modifier
                            .align(Alignment.BottomCenter)
                            .fillMaxWidth()
                            .background(Color.Black.copy(alpha = 0.55f))
                            .padding(vertical = 2.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text(if (chipBitmap != null) "DG2" else "NFC", fontSize = 9.sp, fontWeight = FontWeight.Bold, color = Color.White)
                    }
                }

                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text("Số / No.", fontSize = 9.5.sp, color = Color(0xFF475569))
                    Text(
                        text = idNumber,
                        style = MaterialTheme.typography.titleMedium.withTabularFigures().copy(fontSize = 15.5.sp, fontWeight = FontWeight.ExtraBold),
                        color = Color(0xFFB91C1C),
                    )
                    Text("Họ và tên / Full name", fontSize = 9.5.sp, color = Color(0xFF475569))
                    Text(fullName, fontSize = 13.5.sp, fontWeight = FontWeight.ExtraBold, color = Color(0xFF0F172A), maxLines = 1, overflow = TextOverflow.Ellipsis)
                    Text("Ngày sinh: $dob  •  Giới tính: $gender", style = MaterialTheme.typography.bodySmall.withTabularFigures().copy(fontSize = 11.sp), color = Color(0xFF1E293B))
                    Text("Quốc tịch: $nationality", fontSize = 11.sp, color = Color(0xFF1E293B))
                    Text("Quê quán: $placeOfOrigin", fontSize = 10.5.sp, color = Color(0xFF334155), maxLines = 2, overflow = TextOverflow.Ellipsis)
                }
            }

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    text = "Có giá trị đến: $expiryDate",
                    style = MaterialTheme.typography.labelSmall.withTabularFigures().copy(fontWeight = FontWeight.Bold),
                    color = Color(0xFF0F172A),
                )
                Text("Chạm thẻ để xem mặt sau ↻", fontSize = 10.5.sp, fontWeight = FontWeight.SemiBold, color = Color(0xFF0369A1))
            }
        }
    }
}

@Composable
private fun CccdBackCard(
    personalIdFeature: String,
    issueDate: String,
    issuePlace: String,
    mrzLines: List<String>,
    hasRealMrz: Boolean,
    onFlip: () -> Unit,
) {
    Box(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(20.dp))
            .background(
                Brush.linearGradient(
                    listOf(Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF334155)),
                ),
            )
            .border(1.dp, Color(0xFFF59E0B).copy(alpha = 0.45f), RoundedCornerShape(20.dp))
            .clickable(onClick = onFlip)
            .padding(16.dp),
    ) {
        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Box(
                        modifier = Modifier
                            .size(width = 38.dp, height = 28.dp)
                            .clip(RoundedCornerShape(6.dp))
                            .background(Brush.linearGradient(listOf(Color(0xFFFDE68A), Color(0xFFD97706)))),
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(Icons.Rounded.Memory, contentDescription = null, tint = Color(0xFF78350F), modifier = Modifier.size(18.dp))
                    }
                    Text(
                        text = if (hasRealMrz) "DG1 MRZ THẬT" else "ICAO 9303 CHIP",
                        fontSize = 10.5.sp,
                        fontWeight = FontWeight.ExtraBold,
                        color = Color(0xFFFDE68A),
                        letterSpacing = 0.6.sp,
                    )
                }
                Text("Chạm để lật ↻", fontSize = 10.5.sp, color = Color.White.copy(alpha = 0.78f))
            }

            Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                Text("Đặc điểm nhân dạng: $personalIdFeature", fontSize = 11.5.sp, color = Color.White.copy(alpha = 0.9f))
                Text("Ngày cấp: $issueDate  •  $issuePlace", style = MaterialTheme.typography.bodySmall.withTabularFigures().copy(fontSize = 11.sp), color = Color.White.copy(alpha = 0.78f))
            }

            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(12.dp))
                    .background(Color.Black.copy(alpha = 0.42f))
                    .border(0.75.dp, Color.White.copy(alpha = 0.14f), RoundedCornerShape(12.dp))
                    .padding(horizontal = 10.dp, vertical = 9.dp),
                verticalArrangement = Arrangement.spacedBy(2.dp),
            ) {
                mrzLines.forEach { line ->
                    Text(
                        text = line,
                        fontFamily = FontFamily.Monospace,
                        fontSize = 10.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = Color(0xFFE2E8F0),
                        maxLines = 1,
                        overflow = TextOverflow.Clip,
                    )
                }
            }
        }
    }
}

/**
 * Sinh chuẩn 3 dòng MRZ ICAO 9303 TD1 (30 ký tự/dòng) với check digit Modulo-10 trọng số [7, 3, 1].
 */
private fun buildIcaoTd1Mrz(
    idNumber: String,
    dobDisplay: String,
    gender: String,
    expiryDisplay: String,
    fullName: String,
): List<String> {
    val digitsOnly = idNumber.filter { it.isDigit() }.padStart(12, '0').takeLast(12)
    val doc9 = digitsOnly.takeLast(9)
    val docCheck = icaoCheckDigit(doc9)
    val line1 = ("IDVNM$doc9$docCheck$digitsOnly").padEnd(30, '<').take(30)

    val dobYyMmDd = toMrzDate(dobDisplay, "980815")
    val dobCheck = icaoCheckDigit(dobYyMmDd)
    val sex = if (gender.contains("Nữ", ignoreCase = true) || gender.equals("F", ignoreCase = true)) "F" else "M"
    val expYyMmDd = toMrzDate(expiryDisplay, "380815")
    val expCheck = icaoCheckDigit(expYyMmDd)
    val composite = "$doc9$docCheck${digitsOnly.padEnd(15, '<').take(15)}$dobYyMmDd$dobCheck$expYyMmDd$expCheck"
    val finalCheck = icaoCheckDigit(composite)
    val line2 = ("$dobYyMmDd$dobCheck$sex$expYyMmDd$expCheck" + "VNM" + "<<<<<<<<<<<" + finalCheck).take(30)

    val asciiName = Normalizer.normalize(fullName, Normalizer.Form.NFD)
        .replace(Regex("\\p{InCombiningDiacriticalMarks}+"), "")
        .replace('Đ', 'D')
        .replace('đ', 'D')
        .uppercase()
        .replace(Regex("[^A-Z ]"), "")
        .trim()
    val parts = asciiName.split(Regex("\\s+")).filter { it.isNotBlank() }
    val surname = parts.firstOrNull() ?: "SENHONG"
    val given = parts.drop(1).joinToString("<")
    val line3 = ("$surname<<$given").padEnd(30, '<').take(30)
    return listOf(line1, line2, line3)
}

private fun toMrzDate(display: String, fallback: String): String {
    val parts = display.trim().split("/", "-")
    if (parts.size == 3) {
        return if (parts[0].length == 4) {
            "${parts[0].takeLast(2)}${parts[1].padStart(2, '0')}${parts[2].padStart(2, '0')}"
        } else {
            "${parts[2].takeLast(2)}${parts[1].padStart(2, '0')}${parts[0].padStart(2, '0')}"
        }
    }
    return fallback
}

private fun icaoCheckDigit(input: String): Int {
    val weights = intArrayOf(7, 3, 1)
    var sum = 0
    input.forEachIndexed { idx, ch ->
        val value = when {
            ch in '0'..'9' -> ch - '0'
            ch in 'A'..'Z' -> ch - 'A' + 10
            else -> 0
        }
        sum += value * weights[idx % 3]
    }
    return sum % 10
}
