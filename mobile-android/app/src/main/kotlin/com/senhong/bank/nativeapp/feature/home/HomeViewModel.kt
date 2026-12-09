package com.senhong.bank.nativeapp.feature.home

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import com.senhong.bank.core.data.api.PromotionCampaignDto
import com.senhong.bank.core.data.repository.NotificationRepository
import com.senhong.bank.core.data.repository.ProfileSupportRepository
import com.senhong.bank.core.data.repository.PromotionRepository
import com.senhong.bank.core.data.repository.UserSession
import com.senhong.bank.core.data.repository.WalletRepository
import com.senhong.bank.core.data.repository.doubleOrNull
import com.senhong.bank.core.data.repository.strOrNull
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.core.model.TransactionEntity
import com.senhong.bank.core.model.WalletEntity
import com.senhong.bank.core.realtime.RealtimeConnectionState
import com.senhong.bank.core.realtime.RealtimeNotificationClient
import kotlinx.coroutines.Job
import kotlinx.coroutines.async
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.doubleOrNull
import kotlinx.serialization.json.jsonPrimitive
import java.math.BigDecimal

/**
 * Mô tả 1 banner khuyến mãi (khớp 1-1 `_PromoData` trong `curved_promo_banner.dart`).
 */
data class HomePromoItem(
    val badgeText: String,
    val title: String,
    val highlightValue: String,
    val buttonText: String,
    val route: String,
    val imageAsset: String,
    val fallbackAsset: String,
    val category: String,
    val placement: String,
)

data class HomeUiState(
    val isLoading: Boolean = true,
    val isRefreshing: Boolean = false,
    val wallet: WalletEntity? = null,
    val transactions: List<TransactionEntity> = emptyList(),
    val displayName: String = "",
    val accountNumber: String = "",
    val avatarUrl: String? = null,
    val unreadNotifCount: Int = 0,
    val isLoadingCampaigns: Boolean = true,
    val carouselPromos: List<HomePromoItem> = emptyList(),
    val slantedPromo: HomePromoItem? = null,
    val hasShownPromoPopup: Boolean = false,
    val realtimeState: RealtimeConnectionState = RealtimeConnectionState.DISCONNECTED,
    val lastRealtimeBanner: String? = null,
    val errorMessage: String? = null,
)

class HomeViewModel(
    private val walletRepository: WalletRepository,
    private val realtimeClient: RealtimeNotificationClient,
    private val promotionRepository: PromotionRepository,
    private val notificationRepository: NotificationRepository,
    private val profileSupportRepository: ProfileSupportRepository,
) : ViewModel() {

    private val _uiState = MutableStateFlow(HomeUiState())
    val uiState: StateFlow<HomeUiState> = _uiState.asStateFlow()

    private var activeSession: UserSession? = null
    private var realtimeThrottleJob: Job? = null
    private val recentRealtimeTxIds = LinkedHashSet<String>()
    private val lenientJson = Json { ignoreUnknownKeys = true }

    init {
        viewModelScope.launch {
            realtimeClient.connectionState.collect { state ->
                _uiState.update { it.copy(realtimeState = state) }
            }
        }
        viewModelScope.launch {
            realtimeClient.notifications.collect { payload ->
                val txId = payload.strOrNull("transactionId")
                    ?: payload.strOrNull("id")
                    ?: ""
                if (txId.isNotEmpty() && !recentRealtimeTxIds.add(txId)) {
                    return@collect
                }
                if (recentRealtimeTxIds.size > 50) {
                    recentRealtimeTxIds.iterator().let { if (it.hasNext()) { it.next(); it.remove() } }
                }

                // Cập nhật lạc quan số dư tức thì từ payload nếu backend đã gửi kèm (khớp Flutter)
                val newBalanceRaw = payload.doubleOrNull("newBalance")
                if (newBalanceRaw != null) {
                    val bd = BigDecimal.valueOf(newBalanceRaw)
                    _uiState.update { st ->
                        st.copy(
                            wallet = st.wallet?.copy(balance = bd, availableBalance = bd),
                            isLoading = false,
                        )
                    }
                }

                val message = payload.strOrNull("message")
                    ?: payload.strOrNull("title")
                    ?: "Số dư vừa cập nhật biến động mới"
                _uiState.update { it.copy(lastRealtimeBanner = message) }

                // Gộp/throttle làm mới số dư + unread count 550ms (khớp Flutter _listenRealtime)
                realtimeThrottleJob?.cancel()
                realtimeThrottleJob = viewModelScope.launch {
                    delay(550L)
                    refreshWalletAndUnread()
                }
            }
        }
    }

    fun bindSession(session: UserSession) {
        if (activeSession?.accessToken == session.accessToken && _uiState.value.wallet != null) {
            return
        }
        activeSession = session
        _uiState.update {
            it.copy(
                displayName = cleanDisplayName(session.fullName),
                accountNumber = session.phoneNumber,
            )
        }
        refresh(isPullToRefresh = false)
    }

    fun markPromoPopupShown() {
        _uiState.update { it.copy(hasShownPromoPopup = true) }
    }

    fun updateAvatarUrl(avatarUrl: String?) {
        _uiState.update { it.copy(avatarUrl = avatarUrl?.takeIf { value -> value.isNotBlank() }) }
    }

    fun dismissBanner() {
        _uiState.update { it.copy(lastRealtimeBanner = null) }
    }

    fun refresh(isPullToRefresh: Boolean = false) {
        val session = activeSession ?: return
        viewModelScope.launch {
            _uiState.update {
                it.copy(
                    isLoading = it.wallet == null,
                    isRefreshing = isPullToRefresh,
                    errorMessage = null,
                )
            }

            val walletDeferred = async { walletRepository.getMyWallet() }
            val unreadDeferred = async { notificationRepository.getUnreadCount() }
            val campaignsDeferred = async { promotionRepository.getCampaigns() }
            val profileDeferred = async { profileSupportRepository.getUserProfile() }

            val walletResult = walletDeferred.await()
            val unreadResult = unreadDeferred.await()
            val campaignsResult = campaignsDeferred.await()
            val profileResult = profileDeferred.await()

            val unreadCount = (unreadResult as? AppResult.Success)?.data ?: _uiState.value.unreadNotifCount

            if (profileResult is AppResult.Success) {
                val obj = profileResult.data
                val fullName = cleanDisplayName(obj.strOrNull("fullName").orEmpty())
                val phone = obj.strOrNull("phoneNumber").orEmpty()
                val avatar = obj.strOrNull("avatarUrl")
                _uiState.update { st ->
                    st.copy(
                        displayName = fullName.ifBlank { st.displayName },
                        accountNumber = phone.ifBlank { st.accountNumber },
                        avatarUrl = avatar?.takeIf { it.isNotBlank() } ?: st.avatarUrl,
                    )
                }
            }

            when (campaignsResult) {
                is AppResult.Success -> {
                    val mapped = campaignsResult.data.map(::campaignToPromo)
                    val carousel = mapped.filter { it.placement == "ALL" || it.placement == "HOME_CAROUSEL" }
                    val slanted = mapped.firstOrNull { it.placement == "HOME_SLANTED" }
                    _uiState.update {
                        it.copy(
                            isLoadingCampaigns = false,
                            carouselPromos = carousel.ifEmpty { DEFAULT_FALLBACK_CAROUSEL_PROMOS },
                            slantedPromo = slanted,
                        )
                    }
                }
                is AppResult.Failure -> {
                    _uiState.update { st ->
                        st.copy(
                            isLoadingCampaigns = false,
                            carouselPromos = st.carouselPromos.ifEmpty { DEFAULT_FALLBACK_CAROUSEL_PROMOS },
                        )
                    }
                }
            }

            when (walletResult) {
                is AppResult.Success -> {
                    val wallet = walletResult.data
                    _uiState.update {
                        it.copy(
                            wallet = wallet,
                            unreadNotifCount = unreadCount,
                            isLoading = false,
                            isRefreshing = false,
                        )
                    }

                    // Kết nối STOMP realtime theo walletId & userId ngay khi có ví
                    realtimeClient.connect(
                        accessToken = session.accessToken,
                        walletId = wallet.id,
                        userId = session.userId.ifBlank { wallet.userId },
                    )

                    // Nạp trước lịch sử giao dịch cho màn History mà không chặn Home
                    when (val txResult = walletRepository.getRecentTransactions(wallet.id, page = 0, size = 15)) {
                        is AppResult.Success -> _uiState.update { it.copy(transactions = txResult.data) }
                        is AppResult.Failure -> Unit
                    }
                }
                is AppResult.Failure -> {
                    _uiState.update {
                        it.copy(
                            unreadNotifCount = unreadCount,
                            isLoading = false,
                            isRefreshing = false,
                            errorMessage = walletResult.error.message,
                        )
                    }
                }
            }
        }
    }

    fun refreshUnreadCount() {
        viewModelScope.launch {
            when (val res = notificationRepository.getUnreadCount()) {
                is AppResult.Success -> _uiState.update { it.copy(unreadNotifCount = res.data) }
                is AppResult.Failure -> Unit
            }
        }
    }

    private suspend fun refreshWalletAndUnread() {
        val walletRes = walletRepository.getMyWallet()
        val unreadRes = notificationRepository.getUnreadCount()
        _uiState.update { st ->
            st.copy(
                wallet = (walletRes as? AppResult.Success)?.data ?: st.wallet,
                unreadNotifCount = (unreadRes as? AppResult.Success)?.data ?: st.unreadNotifCount,
                isLoading = false,
            )
        }
        val walletId = _uiState.value.wallet?.id ?: return
        when (val txResult = walletRepository.getRecentTransactions(walletId, page = 0, size = 15)) {
            is AppResult.Success -> _uiState.update { it.copy(transactions = txResult.data) }
            is AppResult.Failure -> Unit
        }
    }

    private fun campaignToPromo(dto: PromotionCampaignDto): HomePromoItem {
        val rules: JsonObject? = dto.rulesJson?.takeIf { it.isNotBlank() }?.let {
            runCatching { lenientJson.parseToJsonElement(it) as? JsonObject }.getOrNull()
        }
        val category = (dto.category
            ?: rules.strOrNull("category")
            ?: dto.type.orEmpty()).lowercase()
        val fallbackAsset = CAMPAIGN_VISUALS[category] ?: CAMPAIGN_VISUALS.getValue("default")
        val rawImageUrl = (dto.imageUrl
            ?: rules.strOrNull("imagePath")
            ?: rules.strOrNull("mediaId")?.takeIf { it.isNotBlank() }?.let { "/promotions/media/$it" }
            ?: "").trim()
        val imageAsset = rawImageUrl.ifEmpty { fallbackAsset }
        val reward = dto.rewardAmount?.toInt() ?: 0
        val rewardText = when {
            reward >= 1_000_000 -> "THƯỞNG %.1f TRIỆU".format(reward / 1_000_000.0)
            reward > 0 -> "THƯỞNG ${reward / 1000}K"
            else -> "ƯU ĐÃI THẬT"
        }
        val badgeRaw = dto.badgeText
            ?: rules.strOrNull("badge")
            ?: dto.type
            ?: "SEN HỒNG"
        val buttonRaw = dto.buttonText
            ?: rules.strOrNull("buttonText")
            ?: "KHÁM PHÁ"
        val routeRaw = dto.targetRoute
            ?: rules.strOrNull("route")
            ?: "/promotions"
        val placementRaw = (dto.placement ?: "ALL").trim().uppercase().ifEmpty { "ALL" }

        return HomePromoItem(
            badgeText = badgeRaw.trim().uppercase().ifEmpty { "SEN HỒNG" },
            title = (dto.name ?: "").uppercase(),
            highlightValue = rewardText,
            buttonText = buttonRaw.trim().uppercase().ifEmpty { "KHÁM PHÁ" },
            route = routeRaw.trim().ifEmpty { "/promotions" },
            imageAsset = imageAsset,
            fallbackAsset = fallbackAsset,
            category = category,
            placement = placementRaw,
        )
    }

    private fun cleanDisplayName(raw: String): String {
        val trimmed = raw.trim().replace(Regex("\\s+"), " ")
        if (trimmed.equals("null", ignoreCase = true) || trimmed.equals("undefined", ignoreCase = true)) {
            return ""
        }
        return trimmed
    }

    class Factory(
        private val walletRepository: WalletRepository,
        private val realtimeClient: RealtimeNotificationClient,
        private val promotionRepository: PromotionRepository,
        private val notificationRepository: NotificationRepository,
        private val profileSupportRepository: ProfileSupportRepository,
    ) : ViewModelProvider.Factory {
        @Suppress("UNCHECKED_CAST")
        override fun <T : ViewModel> create(modelClass: Class<T>): T {
            return HomeViewModel(
                walletRepository = walletRepository,
                realtimeClient = realtimeClient,
                promotionRepository = promotionRepository,
                notificationRepository = notificationRepository,
                profileSupportRepository = profileSupportRepository,
            ) as T
        }
    }

    companion object {
        private val CAMPAIGN_VISUALS = mapOf(
            "deposit" to "assets/images/banners/clean_visa_banner.webp",
            "referral" to "assets/images/banners/vietnam_halong_bay.jpg",
            "savings" to "assets/images/banners/clean_stellar_banner.webp",
            "bills" to "assets/images/banners/clean_jcb_banner.webp",
            "p2p" to "assets/images/banners/vietnam_phu_quoc.jpg",
            "default" to "assets/images/banners/clean_visa_banner.webp",
        )

        private val DEFAULT_FALLBACK_CAROUSEL_PROMOS = listOf(
            HomePromoItem(
                badgeText = "SEN HỒNG VISA",
                title = "ƯU ĐÃI THẺ VISA SEN HỒNG",
                highlightValue = "THƯỞNG 500K",
                buttonText = "KHÁM PHÁ",
                route = "/promotions",
                imageAsset = "assets/images/banners/clean_visa_banner.webp",
                fallbackAsset = "assets/images/banners/clean_visa_banner.webp",
                category = "deposit",
                placement = "HOME_CAROUSEL",
            ),
            HomePromoItem(
                badgeText = "TIẾT KIỆM",
                title = "GỬI TIẾT KIỆM NHẬN THƯỞNG",
                highlightValue = "THƯỞNG 200K",
                buttonText = "MỞ SỔ NGAY",
                route = "/bills/savings",
                imageAsset = "assets/images/banners/clean_stellar_banner.webp",
                fallbackAsset = "assets/images/banners/clean_stellar_banner.webp",
                category = "savings",
                placement = "HOME_CAROUSEL",
            ),
            HomePromoItem(
                badgeText = "SEN HỒNG JCB",
                title = "THANH TOÁN HÓA ĐƠN HOÀN TIỀN",
                highlightValue = "THƯỞNG 100K",
                buttonText = "KHÁM PHÁ",
                route = "/bills",
                imageAsset = "assets/images/banners/clean_jcb_banner.webp",
                fallbackAsset = "assets/images/banners/clean_jcb_banner.webp",
                category = "bills",
                placement = "HOME_CAROUSEL",
            ),
            HomePromoItem(
                badgeText = "DU LỊCH HẠ LONG",
                title = "KHÁM PHÁ DI SẢN VIỆT NAM",
                highlightValue = "ƯU ĐÃI THẬT",
                buttonText = "ĐẶT NGAY",
                route = "/imedia-flight",
                imageAsset = "assets/images/banners/vietnam_halong_bay.jpg",
                fallbackAsset = "assets/images/banners/vietnam_halong_bay.jpg",
                category = "referral",
                placement = "HOME_CAROUSEL",
            ),
        )
    }
}
