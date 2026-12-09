package com.senhong.bank.nativeapp.feature.promotions

import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.tween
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
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.PagerState
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.rounded.AcUnit
import androidx.compose.material.icons.rounded.Apartment
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.BakeryDining
import androidx.compose.material.icons.rounded.CardGiftcard
import androidx.compose.material.icons.rounded.Casino
import androidx.compose.material.icons.rounded.Checkroom
import androidx.compose.material.icons.rounded.Coffee
import androidx.compose.material.icons.rounded.CreditCard
import androidx.compose.material.icons.rounded.DevicesOther
import androidx.compose.material.icons.rounded.DirectionsCar
import androidx.compose.material.icons.rounded.ElectricMoped
import androidx.compose.material.icons.rounded.Explore
import androidx.compose.material.icons.rounded.FamilyRestroom
import androidx.compose.material.icons.rounded.FlightTakeoff
import androidx.compose.material.icons.rounded.HomeWork
import androidx.compose.material.icons.rounded.Hotel
import androidx.compose.material.icons.rounded.Kitchen
import androidx.compose.material.icons.rounded.LaptopMac
import androidx.compose.material.icons.rounded.LocalCafe
import androidx.compose.material.icons.rounded.LocalFlorist
import androidx.compose.material.icons.rounded.LocalOffer
import androidx.compose.material.icons.rounded.LocationCity
import androidx.compose.material.icons.rounded.Public
import androidx.compose.material.icons.rounded.ShoppingBag
import androidx.compose.material.icons.rounded.Smartphone
import androidx.compose.material.icons.rounded.Sports
import androidx.compose.material.icons.rounded.Storefront
import androidx.compose.material.icons.rounded.Tv
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.senhong.bank.core.designsystem.kits.SenAssetImage
import com.senhong.bank.core.designsystem.theme.BeVietnamProFontFamily
import com.senhong.bank.core.designsystem.theme.SenTheme
import kotlinx.coroutines.delay

private data class CategorySlideSpec(
    val image: String,
    val title: String,
    val detail: String,
    val credit: String? = null,
)

private data class CategoryCatalogItemSpec(
    val title: String,
    val detail: String,
    val badge: String,
    val image: String?,
    val icon: ImageVector,
    val route: String,
    val actionLabel: String,
)

private data class PromotionCategoryThemeSpec(
    val key: String,
    val title: String,
    val eyebrow: String,
    val intro: String,
    val accent: Color,
    val icon: ImageVector,
    val slides: List<CategorySlideSpec>,
    val catalog: List<CategoryCatalogItemSpec> = emptyList(),
    val containedSlides: Boolean = false,
)

private val PROMOTION_CATEGORY_THEMES: Map<String, PromotionCategoryThemeSpec> = mapOf(
    "car" to PromotionCategoryThemeSpec(
        key = "car",
        title = "Vay xe 0%",
        eyebrow = "LĂN BÁNH THEO CÁCH CỦA BẠN",
        intro = "Chọn mẫu xe, xem ưu đãi vay và phương án trả góp phù hợp.",
        accent = Color(0xFF0878A5),
        icon = Icons.Rounded.DirectionsCar,
        slides = listOf(
            CategorySlideSpec("images/banners/banner_car_couple_raw.jpg", "Cùng nhau đi xa hơn", "Ưu đãi vay xe dành cho những hành trình mới"),
            CategorySlideSpec("images/banners/banner_car_driver_raw.jpg", "Chủ động tay lái", "Xem gói vay xe điện và xe gia đình"),
            CategorySlideSpec("images/banners/banner_car_loan_couple.webp", "Ưu đãi vay xe", "Thông tin khoản vay và điều kiện áp dụng"),
        ),
        catalog = listOf(
            CategoryCatalogItemSpec("Ô tô điện VF3 · VF5 · VF8", "Gói vay xe điện, hỗ trợ tối đa 85% giá trị xe.", "Ô TÔ ĐIỆN", "images/banners/banner_car_loan_couple.webp", Icons.Rounded.DirectionsCar, "/bills/quick-loan", "Xem gói vay"),
            CategoryCatalogItemSpec("Feliz S · Evo200", "Gói trả góp xe máy điện, tham khảo từ 390.000đ/tháng.", "XE MÁY ĐIỆN", "images/banners/banner_car_driver_raw.jpg", Icons.Rounded.ElectricMoped, "/bills/quick-loan", "Xem gói vay"),
            CategoryCatalogItemSpec("Ô tô gia đình", "Xem phương án trả góp và kỳ hạn vay theo hồ sơ.", "TƯ VẤN VAY", "images/banners/banner_car_couple_raw.jpg", Icons.Rounded.FamilyRestroom, "/bills/quick-loan", "Tìm hiểu"),
        ),
    ),
    "home" to PromotionCategoryThemeSpec(
        key = "home",
        title = "Ưu đãi mua nhà",
        eyebrow = "AN CƯ DÀI LÂU",
        intro = "Khám phá các gói vay nhà ở cùng hình ảnh khu đô thị tại Việt Nam.",
        accent = Color(0xFF537A68),
        icon = Icons.Rounded.HomeWork,
        slides = listOf(
            CategorySlideSpec("images/banners/mizuki_residence.webp", "Mizuki Park", "Khu đô thị Nam Sài Gòn", "Ảnh: Khudothi · CC BY-SA 4.0"),
            CategorySlideSpec("images/banners/lavita_residence.webp", "Lavita Charm", "Không gian sống tại TP. Thủ Đức", "Ảnh: Trieudu · CC BY-SA 4.0"),
        ),
        catalog = listOf(
            CategoryCatalogItemSpec("Căn hộ & chung cư", "Gói vay nhà ở hiện có: thời hạn đến 35 năm.", "AN CƯ", "images/banners/mizuki_residence.webp", Icons.Rounded.Apartment, "/bills/quick-loan", "Xem gói vay"),
            CategoryCatalogItemSpec("Nhà phố", "Tìm hiểu hạn mức và phương án trả góp phù hợp.", "NHÀ Ở", "images/banners/lavita_residence.webp", Icons.Rounded.HomeWork, "/bills/quick-loan", "Tìm hiểu"),
            CategoryCatalogItemSpec("Dự án đối tác", "Vinhomes, Masterise và Novaland được nêu trong gói vay.", "ĐỐI TÁC", "images/banners/mizuki_residence.webp", Icons.Rounded.LocationCity, "/bills/quick-loan", "Xem gói vay"),
        ),
    ),
    "electronics" to PromotionCategoryThemeSpec(
        key = "electronics",
        title = "Điện máy & Công nghệ",
        eyebrow = "NÂNG CẤP GÓC SỐNG SỐ",
        intro = "Ưu đãi trả góp cho điện thoại, máy tính và thiết bị gia đình.",
        accent = Color(0xFF1976A8),
        icon = Icons.Rounded.DevicesOther,
        slides = listOf(
            CategorySlideSpec("images/banners/tech_at_home.webp", "Công nghệ trong tầm tay", "Xem ưu đãi điện máy và thiết bị cá nhân", "Ảnh: Shixart1985 · CC BY 2.0"),
            CategorySlideSpec("images/banners/laptop_product.webp", "Thiết bị cho công việc", "Laptop và sản phẩm công nghệ", "Ảnh thuộc phạm vi công cộng · Wikimedia Commons"),
            CategorySlideSpec("images/service-icons/promo_3d_phone.png", "Trả góp thiết bị", "Xem kỳ hạn và điều kiện của từng ưu đãi"),
        ),
        catalog = listOf(
            CategoryCatalogItemSpec("Điện thoại", "Tham khảo gói trả góp điện thoại qua thẻ SenBank.", "SMARTPHONE", "images/service-icons/promo_3d_phone.png", Icons.Rounded.Smartphone, "/cards", "Xem thẻ"),
            CategoryCatalogItemSpec("Laptop & MacBook", "Gói điện máy có nhắc MacBook Air M3 và laptop gaming.", "MÁY TÍNH", "images/banners/laptop_product.webp", Icons.Rounded.LaptopMac, "/cards", "Xem thẻ"),
            CategoryCatalogItemSpec("TV Sony OLED", "Thiết bị giải trí gia đình trong danh mục trả góp điện máy.", "TV", "images/banners/tech_at_home.webp", Icons.Rounded.Tv, "/cards", "Xem thẻ"),
            CategoryCatalogItemSpec("Tủ lạnh Samsung Bespoke", "Xem điều kiện chuyển đổi trả góp tại đối tác bán lẻ.", "ĐIỆN GIA DỤNG", "images/banners/tech_at_home.webp", Icons.Rounded.Kitchen, "/cards", "Xem thẻ"),
        ),
    ),
    "highlands" to PromotionCategoryThemeSpec(
        key = "highlands",
        title = "Highlands Coffee",
        eyebrow = "HẸN NHAU BÊN LY CÀ PHÊ",
        intro = "Ưu đãi đồ uống và bánh từ Highlands Coffee trong danh sách SenBank.",
        accent = Color(0xFF8A3F2D),
        icon = Icons.Rounded.LocalCafe,
        slides = listOf(
            CategorySlideSpec("images/banners/highlands_drip.webp", "Cà phê phin Việt Nam", "Ảnh chụp tại Highlands Coffee, Đà Nẵng", "Ảnh: Dragfyre · CC BY-SA 3.0"),
            CategorySlideSpec("images/banners/rome_coffee_bar.webp", "Từ quầy pha đến tách cà phê", "Một góc quán cà phê tại Rome", "Ảnh: Wilfredor · CC0 1.0"),
        ),
        catalog = listOf(
            CategoryCatalogItemSpec("Cà phê phin", "Khám phá thức uống cà phê truyền thống của Highlands.", "CÀ PHÊ", "images/banners/highlands_drip.webp", Icons.Rounded.Coffee, "/scan-qr", "Thanh toán QR"),
            CategoryCatalogItemSpec("Freeze", "Freeze nằm trong chương trình giờ vàng của cửa hàng.", "GIỜ VÀNG", "images/banners/highlands_drip.webp", Icons.Rounded.AcUnit, "/scan-qr", "Thanh toán QR"),
            CategoryCatalogItemSpec("Trà Sen Vàng", "Sản phẩm có trong ưu đãi Highlands đang hiển thị.", "GIỜ VÀNG", "images/banners/rome_coffee_bar.webp", Icons.Rounded.LocalFlorist, "/scan-qr", "Thanh toán QR"),
            CategoryCatalogItemSpec("Bánh & món ăn nhẹ", "Quét VietQR SenBank khi thanh toán tại cửa hàng.", "TẠI QUẦY", "images/banners/highlands_drip.webp", Icons.Rounded.BakeryDining, "/scan-qr", "Thanh toán QR"),
        ),
    ),
    "travel" to PromotionCategoryThemeSpec(
        key = "travel",
        title = "Vé bay & Du lịch",
        eyebrow = "MỞ LỐI NHỮNG CHUYẾN ĐI",
        intro = "Tìm ưu đãi vé bay và cảm hứng cho hành trình tiếp theo.",
        accent = Color(0xFF087F8C),
        icon = Icons.Rounded.FlightTakeoff,
        slides = listOf(
            CategorySlideSpec("images/banners/paris_from_eiffel.webp", "Paris, nước Pháp", "Toàn cảnh thành phố từ tháp Eiffel", "Ảnh: Kalepook · CC BY 2.5"),
            CategorySlideSpec("images/banners/venice_canal.webp", "Venice, nước Ý", "Đại Kênh đào và những chuyến thuyền", "Ảnh: Ray in Manila · CC BY 2.0"),
            CategorySlideSpec("images/banners/tokyo_tower.webp", "Tokyo, Nhật Bản", "Tháp Tokyo lên đèn khi thành phố về đêm", "Ảnh: Douglas P Perkins · Phạm vi công cộng"),
        ),
        catalog = listOf(
            CategoryCatalogItemSpec("Vé bay nội địa", "Tìm chuyến bay và xem lựa chọn vé điện tử.", "VÉ BAY", "images/banners/paris_from_eiffel.webp", Icons.Rounded.FlightTakeoff, "/digital-flight", "Tìm vé"),
            CategoryCatalogItemSpec("Vé bay quốc tế", "Tra cứu hành trình và thông tin vé trên SenBank.", "QUỐC TẾ", "images/banners/tokyo_tower.webp", Icons.Rounded.Public, "/digital-flight", "Tìm vé"),
            CategoryCatalogItemSpec("Khách sạn & resort", "Mở mục thanh toán dịch vụ lưu trú.", "LƯU TRÚ", "images/banners/venice_canal.webp", Icons.Rounded.Hotel, "/bills", "Xem dịch vụ"),
            CategoryCatalogItemSpec("Điểm đến nổi bật", "Paris, Venice và Tokyo trong bộ ảnh du lịch.", "CẢM HỨNG", "images/banners/paris_from_eiffel.webp", Icons.Rounded.Explore, "/digital-flight", "Tìm chuyến đi"),
        ),
    ),
    "shopee" to PromotionCategoryThemeSpec(
        key = "shopee",
        title = "Ưu đãi Shopee",
        eyebrow = "MUA SẮM THÊM NIỀM VUI",
        intro = "Tổng hợp ưu đãi mua sắm và voucher từ các đối tác bán lẻ.",
        accent = Color(0xFFDA4B36),
        icon = Icons.Rounded.ShoppingBag,
        slides = listOf(
            CategorySlideSpec("images/banners/banner_zara_uniqlo.jpg", "Thời trang mỗi ngày", "Khám phá ưu đãi mua sắm đang có"),
            CategorySlideSpec("images/banners/banner_nike_adidas.jpg", "Năng lượng vận động", "Ưu đãi sản phẩm thể thao"),
            CategorySlideSpec("images/banners/banner_gucci_luxury.jpg", "Chọn món đồ bạn yêu thích", "Thanh toán qua SenBank để xem điều kiện ưu đãi"),
        ),
        catalog = listOf(
            CategoryCatalogItemSpec("Thời trang", "Khám phá ưu đãi mua sắm và phương thức thanh toán.", "MUA SẮM", "images/banners/banner_zara_uniqlo.jpg", Icons.Rounded.Checkroom, "/cards", "Xem phương thức"),
            CategoryCatalogItemSpec("Thể thao", "Xem chương trình ưu đãi cho sản phẩm thể thao.", "THỂ THAO", "images/banners/banner_nike_adidas.jpg", Icons.Rounded.Sports, "/cards", "Xem phương thức"),
            CategoryCatalogItemSpec("Voucher Shopee Mall", "Mã giảm giá hiện có trong mục giờ vàng.", "VOUCHER", "images/service-icons/promo_3d_bag.png", Icons.Rounded.LocalOffer, "/cards", "Xem voucher"),
            CategoryCatalogItemSpec("Sản phẩm lifestyle", "Tham khảo các ưu đãi bán lẻ và điều kiện thanh toán.", "LIFESTYLE", "images/banners/banner_gucci_luxury.jpg", Icons.Rounded.Storefront, "/cards", "Xem phương thức"),
        ),
    ),
    "cashback" to PromotionCategoryThemeSpec(
        key = "cashback",
        title = "Thẻ hoàn tiền",
        eyebrow = "CHI TIÊU CÓ THÊM GIÁ TRỊ",
        intro = "Xem chương trình hoàn tiền và quyền lợi theo từng dòng thẻ.",
        accent = Color(0xFF345C9B),
        icon = Icons.Rounded.CreditCard,
        containedSlides = true,
        slides = listOf(
            CategorySlideSpec("images/banners/real_featured_visa_exact.webp", "SenBank Visa", "Ưu đãi theo điều kiện chương trình"),
            CategorySlideSpec("images/banners/real_featured_jcb_exact.webp", "SenBank JCB", "Khám phá ưu đãi dành cho chủ thẻ"),
            CategorySlideSpec("images/banners/real_stellar_banner.webp", "Bộ sưu tập thẻ Stellar", "Chọn thiết kế phù hợp với bạn"),
        ),
        catalog = listOf(
            CategoryCatalogItemSpec("Visa Platinum", "Hoàn tiền theo điều kiện chương trình hiện hành.", "HOÀN TIỀN", "images/banners/real_featured_visa_exact.webp", Icons.Rounded.CreditCard, "/cards", "Xem quyền lợi"),
            CategoryCatalogItemSpec("JCB", "Xem dòng thẻ và ưu đãi đối tác liên quan.", "THẺ JCB", "images/banners/real_featured_jcb_exact.webp", Icons.Rounded.CreditCard, "/cards", "Xem thẻ"),
            CategoryCatalogItemSpec("Thẻ Stellar", "Khám phá bộ sưu tập thiết kế thẻ SenBank.", "BỘ SƯU TẬP", "images/banners/real_stellar_banner.webp", Icons.Rounded.AutoAwesome, "/cards", "Chọn thẻ"),
        ),
    ),
    "wheel" to PromotionCategoryThemeSpec(
        key = "wheel",
        title = "Vòng quay may mắn",
        eyebrow = "SỰ KIỆN & QUÀ TẶNG",
        intro = "Theo dõi sự kiện và thể lệ nhận quà đang hiển thị trong ứng dụng.",
        accent = Color(0xFFB97922),
        icon = Icons.Rounded.Casino,
        containedSlides = true,
        slides = listOf(
            CategorySlideSpec("images/banners/stellar_card_goddess.png", "Quà tặng đặc biệt", "Theo dõi sự kiện và điều kiện tham gia"),
            CategorySlideSpec("images/banners/stellar_card_heritage.png", "Bộ sưu tập di sản", "Khám phá những phần quà theo chủ đề"),
            CategorySlideSpec("images/banners/stellar_card_heart.png", "Quà tặng SenBank", "Xem thể lệ trước khi tham gia"),
        ),
    ),
)

/**
 * Màn Chi tiết Danh mục Ưu đãi đối chiếu 100% với Flutter `promotion_category_screen.dart`
 * (hỗ trợ 8 chuyên mục: `car`, `home`, `electronics`, `highlands`, `travel`, `shopee`, `cashback`, `wheel`).
 */
@Composable
fun PromotionCategoryScreen(
    categoryKey: String,
    promotions: List<PromoVoucherItem> = emptyList(),
    flashDeals: List<PromoFlashDealItem> = emptyList(),
    installmentDeals: List<PromoInstallmentDealItem> = emptyList(),
    events: List<PromoEventItem> = emptyList(),
    onNavigateRoute: (String) -> Unit,
    onBack: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val haptics = LocalHapticFeedback.current
    val theme = PROMOTION_CATEGORY_THEMES[categoryKey] ?: PROMOTION_CATEGORY_THEMES.getValue("car")

    val surfaceBg = if (tokens.isDark) {
        Color.Transparent
    } else {
        lerp(Color(0xFFF7F9FC), tokens.meshColors.firstOrNull() ?: Color(0xFFEEF2F6), 0.35f)
    }
    val cardBg = if (tokens.isDark) tokens.surfaceGlass else Color.White
    val cardBorder = if (tokens.isDark) tokens.surfaceHairlineBorder else lerp(Color(0xFFE5EAF0), tokens.buttonOutlinedBorder, 0.18f)
    val textMain = if (tokens.isDark) tokens.textPrimary else Color(0xFF13263A)
    val textSub = if (tokens.isDark) tokens.textSecondary else Color(0xFF64748B)
    val textBody = if (tokens.isDark) tokens.textSecondary else Color(0xFF475569)

    val pagerState = rememberPagerState(pageCount = { theme.slides.size })
    LaunchedEffect(theme.key) {
        if (theme.slides.size < 2) return@LaunchedEffect
        while (true) {
            delay(6000)
            val next = (pagerState.currentPage + 1) % theme.slides.size
            pagerState.animateScrollToPage(next, animationSpec = tween(500))
        }
    }

    val totalCount = theme.catalog.size + promotions.size + flashDeals.size + installmentDeals.size + events.size

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(surfaceBg)
            .statusBarsPadding()
            .navigationBarsPadding(),
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(
                modifier = Modifier
                    .size(40.dp)
                    .clip(CircleShape)
                    .background(cardBg.copy(alpha = 0.92f))
                    .border(0.8.dp, cardBorder, CircleShape)
                    .clickable {
                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        onBack()
                    },
                contentAlignment = Alignment.Center,
            ) {
                Icon(
                    imageVector = Icons.AutoMirrored.Rounded.ArrowBack,
                    contentDescription = "Quay lại",
                    tint = textMain,
                    modifier = Modifier.size(20.dp),
                )
            }
            Spacer(modifier = Modifier.width(12.dp))
            Text(
                text = theme.title,
                fontFamily = BeVietnamProFontFamily,
                fontSize = 17.sp,
                fontWeight = FontWeight.Bold,
                color = textMain,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
        }

        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(bottom = 120.dp),
        ) {
            item(key = "category_hero_pager", contentType = "hero_pager") {
                Column(modifier = Modifier.padding(top = 4.dp)) {
                    HorizontalPager(
                        state = pagerState,
                        contentPadding = PaddingValues(start = 16.dp, end = 24.dp),
                        pageSpacing = 10.dp,
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(if (theme.containedSlides) 184.dp else 204.dp),
                    ) { page ->
                        val slide = theme.slides[page]
                        Box(
                            modifier = Modifier
                                .fillMaxSize()
                                .clip(RoundedCornerShape(20.dp)),
                        ) {
                            if (theme.containedSlides) {
                                CategoryContainedSlide(theme = theme, slide = slide)
                            } else {
                                CategoryPhotoSlide(slide = slide)
                            }
                        }
                    }

                    Spacer(modifier = Modifier.height(9.dp))

                    CategoryHeroPagerDots(
                        pagerState = pagerState,
                        pageCount = theme.slides.size,
                        accent = theme.accent,
                    )
                }
            }

            item(key = "category_intro", contentType = "intro") {
                Column(modifier = Modifier.padding(start = 20.dp, top = 18.dp, end = 20.dp, bottom = 12.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(theme.icon, contentDescription = null, tint = theme.accent, modifier = Modifier.size(18.dp))
                        Spacer(modifier = Modifier.width(8.dp))
                        Text(
                            text = theme.eyebrow,
                            fontSize = 11.sp,
                            fontWeight = FontWeight.Bold,
                            letterSpacing = 0.45.sp,
                            color = theme.accent,
                            modifier = Modifier.weight(1f),
                        )
                        Text(
                            text = "$totalCount mục liên quan",
                            fontSize = 11.sp,
                            fontWeight = FontWeight.Medium,
                            color = textSub,
                        )
                    }
                    Spacer(modifier = Modifier.height(5.dp))
                    Text(
                        text = theme.intro,
                        fontSize = 13.sp,
                        lineHeight = 18.2.sp,
                        color = textBody,
                    )
                }
            }

            if (theme.catalog.isNotEmpty()) {
                item(key = "catalog_heading", contentType = "heading") {
                    CategorySectionHeading(title = "Sản phẩm & dịch vụ", textColor = textMain)
                }
                val rows = theme.catalog.chunked(2)
                items(
                    items = rows,
                    key = { pair -> pair.firstOrNull()?.title ?: pair.hashCode() },
                    contentType = { "catalog_row" },
                ) { pair ->
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 16.dp)
                            .padding(bottom = 10.dp),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        pair.forEach { catItem ->
                            CategoryCatalogCard(
                                item = catItem,
                                accent = theme.accent,
                                cardBg = cardBg,
                                cardBorder = cardBorder,
                                textMain = textMain,
                                textSub = textSub,
                                modifier = Modifier.weight(1f),
                                onClick = {
                                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                    onNavigateRoute(catItem.route)
                                },
                            )
                        }
                        if (pair.size == 1) {
                            Spacer(modifier = Modifier.weight(1f))
                        }
                    }
                }
            }

            if (installmentDeals.isNotEmpty()) {
                item(key = "installments_heading", contentType = "heading") {
                    CategorySectionHeading(title = "Gói trả góp liên quan", textColor = textMain)
                }
                items(
                    items = installmentDeals,
                    key = { it.id },
                    contentType = { "installment_deal" },
                ) { deal ->
                    CategoryOfferSurface(
                        cardBg = cardBg,
                        cardBorder = cardBorder,
                    ) {
                        Text(deal.title, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = textMain)
                        Spacer(modifier = Modifier.height(4.dp))
                        Text(deal.partner, fontSize = 11.5.sp, color = textSub)
                        Spacer(modifier = Modifier.height(10.dp))
                        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            CategoryDealTag(text = deal.interest, color = theme.accent)
                            CategoryDealTag(text = deal.maxLimit, color = theme.accent)
                            CategoryDealTag(text = deal.duration, color = theme.accent)
                        }
                        Spacer(modifier = Modifier.height(8.dp))
                        Text(deal.desc, fontSize = 12.sp, color = textBody)
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
                            TextButton(onClick = { onNavigateRoute("/bills/quick-loan") }) {
                                Text("Tìm hiểu gói vay", color = theme.accent, fontWeight = FontWeight.Bold)
                                Spacer(modifier = Modifier.width(4.dp))
                                Icon(Icons.AutoMirrored.Rounded.ArrowForward, contentDescription = null, tint = theme.accent, modifier = Modifier.size(16.dp))
                            }
                        }
                    }
                }
            }

            if (promotions.isNotEmpty()) {
                item(key = "promotions_heading", contentType = "heading") {
                    CategorySectionHeading(
                        title = if (categoryKey == "wheel") "Ưu đãi đang diễn ra" else "Ưu đãi dành cho bạn",
                        textColor = textMain,
                    )
                }
                items(
                    items = promotions,
                    key = { it.id },
                    contentType = { "promotion" },
                ) { p ->
                    CategoryOfferSurface(cardBg = cardBg, cardBorder = cardBorder) {
                        Row(verticalAlignment = Alignment.Top) {
                            Text(p.brand, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = textSub, modifier = Modifier.weight(1f))
                            CategoryDealTag(text = p.discount, color = theme.accent)
                        }
                        Spacer(modifier = Modifier.height(8.dp))
                        Text(p.title, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = textMain)
                        Spacer(modifier = Modifier.height(5.dp))
                        Text(p.desc, fontSize = 12.sp, color = textBody)
                        Spacer(modifier = Modifier.height(10.dp))
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(
                                text = "${p.code}  ·  ${p.expiry}",
                                fontSize = 10.5.sp,
                                color = textSub,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                                modifier = Modifier.weight(1f),
                            )
                            TextButton(onClick = { onNavigateRoute(p.route) }) {
                                Text("Xem ưu đãi", color = theme.accent, fontWeight = FontWeight.Bold)
                            }
                        }
                    }
                }
            }

            if (flashDeals.isNotEmpty()) {
                item(key = "flash_heading", contentType = "heading") {
                    CategorySectionHeading(title = "Ưu đãi giờ vàng", textColor = textMain)
                }
                items(
                    items = flashDeals,
                    key = { it.id },
                    contentType = { "flash_deal" },
                ) { deal ->
                    CategoryOfferSurface(cardBg = cardBg, cardBorder = cardBorder) {
                        Row {
                            Text(deal.brand, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = textSub, modifier = Modifier.weight(1f))
                            CategoryDealTag(text = deal.discount, color = theme.accent)
                        }
                        Spacer(modifier = Modifier.height(7.dp))
                        Text(deal.title.replace("\n", " "), fontSize = 15.sp, fontWeight = FontWeight.Bold, color = textMain)
                        Spacer(modifier = Modifier.height(8.dp))
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text("${deal.code}  ·  ${deal.left}", fontSize = 11.sp, color = textSub, modifier = Modifier.weight(1f))
                            TextButton(onClick = { onNavigateRoute(deal.route) }) {
                                Text("Dùng ưu đãi", color = theme.accent, fontWeight = FontWeight.Bold)
                            }
                        }
                    }
                }
            }

            if (events.isNotEmpty()) {
                item(key = "events_heading", contentType = "heading") {
                    CategorySectionHeading(title = "Sự kiện & quà tặng", textColor = textMain)
                }
                items(
                    items = events,
                    key = { it.id },
                    contentType = { "event" },
                ) { ev ->
                    CategoryOfferSurface(cardBg = cardBg, cardBorder = cardBorder) {
                        Row(verticalAlignment = Alignment.Top) {
                            Box(
                                modifier = Modifier
                                    .size(44.dp)
                                    .clip(RoundedCornerShape(13.dp))
                                    .background(theme.accent.copy(alpha = 0.10f)),
                                contentAlignment = Alignment.Center,
                            ) {
                                Icon(Icons.Rounded.CardGiftcard, contentDescription = null, tint = theme.accent)
                            }
                            Spacer(modifier = Modifier.width(12.dp))
                            Column(modifier = Modifier.weight(1f)) {
                                Text(ev.title, fontSize = 14.sp, fontWeight = FontWeight.Bold, color = textMain)
                                Spacer(modifier = Modifier.height(5.dp))
                                Text(ev.reward, fontSize = 12.sp, color = textBody)
                                Spacer(modifier = Modifier.height(7.dp))
                                Text("${ev.date}  ·  ${ev.participants}", fontSize = 10.5.sp, color = textSub)
                                Spacer(modifier = Modifier.height(8.dp))
                                CategoryDealTag(
                                    text = if (ev.isActive) "ĐANG DIỄN RA" else "ĐÃ KẾT THÚC",
                                    color = if (ev.isActive) theme.accent else Color(0xFF64748B),
                                )
                            }
                        }
                    }
                }
            }

            if (promotions.isEmpty() && installmentDeals.isEmpty() && events.isEmpty() && flashDeals.isEmpty()) {
                item {
                    Box(modifier = Modifier.padding(start = 20.dp, top = 14.dp, end = 20.dp, bottom = 20.dp)) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(18.dp))
                                .background(cardBg)
                                .border(0.8.dp, cardBorder, RoundedCornerShape(18.dp))
                                .padding(15.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Icon(theme.icon, contentDescription = null, tint = theme.accent, modifier = Modifier.size(24.dp))
                            Spacer(modifier = Modifier.width(12.dp))
                            Text(
                                text = "Hiện chưa có ưu đãi đang áp dụng cho chủ đề này. Chương trình mới sẽ xuất hiện tại đây khi mở bán.",
                                fontSize = 12.sp,
                                lineHeight = 16.8.sp,
                                color = textBody,
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun CategoryHeroPagerDots(
    pagerState: PagerState,
    pageCount: Int,
    accent: Color,
) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.Center,
    ) {
        val currentPage = pagerState.currentPage
        for (idx in 0 until pageCount) {
            val active = idx == currentPage
            val width by animateDpAsState(
                targetValue = if (active) 18.dp else 5.dp,
                animationSpec = tween(180),
                label = "cat_dot_$idx",
            )
            Box(
                modifier = Modifier
                    .padding(horizontal = 3.dp)
                    .width(width)
                    .height(5.dp)
                    .clip(RoundedCornerShape(4.dp))
                    .background(if (active) accent else Color(0xFFCBD5E1)),
            )
        }
    }
}

private val CATEGORY_PHOTO_SCRIM_BRUSH = Brush.verticalGradient(
    0.28f to Color.Transparent,
    1.0f to Color(0xD9000000),
)

@Composable
private fun CategoryPhotoSlide(slide: CategorySlideSpec) {
    Box(modifier = Modifier.fillMaxSize()) {
        SenAssetImage(
            relativePath = slide.image,
            contentDescription = slide.title,
            contentScale = ContentScale.Crop,
            modifier = Modifier.fillMaxSize(),
        )
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(CATEGORY_PHOTO_SCRIM_BRUSH),
        )
        Column(
            modifier = Modifier
                .align(Alignment.BottomStart)
                .padding(start = 18.dp, end = 18.dp, bottom = if (slide.credit == null) 16.dp else 12.dp),
        ) {
            Text(
                text = slide.title,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                fontSize = 20.sp,
                fontWeight = FontWeight.Bold,
                color = Color.White,
            )
            Spacer(modifier = Modifier.height(3.dp))
            Text(
                text = slide.detail,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                fontSize = 12.sp,
                color = Color(0xFFE2E8F0),
            )
            slide.credit?.let { credit ->
                Spacer(modifier = Modifier.height(3.dp))
                Text(
                    text = credit,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    fontSize = 9.sp,
                    color = Color(0xFFE2E8F0),
                )
            }
        }
    }
}

@Composable
private fun CategoryContainedSlide(
    theme: PromotionCategoryThemeSpec,
    slide: CategorySlideSpec,
) {
    val darkWheel = theme.key == "wheel"
    Row(
        modifier = Modifier
            .fillMaxSize()
            .background(if (darkWheel) Color(0xFF18202B) else Color.White)
            .padding(12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(
            modifier = Modifier.weight(1f),
            verticalArrangement = Arrangement.Center,
        ) {
            Text(
                text = slide.title,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
                fontSize = 18.sp,
                lineHeight = 20.7.sp,
                fontWeight = FontWeight.Bold,
                color = if (darkWheel) Color.White else Color(0xFF13263A),
            )
            Spacer(modifier = Modifier.height(6.dp))
            Text(
                text = slide.detail,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
                fontSize = 11.sp,
                lineHeight = 14.3.sp,
                color = if (darkWheel) Color(0xFFCBD5E1) else Color(0xFF64748B),
            )
        }
        Spacer(modifier = Modifier.width(8.dp))
        SenAssetImage(
            relativePath = slide.image,
            contentDescription = slide.title,
            contentScale = ContentScale.Fit,
            modifier = Modifier
                .width(128.dp)
                .height(144.dp),
        )
    }
}

@Composable
private fun CategoryCatalogCard(
    item: CategoryCatalogItemSpec,
    accent: Color,
    cardBg: Color,
    cardBorder: Color,
    textMain: Color,
    textSub: Color,
    modifier: Modifier = Modifier,
    onClick: () -> Unit,
) {
    Column(
        modifier = modifier
            .height(230.dp)
            .clip(RoundedCornerShape(16.dp))
            .background(cardBg)
            .border(1.dp, cardBorder, RoundedCornerShape(16.dp))
            .clickable(onClick = onClick)
            .padding(11.dp),
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(76.dp)
                .clip(RoundedCornerShape(11.dp))
                .background(accent.copy(alpha = 0.08f)),
            contentAlignment = Alignment.Center,
        ) {
            if (item.image != null) {
                SenAssetImage(
                    relativePath = item.image,
                    contentDescription = item.title,
                    contentScale = ContentScale.Crop,
                    modifier = Modifier.fillMaxSize(),
                )
            } else {
                Icon(item.icon, contentDescription = null, tint = accent)
            }
        }
        Spacer(modifier = Modifier.height(8.dp))
        Text(
            text = item.badge,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            fontSize = 9.sp,
            fontWeight = FontWeight.Bold,
            letterSpacing = 0.3.sp,
            color = accent,
        )
        Spacer(modifier = Modifier.height(3.dp))
        Text(
            text = item.title,
            maxLines = 2,
            overflow = TextOverflow.Ellipsis,
            fontSize = 13.sp,
            lineHeight = 15.6.sp,
            fontWeight = FontWeight.Bold,
            color = textMain,
        )
        Spacer(modifier = Modifier.height(4.dp))
        Text(
            text = item.detail,
            maxLines = 2,
            overflow = TextOverflow.Ellipsis,
            fontSize = 10.5.sp,
            lineHeight = 13.6.sp,
            color = textSub,
            modifier = Modifier.weight(1f),
        )
        Box(
            modifier = Modifier.height(36.dp),
            contentAlignment = Alignment.CenterStart,
        ) {
            Text(
                text = item.actionLabel,
                fontSize = 11.sp,
                fontWeight = FontWeight.Bold,
                color = accent,
            )
        }
    }
}

@Composable
private fun CategorySectionHeading(title: String, textColor: Color) {
    Text(
        text = title,
        fontSize = 15.sp,
        fontWeight = FontWeight.Bold,
        color = textColor,
        modifier = Modifier.padding(start = 20.dp, top = 16.dp, end = 20.dp, bottom = 10.dp),
    )
}

@Composable
private fun CategoryOfferSurface(
    cardBg: Color,
    cardBorder: Color,
    content: @Composable () -> Unit,
) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(start = 16.dp, end = 16.dp, bottom = 10.dp)
            .clip(RoundedCornerShape(18.dp))
            .background(cardBg)
            .border(0.8.dp, cardBorder, RoundedCornerShape(18.dp))
            .padding(15.dp),
    ) {
        content()
    }
}

@Composable
private fun CategoryDealTag(text: String, color: Color) {
    Box(
        modifier = Modifier
            .clip(RoundedCornerShape(8.dp))
            .background(color.copy(alpha = 0.10f))
            .padding(horizontal = 8.dp, vertical = 4.dp),
    ) {
        Text(
            text = text,
            fontSize = 10.sp,
            fontWeight = FontWeight.Bold,
            color = color,
        )
    }
}
