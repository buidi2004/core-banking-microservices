package com.senhong.bank.nativeapp.feature.history

import android.content.ClipData
import android.content.ClipboardManager
import android.view.HapticFeedbackConstants
import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.CardGiftcard
import androidx.compose.material.icons.rounded.ChevronLeft
import androidx.compose.material.icons.rounded.ConfirmationNumber
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.DoneAll
import androidx.compose.material.icons.rounded.Info
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.Notifications
import androidx.compose.material.icons.rounded.NotificationsOff
import androidx.compose.material.icons.rounded.SwapVert
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.material3.pulltorefresh.PullToRefreshDefaults
import androidx.compose.material3.pulltorefresh.rememberPullToRefreshState
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.senhong.bank.core.data.api.MoneyRequestDto
import com.senhong.bank.core.data.api.NotificationItemDto
import com.senhong.bank.core.data.repository.NotificationParser
import com.senhong.bank.core.data.repository.NotificationRepository
import com.senhong.bank.core.data.repository.TransferRepository
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.components.SenSkeletonBox
import com.senhong.bank.core.designsystem.components.ThemeMeshBackground
import com.senhong.bank.core.designsystem.components.softPressScale
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.core.model.MoneyFormatter
import com.senhong.bank.core.model.TransactionEntity
import io.github.itshedimisawi.vitro.Glass
import io.github.itshedimisawi.vitro.GlassAppearance
import io.github.itshedimisawi.vitro.ScrollEdgeEffectStyle
import io.github.itshedimisawi.vitro.glassBackdrop
import io.github.itshedimisawi.vitro.glassEffect
import io.github.itshedimisawi.vitro.glassEffectContainer
import io.github.itshedimisawi.vitro.rememberGlassBackdrop
import io.github.itshedimisawi.vitro.rememberGlassEffectState
import io.github.itshedimisawi.vitro.scrollEdgeEffect
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonObject
import java.math.BigDecimal
import java.time.Instant
import java.time.LocalDateTime
import java.time.OffsetDateTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import kotlin.math.abs

private val NOTIF_TIME_FMT = DateTimeFormatter.ofPattern("HH:mm dd/MM/yyyy")
    .withZone(ZoneId.systemDefault())

private fun notifTypeForTab(tab: Int): String = when (tab) {
    0 -> "BALANCE"
    1 -> "PROMOTION"
    else -> "SYSTEM"
}

private fun formatNotifTimestamp(raw: String?): String {
    val clean = raw?.trim().orEmpty()
    if (clean.isEmpty()) return ""
    val instant = runCatching { Instant.parse(clean) }.getOrNull()
        ?: runCatching { OffsetDateTime.parse(clean).toInstant() }.getOrNull()
        ?: runCatching {
            LocalDateTime.parse(clean).atZone(ZoneId.systemDefault()).toInstant()
        }.getOrNull()
    return if (instant != null) {
        NOTIF_TIME_FMT.format(instant)
    } else {
        clean.take(16).replace('T', ' ')
    }
}

private fun formatSignedNotifAmount(amount: Double, isPositive: Boolean): String {
    if (amount == 0.0) return ""
    return MoneyFormatter.formatSignedVnd(BigDecimal.valueOf(abs(amount)), isCredit = isPositive)
}

private fun formatEndingBalanceLine(rawEnding: String?): String? {
    val clean = rawEnding?.trim().orEmpty()
    if (clean.isEmpty()) return null
    val bd = clean.toBigDecimalOrNull() ?: return null
    return "Số dư sau GD: ${MoneyFormatter.formatVnd(bd)}"
}

fun NotificationItemDto.toFallbackTransactionEntity(walletId: String): TransactionEntity {
    val cleanTime = createdAt?.trim().orEmpty()
    val parsedInstant = runCatching { Instant.parse(cleanTime) }.getOrNull()
        ?: runCatching { OffsetDateTime.parse(cleanTime).toInstant() }.getOrNull()
        ?: Instant.now()
    val nonBalanceType = type?.takeIf { it.isNotBlank() && !it.equals("BALANCE", ignoreCase = true) }
    val effectiveType = nonBalanceType ?: if (isPositive) "TRANSFER_IN" else "TRANSFER_OUT"
    return TransactionEntity(
        id = txId.ifBlank { id },
        walletId = walletId,
        type = effectiveType,
        amount = BigDecimal.valueOf(abs(amount)),
        fee = BigDecimal.ZERO,
        currency = "VND",
        status = "COMPLETED",
        description = note ?: message ?: content ?: body ?: title,
        counterpartyName = accountNumber,
        counterpartyAccount = accountNumber,
        createdAt = parsedInstant,
    )
}

/**
 * Trung tâm Thông Báo — đồng bộ 1-1 với `notifications_screen.dart`:
 * - 3 tab (`Biến động số dư`, `Khuyến mãi`, `Hệ thống`) gọi `/notifications` hoặc `/notifications/public` theo `type`.
 * - Hỗ trợ chế độ chưa đăng nhập (tự mở tab Hệ thống, banner công khai, thẻ khóa Biến động số dư).
 * - Lắng nghe STOMP realtime + reconcile DB sau 900ms, L1 cache theo token, Skeleton, PullToRefreshBox.
 * - Chạm thẻ đánh dấu đã đọc (`markRead`), mở Biên lai GD hoặc ModalBottomSheet chi tiết kèm sao chép mã ưu đãi.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun NotificationsScreen(
    notificationRepository: NotificationRepository,
    realtimeNotifications: Flow<JsonObject>? = null,
    isSessionUnlocked: Boolean = false,
    initialTab: Int? = null,
    transferRepository: TransferRepository? = null,
    onOpenRequestTransfer: (() -> Unit)? = null,
    onOpenTransactionDetail: ((NotificationItemDto) -> Unit)? = null,
    onNavigateRoute: ((String) -> Unit)? = null,
    onNavigateToLogin: (() -> Unit)? = null,
    onUnreadCountMayChanged: (() -> Unit)? = null,
    onBack: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val view = LocalView.current
    val scope = rememberCoroutineScope()
    val pullState = rememberPullToRefreshState()

    var selectedTab by rememberSaveable {
        mutableIntStateOf(initialTab?.coerceIn(0, 2) ?: 0)
    }
    var userSelectedTab by rememberSaveable { mutableStateOf(false) }
    var isLoggedIn by remember { mutableStateOf(isSessionUnlocked) }
    var tokenSig by remember { mutableStateOf<String?>(null) }

    var balanceNotifs by remember { mutableStateOf<List<NotificationItemDto>>(emptyList()) }
    var promoNotifs by remember { mutableStateOf<List<NotificationItemDto>>(emptyList()) }
    var systemNotifs by remember { mutableStateOf<List<NotificationItemDto>>(emptyList()) }

    var loadingTabs by remember { mutableStateOf<Set<Int>>(emptySet()) }
    var loadedTabs by remember { mutableStateOf<Set<Int>>(emptySet()) }
    var isRefreshing by remember { mutableStateOf(false) }
    var loadError by remember { mutableStateOf<String?>(null) }

    var detailSheetItem by remember { mutableStateOf<NotificationItemDto?>(null) }
    var detailSheetTab by remember { mutableIntStateOf(0) }
    var reconcileJob by remember { mutableStateOf<Job?>(null) }
    var pendingMoneyRequests by remember { mutableStateOf<List<MoneyRequestDto>>(emptyList()) }
    var moneyRequestBusyId by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(isSessionUnlocked, transferRepository) {
        if (isSessionUnlocked && transferRepository != null) {
            when (val res = transferRepository.getReceivedMoneyRequests()) {
                is AppResult.Success -> {
                    pendingMoneyRequests = res.data.filter { it.status.equals("PENDING", ignoreCase = true) }
                }
                is AppResult.Failure -> Unit
            }
        }
    }

    fun listForTab(tab: Int): List<NotificationItemDto> = when (tab) {
        0 -> balanceNotifs
        1 -> promoNotifs
        else -> systemNotifs
    }

    fun setListForTab(tab: Int, items: List<NotificationItemDto>) {
        when (tab) {
            0 -> balanceNotifs = items
            1 -> promoNotifs = items
            else -> systemNotifs = items
        }
    }

    suspend fun loadTab(
        targetTab: Int,
        silent: Boolean = false,
        isPullToRefresh: Boolean = false,
    ) {
        val tab = targetTab.coerceIn(0, 2)
        val sig = notificationRepository.savedTokenSignature()
        val hasSavedToken = isSessionUnlocked || sig != null
        tokenSig = sig

        if (!hasSavedToken) {
            notificationRepository.clearAuthCache()
            isLoggedIn = false
            balanceNotifs = emptyList()

            var effectiveTab = tab
            if (initialTab == null && !userSelectedTab && tab == 0) {
                effectiveTab = 2
                selectedTab = 2
                loadingTabs = loadingTabs - 0
            }

            if (effectiveTab == 0) {
                loadError = null
                loadingTabs = loadingTabs - 0
                isRefreshing = false
                return
            }

            val publicType = notifTypeForTab(effectiveTab)
            if (listForTab(effectiveTab).isEmpty()) {
                notificationRepository.getWarmCache(publicType, isLoggedIn = false, tokenSig = null)
                    ?.takeIf { it.isNotEmpty() }
                    ?.let { setListForTab(effectiveTab, it) }
            }

            val existing = listForTab(effectiveTab)
            if (!silent && existing.isEmpty()) {
                loadingTabs = loadingTabs + effectiveTab
            }
            if (isPullToRefresh) isRefreshing = true
            loadError = null

            when (val res = notificationRepository.getPublicNotifications(type = publicType)) {
                is AppResult.Success -> {
                    setListForTab(effectiveTab, res.data)
                    loadedTabs = loadedTabs + effectiveTab
                    loadError = null
                }
                is AppResult.Failure -> {
                    loadError = res.error.message
                }
            }
            loadingTabs = loadingTabs - effectiveTab
            isRefreshing = false
            return
        }

        isLoggedIn = true
        val notifType = notifTypeForTab(tab)
        if (listForTab(tab).isEmpty()) {
            notificationRepository.getWarmCache(notifType, isLoggedIn = true, tokenSig = sig)
                ?.takeIf { it.isNotEmpty() }
                ?.let { setListForTab(tab, it) }
        }

        val existing = listForTab(tab)
        if (!silent && existing.isEmpty()) {
            loadingTabs = loadingTabs + tab
        }
        if (isPullToRefresh) isRefreshing = true
        loadError = null

        when (val res = notificationRepository.getNotifications(type = notifType)) {
            is AppResult.Success -> {
                setListForTab(tab, res.data)
                loadedTabs = loadedTabs + tab
                loadError = null
            }
            is AppResult.Failure -> {
                if (!isSessionUnlocked) {
                    // Token hết hạn âm thầm ở màn khóa -> rơi về chế độ công khai êm ái
                    isLoggedIn = false
                    balanceNotifs = emptyList()
                    if (tab != 0) {
                        val publicRes = notificationRepository.getPublicNotifications(type = notifType)
                        if (publicRes is AppResult.Success) {
                            setListForTab(tab, publicRes.data)
                            loadedTabs = loadedTabs + tab
                            loadError = null
                        } else if (publicRes is AppResult.Failure) {
                            loadError = publicRes.error.message
                        }
                    }
                } else {
                    loadError = res.error.message
                    if (existing.isNotEmpty()) {
                        Toast.makeText(context, res.error.message, Toast.LENGTH_SHORT).show()
                    }
                }
            }
        }
        loadingTabs = loadingTabs - tab
        isRefreshing = false
    }

    LaunchedEffect(isSessionUnlocked, initialTab) {
        val sig = notificationRepository.savedTokenSignature()
        val hasKnownToken = isSessionUnlocked || sig != null
        tokenSig = sig
        isLoggedIn = hasKnownToken

        if (initialTab != null && initialTab in 0..2) {
            selectedTab = initialTab
        } else if (!hasKnownToken && !userSelectedTab) {
            selectedTab = 2
        }

        // Khôi phục warm cache tức thì nếu đã nạp trước đó
        if (hasKnownToken) {
            notificationRepository.getWarmCache("BALANCE", true, sig)?.let { balanceNotifs = it }
            notificationRepository.getWarmCache("PROMOTION", true, sig)?.let { promoNotifs = it }
            notificationRepository.getWarmCache("SYSTEM", true, sig)?.let { systemNotifs = it }
        } else {
            notificationRepository.getWarmCache("PROMOTION", false, null)?.let { promoNotifs = it }
            notificationRepository.getWarmCache("SYSTEM", false, null)?.let { systemNotifs = it }
        }

        loadTab(selectedTab, silent = listForTab(selectedTab).isNotEmpty())
    }

    // Lắng nghe STOMP realtime khi phiên đã mở khóa và reconcile DB sau 900ms
    LaunchedEffect(isSessionUnlocked, realtimeNotifications) {
        if (!isSessionUnlocked || realtimeNotifications == null) return@LaunchedEffect
        realtimeNotifications.collect { payload ->
            val liveItem = NotificationParser.fromRealtimePayload(payload)
            val txId = liveItem.txId
            val current = balanceNotifs
            val existingIdx = if (txId.isBlank()) -1 else current.indexOfFirst { it.txId == txId }
            val updatedList = if (existingIdx >= 0) {
                val old = current[existingIdx]
                val merged = liveItem.copy(
                    id = old.id,
                    read = old.read,
                    isRead = old.isRead,
                    endingBalance = liveItem.endingBalance ?: old.endingBalance,
                    accountNumber = liveItem.accountNumber ?: old.accountNumber,
                    note = liveItem.note ?: old.note,
                )
                current.toMutableList().apply { set(existingIdx, merged) }
            } else {
                listOf(liveItem) + current
            }
            balanceNotifs = updatedList
            notificationRepository.updateWarmCache("BALANCE", isLoggedIn = true, tokenSig = tokenSig, items = updatedList)
            onUnreadCountMayChanged?.invoke()

            if (existingIdx < 0) {
                reconcileJob?.cancel()
                reconcileJob = scope.launch {
                    delay(900L)
                    loadTab(0, silent = true)
                }
            }
        }
    }

    val currentList = listForTab(selectedTab)
    val isTabLoading = selectedTab in loadingTabs && currentList.isEmpty()

    val notifBackdrop = rememberGlassBackdrop()
    val statusTop = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    val navBottom = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
    val headerBottomPadding = statusTop + 110.dp

    val topGlass = remember { Glass.Regular }
    val interactiveGlass = remember { Glass.Regular.interactive() }
    val selectedChipGlass = remember(tokens.brandPrimary) {
        Glass.Regular.tint(tokens.brandPrimary.copy(alpha = 0.76f)).interactive()
    }
    val backGlassState = rememberGlassEffectState()
    val backInteraction = remember { MutableInteractionSource() }
    val titleGlassState = rememberGlassEffectState()
    val doneGlassState = rememberGlassEffectState()
    val doneInteraction = remember { MutableInteractionSource() }

    Box(modifier = Modifier.fillMaxSize()) {
        // Layer 1: Backdrop nền + danh sách thông báo giữ nguyên card phẳng cho cuộn dài mượt mà
        Box(
            modifier = Modifier
                .fillMaxSize()
                .graphicsLayer()
                .glassBackdrop(notifBackdrop),
        ) {
            ThemeMeshBackground(animate = false)

            PullToRefreshBox(
                isRefreshing = isRefreshing,
                onRefresh = {
                    scope.launch {
                        loadTab(selectedTab, silent = false, isPullToRefresh = true)
                    }
                },
                state = pullState,
                indicator = {
                    PullToRefreshDefaults.Indicator(
                        state = pullState,
                        isRefreshing = isRefreshing,
                        color = tokens.brandPrimary,
                        modifier = Modifier
                            .align(Alignment.TopCenter)
                            .padding(top = headerBottomPadding),
                    )
                },
                modifier = Modifier.fillMaxSize(),
            ) {
                when {
                    isTabLoading -> {
                        LazyColumn(
                            modifier = Modifier
                                .fillMaxSize()
                                .scrollEdgeEffect(
                                    style = ScrollEdgeEffectStyle.Soft,
                                    isBottomHidden = true,
                                ),
                            contentPadding = PaddingValues(
                                start = 16.dp,
                                top = headerBottomPadding + 8.dp,
                                end = 16.dp,
                                bottom = navBottom + 28.dp,
                            ),
                            verticalArrangement = Arrangement.spacedBy(12.dp),
                        ) {
                            items(
                                count = 6,
                                key = { "skel_$it" },
                                contentType = { "skeleton" },
                            ) {
                                SenSkeletonBox(
                                    height = 108.dp,
                                    shape = RoundedCornerShape(20.dp),
                                )
                            }
                        }
                    }

                    !isLoggedIn && selectedTab == 0 -> {
                        Box(
                            modifier = Modifier
                                .fillMaxSize()
                                .padding(
                                    start = 24.dp,
                                    top = headerBottomPadding + 16.dp,
                                    end = 24.dp,
                                    bottom = navBottom + 24.dp,
                                ),
                            contentAlignment = Alignment.Center,
                        ) {
                            LiquidGlassSurface(
                                modifier = Modifier.fillMaxWidth(),
                                shape = RoundedCornerShape(24.dp),
                            ) {
                                Column(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .padding(horizontal = 24.dp, vertical = 32.dp),
                                    horizontalAlignment = Alignment.CenterHorizontally,
                                    verticalArrangement = Arrangement.spacedBy(12.dp),
                                ) {
                                    Icon(
                                        imageVector = Icons.Rounded.Lock,
                                        contentDescription = null,
                                        tint = tokens.brandPrimaryText,
                                        modifier = Modifier.size(46.dp),
                                    )
                                    Text(
                                        text = "Đăng nhập để xem biến động số dư",
                                        style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                                        color = tokens.textPrimary,
                                        textAlign = TextAlign.Center,
                                    )
                                    Text(
                                        text = "Thông báo khuyến mãi & hệ thống có thể xem ngay ở 2 mục bên cạnh. Để xem biến động số dư cá nhân, vui lòng đăng nhập tài khoản (chưa đăng xuất vẫn xem lại được từ màn hình khóa).",
                                        style = MaterialTheme.typography.bodySmall,
                                        color = tokens.textSecondary,
                                        textAlign = TextAlign.Center,
                                    )
                                    Spacer(modifier = Modifier.height(4.dp))
                                    SenActionButton(
                                        text = "Đăng nhập ngay",
                                        onClick = {
                                            view.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
                                            onNavigateToLogin?.invoke() ?: onBack()
                                        },
                                    )
                                }
                            }
                        }
                    }

                    currentList.isEmpty() -> {
                        LazyColumn(
                            modifier = Modifier
                                .fillMaxSize()
                                .scrollEdgeEffect(
                                    style = ScrollEdgeEffectStyle.Soft,
                                    isBottomHidden = true,
                                ),
                            contentPadding = PaddingValues(
                                start = 28.dp,
                                top = headerBottomPadding + 24.dp,
                                end = 28.dp,
                                bottom = navBottom + 48.dp,
                            ),
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.Center,
                        ) {
                            item {
                                Spacer(modifier = Modifier.height(36.dp))
                                Column(
                                    horizontalAlignment = Alignment.CenterHorizontally,
                                    verticalArrangement = Arrangement.spacedBy(10.dp),
                                ) {
                                    Icon(
                                        imageVector = if (selectedTab == 0) Icons.Rounded.SwapVert else Icons.Rounded.NotificationsOff,
                                        contentDescription = null,
                                        tint = tokens.textSecondary.copy(alpha = 0.5f),
                                        modifier = Modifier.size(56.dp),
                                    )
                                    Text(
                                        text = when {
                                            selectedTab == 0 -> "Chưa có biến động số dư nào"
                                            loadError != null && !isLoggedIn -> "Không thể tải thông báo công khai"
                                            loadError != null -> "Không thể tải thông báo"
                                            else -> "Chưa có thông báo nào trong mục này"
                                        },
                                        style = MaterialTheme.typography.bodyLarge.copy(fontWeight = FontWeight.SemiBold),
                                        color = tokens.textSecondary,
                                        textAlign = TextAlign.Center,
                                    )
                                    Text(
                                        text = if (loadError != null) {
                                            loadError ?: "Vui lòng kiểm tra kết nối mạng và kéo xuống thử lại"
                                        } else {
                                            "Kéo xuống để cập nhật từ máy chủ"
                                        },
                                        style = MaterialTheme.typography.bodySmall,
                                        color = tokens.textSecondary.copy(alpha = 0.72f),
                                        textAlign = TextAlign.Center,
                                    )
                                    if (loadError != null) {
                                        Spacer(modifier = Modifier.height(6.dp))
                                        SenActionButton(
                                            text = "Thử lại",
                                            secondary = true,
                                            onClick = {
                                                scope.launch { loadTab(selectedTab, silent = false) }
                                            },
                                        )
                                    }
                                }
                            }
                        }
                    }

                    else -> {
                        val stableKeys = remember(currentList, selectedTab) {
                            val seen = HashMap<String, Int>(currentList.size)
                            Array(currentList.size) { i ->
                                val item = currentList[i]
                                val raw = when {
                                    item.id.isNotBlank() -> "id:${item.id}:$selectedTab"
                                    item.txId.isNotBlank() -> "tx:${item.txId}:$selectedTab"
                                    else -> "hash:${item.title.hashCode()}:${item.createdAt.hashCode()}:$selectedTab"
                                }
                                val count = seen.getOrDefault(raw, 0)
                                seen[raw] = count + 1
                                if (count == 0) raw else "$raw#$count"
                            }
                        }

                        LazyColumn(
                            modifier = Modifier
                                .fillMaxSize()
                                .scrollEdgeEffect(
                                    style = ScrollEdgeEffectStyle.Soft,
                                    isBottomHidden = true,
                                ),
                            contentPadding = PaddingValues(
                                start = 20.dp,
                                end = 20.dp,
                                top = headerBottomPadding + 8.dp,
                                bottom = navBottom + 32.dp,
                            ),
                            verticalArrangement = Arrangement.spacedBy(12.dp),
                        ) {
                        if (!isLoggedIn) {
                            item(key = "public_banner") {
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clip(RoundedCornerShape(16.dp))
                                        .background(
                                            if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.85f),
                                        )
                                        .border(
                                            0.6.dp,
                                            tokens.brandPrimary.copy(alpha = 0.16f),
                                            RoundedCornerShape(16.dp),
                                        )
                                        .padding(horizontal = 14.dp, vertical = 10.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                                ) {
                                    Icon(
                                        imageVector = Icons.Rounded.Info,
                                        contentDescription = null,
                                        tint = tokens.brandPrimaryText,
                                        modifier = Modifier.size(18.dp),
                                    )
                                    Text(
                                        text = "Đang xem thông báo công khai từ SenBank",
                                        style = MaterialTheme.typography.bodySmall.copy(
                                            fontWeight = FontWeight.Medium,
                                            fontSize = 12.5.sp,
                                        ),
                                        color = tokens.textPrimary,
                                        modifier = Modifier.weight(1f),
                                    )
                                    Box(
                                        modifier = Modifier
                                            .clip(CircleShape)
                                            .background(tokens.buttonPrimaryBg)
                                            .clickable {
                                                view.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
                                                onNavigateToLogin?.invoke() ?: onBack()
                                            }
                                            .padding(horizontal = 12.dp, vertical = 6.dp),
                                    ) {
                                        Text(
                                            text = "Đăng nhập",
                                            color = tokens.buttonPrimaryFg,
                                            fontSize = 11.5.sp,
                                            fontWeight = FontWeight.Bold,
                                        )
                                    }
                                }
                            }
                        }

                        val topReq = if (isLoggedIn && selectedTab == 0) pendingMoneyRequests.firstOrNull() else null
                        if (topReq != null) {
                            item(key = "pending_money_requests") {
                                Column(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clip(RoundedCornerShape(18.dp))
                                        .background(if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.92f))
                                        .border(0.8.dp, tokens.brandPrimary.copy(alpha = 0.25f), RoundedCornerShape(18.dp))
                                        .padding(14.dp),
                                    verticalArrangement = Arrangement.spacedBy(8.dp),
                                ) {
                                    Row(
                                        modifier = Modifier.fillMaxWidth(),
                                        horizontalArrangement = Arrangement.SpaceBetween,
                                        verticalAlignment = Alignment.CenterVertically,
                                    ) {
                                        Text(
                                            text = "Yêu cầu chia tiền đang chờ (${pendingMoneyRequests.size})",
                                            style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.Bold),
                                            color = tokens.textPrimary,
                                        )
                                        Text(
                                            text = "Xem tất cả",
                                            style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.SemiBold),
                                            color = tokens.brandPrimary,
                                            modifier = Modifier.clickable { onOpenRequestTransfer?.invoke() },
                                        )
                                    }
                                    Text(
                                        text = "${MoneyFormatter.formatVnd(BigDecimal.valueOf(topReq.amount))} • ${topReq.note?.takeIf { it.isNotBlank() } ?: "Yêu cầu chuyển tiền"}",
                                        style = MaterialTheme.typography.bodySmall.withTabularFigures(),
                                        color = tokens.textSecondary,
                                    )
                                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                        OutlinedButton(
                                            onClick = {
                                                val repo = transferRepository ?: return@OutlinedButton
                                                scope.launch {
                                                    moneyRequestBusyId = topReq.id
                                                    when (val r = repo.rejectMoneyRequest(topReq.id)) {
                                                        is AppResult.Success -> {
                                                            pendingMoneyRequests = pendingMoneyRequests.filterNot { it.id == topReq.id }
                                                            Toast.makeText(context, "Đã từ chối yêu cầu tiền", Toast.LENGTH_SHORT).show()
                                                        }
                                                        is AppResult.Failure -> Toast.makeText(context, r.error.message, Toast.LENGTH_SHORT).show()
                                                    }
                                                    moneyRequestBusyId = null
                                                }
                                            },
                                            enabled = moneyRequestBusyId != topReq.id,
                                            shape = RoundedCornerShape(12.dp),
                                            modifier = Modifier.weight(1f),
                                        ) {
                                            Text("Từ chối", fontSize = 12.sp)
                                        }
                                        SenActionButton(
                                            text = "Chấp nhận",
                                            loading = moneyRequestBusyId == topReq.id,
                                            onClick = {
                                                val repo = transferRepository ?: return@SenActionButton
                                                scope.launch {
                                                    moneyRequestBusyId = topReq.id
                                                    when (val r = repo.acceptMoneyRequest(topReq.id)) {
                                                        is AppResult.Success -> {
                                                            pendingMoneyRequests = pendingMoneyRequests.filterNot { it.id == topReq.id }
                                                            Toast.makeText(context, "Đã chấp nhận yêu cầu", Toast.LENGTH_SHORT).show()
                                                            onOpenRequestTransfer?.invoke()
                                                        }
                                                        is AppResult.Failure -> Toast.makeText(context, r.error.message, Toast.LENGTH_SHORT).show()
                                                    }
                                                    moneyRequestBusyId = null
                                                }
                                            },
                                            modifier = Modifier.weight(1f),
                                        )
                                    }
                                }
                            }
                        }

                        itemsIndexed(
                            items = currentList,
                            key = { idx, _ -> stableKeys[idx] },
                            contentType = { _, _ -> if (selectedTab == 0) "balance" else "alert" },
                        ) { _, noti ->
                            NotificationListCard(
                                item = noti,
                                selectedTab = selectedTab,
                                onClick = {
                                    view.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
                                    val wasRead = noti.read || noti.isRead
                                    if (!wasRead) {
                                        val tabNow = selectedTab
                                        val tabType = notifTypeForTab(tabNow)
                                        val updated = listForTab(tabNow).map { existing ->
                                            if (existing.id == noti.id && existing.txId == noti.txId) {
                                                existing.copy(read = true, isRead = true)
                                            } else {
                                                existing
                                            }
                                        }
                                        setListForTab(tabNow, updated)
                                        notificationRepository.updateWarmCache(
                                            type = tabType,
                                            isLoggedIn = isLoggedIn,
                                            tokenSig = tokenSig,
                                            items = updated,
                                        )
                                        onUnreadCountMayChanged?.invoke()
                                        if (isLoggedIn && noti.id.isNotBlank() && !noti.id.startsWith("live-")) {
                                            scope.launch {
                                                notificationRepository.markRead(noti.id)
                                            }
                                        }
                                    }

                                    if (selectedTab == 0 && isSessionUnlocked && onOpenTransactionDetail != null) {
                                        onOpenTransactionDetail(noti.copy(read = true, isRead = true))
                                    } else {
                                        detailSheetItem = noti.copy(read = true, isRead = true)
                                        detailSheetTab = selectedTab
                                    }
                                },
                            )
                        }
                    }
                }
            }
        }
        }

        // Layer 2: Floating Vitro Liquid Glass Top App Bar + Filter Chip Bar
        Column(
            modifier = Modifier
                .align(Alignment.TopCenter)
                .fillMaxWidth()
                .statusBarsPadding(),
        ) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = 56.dp)
                    .padding(horizontal = 16.dp, vertical = 8.dp)
                    .glassEffectContainer(spacing = 8.5.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(
                    modifier = Modifier
                        .size(44.dp)
                        .glassEffect(
                            backdrop = notifBackdrop,
                            glass = interactiveGlass,
                            shape = CircleShape,
                            state = backGlassState,
                            interactionSource = backInteraction,
                        )
                        .clickable(
                            interactionSource = backInteraction,
                            indication = null,
                        ) {
                            view.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
                            onBack()
                        },
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(
                        imageVector = Icons.Rounded.ChevronLeft,
                        contentDescription = "Quay lại",
                        tint = backGlassState.contentColor,
                        modifier = Modifier.size(24.dp),
                    )
                }

                Box(
                    modifier = Modifier.weight(1f),
                    contentAlignment = Alignment.Center,
                ) {
                    Box(
                        modifier = Modifier
                            .heightIn(min = 44.dp)
                            .glassEffect(
                                backdrop = notifBackdrop,
                                glass = topGlass,
                                shape = RoundedCornerShape(22.dp),
                                state = titleGlassState,
                            )
                            .padding(horizontal = 22.dp, vertical = 10.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text(
                            text = "Thông Báo",
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            style = MaterialTheme.typography.titleMedium.copy(
                                fontSize = 18.sp,
                                fontWeight = FontWeight.Bold,
                            ),
                            color = titleGlassState.contentColor,
                        )
                    }
                }

                if (isLoggedIn) {
                    Box(
                        modifier = Modifier
                            .size(44.dp)
                            .glassEffect(
                                backdrop = notifBackdrop,
                                glass = interactiveGlass,
                                shape = CircleShape,
                                state = doneGlassState,
                                interactionSource = doneInteraction,
                            )
                            .clickable(
                                interactionSource = doneInteraction,
                                indication = null,
                            ) {
                                view.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
                                scope.launch {
                                    val tabNow = selectedTab
                                    val tabType = notifTypeForTab(tabNow)
                                    val prev = listForTab(tabNow)
                                    val optimistic = prev.map { it.copy(read = true, isRead = true) }
                                    setListForTab(tabNow, optimistic)
                                    notificationRepository.updateWarmCache(
                                        type = tabType,
                                        isLoggedIn = true,
                                        tokenSig = tokenSig,
                                        items = optimistic,
                                    )
                                    when (val res = notificationRepository.markAllRead(tabType)) {
                                        is AppResult.Success -> {
                                            onUnreadCountMayChanged?.invoke()
                                            Toast.makeText(context, "Đã đánh dấu tất cả là đã đọc", Toast.LENGTH_SHORT).show()
                                        }
                                        is AppResult.Failure -> {
                                            setListForTab(tabNow, prev)
                                            Toast.makeText(context, res.error.message, Toast.LENGTH_SHORT).show()
                                        }
                                    }
                                }
                            },
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.DoneAll,
                            contentDescription = "Đọc tất cả",
                            tint = if (tokens.isDark || doneGlassState.appearance == GlassAppearance.Dark) {
                                doneGlassState.contentColor
                            } else {
                                tokens.brandPrimary
                            },
                            modifier = Modifier.size(20.dp),
                        )
                    }
                } else {
                    Spacer(modifier = Modifier.size(44.dp))
                }
            }

            // Thanh chip lọc 3 tab (Biến động số dư / Khuyến mãi / Hệ thống) gắn Glass.Regular
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 20.dp, top = 2.dp, end = 20.dp, bottom = 10.dp)
                    .glassEffectContainer(spacing = 6.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                listOf(
                    0 to "Biến động số dư",
                    1 to "Khuyến mãi",
                    2 to "Hệ thống",
                ).forEach { (idx, label) ->
                    val isSelected = selectedTab == idx
                    val chipInteraction = remember(idx) { MutableInteractionSource() }
                    val chipState = rememberGlassEffectState()
                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .glassEffect(
                                backdrop = notifBackdrop,
                                glass = if (isSelected) selectedChipGlass else interactiveGlass,
                                shape = CircleShape,
                                state = chipState,
                                interactionSource = chipInteraction,
                            )
                            .clickable(
                                interactionSource = chipInteraction,
                                indication = null,
                            ) {
                                if (selectedTab != idx) {
                                    view.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
                                    userSelectedTab = true
                                    selectedTab = idx
                                    if (idx !in loadedTabs && idx !in loadingTabs && (isLoggedIn || idx != 0)) {
                                        scope.launch {
                                            loadTab(idx, silent = listForTab(idx).isNotEmpty())
                                        }
                                    }
                                }
                            }
                            .padding(horizontal = 8.dp, vertical = 10.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text(
                            text = label,
                            maxLines = 1,
                            softWrap = false,
                            overflow = TextOverflow.Ellipsis,
                            color = chipState.contentColor,
                            fontSize = 11.5.sp,
                            fontWeight = if (isSelected) FontWeight.Bold else FontWeight.Medium,
                        )
                    }
                }
            }
        }
    }

    val activeSheetItem = detailSheetItem
    if (activeSheetItem != null) {
        val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
        ModalBottomSheet(
            onDismissRequest = { detailSheetItem = null },
            sheetState = sheetState,
            containerColor = if (tokens.isDark) Color(0xFF190A0D) else Color.White,
            shape = RoundedCornerShape(topStart = 24.dp, topEnd = 24.dp),
            dragHandle = null,
        ) {
            NotificationDetailSheetContent(
                item = activeSheetItem,
                tabIndex = detailSheetTab,
                isSessionUnlocked = isSessionUnlocked,
                onDismiss = { detailSheetItem = null },
                onPrimaryAction = {
                    detailSheetItem = null
                    if (isSessionUnlocked) {
                        val rawType = activeSheetItem.type.orEmpty()
                        val route = when {
                            rawType.contains("MONEY_REQUEST", ignoreCase = true) ||
                                activeSheetItem.title.orEmpty().contains("nhắc chuyển", ignoreCase = true) -> "/money-requests"
                            detailSheetTab == 0 -> "/history"
                            detailSheetTab == 1 -> "/promotions"
                            else -> "/settings/security"
                        }
                        onNavigateRoute?.invoke(route)
                    } else {
                        onNavigateToLogin?.invoke() ?: onBack()
                    }
                },
            )
        }
    }
}

@Composable
private fun NotificationListCard(
    item: NotificationItemDto,
    selectedTab: Int,
    onClick: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val isBalance = selectedTab == 0
    val isRead = item.read || item.isRead
    val bodyStr = item.content ?: item.body ?: item.message.orEmpty()
    val titleStr = item.title?.takeIf { it.isNotBlank() } ?: "Thông báo Sen Hồng"
    val formattedAmount = remember(item.amount, item.isPositive) {
        formatSignedNotifAmount(item.amount, item.isPositive)
    }
    val formattedEnding = remember(isBalance, item.endingBalance) {
        if (isBalance) formatEndingBalanceLine(item.endingBalance) else null
    }
    val formattedTime = remember(item.createdAt) {
        formatNotifTimestamp(item.createdAt).ifBlank { "Vừa xong" }
    }

    LiquidGlassSurface(
        modifier = Modifier
            .fillMaxWidth()
            .softPressScale()
            .clip(RoundedCornerShape(20.dp))
            .clickable(onClick = onClick),
        shape = RoundedCornerShape(20.dp),
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 14.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            if (!isBalance) {
                Box(modifier = Modifier.size(40.dp)) {
                    Box(
                        modifier = Modifier
                            .size(40.dp)
                            .clip(CircleShape)
                            .background(tokens.brandPrimary.copy(alpha = 0.16f)),
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(
                            imageVector = if (selectedTab == 1) Icons.Rounded.CardGiftcard else Icons.Rounded.Notifications,
                            contentDescription = null,
                            tint = tokens.brandPrimary,
                            modifier = Modifier.size(20.dp),
                        )
                    }
                    if (!isRead) {
                        Box(
                            modifier = Modifier
                                .align(Alignment.TopEnd)
                                .size(10.dp)
                                .clip(CircleShape)
                                .background(tokens.brandPrimary),
                        )
                    }
                }
            }

            Column(
                modifier = Modifier.weight(1f),
                verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(
                        text = titleStr,
                        style = MaterialTheme.typography.bodyMedium.copy(
                            fontSize = 13.5.sp,
                            fontWeight = if (isRead) FontWeight.Medium else FontWeight.Bold,
                        ),
                        color = if (isRead) tokens.textSecondary else tokens.textPrimary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.weight(1f),
                    )
                    if (isBalance && formattedAmount.isNotEmpty()) {
                        Spacer(modifier = Modifier.width(8.dp))
                        Text(
                            text = formattedAmount,
                            style = MaterialTheme.typography.labelMedium.withTabularFigures().copy(
                                fontSize = 12.5.sp,
                                fontWeight = FontWeight.Bold,
                            ),
                            color = if (item.isPositive) tokens.financialCredit else tokens.financialDebit,
                        )
                    }
                }

                if (bodyStr.isNotBlank()) {
                    Text(
                        text = bodyStr,
                        style = MaterialTheme.typography.bodySmall.copy(
                            fontSize = 13.sp,
                            lineHeight = 18.sp,
                        ),
                        color = if (isRead) tokens.textSecondary.copy(alpha = 0.72f) else tokens.textSecondary,
                    )
                }

                if (formattedEnding != null) {
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(10.dp))
                            .background(tokens.buttonSecondaryBg)
                            .border(
                                0.6.dp,
                                tokens.buttonOutlinedBorder.copy(alpha = 0.25f),
                                RoundedCornerShape(10.dp),
                            )
                            .padding(horizontal = 8.dp, vertical = 4.dp),
                    ) {
                        Text(
                            text = formattedEnding,
                            style = MaterialTheme.typography.labelSmall.withTabularFigures().copy(
                                fontSize = 11.sp,
                                fontWeight = FontWeight.SemiBold,
                            ),
                            color = tokens.brandPrimaryText,
                        )
                    }
                }

                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 2.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(
                        text = formattedTime,
                        style = MaterialTheme.typography.labelSmall.withTabularFigures().copy(fontSize = 11.sp),
                        color = tokens.textSecondary.copy(alpha = 0.8f),
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.weight(1f),
                    )
                    Spacer(modifier = Modifier.width(8.dp))
                    Text(
                        text = "Xem chi tiết ›",
                        style = MaterialTheme.typography.labelSmall.copy(
                            fontSize = 11.5.sp,
                            fontWeight = FontWeight.SemiBold,
                        ),
                        color = tokens.brandPrimaryText,
                    )
                }
            }
        }
    }
}

@Composable
private fun NotificationDetailSheetContent(
    item: NotificationItemDto,
    tabIndex: Int,
    isSessionUnlocked: Boolean,
    onDismiss: () -> Unit,
    onPrimaryAction: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val view = LocalView.current

    val isBalance = tabIndex == 0
    val isPromo = tabIndex == 1
    val titleStr = item.title?.takeIf { it.isNotBlank() } ?: "Thông báo Sen Hồng"
    val bodyStr = item.content ?: item.body ?: item.message.orEmpty()
    val timeStr = formatNotifTimestamp(item.createdAt)
    val formattedAmount = formatSignedNotifAmount(item.amount, item.isPositive)
    val formattedEnding = if (isBalance) formatEndingBalanceLine(item.endingBalance) else null
    val voucherCode = item.voucherCode?.takeIf { it.isNotBlank() }

    val badgeBg = if (isPromo) Color(0x1FD97706) else tokens.buttonSecondaryBg
    val badgeBorder = if (isPromo) Color(0x47D97706) else tokens.buttonOutlinedBorder.copy(alpha = 0.30f)
    val badgeTextColor = if (isPromo) Color(0xFFB45309) else tokens.brandPrimaryText

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .navigationBarsPadding()
            .padding(start = 22.dp, top = 12.dp, end = 22.dp, bottom = 24.dp),
    ) {
        Box(
            modifier = Modifier
                .align(Alignment.CenterHorizontally)
                .size(width = 40.dp, height = 4.dp)
                .clip(RoundedCornerShape(2.dp))
                .background(tokens.textSecondary.copy(alpha = 0.22f)),
        )
        Spacer(modifier = Modifier.height(16.dp))

        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(
                modifier = Modifier
                    .clip(CircleShape)
                    .background(badgeBg)
                    .border(0.6.dp, badgeBorder, CircleShape)
                    .padding(horizontal = 10.dp, vertical = 4.dp),
            ) {
                Text(
                    text = when {
                        isBalance -> "Biến động số dư"
                        isPromo -> "Khuyến mãi"
                        else -> "Thông báo hệ thống"
                    },
                    fontSize = 11.5.sp,
                    fontWeight = FontWeight.Bold,
                    color = badgeTextColor,
                    maxLines = 1,
                )
            }
            if (timeStr.isNotEmpty()) {
                Text(
                    text = timeStr,
                    style = MaterialTheme.typography.labelSmall.withTabularFigures().copy(fontSize = 12.sp),
                    color = tokens.textSecondary,
                    maxLines = 1,
                )
            }
        }

        Spacer(modifier = Modifier.height(12.dp))
        Text(
            text = titleStr,
            style = MaterialTheme.typography.titleMedium.copy(
                fontSize = 17.sp,
                fontWeight = FontWeight.Bold,
                lineHeight = 22.sp,
            ),
            color = tokens.textPrimary,
        )

        if (isBalance && formattedAmount.isNotEmpty()) {
            Spacer(modifier = Modifier.height(10.dp))
            Text(
                text = formattedAmount,
                style = MaterialTheme.typography.headlineSmall.withTabularFigures().copy(
                    fontSize = 22.sp,
                    fontWeight = FontWeight.ExtraBold,
                ),
                color = if (item.isPositive) tokens.financialCredit else tokens.financialDebit,
            )
        }

        if (formattedEnding != null) {
            Spacer(modifier = Modifier.height(6.dp))
            Text(
                text = formattedEnding,
                style = MaterialTheme.typography.bodySmall.withTabularFigures().copy(
                    fontSize = 13.sp,
                    fontWeight = FontWeight.SemiBold,
                ),
                color = tokens.brandPrimaryText,
            )
        }

        Spacer(modifier = Modifier.height(10.dp))
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(max = 260.dp)
                .verticalScroll(rememberScrollState()),
        ) {
            Text(
                text = bodyStr,
                style = MaterialTheme.typography.bodyMedium.copy(
                    fontSize = 14.5.sp,
                    lineHeight = 21.sp,
                ),
                color = tokens.textSecondary,
            )
        }

        if (voucherCode != null) {
            Spacer(modifier = Modifier.height(14.dp))
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(14.dp))
                    .background(tokens.buttonSecondaryBg)
                    .border(
                        0.8.dp,
                        tokens.buttonOutlinedBorder.copy(alpha = 0.30f),
                        RoundedCornerShape(14.dp),
                    )
                    .padding(horizontal = 14.dp, vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(
                    imageVector = Icons.Rounded.ConfirmationNumber,
                    contentDescription = null,
                    tint = tokens.brandPrimaryText,
                    modifier = Modifier.size(18.dp),
                )
                Spacer(modifier = Modifier.width(8.dp))
                Text(
                    text = "Mã ưu đãi: $voucherCode",
                    style = MaterialTheme.typography.bodySmall.copy(
                        fontSize = 13.5.sp,
                        fontWeight = FontWeight.Bold,
                    ),
                    color = tokens.brandPrimaryText,
                    modifier = Modifier.weight(1f),
                )
                TextButton(
                    onClick = {
                        view.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
                        val cm = context.getSystemService(ClipboardManager::class.java)
                        cm?.setPrimaryClip(ClipData.newPlainText("Mã ưu đãi", voucherCode))
                        Toast.makeText(context, "Đã sao chép mã $voucherCode.", Toast.LENGTH_SHORT).show()
                    },
                ) {
                    Icon(
                        imageVector = Icons.Rounded.ContentCopy,
                        contentDescription = null,
                        modifier = Modifier.size(14.dp),
                    )
                    Spacer(modifier = Modifier.width(4.dp))
                    Text("Sao chép")
                }
            }
        }

        Spacer(modifier = Modifier.height(18.dp))
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            OutlinedButton(
                onClick = onDismiss,
                shape = RoundedCornerShape(16.dp),
                modifier = Modifier
                    .weight(1f)
                    .height(50.dp),
            ) {
                Text("Đóng")
            }
            SenActionButton(
                text = if (isSessionUnlocked) {
                    when {
                        isBalance -> "Lịch sử GD"
                        isPromo -> "Xem ưu đãi"
                        else -> "Bảo mật"
                    }
                } else {
                    "Đăng nhập ngay"
                },
                onClick = onPrimaryAction,
                modifier = Modifier.weight(1f),
            )
        }
    }
}
