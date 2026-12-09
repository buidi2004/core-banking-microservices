package com.senhong.bank.nativeapp.feature.settings

import android.widget.Toast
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
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Help
import androidx.compose.material.icons.automirrored.rounded.ReceiptLong
import androidx.compose.material.icons.rounded.AccountBalance
import androidx.compose.material.icons.rounded.AccountBalanceWallet
import androidx.compose.material.icons.rounded.Badge
import androidx.compose.material.icons.rounded.BarChart
import androidx.compose.material.icons.rounded.CardGiftcard
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.ConfirmationNumber
import androidx.compose.material.icons.rounded.Contactless
import androidx.compose.material.icons.rounded.CreditCard
import androidx.compose.material.icons.rounded.DarkMode
import androidx.compose.material.icons.rounded.Description
import androidx.compose.material.icons.rounded.Devices
import androidx.compose.material.icons.rounded.EventRepeat
import androidx.compose.material.icons.rounded.FaceRetouchingNatural
import androidx.compose.material.icons.rounded.FlashOn
import androidx.compose.material.icons.rounded.Group
import androidx.compose.material.icons.rounded.Key
import androidx.compose.material.icons.rounded.LightMode
import androidx.compose.material.icons.rounded.NotificationsNone
import androidx.compose.material.icons.rounded.Palette
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.PhoneAndroid
import androidx.compose.material.icons.rounded.ReportProblem
import androidx.compose.material.icons.rounded.RequestQuote
import androidx.compose.material.icons.rounded.Savings
import androidx.compose.material.icons.rounded.Security
import androidx.compose.material.icons.rounded.ShoppingBag
import androidx.compose.material.icons.rounded.SupportAgent
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.LaunchedEffect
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
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.senhong.bank.core.data.api.FaqItemDto
import com.senhong.bank.core.data.api.SessionDeviceDto
import com.senhong.bank.core.data.repository.ProfileSupportRepository
import com.senhong.bank.core.designsystem.components.LiquidGlassBottomBarClearance
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.components.SenInnerTopBar
import com.senhong.bank.core.designsystem.kits.GlassSearchBar
import com.senhong.bank.core.designsystem.kits.GlassSettingsScaffold
import com.senhong.bank.core.designsystem.kits.SenAssetImage
import com.senhong.bank.core.designsystem.kits.SenMediaPaths
import com.senhong.bank.core.designsystem.kits.SettingsKeyValueRow
import com.senhong.bank.core.designsystem.kits.SettingsSectionCard
import com.senhong.bank.core.designsystem.theme.AppButtonFinish
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.SenThemePresets
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.AppResult
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonPrimitive

private data class MoreMenuItem(
    val title: String,
    val subtitle: String,
    val icon: ImageVector,
    val group: String,
    val route: String,
)

private val MORE_MENU_CATALOG = listOf(
    // Tài chính & Nguồn tiền
    MoreMenuItem("Quản lý thẻ Sen Hồng (Visa / Napas)", "Khóa/mở thẻ, hạn mức thanh toán, phát hành thẻ ảo", Icons.Rounded.CreditCard, "Tài chính & Nguồn tiền", "tab:cards"),
    MoreMenuItem("Nguồn tiền & Phương thức thanh toán", "Quản lý nguồn tiền trích nợ & mặc định", Icons.Rounded.AccountBalanceWallet, "Tài chính & Nguồn tiền", "payment_methods"),
    MoreMenuItem("Tài khoản ngân hàng liên kết", "Nạp rút tiền nhanh 24/7 qua Napas & VietQR", Icons.Rounded.AccountBalance, "Tài chính & Nguồn tiền", "bank_cards"),
    MoreMenuItem("Chia tiền & Nhắc chuyển tiền", "Gửi yêu cầu thu tiền & thanh toán yêu cầu bạn bè", Icons.Rounded.RequestQuote, "Tài chính & Nguồn tiền", "money_requests"),
    MoreMenuItem("Danh bạ người thụ hưởng", "Quản lý tài khoản chuyển tiền đã lưu", Icons.Rounded.Group, "Tài chính & Nguồn tiền", "beneficiaries"),
    MoreMenuItem("Chuyển tiền định kỳ & Tự động", "Quản lý và hủy lịch chuyển khoản hẹn giờ", Icons.Rounded.EventRepeat, "Tài chính & Nguồn tiền", "scheduled_transfers"),
    MoreMenuItem("Tiết kiệm Sen Lộc Phát Online", "Lãi suất dẫn đầu tới 7.4%/năm, tất toán 24/7", Icons.Rounded.Savings, "Tài chính & Nguồn tiền", "savings"),
    MoreMenuItem("Hồ sơ cá nhân & Cấp độ eKYC", "Hội viên Sen V-Gold · Đối soát chip C06 QĐ 2345", Icons.Rounded.Person, "Tài chính & Nguồn tiền", "profile"),
    MoreMenuItem("Hạn mức giao dịch & Cấp độ eKYC", "Tùy chỉnh hạn mức ngày, chuẩn nâng cấp Cấp 3", Icons.Rounded.BarChart, "Tài chính & Nguồn tiền", "kyc_level"),
    MoreMenuItem("Hồ sơ CCCD & Sinh trắc học", "Thông tin giấy tờ tùy thân & chip C06 QĐ 2345", Icons.Rounded.Badge, "Tài chính & Nguồn tiền", "identity_document"),
    MoreMenuItem("Xác thực khuôn mặt (eKYC Liveness)", "Active Liveness 3 thử thách CameraX chuẩn QĐ 2345", Icons.Rounded.FaceRetouchingNatural, "Tài chính & Nguồn tiền", "face_liveness"),
    MoreMenuItem("Đọc chip CCCD gắn chip (NFC eKYC)", "Chuẩn ICAO 9303 PACE/BAC trực tiếp Native", Icons.Rounded.Contactless, "Tài chính & Nguồn tiền", "nfc_cccd"),
    MoreMenuItem("Vay tiêu dùng siêu tốc", "Hạn mức duyệt sẵn đến 50 triệu giải ngân 15 phút", Icons.Rounded.FlashOn, "Tài chính & Nguồn tiền", "loans"),
    // Tiện ích đời sống
    MoreMenuItem("Thanh toán hóa đơn thiết yếu", "Điện EVN, Nước sinh hoạt, Internet, Auto-Debit", Icons.AutoMirrored.Rounded.ReceiptLong, "Tiện ích đời sống", "bills"),
    MoreMenuItem("Nạp tiền điện thoại (Top-up)", "Chiết khấu 3% Viettel, VinaPhone, MobiFone", Icons.Rounded.PhoneAndroid, "Tiện ích đời sống", "topup"),
    MoreMenuItem("Vé số Vietlott & Vua Xổ Số", "Mega 6/45, Power 6/55 trúng thưởng tự động", Icons.Rounded.ConfirmationNumber, "Tiện ích đời sống", "vietlott"),
    MoreMenuItem("Chuyển tiền quốc tế FX / SWIFT", "Tỷ giá cạnh tranh, gửi kiều hối đa ngoại tệ", Icons.Rounded.Description, "Tiện ích đời sống", "fx_swift"),
    MoreMenuItem("Đơn hàng Tiện ích & VAS", "Tra cứu đơn nạp data, thẻ game, vé máy bay", Icons.Rounded.ShoppingBag, "Tiện ích đời sống", "lifestyle_orders"),
    MoreMenuItem("Giới thiệu bạn bè nhận thưởng", "Nhận ngay 50.000đ khi mời bạn mới mở tài khoản", Icons.Rounded.CardGiftcard, "Tiện ích đời sống", "referral"),
    // Cài đặt chung
    MoreMenuItem("Cài đặt thông báo & Chuông Ting Ting", "Quản lý biến động số dư và cảnh báo bảo mật", Icons.Rounded.NotificationsNone, "Cài đặt chung", "notification_settings"),
    MoreMenuItem("Smart OTP & Chữ ký số PKI", "Bảo mật giao dịch đa lớp chuẩn Ed25519 HSM", Icons.Rounded.Key, "Cài đặt chung", "digital_signature"),
    MoreMenuItem("Bảo mật & Xác thực sinh trắc QĐ 2345", "Face Match, Đổi mật khẩu, 2FA & Khóa khẩn cấp", Icons.Rounded.VerifiedUser, "Cài đặt chung", "security_settings"),
    MoreMenuItem("Đổi mã PIN giao dịch bảo mật", "Cập nhật mã PIN 6 số dùng cho ký duyệt giao dịch", Icons.Rounded.Security, "Cài đặt chung", "change_pin"),
    MoreMenuItem("Quản lý phiên & Thiết bị đăng nhập", "Kiểm soát toàn bộ thiết bị đang kết nối tài khoản", Icons.Rounded.Devices, "Cài đặt chung", "devices"),
    MoreMenuItem("Giao diện Liquid Glass & Hiệu ứng", "6 chủ đề, OLED Dark, Hero Banner & Nền Đăng nhập", Icons.Rounded.Palette, "Cài đặt chung", "settings_theme"),
    // Hỗ trợ & Hợp tác
    MoreMenuItem("Trung tâm trợ giúp & Hotline 24/7", "Câu hỏi thường gặp, Ticket tra soát & tổng đài 1900 6868", Icons.AutoMirrored.Rounded.Help, "Hỗ trợ & Hợp tác", "help_center"),
    MoreMenuItem("Tra soát & Khiếu nại giao dịch", "Theo dõi tiến độ xử lý & nhật ký sự kiện", Icons.Rounded.ReportProblem, "Hỗ trợ & Hợp tác", "disputes"),
    MoreMenuItem("Trợ lý AI & Hỗ trợ trực tuyến", "Hỏi đáp RAG Streaming SSE 24/7 cùng SenAI", Icons.Rounded.SupportAgent, "Hỗ trợ & Hợp tác", "ai_chat"),
    MoreMenuItem("Điều khoản dịch vụ & Giấy phép NHNN", "Chính sách bảo mật, QĐ 2345 & Sổ cái kép bất biến", Icons.Rounded.Security, "Hỗ trợ & Hợp tác", "terms"),
)

/**
 * Tab Xem Thêm khớp 100% với `10_more_tab.png` & `more_screen.dart`:
 * - Top bar: Căn giữa `Tiện Ích & Dịch Vụ` + nút chuông thông báo.
 * - Thanh tìm kiếm lọc live toàn bộ tiện ích.
 * - Lưới 4 ô `Tiện ích trọng tâm`.
 * - Danh sách phân nhóm thoáng gọn không bọc khung rườm rà (`Tài chính & Nguồn tiền`, `Tiện ích đời sống`,
 *   `Cài đặt chung`, `Hỗ trợ & Hợp tác`).
 * - Nút `Đăng xuất tài khoản` viền đỏ mềm có hộp thoại xác nhận + footer `◆ SEN HỒNG DIGITAL BANK`.
 */
@Composable
fun MoreScreen(
    onOpenRoute: (String) -> Unit,
    onLogout: () -> Unit,
) {
    val tokens = SenTheme.tokens
    var searchQuery by rememberSaveable { mutableStateOf("") }
    var showLogoutConfirm by rememberSaveable { mutableStateOf(false) }

    val filtered = remember(searchQuery) {
        if (searchQuery.isBlank()) {
            MORE_MENU_CATALOG
        } else {
            MORE_MENU_CATALOG.filter {
                it.title.contains(searchQuery, ignoreCase = true) ||
                    it.subtitle.contains(searchQuery, ignoreCase = true)
            }
        }
    }

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .statusBarsPadding(),
        contentPadding = PaddingValues(
            start = 16.dp,
            top = 12.dp,
            end = 16.dp,
            bottom = LiquidGlassBottomBarClearance,
        ),
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        // Centered Header + Bell Icon
        item {
            Box(modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
                Text(
                    text = "Tiện Ích & Dịch Vụ",
                    fontSize = 20.sp,
                    fontWeight = FontWeight.Bold,
                    color = tokens.textPrimary,
                    modifier = Modifier.align(Alignment.Center),
                )
                Icon(
                    imageVector = Icons.Rounded.NotificationsNone,
                    contentDescription = "Thông báo",
                    tint = tokens.textPrimary,
                    modifier = Modifier
                        .align(Alignment.CenterEnd)
                        .size(24.dp)
                        .clickable { onOpenRoute("notifications") },
                )
            }
        }

        // Search bar
        item {
            GlassSearchBar(
                query = searchQuery,
                onQueryChange = { searchQuery = it },
                placeholder = "Tìm kiếm tiện ích, dịch vụ, hóa đơn, bảo mật...",
            )
        }

        if (searchQuery.isBlank()) {
            // Quick Actions 4-column Strip
            item {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text(
                        text = "Tiện ích trọng tâm",
                        fontSize = 17.sp,
                        fontWeight = FontWeight.Bold,
                        color = tokens.textPrimary,
                    )
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        listOf(
                            Triple("my_qr", "QR của tôi", Icons.Rounded.Contactless),
                            Triple("history", "Lịch sử GD", Icons.AutoMirrored.Rounded.ReceiptLong),
                            Triple("settings_theme", "Giao diện", Icons.Rounded.Palette),
                            Triple("ai_chat", "Trợ lý AI", Icons.Rounded.SupportAgent),
                        ).forEach { (route, label, icon) ->
                            Column(
                                modifier = Modifier
                                    .weight(1f)
                                    .clip(RoundedCornerShape(18.dp))
                                    .background(if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.88f))
                                    .border(0.75.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(18.dp))
                                    .clickable { onOpenRoute(route) }
                                    .padding(vertical = 12.dp, horizontal = 6.dp),
                                horizontalAlignment = Alignment.CenterHorizontally,
                                verticalArrangement = Arrangement.spacedBy(6.dp),
                            ) {
                                Box(
                                    modifier = Modifier
                                        .size(38.dp)
                                        .clip(CircleShape)
                                        .background(tokens.buttonSecondaryBg),
                                    contentAlignment = Alignment.Center,
                                ) {
                                    Icon(icon, contentDescription = label, tint = tokens.brandPrimary, modifier = Modifier.size(20.dp))
                                }
                                Text(
                                    text = label,
                                    fontSize = 11.5.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = tokens.textPrimary,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                )
                            }
                        }
                    }
                }
            }

            val groups = listOf(
                "Tài chính & Nguồn tiền",
                "Tiện ích đời sống",
                "Cài đặt chung",
                "Hỗ trợ & Hợp tác",
            )
            groups.forEach { groupName ->
                val itemsInGroup = MORE_MENU_CATALOG.filter { it.group == groupName }
                item {
                    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text(
                            text = groupName,
                            fontSize = 17.sp,
                            fontWeight = FontWeight.Bold,
                            color = tokens.textPrimary,
                            modifier = Modifier.padding(bottom = 4.dp),
                        )
                        itemsInGroup.forEach { item ->
                            MoreBorderlessRow(item = item, onClick = { onOpenRoute(item.route) })
                        }
                    }
                }
            }
        } else {
            item {
                Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(
                        text = "KẾT QUẢ TÌM KIẾM (${filtered.size})",
                        fontSize = 12.sp,
                        fontWeight = FontWeight.Bold,
                        color = tokens.textSecondary,
                    )
                    if (filtered.isEmpty()) {
                        Text(
                            text = "Không có dịch vụ nào khớp với \"$searchQuery\".",
                            style = MaterialTheme.typography.bodyMedium,
                            color = tokens.textSecondary,
                            modifier = Modifier.padding(vertical = 16.dp),
                        )
                    } else {
                        filtered.forEach { item ->
                            MoreBorderlessRow(item = item, onClick = { onOpenRoute(item.route) })
                        }
                    }
                }
            }
        }

        // Soft-red Logout Button + Footer (10_more_tab.png)
        item {
            Column(
                modifier = Modifier.fillMaxWidth(),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(16.dp),
            ) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(18.dp))
                        .background(if (tokens.isDark) Color(0xFF2B0B0E) else Color(0xFFFEF2F2))
                        .border(1.dp, Color(0xFFFECACA), RoundedCornerShape(18.dp))
                        .clickable { showLogoutConfirm = true }
                        .padding(vertical = 15.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    Text(
                        text = "Đăng xuất tài khoản",
                        style = MaterialTheme.typography.labelLarge.copy(fontWeight = FontWeight.Bold, fontSize = 15.sp),
                        color = Color(0xFFDC2626),
                    )
                }

                Text(
                    text = "◆  SEN HỒNG DIGITAL BANK",
                    style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.Bold, letterSpacing = 0.8.sp),
                    color = tokens.brandPrimary,
                )
            }
        }
    }

    if (showLogoutConfirm) {
        AlertDialog(
            onDismissRequest = { showLogoutConfirm = false },
            title = { Text("Đăng Xuất Tài Khoản?", fontWeight = FontWeight.Bold) },
            text = { Text("Bạn có chắc chắn muốn đăng xuất khỏi tài khoản Sen Hồng Bank trên thiết bị này?") },
            confirmButton = {
                TextButton(
                    onClick = {
                        showLogoutConfirm = false
                        onLogout()
                    },
                ) {
                    Text("Đăng Xuất", color = Color(0xFFDC2626), fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = {
                TextButton(onClick = { showLogoutConfirm = false }) {
                    Text("Hủy", fontWeight = FontWeight.SemiBold)
                }
            },
        )
    }
}

@Composable
private fun MoreBorderlessRow(item: MoreMenuItem, onClick: () -> Unit) {
    val tokens = SenTheme.tokens
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(14.dp))
            .clickable(onClick = onClick)
            .padding(vertical = 11.dp, horizontal = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Icon(
            imageVector = item.icon,
            contentDescription = null,
            tint = if (tokens.isDark) tokens.accentGlow else Color(0xFF475569),
            modifier = Modifier.size(23.dp),
        )
        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(
                text = item.title,
                fontSize = 15.5.sp,
                fontWeight = FontWeight.SemiBold,
                color = tokens.textPrimary,
            )
            Text(
                text = item.subtitle,
                fontSize = 12.5.sp,
                color = tokens.textSecondary,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
            )
        }
        Icon(
            imageVector = Icons.Rounded.ChevronRight,
            contentDescription = null,
            tint = tokens.textSecondary.copy(alpha = 0.7f),
            modifier = Modifier.size(18.dp),
        )
    }
}

@Immutable
data class ThemeCustomizationState(
    val selectedPresetId: String,
    val isDarkMode: Boolean,
    val buttonFinish: AppButtonFinish,
    val heroBannerId: String,
    val customHeroBannerPath: String?,
    val loginBgId: String,
    val customLoginBgPath: String?,
    val syncHeroWithTheme: Boolean,
)

@Immutable
data class ThemeCustomizationActions(
    val onSelectPreset: (String) -> Unit,
    val onToggleDarkMode: (Boolean) -> Unit,
    val onSelectButtonFinish: (AppButtonFinish) -> Unit,
    val onToggleSyncHeroWithTheme: (Boolean) -> Unit,
    val onSelectHeroPreset: (BackdropPresetOption) -> Unit,
    val onSaveCustomHeroPath: (String) -> Unit,
    val onClearCustomHeroPath: () -> Unit,
    val onResetHeroDefault: () -> Unit,
    val onSelectLoginPreset: (BackdropPresetOption) -> Unit,
    val onSaveCustomLoginPath: (String) -> Unit,
    val onClearCustomLoginPath: () -> Unit,
    val onResetLoginDefault: () -> Unit,
)

/**
 * Màn Cài Đặt Giao Diện Studio khớp Flutter (`appearance_settings_studio` + `HeroBannerSettingsCard` +
 * `LoginBackgroundSettingsCard`):
 * - Xem trước trực tiếp Hero Trang chủ, Nền Đăng nhập, Thẻ số dư và Nút bấm.
 * - Tab `Chủ đề màu`: OLED Dark Mode, Đồng bộ Hero/Nền, kiểu nút 3 chế độ và 6 chủ đề chính thức.
 * - Tab `Hero Trang chủ`: Chọn ảnh từ thiết bị, Chụp ảnh mới, Khôi phục mặc định hoặc 13 mẫu SenBank.
 * - Tab `Nền Đăng nhập`: Chọn/chụp ảnh từ thiết bị hoặc 14 mẫu Nền Đăng nhập (đồng bộ 1-1 LoginScreen).
 */
@Composable
fun ThemeSettingsScreen(
    state: ThemeCustomizationState,
    actions: ThemeCustomizationActions,
    onBack: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val activePreset = SenThemePresets.byId(state.selectedPresetId)
    var studioTab by rememberSaveable { mutableIntStateOf(0) }
    val heroLabel = remember(state.heroBannerId, state.customHeroBannerPath) {
        SenBackdropCatalog.resolveHeroDisplayLabel(state.heroBannerId, state.customHeroBannerPath)
    }
    val loginLabel = remember(state.loginBgId, state.customLoginBgPath) {
        SenBackdropCatalog.resolveLoginDisplayLabel(state.loginBgId, state.customLoginBgPath)
    }

    Column(modifier = Modifier.fillMaxSize()) {
        SenInnerTopBar(title = "Cài Đặt Giao Diện", onBack = onBack)

        LazyColumn(
            modifier = Modifier.weight(1f),
            contentPadding = PaddingValues(horizontal = 16.dp, vertical = 10.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            // Live Theme + Hero + Login Preview Card
            item {
                LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(24.dp)) {
                    Column(
                        modifier = Modifier.padding(14.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(10.dp),
                        ) {
                            Box(
                                modifier = Modifier
                                    .weight(1f)
                                    .height(84.dp)
                                    .clip(RoundedCornerShape(14.dp))
                                    .clickable { studioTab = 1 },
                            ) {
                                BackdropPresetSurface(
                                    id = state.heroBannerId,
                                    customFilePath = state.customHeroBannerPath,
                                    isHeroMode = true,
                                    modifier = Modifier.fillMaxSize(),
                                )
                                Box(modifier = Modifier.fillMaxSize().background(Color.Black.copy(alpha = 0.42f)))
                                Column(modifier = Modifier.align(Alignment.BottomStart).padding(8.dp)) {
                                    Text("• HERO TRANG CHỦ", fontSize = 9.sp, fontWeight = FontWeight.Bold, color = Color(0xFFFDE68A))
                                    Text(heroLabel, fontSize = 11.5.sp, fontWeight = FontWeight.Bold, color = Color.White, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                }
                            }
                            Box(
                                modifier = Modifier
                                    .weight(1f)
                                    .height(84.dp)
                                    .clip(RoundedCornerShape(14.dp))
                                    .clickable { studioTab = 2 },
                            ) {
                                BackdropPresetSurface(
                                    id = state.loginBgId,
                                    customFilePath = state.customLoginBgPath,
                                    isHeroMode = false,
                                    modifier = Modifier.fillMaxSize(),
                                )
                                Box(modifier = Modifier.fillMaxSize().background(Color.Black.copy(alpha = 0.42f)))
                                Column(modifier = Modifier.align(Alignment.BottomStart).padding(8.dp)) {
                                    Text("• NỀN ĐĂNG NHẬP", fontSize = 9.sp, fontWeight = FontWeight.Bold, color = Color(0xFFA7F3D0))
                                    Text(loginLabel, fontSize = 11.5.sp, fontWeight = FontWeight.Bold, color = Color.White, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                }
                            }
                        }

                        // Gradient Preview Balance Card
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(16.dp))
                                .background(Brush.horizontalGradient(tokens.balanceCardColors))
                                .padding(14.dp),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Column {
                                Text("SỐ DƯ XEM TRƯỚC", fontSize = 10.sp, fontWeight = FontWeight.SemiBold, color = Color.White.copy(alpha = 0.85f))
                                Text(
                                    text = "12.580.000 VND",
                                    style = MaterialTheme.typography.titleLarge.withTabularFigures().copy(fontWeight = FontWeight.Bold),
                                    color = Color.White,
                                )
                            }
                            Box(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(Color.White.copy(alpha = 0.22f))
                                    .padding(horizontal = 10.dp, vertical = 4.dp),
                            ) {
                                Text(state.buttonFinish.label, fontSize = 11.sp, fontWeight = FontWeight.Bold, color = Color.White)
                            }
                        }

                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            SenActionButton(text = "Xác nhận chuyển", onClick = {}, modifier = Modifier.weight(1.2f))
                            SenActionButton(text = "Chi tiết", secondary = true, onClick = {}, modifier = Modifier.weight(0.8f))
                        }

                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            Icon(Icons.Rounded.VerifiedUser, contentDescription = null, tint = tokens.brandPrimary, modifier = Modifier.size(18.dp))
                            Column {
                                Text("Chủ đề: ${if (state.isDarkMode) "Đỏ Huyền Bí (OLED)" else activePreset.title}", fontSize = 13.5.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                                Text("Kiểu nút ${state.buttonFinish.label} · chạm vào ô preview để đổi nền", fontSize = 11.5.sp, color = tokens.textSecondary)
                            }
                        }
                    }
                }
            }

            // Segmented Studio Switcher: Chủ đề màu | Hero Trang chủ | Nền Đăng nhập
            item {
                val tabs = listOf("Chủ đề màu", "Hero Trang chủ", "Nền Đăng nhập")
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(18.dp))
                        .background(if (tokens.isDark) tokens.surfaceGlass else Color.White)
                        .border(0.75.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(18.dp))
                        .padding(4.dp),
                    horizontalArrangement = Arrangement.spacedBy(4.dp),
                ) {
                    tabs.forEachIndexed { idx, label ->
                        val active = studioTab == idx
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .clip(RoundedCornerShape(14.dp))
                                .background(if (active) tokens.chipSelectedBg else Color.Transparent)
                                .clickable { studioTab = idx }
                                .padding(vertical = 10.dp, horizontal = 4.dp),
                            contentAlignment = Alignment.Center,
                        ) {
                            Text(
                                text = label,
                                fontSize = 12.sp,
                                fontWeight = FontWeight.Bold,
                                color = if (active) Color.White else tokens.textPrimary,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                            )
                        }
                    }
                }
            }

            when (studioTab) {
                0 -> {
                    // OLED Dark Mode + Sync Hero/Background Toggle
                    item {
                        LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(20.dp)) {
                            Column(modifier = Modifier.fillMaxWidth()) {
                                Row(
                                    modifier = Modifier.fillMaxWidth().padding(16.dp),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Row(
                                        modifier = Modifier.weight(1f),
                                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                    ) {
                                        Icon(if (state.isDarkMode) Icons.Rounded.DarkMode else Icons.Rounded.LightMode, contentDescription = null, tint = tokens.brandPrimary)
                                        Column {
                                            Text("Chế độ Tối Đỏ Huyền Bí (OLED)", style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.Bold), color = tokens.textPrimary)
                                            Text("Tắt sẽ khôi phục đúng preset trước đó", style = MaterialTheme.typography.labelSmall, color = tokens.textSecondary)
                                        }
                                    }
                                    Switch(checked = state.isDarkMode, onCheckedChange = actions.onToggleDarkMode)
                                }
                                HorizontalDivider(
                                    modifier = Modifier.padding(horizontal = 16.dp),
                                    color = tokens.surfaceHairlineBorder,
                                )
                                Row(
                                    modifier = Modifier.fillMaxWidth().padding(16.dp),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Row(
                                        modifier = Modifier.weight(1f),
                                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                    ) {
                                        Icon(Icons.Rounded.Palette, contentDescription = null, tint = tokens.brandPrimary)
                                        Column {
                                            Text("Tự đồng bộ Hero & Nền theo Chủ đề", style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.Bold), color = tokens.textPrimary)
                                            Text("Tắt để tự chọn ảnh Hero và Nền riêng từ thiết bị", style = MaterialTheme.typography.labelSmall, color = tokens.textSecondary)
                                        }
                                    }
                                    Switch(checked = state.syncHeroWithTheme, onCheckedChange = actions.onToggleSyncHeroWithTheme)
                                }
                            }
                        }
                    }

                    // 3-Segment Button Finish Switcher
                    item {
                        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Text("KIỂU HOÀN THIỆN NÚT BẤM", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = tokens.textSecondary)
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(18.dp))
                                    .background(if (tokens.isDark) tokens.surfaceGlass else Color.White)
                                    .border(0.75.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(18.dp))
                                    .padding(4.dp),
                                horizontalArrangement = Arrangement.spacedBy(4.dp),
                            ) {
                                AppButtonFinish.entries.forEach { finish ->
                                    val active = finish == state.buttonFinish
                                    Box(
                                        modifier = Modifier
                                            .weight(1f)
                                            .clip(RoundedCornerShape(14.dp))
                                            .background(if (active) tokens.chipSelectedBg else Color.Transparent)
                                            .clickable { actions.onSelectButtonFinish(finish) }
                                            .padding(vertical = 10.dp),
                                        contentAlignment = Alignment.Center,
                                    ) {
                                        Text(
                                            text = finish.label,
                                            fontSize = 12.5.sp,
                                            fontWeight = FontWeight.Bold,
                                            color = if (active) Color.White else tokens.textPrimary,
                                        )
                                    }
                                }
                            }
                        }
                    }

                    // 2-Column Grid of 6 Official Themes
                    item {
                        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                            Text("6 CHỦ ĐỀ MÀU NÚT & ĐIỂM NHẤN", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = tokens.textSecondary)
                            SenThemePresets.all.chunked(2).forEach { pair ->
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                                ) {
                                    pair.forEach { preset ->
                                        val selected = !state.isDarkMode && preset.id == state.selectedPresetId
                                        Column(
                                            modifier = Modifier
                                                .weight(1f)
                                                .clip(RoundedCornerShape(18.dp))
                                                .background(if (tokens.isDark) tokens.surfaceGlass else Color.White)
                                                .border(
                                                    width = if (selected) 2.dp else 0.75.dp,
                                                    color = if (selected) preset.tokens.brandPrimary else tokens.surfaceHairlineBorder,
                                                    shape = RoundedCornerShape(18.dp),
                                                )
                                                .clickable { actions.onSelectPreset(preset.id) }
                                                .padding(12.dp),
                                            verticalArrangement = Arrangement.spacedBy(8.dp),
                                        ) {
                                            Row(
                                                modifier = Modifier.fillMaxWidth(),
                                                horizontalArrangement = Arrangement.SpaceBetween,
                                                verticalAlignment = Alignment.CenterVertically,
                                            ) {
                                                Box(
                                                    modifier = Modifier
                                                        .size(30.dp)
                                                        .clip(CircleShape)
                                                        .background(preset.tokens.brandPrimary),
                                                    contentAlignment = Alignment.Center,
                                                ) {
                                                    if (selected) {
                                                        Icon(Icons.Rounded.Check, contentDescription = null, tint = Color.White, modifier = Modifier.size(16.dp))
                                                    }
                                                }
                                                Box(
                                                    modifier = Modifier
                                                        .clip(RoundedCornerShape(10.dp))
                                                        .background(preset.tokens.buttonPrimaryBg)
                                                        .padding(horizontal = 8.dp, vertical = 3.dp),
                                                ) {
                                                    Text("Nút CTA", fontSize = 10.sp, fontWeight = FontWeight.Bold, color = Color.White)
                                                }
                                            }
                                            Row(
                                                verticalAlignment = Alignment.CenterVertically,
                                                horizontalArrangement = Arrangement.spacedBy(5.dp),
                                            ) {
                                                Text(
                                                    text = preset.title,
                                                    fontSize = 13.5.sp,
                                                    fontWeight = FontWeight.Bold,
                                                    color = tokens.textPrimary,
                                                    maxLines = 1,
                                                    overflow = TextOverflow.Ellipsis,
                                                    modifier = Modifier.weight(1f, fill = false),
                                                )
                                                if (preset.id == SenThemePresets.DEFAULT_PRESET_ID) {
                                                    Box(
                                                        modifier = Modifier
                                                            .clip(RoundedCornerShape(6.dp))
                                                            .background(tokens.buttonSecondaryBg)
                                                            .padding(horizontal = 5.dp, vertical = 1.dp),
                                                    ) {
                                                        Text("Gốc", fontSize = 9.sp, fontWeight = FontWeight.Bold, color = tokens.brandPrimary)
                                                    }
                                                }
                                            }
                                            Text(
                                                text = preset.subtitle,
                                                fontSize = 11.sp,
                                                color = tokens.textSecondary,
                                                maxLines = 2,
                                                overflow = TextOverflow.Ellipsis,
                                            )
                                        }
                                    }
                                    if (pair.size == 1) Spacer(modifier = Modifier.weight(1f))
                                }
                            }
                        }
                    }
                }

                1 -> {
                    item {
                        MediaBackgroundCustomizerCard(
                            config = MediaCustomizerConfig(
                                activeId = state.heroBannerId,
                                customPath = state.customHeroBannerPath,
                                isHeroMode = true,
                                outputFileName = "custom_hero_bg.jpg",
                                statusTitle = "Hero: $heroLabel",
                                statusSubtitle = if (state.syncHeroWithTheme) {
                                    "Chọn ảnh từ thiết bị hoặc mẫu để đổi Hero Trang chủ"
                                } else {
                                    "Chế độ độc lập — Hero Trang chủ tách biệt khỏi màu chủ đề"
                                },
                                presetsHeaderLabel = "13 MẪU HERO SENBANK & VIỆT NAM",
                                presets = SenBackdropCatalog.heroBannerOptions,
                                customAppliedFeedback = "Đã cập nhật ảnh bìa Hero Trang chủ từ thiết bị!",
                                onSelectPreset = actions.onSelectHeroPreset,
                                onSaveCustomPath = actions.onSaveCustomHeroPath,
                                onClearCustomPath = actions.onClearCustomHeroPath,
                                onResetDefault = actions.onResetHeroDefault,
                            ),
                        )
                    }
                }

                else -> {
                    item {
                        MediaBackgroundCustomizerCard(
                            config = MediaCustomizerConfig(
                                activeId = state.loginBgId,
                                customPath = state.customLoginBgPath,
                                isHeroMode = false,
                                outputFileName = "custom_login_bg.jpg",
                                statusTitle = "Nền đăng nhập: $loginLabel",
                                statusSubtitle = "Đồng bộ 1-1 với màn Đăng nhập & có thể tải ảnh từ thiết bị",
                                presetsHeaderLabel = "14 MẪU NỀN ĐĂNG NHẬP SENBANK",
                                presets = SenBackdropCatalog.loginBgOptions,
                                customAppliedFeedback = "Đã cập nhật hình nền Màn Đăng nhập từ thiết bị!",
                                onSelectPreset = actions.onSelectLoginPreset,
                                onSaveCustomPath = actions.onSaveCustomLoginPath,
                                onClearCustomPath = actions.onClearCustomLoginPath,
                                onResetDefault = actions.onResetLoginDefault,
                            ),
                        )
                    }
                }
            }
            item { Spacer(modifier = Modifier.height(16.dp)) }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ProfileAndSecuritySubScreen(
    section: String,
    repository: ProfileSupportRepository,
    onOpenAiChat: () -> Unit,
    onBack: () -> Unit,
    isAuthenticated: Boolean = true,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    when (section) {
        "devices" -> {
            var devices by remember { mutableStateOf<List<SessionDeviceDto>>(emptyList()) }
            var loadingDevices by remember { mutableStateOf(true) }
            var revokingId by remember { mutableStateOf<String?>(null) }
            var confirmRevokeDevice by remember { mutableStateOf<SessionDeviceDto?>(null) }
            var confirmRevokeAll by remember { mutableStateOf(false) }

            suspend fun reloadSessions() {
                loadingDevices = true
                when (val res = repository.getSessions()) {
                    is AppResult.Success -> devices = res.data
                    is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_SHORT).show()
                }
                loadingDevices = false
            }

            LaunchedEffect(Unit) { reloadSessions() }

            val otherDevices = remember(devices) { devices.filter { !it.resolvedIsCurrent && !it.id.isNullOrBlank() } }

            GlassSettingsScaffold(title = "Quản Lý Thiết Bị", onBack = onBack) {
                item {
                    SettingsSectionCard(title = "Phiên đang hoạt động (${devices.size})") {
                        if (loadingDevices) {
                            Text("Đang tải danh sách thiết bị...", fontSize = 13.sp, color = tokens.textSecondary)
                        } else if (devices.isEmpty()) {
                            SettingsKeyValueRow("Thiết bị hiện tại", "Android Native (Đang hoạt động)", showDivider = false)
                        } else {
                            devices.forEachIndexed { idx, d ->
                                val isCurrent = d.resolvedIsCurrent
                                val osPart = d.resolvedPlatform?.takeIf { it.isNotBlank() } ?: "Android"
                                val ipPart = d.ipAddress?.takeIf { it.isNotBlank() }?.let { " • IP: $it" } ?: ""
                                val lastSeen = d.resolvedLastActive?.take(16)?.replace("T", " ") ?: "Đang hoạt động"
                                Column(modifier = Modifier.fillMaxWidth().padding(vertical = 8.dp)) {
                                    Row(
                                        modifier = Modifier.fillMaxWidth(),
                                        horizontalArrangement = Arrangement.SpaceBetween,
                                        verticalAlignment = Alignment.CenterVertically,
                                    ) {
                                        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                            Text(
                                                text = d.deviceName ?: osPart,
                                                style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.Bold),
                                                color = tokens.textPrimary,
                                            )
                                            Text(
                                                text = "$osPart$ipPart",
                                                style = MaterialTheme.typography.labelSmall,
                                                color = tokens.textSecondary,
                                            )
                                            Text(
                                                text = if (isCurrent) "Thiết bị hiện tại • $lastSeen" else "Truy cập: $lastSeen",
                                                style = MaterialTheme.typography.labelSmall,
                                                color = if (isCurrent) Color(0xFF059669) else tokens.textSecondary,
                                            )
                                        }
                                        if (isCurrent) {
                                            Box(
                                                modifier = Modifier
                                                    .clip(CircleShape)
                                                    .background(Color(0xFFD1FAE5))
                                                    .padding(horizontal = 10.dp, vertical = 4.dp),
                                            ) {
                                                Text("Hiện tại", fontSize = 11.sp, fontWeight = FontWeight.Bold, color = Color(0xFF047857))
                                            }
                                        } else if (!d.id.isNullOrBlank()) {
                                            TextButton(
                                                enabled = revokingId == null,
                                                onClick = { confirmRevokeDevice = d },
                                            ) {
                                                Text(
                                                    text = if (revokingId == d.id) "Đang thu hồi..." else "Đăng xuất",
                                                    color = Color(0xFFDC2626),
                                                    fontWeight = FontWeight.Bold,
                                                )
                                            }
                                        }
                                    }
                                    if (idx < devices.lastIndex) {
                                        Spacer(modifier = Modifier.height(6.dp))
                                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                                    }
                                }
                            }
                        }
                    }
                }
                if (otherDevices.isNotEmpty()) {
                    item {
                        SenActionButton(
                            text = "Đăng xuất khỏi tất cả thiết bị khác (${otherDevices.size})",
                            secondary = true,
                            onClick = { confirmRevokeAll = true },
                            modifier = Modifier.fillMaxWidth(),
                        )
                    }
                }
            }

            confirmRevokeDevice?.let { target ->
                AlertDialog(
                    onDismissRequest = { confirmRevokeDevice = null },
                    title = { Text("Thu hồi phiên đăng nhập?", fontWeight = FontWeight.Bold) },
                    text = { Text("Thiết bị ${target.deviceName ?: target.resolvedPlatform ?: "khác"} sẽ phải đăng nhập lại để sử dụng.") },
                    confirmButton = {
                        TextButton(
                            onClick = {
                                val sid = target.id ?: return@TextButton
                                confirmRevokeDevice = null
                                scope.launch {
                                    revokingId = sid
                                    when (val res = repository.revokeSession(sid)) {
                                        is AppResult.Success -> {
                                            Toast.makeText(context, "Đã thu hồi phiên thiết bị", Toast.LENGTH_SHORT).show()
                                            reloadSessions()
                                        }
                                        is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                                    }
                                    revokingId = null
                                }
                            },
                        ) {
                            Text("Thu hồi", color = Color(0xFFDC2626), fontWeight = FontWeight.Bold)
                        }
                    },
                    dismissButton = {
                        TextButton(onClick = { confirmRevokeDevice = null }) { Text("Hủy") }
                    },
                )
            }

            if (confirmRevokeAll) {
                AlertDialog(
                    onDismissRequest = { confirmRevokeAll = false },
                    title = { Text("Đăng xuất toàn bộ thiết bị khác?", fontWeight = FontWeight.Bold) },
                    text = { Text("Tất cả ${otherDevices.size} phiên đăng nhập trên các thiết bị khác sẽ bị thu hồi ngay.") },
                    confirmButton = {
                        TextButton(
                            onClick = {
                                confirmRevokeAll = false
                                scope.launch {
                                    var count = 0
                                    otherDevices.forEach { dev ->
                                        val sid = dev.id ?: return@forEach
                                        if (repository.revokeSession(sid) is AppResult.Success) count++
                                    }
                                    Toast.makeText(context, "Đã đăng xuất $count thiết bị khác", Toast.LENGTH_SHORT).show()
                                    reloadSessions()
                                }
                            },
                        ) {
                            Text("Đồng ý", color = Color(0xFFDC2626), fontWeight = FontWeight.Bold)
                        }
                    },
                    dismissButton = {
                        TextButton(onClick = { confirmRevokeAll = false }) { Text("Hủy") }
                    },
                )
            }
        }

        else -> {
            var faqs by remember { mutableStateOf<List<FaqItemDto>>(emptyList()) }
            var tickets by remember { mutableStateOf<List<JsonObject>>(emptyList()) }
            var faqFilter by rememberSaveable { mutableStateOf("") }
            var showCreateTicketSheet by remember { mutableStateOf(false) }
            var showFeedbackSheet by remember { mutableStateOf(false) }
            var feedbackText by rememberSaveable { mutableStateOf("") }
            var sendingFeedback by remember { mutableStateOf(false) }
            var ticketSubject by remember { mutableStateOf("") }
            var ticketCategory by remember { mutableStateOf("GENERAL") }
            var ticketMessage by remember { mutableStateOf("") }
            var creatingTicket by remember { mutableStateOf(false) }

            var selectedTicketDetail by remember { mutableStateOf<JsonObject?>(null) }
            var replyText by remember { mutableStateOf("") }
            var sendingReply by remember { mutableStateOf(false) }
            var closingTicket by remember { mutableStateOf(false) }

            suspend fun reloadHelpCenter() {
                when (val res = repository.getFaq()) {
                    is AppResult.Success -> faqs = res.data
                    is AppResult.Failure -> Unit
                }
                if (isAuthenticated) {
                    when (val tRes = repository.getSupportTickets()) {
                        is AppResult.Success -> tickets = tRes.data
                        is AppResult.Failure -> Unit
                    }
                }
            }

            LaunchedEffect(isAuthenticated) { reloadHelpCenter() }

            val filteredFaqs = remember(faqs, faqFilter) {
                if (faqFilter.isBlank()) faqs
                else faqs.filter {
                    it.question.contains(faqFilter, ignoreCase = true) ||
                        it.answer.contains(faqFilter, ignoreCase = true)
                }
            }

            GlassSettingsScaffold(title = "Trung Tâm Trợ Giúp", onBack = onBack) {
                item {
                    GlassSearchBar(
                        query = faqFilter,
                        onQueryChange = { faqFilter = it },
                        placeholder = "Tìm kiếm câu hỏi thường gặp (eKYC, Smart OTP, phí...)",
                    )
                }
                item {
                    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        SenActionButton(
                            text = "Chat ngay với Trợ lý AI Sen Hồng 24/7",
                            onClick = onOpenAiChat,
                            modifier = Modifier.fillMaxWidth(),
                        )
                        if (isAuthenticated) {
                            SenActionButton(
                                text = "Gửi yêu cầu hỗ trợ / Tra soát (Ticket)",
                                secondary = true,
                                onClick = { showCreateTicketSheet = true },
                                modifier = Modifier.fillMaxWidth(),
                            )
                            SenActionButton(
                                text = "Gửi góp ý về ứng dụng",
                                secondary = true,
                                onClick = { showFeedbackSheet = true },
                                modifier = Modifier.fillMaxWidth(),
                            )
                        }
                    }
                }
                if (isAuthenticated && tickets.isNotEmpty()) {
                    item {
                        SettingsSectionCard(title = "Yêu cầu hỗ trợ của bạn (${tickets.size})") {
                            tickets.take(6).forEachIndexed { idx, t ->
                                val tid = t.str("id").orEmpty()
                                val subj = t.str("subject") ?: "Yêu cầu hỗ trợ"
                                val st = t.str("status") ?: "OPEN"
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clickable(enabled = tid.isNotBlank()) {
                                            scope.launch {
                                                when (val dRes = repository.getSupportTicketDetail(tid)) {
                                                    is AppResult.Success -> selectedTicketDetail = dRes.data
                                                    is AppResult.Failure -> Toast.makeText(context, dRes.error.message, Toast.LENGTH_SHORT).show()
                                                }
                                            }
                                        }
                                        .padding(vertical = 8.dp),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text(subj, fontWeight = FontWeight.SemiBold, fontSize = 14.sp, color = tokens.textPrimary)
                                        Text(
                                            text = "Trạng thái: $st • Chạm để xem & phản hồi",
                                            fontSize = 12.sp,
                                            color = tokens.textSecondary,
                                        )
                                    }
                                    Icon(Icons.Rounded.ChevronRight, contentDescription = null, tint = tokens.textSecondary)
                                }
                                if (idx < tickets.take(6).lastIndex) {
                                    HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                                }
                            }
                        }
                    }
                }
                item {
                    SettingsSectionCard(title = "Câu hỏi thường gặp (${filteredFaqs.size})") {
                        if (filteredFaqs.isEmpty()) {
                            SettingsKeyValueRow("Tổng đài 24/7", "Hotline 1900 6868")
                            SettingsKeyValueRow("eKYC & NFC", "Bật NFC & áp CCCD mặt lưng", showDivider = false)
                        } else {
                            filteredFaqs.forEachIndexed { idx, f ->
                                Column(
                                    modifier = Modifier.fillMaxWidth().padding(vertical = 8.dp),
                                    verticalArrangement = Arrangement.spacedBy(4.dp),
                                ) {
                                    Text(
                                        text = f.question,
                                        style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.Bold),
                                        color = tokens.textPrimary,
                                    )
                                    Text(
                                        text = f.answer,
                                        style = MaterialTheme.typography.bodySmall,
                                        color = tokens.textSecondary,
                                    )
                                }
                                if (idx < filteredFaqs.lastIndex) {
                                    HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                                }
                            }
                        }
                    }
                }
            }

            if (showCreateTicketSheet) {
                ModalBottomSheet(
                    onDismissRequest = { showCreateTicketSheet = false },
                    containerColor = if (tokens.isDark) Color(0xFF1F090C) else Color.White,
                ) {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .navigationBarsPadding()
                            .padding(horizontal = 20.dp, vertical = 10.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        Text("Tạo yêu cầu hỗ trợ mới", fontSize = 17.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                        OutlinedTextField(
                            value = ticketSubject,
                            onValueChange = { ticketSubject = it },
                            label = { Text("Tiêu đề yêu cầu") },
                            singleLine = true,
                            modifier = Modifier.fillMaxWidth(),
                        )
                        OutlinedTextField(
                            value = ticketCategory,
                            onValueChange = { ticketCategory = it.uppercase() },
                            label = { Text("Danh mục (GENERAL / TRANSFER / EKYC / CARD)") },
                            singleLine = true,
                            modifier = Modifier.fillMaxWidth(),
                        )
                        OutlinedTextField(
                            value = ticketMessage,
                            onValueChange = { ticketMessage = it },
                            label = { Text("Nội dung chi tiết") },
                            minLines = 3,
                            modifier = Modifier.fillMaxWidth(),
                        )
                        SenActionButton(
                            text = "Gửi yêu cầu hỗ trợ",
                            enabled = ticketSubject.isNotBlank() && ticketMessage.isNotBlank(),
                            loading = creatingTicket,
                            onClick = {
                                scope.launch {
                                    creatingTicket = true
                                    when (val res = repository.createSupportTicket(ticketSubject, ticketMessage, ticketCategory)) {
                                        is AppResult.Success -> {
                                            showCreateTicketSheet = false
                                            ticketSubject = ""
                                            ticketMessage = ""
                                            Toast.makeText(context, "Đã gửi yêu cầu hỗ trợ thành công", Toast.LENGTH_SHORT).show()
                                            reloadHelpCenter()
                                        }
                                        is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                                    }
                                    creatingTicket = false
                                }
                            },
                            modifier = Modifier.fillMaxWidth(),
                        )
                        Spacer(modifier = Modifier.height(10.dp))
                    }
                }
            }

            if (showFeedbackSheet) {
                ModalBottomSheet(
                    onDismissRequest = { showFeedbackSheet = false },
                    containerColor = if (tokens.isDark) Color(0xFF1F090C) else Color.White,
                ) {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .navigationBarsPadding()
                            .padding(horizontal = 20.dp, vertical = 10.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        Text("Góp ý về ứng dụng", fontSize = 17.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                        Text("Ý kiến của bạn sẽ được gửi trực tiếp đến đội ngũ Sen Hồng.", fontSize = 13.sp, color = tokens.textSecondary)
                        OutlinedTextField(
                            value = feedbackText,
                            onValueChange = { feedbackText = it },
                            label = { Text("Nội dung góp ý") },
                            minLines = 4,
                            modifier = Modifier.fillMaxWidth(),
                        )
                        SenActionButton(
                            text = "Gửi góp ý",
                            enabled = feedbackText.isNotBlank(),
                            loading = sendingFeedback,
                            onClick = {
                                scope.launch {
                                    sendingFeedback = true
                                    when (val res = repository.submitFeedback(feedbackText, category = "APP")) {
                                        is AppResult.Success -> {
                                            showFeedbackSheet = false
                                            feedbackText = ""
                                            Toast.makeText(context, "Đã gửi góp ý. Cảm ơn bạn!", Toast.LENGTH_SHORT).show()
                                        }
                                        is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                                    }
                                    sendingFeedback = false
                                }
                            },
                            modifier = Modifier.fillMaxWidth(),
                        )
                        Spacer(modifier = Modifier.height(10.dp))
                    }
                }
            }

            selectedTicketDetail?.let { detail ->
                val ticketObj = (detail["ticket"] as? JsonObject) ?: detail
                val tid = ticketObj.str("id").orEmpty()
                val messagesArr = (detail["messages"] as? JsonArray)?.mapNotNull { it as? JsonObject }.orEmpty()
                ModalBottomSheet(
                    onDismissRequest = { selectedTicketDetail = null },
                    containerColor = if (tokens.isDark) Color(0xFF1F090C) else Color.White,
                ) {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .navigationBarsPadding()
                            .padding(horizontal = 20.dp, vertical = 10.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        Text(
                            text = ticketObj.str("subject") ?: "Chi tiết Ticket",
                            fontSize = 17.sp,
                            fontWeight = FontWeight.Bold,
                            color = tokens.textPrimary,
                        )
                        Text(
                            text = "Trạng thái: ${ticketObj.str("status") ?: "OPEN"}",
                            fontSize = 12.sp,
                            color = tokens.brandPrimaryText,
                            fontWeight = FontWeight.SemiBold,
                        )
                        messagesArr.takeLast(6).forEach { msg ->
                            Column(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(if (tokens.isDark) Color(0xFF2B0E12) else Color(0xFFF8FAFC))
                                    .padding(10.dp),
                            ) {
                                Text(
                                    text = msg.str("senderType") ?: "USER",
                                    fontSize = 10.5.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = tokens.brandPrimaryText,
                                )
                                Text(
                                    text = msg.str("content").orEmpty(),
                                    fontSize = 13.sp,
                                    color = tokens.textPrimary,
                                )
                            }
                        }
                        if (tid.isNotBlank()) {
                            OutlinedTextField(
                                value = replyText,
                                onValueChange = { replyText = it },
                                label = { Text("Thêm tin nhắn phản hồi") },
                                singleLine = true,
                                modifier = Modifier.fillMaxWidth(),
                            )
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.spacedBy(8.dp),
                            ) {
                                SenActionButton(
                                    text = "Gửi phản hồi",
                                    enabled = replyText.isNotBlank() && !sendingReply,
                                    loading = sendingReply,
                                    onClick = {
                                        scope.launch {
                                            sendingReply = true
                                            when (val res = repository.addSupportTicketMessage(tid, replyText)) {
                                                is AppResult.Success -> {
                                                    replyText = ""
                                                    when (val dRes = repository.getSupportTicketDetail(tid)) {
                                                        is AppResult.Success -> selectedTicketDetail = dRes.data
                                                        is AppResult.Failure -> Unit
                                                    }
                                                }
                                                is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                                            }
                                            sendingReply = false
                                        }
                                    },
                                    modifier = Modifier.weight(1f),
                                )
                                TextButton(
                                    enabled = !closingTicket && !sendingReply,
                                    onClick = {
                                        scope.launch {
                                            closingTicket = true
                                            when (val rRes = repository.resolveSupportTicket(tid)) {
                                                is AppResult.Success -> {
                                                    selectedTicketDetail = null
                                                    Toast.makeText(context, "Đã hoàn tất yêu cầu hỗ trợ", Toast.LENGTH_SHORT).show()
                                                    reloadHelpCenter()
                                                }
                                                is AppResult.Failure -> Toast.makeText(context, rRes.error.message, Toast.LENGTH_LONG).show()
                                            }
                                            closingTicket = false
                                        }
                                    },
                                ) {
                                    Text("Hoàn tất", color = Color(0xFF059669), fontWeight = FontWeight.Bold)
                                }
                                TextButton(
                                    enabled = !closingTicket && !sendingReply,
                                    onClick = {
                                        scope.launch {
                                            closingTicket = true
                                            when (val cRes = repository.closeSupportTicket(tid)) {
                                                is AppResult.Success -> {
                                                    selectedTicketDetail = null
                                                    Toast.makeText(context, "Đã đóng ticket hỗ trợ", Toast.LENGTH_SHORT).show()
                                                    reloadHelpCenter()
                                                }
                                                is AppResult.Failure -> Toast.makeText(context, cRes.error.message, Toast.LENGTH_LONG).show()
                                            }
                                            closingTicket = false
                                        }
                                    },
                                ) {
                                    Text("Đóng hẳn", color = tokens.financialDebit, fontWeight = FontWeight.Bold)
                                }
                            }
                        }
                        Spacer(modifier = Modifier.height(10.dp))
                    }
                }
            }
        }
    }
}
