package com.senhong.bank.nativeapp.feature.promotions

import com.senhong.bank.core.data.api.PromotionCampaignDto
import com.senhong.bank.core.data.api.PromotionDto
import com.senhong.bank.core.data.repository.strOrNull
import com.senhong.bank.nativeapp.feature.home.resolveBannerNetworkUrl
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import java.text.NumberFormat
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale

data class PromoHeroBannerItem(
    val title: String,
    val subtitle: String,
    val tag: String,
    val route: String,
    val imagePath: String,
    val isNetworkImage: Boolean = false,
    val fallbackAsset: String = "images/banners/banner_smartphone_tech.jpg",
)

data class PromoVoucherItem(
    val id: String,
    val brand: String,
    val category: String,
    val title: String,
    val desc: String,
    val discount: String,
    val code: String,
    val condition: String,
    val expiry: String,
    val route: String,
    val isHot: Boolean,
    val isCurrentlyActive: Boolean,
)

data class PromoEventItem(
    val id: String,
    val title: String,
    val date: String,
    val badge: String,
    val reward: String,
    val participants: String,
    val route: String,
    val category: String,
    val isActive: Boolean,
)

data class PromoInstallmentDealItem(
    val id: String,
    val type: String,
    val title: String,
    val partner: String,
    val interest: String,
    val maxLimit: String,
    val duration: String,
    val desc: String,
    val imagePath: String?,
    val tag: String,
)

data class PromoFlashDealItem(
    val id: String,
    val brand: String,
    val title: String,
    val discount: String,
    val code: String,
    val left: String,
    val progress: Float,
    val route: String,
)

internal fun formatVndCompact(amount: Long): String {
    val nf = NumberFormat.getNumberInstance(Locale.forLanguageTag("vi-VN"))
    return "${nf.format(amount)} VND"
}

private fun parseIsoDateDdMmYyyy(raw: String?): LocalDate? {
    if (raw.isNullOrBlank()) return null
    val trimmed = raw.trim()
    val instant = runCatching { Instant.parse(trimmed) }.getOrNull()
    if (instant != null) {
        return instant.atZone(ZoneId.systemDefault()).toLocalDate()
    }
    if (trimmed.length >= 10) {
        return runCatching { LocalDate.parse(trimmed.take(10)) }.getOrNull()
    }
    return null
}

internal fun isExpiryActive(expiryText: String?): Boolean {
    if (expiryText.isNullOrBlank()) return true
    if (expiryText.contains("không giới hạn", ignoreCase = true) ||
        expiryText.contains("liên tục", ignoreCase = true)
    ) {
        return true
    }
    val match = Regex("""(\d{1,2})/(\d{1,2})/(\d{4})""").findAll(expiryText).lastOrNull() ?: return true
    val d = match.groupValues[1].toIntOrNull() ?: return true
    val m = match.groupValues[2].toIntOrNull() ?: return true
    val y = match.groupValues[3].toIntOrNull() ?: return true
    val date = runCatching { LocalDate.of(y, m, d) }.getOrNull() ?: return true
    return !date.isBefore(LocalDate.now())
}

internal fun mapDtoToPromoVoucher(dto: PromotionDto): PromoVoucherItem {
    val value = dto.discountValue
        ?: dto.discountAmount?.toLong()
        ?: dto.discountPercent?.toLong()
        ?: 0L
    val isPercent = dto.discountType?.equals("PERCENT", ignoreCase = true) == true ||
        (dto.discountValue == null && (dto.discountPercent ?: 0.0) > 0.0)
    val discount = when {
        value <= 0L -> "ƯU ĐÃI"
        isPercent -> "GIẢM $value%"
        value >= 1_000_000L && value % 1_000_000L == 0L -> "GIẢM ${value / 1_000_000L}TR"
        value >= 1_000L -> "GIẢM ${(value / 1_000.0).let { kotlin.math.round(it).toLong() }}K"
        else -> "GIẢM ${formatVndCompact(value)}"
    }
    val minOrder = dto.minOrderAmount ?: 0L
    val validDate = parseIsoDateDdMmYyyy(dto.validUntil ?: dto.expiryDate)
    val expiry = if (validDate != null) {
        "HSD: ${validDate.dayOfMonth}/${validDate.monthValue}/${validDate.year}"
    } else {
        "HSD: liên tục"
    }
    val isHot = discount.contains("50%") || discount.contains("100%") || discount.contains("2TR")
    return PromoVoucherItem(
        id = dto.id,
        brand = "Sen Hồng Bank",
        category = "Ưu đãi Sen Hồng",
        title = dto.title ?: dto.name ?: dto.code ?: "Ưu đãi Sen Hồng",
        desc = dto.description.orEmpty(),
        discount = discount,
        code = dto.code ?: "SENHONG",
        condition = if (minOrder > 0L) {
            "Đơn tối thiểu ${formatVndCompact(minOrder)}"
        } else {
            "Áp dụng mọi đơn hàng"
        },
        expiry = expiry,
        route = "/scan-qr",
        isHot = isHot,
        isCurrentlyActive = dto.active && isExpiryActive(expiry),
    )
}

private val RULES_JSON = Json { ignoreUnknownKeys = true }

private fun parseRulesJson(raw: String?): JsonObject? {
    if (raw.isNullOrBlank()) return null
    return runCatching { RULES_JSON.parseToJsonElement(raw) as? JsonObject }.getOrNull()
}

private fun defaultBannerAssetForCategory(cat: String): String = when (cat.lowercase()) {
    "deposit" -> "images/banners/banner_smartphone_tech.jpg"
    "referral" -> "images/banners/banner_car_loan_couple.webp"
    "savings", "travel" -> "images/banners/banner_tropical_travel.jpg"
    "bills" -> "images/banners/highlands_drip.webp"
    "p2p" -> "images/banners/da_nang_golden_bridge.webp"
    "car" -> "images/banners/banner_luxury_car.jpg"
    else -> "images/banners/banner_smartphone_tech.jpg"
}

internal fun mapCampaignToBanner(c: PromotionCampaignDto): PromoHeroBannerItem {
    val rules = parseRulesJson(c.rulesJson)
    val category = (c.category ?: rules.strOrNull("category") ?: c.type.orEmpty()).lowercase()
    val fallback = defaultBannerAssetForCategory(category)
    val rawImage = c.imageUrl
        ?: rules.strOrNull("imagePath")
        ?: rules.strOrNull("mediaId")?.takeIf { it.isNotBlank() }?.let { "/promotions/media/$it" }
    val cleanedRaw = rawImage?.trim().orEmpty()
    val networkUrl = if (cleanedRaw.isNotEmpty()) resolveBannerNetworkUrl(cleanedRaw) else null
    val resolvedAsset = when {
        cleanedRaw.startsWith("assets/") -> cleanedRaw.removePrefix("assets/")
        cleanedRaw.startsWith("images/") -> cleanedRaw
        cleanedRaw.isNotEmpty() && networkUrl == null -> cleanedRaw.trimStart('/')
        else -> fallback
    }
    return PromoHeroBannerItem(
        title = c.name.orEmpty(),
        subtitle = c.description.orEmpty(),
        tag = (c.badgeText ?: rules.strOrNull("badge") ?: c.type ?: "ƯU ĐÃI").uppercase(),
        route = c.targetRoute ?: rules.strOrNull("route") ?: "/promotions",
        imagePath = networkUrl ?: resolvedAsset,
        isNetworkImage = networkUrl != null,
        fallbackAsset = fallback,
    )
}

internal fun mapCampaignToEvent(c: PromotionCampaignDto): PromoEventItem {
    val rules = parseRulesJson(c.rulesJson)
    val category = (c.category ?: rules.strOrNull("category") ?: c.type.orEmpty()).lowercase()
    val participants = c.participantsCount ?: 0
    val rewardAmt = c.rewardAmount?.toLong() ?: 0L
    val end = parseIsoDateDdMmYyyy(c.endDate)
    val dateText = if (end != null) {
        "Đến ${end.format(DateTimeFormatter.ofPattern("dd/MM/yyyy"))}"
    } else {
        "Diễn ra liên tục"
    }
    return PromoEventItem(
        id = c.id ?: "${c.name}-${c.endDate}",
        title = c.name ?: "Sự kiện Sen Hồng Bank",
        date = dateText,
        badge = (c.badgeText ?: rules.strOrNull("badge") ?: c.type ?: "SỰ KIỆN").uppercase(),
        reward = if (rewardAmt > 0L) formatVndCompact(rewardAmt) else "Theo quy định chương trình",
        participants = if (participants > 0) "$participants người đã tham gia" else "Mới mở — hãy là người đầu tiên",
        route = c.targetRoute ?: rules.strOrNull("route") ?: "/promotions",
        category = category,
        isActive = isExpiryActive(dateText),
    )
}
