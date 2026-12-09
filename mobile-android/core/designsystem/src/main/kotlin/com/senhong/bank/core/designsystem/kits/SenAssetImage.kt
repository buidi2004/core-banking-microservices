package com.senhong.bank.core.designsystem.kits

import android.content.Context
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import coil.compose.AsyncImage
import coil.request.ImageRequest
import coil.size.Precision
import java.util.concurrent.ConcurrentHashMap

private val resolvedAssetPathCache = ConcurrentHashMap<String, String>()

/**
 * Chuẩn hóa đường dẫn asset từ Backend/Flutter (`assets/images/...png`) sang đúng
 * file thực tế đã đóng gói trong `assets/senhong/` (ví dụ `.png` -> `.webp`).
 */
fun resolveExistingSenAssetPath(context: Context, relativePath: String): String {
    val cleanPath = relativePath.trim().removePrefix("assets/").removePrefix("/")
    if (cleanPath.isEmpty()) return cleanPath
    resolvedAssetPathCache[cleanPath]?.let { return it }

    fun assetExists(path: String): Boolean = runCatching {
        context.assets.open("senhong/$path").use { true }
    }.getOrDefault(false)

    val resolved = if (assetExists(cleanPath)) {
        cleanPath
    } else {
        val dotIdx = cleanPath.lastIndexOf('.')
        if (dotIdx > 0) {
            val stem = cleanPath.substring(0, dotIdx)
            listOf(".webp", ".jpg", ".png", ".jpeg")
                .map { "$stem$it" }
                .firstOrNull { assetExists(it) }
                ?: cleanPath
        } else {
            cleanPath
        }
    }
    if (resolvedAssetPathCache.size < 256) {
        resolvedAssetPathCache[cleanPath] = resolved
    }
    return resolved
}

/**
 * Tải trực tiếp mọi tài nguyên hình ảnh đã đồng bộ từ `mobile/assets/` (icon 3D, banner du lịch,
 * Hero/Login backgrounds, logo ngân hàng/ví) theo đúng đường dẫn tương đối như bản Flutter.
 */
@Composable
fun SenAssetImage(
    relativePath: String,
    contentDescription: String?,
    modifier: Modifier = Modifier,
    contentScale: ContentScale = ContentScale.Crop,
    maxWidthPx: Int? = null,
    maxHeightPx: Int? = null,
) {
    val context = LocalContext.current
    val resolvedPath = remember(relativePath) { resolveExistingSenAssetPath(context, relativePath) }
    val model = remember(resolvedPath, maxWidthPx, maxHeightPx, context) {
        val data = "file:///android_asset/senhong/$resolvedPath"
        if (maxWidthPx != null && maxHeightPx != null) {
            ImageRequest.Builder(context)
                .data(data)
                .size(maxWidthPx, maxHeightPx)
                .precision(Precision.INEXACT)
                .crossfade(false)
                .build()
        } else {
            data
        }
    }
    AsyncImage(
        model = model,
        contentDescription = contentDescription,
        contentScale = contentScale,
        modifier = modifier,
    )
}

object SenMediaPaths {
    fun heroBannerForPreset(linkedMediaId: String): String = when (linkedMediaId) {
        "senbank_festival" -> "images/senbank_hero_banner.jpg"
        "vietnam_spirit" -> "images/vietnam_hero_banner.jpg"
        "halong_bay" -> "images/banners/halong_bay.webp"
        "trang_an" -> "images/banners/trang_an.webp"
        "golden_bridge" -> "images/banners/da_nang_golden_bridge.webp"
        "sapa_terraces" -> "images/banners/sapa_terraces.webp"
        "crimson_aura" -> "images/hero_crimson_forest.webp"
        else -> "images/hero_$linkedMediaId.webp"
    }

    fun loginBackgroundForPreset(linkedMediaId: String): String = when (linkedMediaId) {
        "tropical_beach" -> "images/login_tropical_beach.webp"
        "crimson_forest" -> "images/login_crimson_forest.webp"
        "emerald_forest" -> "images/login_emerald_forest.webp"
        "amber_sunset" -> "images/login_amber_sunset.webp"
        "violet_sakura" -> "images/login_violet_sakura.webp"
        "obsidian_peak" -> "images/login_obsidian_peak.webp"
        "glass_liquid" -> "images/glass_background_pattern.webp"
        "senbank_festival" -> "images/senbank_hero_banner.jpg"
        "vietnam_spirit" -> "images/vietnam_hero_banner.jpg"
        "halong_bay" -> "images/banners/halong_bay.webp"
        "trang_an" -> "images/banners/trang_an.webp"
        "golden_bridge" -> "images/banners/da_nang_golden_bridge.webp"
        "sapa_terraces" -> "images/banners/sapa_terraces.webp"
        "crimson_aura" -> "images/login_crimson_forest.webp"
        else -> "images/login_$linkedMediaId.webp"
    }

    const val LOGO = "icons/senbank_logo.png"
    const val LOTUS_MARK = "icons/senbank_lotus_isolated.png"

    // 3D Service Icons (đồng bộ trực tiếp từ mobile/assets/images/service-icons/)
    const val ICON_TRANSFER = "images/service-icons/transfer.png"
    const val ICON_BILL_PAYMENT = "images/service-icons/bill-payment.png"
    const val ICON_PHONE_TOPUP = "images/service-icons/phone-topup.png"
    const val ICON_SAVINGS = "images/service-icons/savings.png"
    const val ICON_QUICK_LOAN = "images/service-icons/quick-loan.png"
    const val ICON_VIETLOTT = "images/service-icons/vietlott.png"
    const val ICON_VIETLOTT_TILE = "images/service-icons/02_ve_so_vietlott.png"
    const val ICON_FLIGHT = "images/service-icons/05_ve_may_bay.png"
    const val ICON_MORE_SERVICES = "images/service-icons/08_xem_them_dich_vu.png"
    const val ICON_DATA_4G = "images/service-icons/03_data_4g_nap_tien.png"
    const val ICON_GAME_CARD = "images/service-icons/06_data_4g_the_game.png"
    const val ICON_VUA_XO_SO = "images/service-icons/01_vua_xo_so.png"
    const val ICON_VAN_SO = "images/service-icons/07_van_so.png"
    const val ICON_DIGITAL_FLIGHT = "images/service-icons/04_ve_may_bay_so.png"

    val vietnamDestinations: List<Pair<String, String>> = listOf(
        "Vịnh Hạ Long · Ưu đãi du lịch" to "images/banners/halong_bay.webp",
        "Cầu Vàng Đà Nẵng · Hoàn tiền 10%" to "images/banners/da_nang_golden_bridge.webp",
        "Đảo Ngọc Phú Quốc · Vé bay 0đ phí" to "images/banners/phu_quoc.webp",
        "Ruộng bậc thang Sapa · Đặt phòng" to "images/banners/sapa_terraces.webp",
        "Di sản Tràng An · Thanh toán QR" to "images/banners/trang_an.webp",
    )
}
