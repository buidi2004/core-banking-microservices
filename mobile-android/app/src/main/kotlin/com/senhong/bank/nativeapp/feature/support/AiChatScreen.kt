package com.senhong.bank.nativeapp.feature.support

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.widget.Toast
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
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
import androidx.compose.foundation.layout.ime
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsBottomHeight
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.AttachFile
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.History
import androidx.compose.material.icons.rounded.Info
import androidx.compose.material.icons.rounded.MoreVert
import androidx.compose.material.icons.rounded.NorthEast
import androidx.compose.material.icons.rounded.PhoneInTalk
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.SupportAgent
import androidx.compose.material.icons.rounded.ThumbDown
import androidx.compose.material.icons.rounded.ThumbUp
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateListOf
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
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.senhong.bank.core.data.api.ChatActionDto
import com.senhong.bank.core.data.api.ChatHistoryMessageDto
import com.senhong.bank.core.data.repository.ChatRepository
import com.senhong.bank.core.data.repository.ChatSessionSummary
import com.senhong.bank.core.data.repository.ChatStreamEvent
import com.senhong.bank.core.data.repository.EkycAiRepository
import com.senhong.bank.core.data.repository.LiveChatPresence
import com.senhong.bank.core.data.repository.TransferRepository
import com.senhong.bank.core.data.repository.WalletRepository
import com.senhong.bank.core.data.repository.strOrNull
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.ThemeMeshBackground
import com.senhong.bank.core.designsystem.theme.BeVietnamProFontFamily
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.SenThemeTokens
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.core.realtime.RealtimeNotificationClient
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import io.github.itshedimisawi.vitro.Glass
import io.github.itshedimisawi.vitro.GlassAppearance
import io.github.itshedimisawi.vitro.GlassBackdrop
import io.github.itshedimisawi.vitro.ScrollEdgeEffectStyle
import io.github.itshedimisawi.vitro.glassBackdrop
import io.github.itshedimisawi.vitro.glassEffect
import io.github.itshedimisawi.vitro.glassEffectContainer
import io.github.itshedimisawi.vitro.rememberGlassBackdrop
import io.github.itshedimisawi.vitro.rememberGlassEffectState
import io.github.itshedimisawi.vitro.scrollEdgeEffect
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonPrimitive
import java.time.LocalTime
import java.time.format.DateTimeFormatter
import java.util.UUID

private data class ChatBubble(
    val id: String = UUID.randomUUID().toString(),
    val text: String,
    val isUser: Boolean,
    val timestamp: String = "Vừa xong",
    val interactionId: String? = null,
    val feedback: Int? = null,
    val suggestedAction: ChatActionDto? = null,
    val uiCards: List<JsonObject> = emptyList(),
)

private val DEFAULT_WELCOME_MESSAGE =
    "Xin chào quý khách! Em là Trợ lý AI Tài chính Thông minh 24/7 của Ngân hàng Số Sen Hồng. " +
        "Em có thể giải đáp ngay mọi thông tin về biểu phí, lãi suất tiết kiệm, hạn mức giao dịch hay quản lý thẻ Visa ạ!"

private val DEFAULT_QUICK_REPLIES = listOf(
    "Tổng quan tài chính của tôi",
    "Kiểm tra số dư ví",
    "Thẻ Visa của tôi",
    "Sổ tiết kiệm của tôi",
    "Khoản vay của tôi",
    "Thông tin eKYC của tôi",
    "Biểu phí chuyển tiền Napas 247",
    "Lãi suất tiết kiệm online",
    "Quy định sinh trắc học QĐ 2345",
    "Cách mở thẻ Visa miễn phí",
)

private fun newChatSessionId(): String = "mobile-${System.currentTimeMillis()}"

private fun currentTimeLabel(): String =
    LocalTime.now().format(DateTimeFormatter.ofPattern("HH:mm"))

/**
 * Màn Trợ lý AI & CSKH Trực tuyến đối chiếu bố cục 100% với Flutter `live_chat_screen.dart`
 * (giữ nguyên hệ màu sắc & nền chủ đạo của Android Native `SenTheme.tokens`):
 * - Top Floating Pill Header: [44dp Back Circle] — [Centered Pill Capsule: 32dp AI Orb + Title] — [44dp MoreVert Circle]
 * - Dismissible Notice Card: Info + text + nút `Gặp CSKH` + nút đóng tròn `×`
 * - Danh sách tin nhắn cuộn phía dưới vùng nhập nổi (`padding bottom = 138dp`), bot có Orb Avatar 32dp bên trái,
 *   nút phản hồi `Hữu ích` / `Chưa đạt` + timestamp, action pill điều hướng nhanh, thẻ dữ liệu UI Card
 * - Vùng đáy nổi: Dải Quick Replies cuộn ngang (icon sparkle + text) + thanh nhập viên thuốc min 54dp (`paperclip` + multiline input + nút tròn `42dp` mũi tên phải).
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AiChatScreen(
    chatRepository: ChatRepository,
    onBack: () -> Unit,
    onNavigateRoute: (String) -> Unit = {},
    realtimeClient: RealtimeNotificationClient? = null,
    transferRepository: TransferRepository? = null,
    ekycAiRepository: EkycAiRepository? = null,
    walletRepository: WalletRepository? = null,
    deviceId: String? = null,
    onBalanceChanged: () -> Unit = {},
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val haptics = LocalHapticFeedback.current
    val scope = rememberCoroutineScope()
    val listState = rememberLazyListState()

    val messages = remember {
        mutableStateListOf(
            ChatBubble(
                text = DEFAULT_WELCOME_MESSAGE,
                isUser = false,
                timestamp = "Vừa xong",
            ),
        )
    }
    var quickReplies by remember { mutableStateOf(DEFAULT_QUICK_REPLIES) }
    var composerResetKey by remember { mutableIntStateOf(0) }
    var sessionId by rememberSaveable { mutableStateOf(newChatSessionId()) }
    var isAgentTyping by remember { mutableStateOf(false) }
    var showNoticeStrip by rememberSaveable { mutableStateOf(true) }

    // Live Agent Mode
    var isLiveAgentMode by rememberSaveable { mutableStateOf(false) }
    var isConnectingLiveAgent by remember { mutableStateOf(false) }
    var liveTicketId by rememberSaveable { mutableStateOf<String?>(null) }
    val seenLiveIds = remember { mutableSetOf<String>() }
    var livePresence by remember { mutableStateOf<LiveChatPresence?>(null) }

    // Bottom sheets / dialogs
    var showOptionsSheet by remember { mutableStateOf(false) }
    var showHistorySheet by remember { mutableStateOf(false) }
    var showHotlineSheet by remember { mutableStateOf(false) }
    var showResetConfirmDialog by remember { mutableStateOf(false) }

    // History sheet data
    var isLoadingSessions by remember { mutableStateOf(false) }
    var openingSessionId by remember { mutableStateOf<String?>(null) }
    val sessions = remember { mutableStateListOf<ChatSessionSummary>() }

    var scrollJob by remember { mutableStateOf<Job?>(null) }

    fun scrollToBottom(coalesce: Boolean = false) {
        if (coalesce && scrollJob?.isActive == true) return
        scrollJob?.cancel()
        scrollJob = scope.launch {
            delay(80)
            if (messages.isNotEmpty()) {
                val targetIndex = (messages.size - 1 + if (isAgentTyping) 1 else 0).coerceAtLeast(0)
                listState.animateScrollToItem(targetIndex)
            }
        }
    }

    // Kiểm tra trạng thái trực tuyến CSKH + tự động khôi phục phiên chat gần nhất khi mở màn
    LaunchedEffect(Unit) {
        launch {
            when (val pRes = chatRepository.getLiveChatPresence()) {
                is AppResult.Success -> livePresence = pRes.data
                is AppResult.Failure -> Unit
            }
        }
        if (messages.size <= 1 && !isLiveAgentMode) {
            when (val sessRes = chatRepository.getChatSessions(10)) {
                is AppResult.Success -> {
                    val latest = sessRes.data.firstOrNull()
                    if (latest != null && messages.size <= 1 && !isLiveAgentMode) {
                        when (val detailRes = chatRepository.getChatSessionDetail(latest.sessionId)) {
                            is AppResult.Success -> {
                                val turns = detailRes.data
                                if (turns.isNotEmpty() && messages.size <= 1 && !isLiveAgentMode) {
                                    sessionId = latest.sessionId
                                    messages.clear()
                                    turns.forEach { turn ->
                                        val tLabel = turn.createdAt.takeIf { it.length >= 16 }?.substring(11, 16) ?: "Đã lưu"
                                        if (turn.question.isNotBlank()) {
                                            messages.add(
                                                ChatBubble(
                                                    text = turn.question,
                                                    isUser = true,
                                                    timestamp = tLabel,
                                                ),
                                            )
                                        }
                                        if (turn.answer.isNotBlank()) {
                                            messages.add(
                                                ChatBubble(
                                                    text = turn.answer,
                                                    isUser = false,
                                                    timestamp = tLabel,
                                                    interactionId = turn.interactionId,
                                                    feedback = turn.feedback,
                                                    suggestedAction = turn.suggestedAction,
                                                    uiCards = turn.uiCards,
                                                ),
                                            )
                                        }
                                    }
                                    turns.lastOrNull()?.quickReplies?.takeIf { it.isNotEmpty() }?.let {
                                        quickReplies = it
                                    }
                                    scrollToBottom()
                                }
                            }
                            is AppResult.Failure -> Unit
                        }
                    }
                }
                is AppResult.Failure -> Unit
            }
        }
    }

    DisposableEffect(realtimeClient) {
        onDispose {
            liveTicketId?.let { realtimeClient?.unsubscribeSupportTicket(it) }
        }
    }

    // Subscribe STOMP /topic/support/tickets/{id} + poll dự phòng 4s khi đang chat với chuyên viên CSKH
    LaunchedEffect(isLiveAgentMode, liveTicketId, realtimeClient) {
        val tid = liveTicketId
        if (!isLiveAgentMode || tid.isNullOrBlank()) return@LaunchedEffect
        realtimeClient?.subscribeSupportTicket(tid)
        if (realtimeClient != null) {
            launch {
                realtimeClient.notifications.collect { payload ->
                    if (!isLiveAgentMode || liveTicketId != tid) return@collect
                    val payloadTicket = payload.strOrNull("ticketId")
                    val senderType = payload.strOrNull("senderType")?.uppercase().orEmpty()
                    val msgId = payload.strOrNull("id").orEmpty()
                    val content = (payload.strOrNull("content")
                        ?: payload.strOrNull("body")
                        ?: payload.strOrNull("message")).orEmpty()
                    val isTicketEvent = payloadTicket == tid || (payloadTicket.isNullOrBlank() && senderType.isNotBlank())
                    if (isTicketEvent && content.isNotBlank() && senderType != "USER" && senderType != "AI_BOT") {
                        if (msgId.isBlank() || seenLiveIds.add(msgId)) {
                            messages.add(
                                ChatBubble(
                                    text = content,
                                    isUser = false,
                                    timestamp = currentTimeLabel(),
                                ),
                            )
                            scrollToBottom()
                        }
                    }
                }
            }
        }
        while (true) {
            delay(4000)
            when (val res = chatRepository.fetchLiveTicketMessages(tid)) {
                is AppResult.Success -> {
                    var added = false
                    res.data.forEach { rec ->
                        if (rec.id.isNotBlank() && !seenLiveIds.add(rec.id)) return@forEach
                        if (rec.senderType != "USER" && rec.senderType != "AI_BOT") {
                            messages.add(
                                ChatBubble(
                                    text = rec.content,
                                    isUser = false,
                                    timestamp = currentTimeLabel(),
                                ),
                            )
                            added = true
                        }
                    }
                    if (added) scrollToBottom()
                }
                is AppResult.Failure -> Unit
            }
        }
    }

    fun resetConversationState() {
        liveTicketId?.let { realtimeClient?.unsubscribeSupportTicket(it) }
        isLiveAgentMode = false
        isConnectingLiveAgent = false
        liveTicketId = null
        seenLiveIds.clear()
        isAgentTyping = false
        sessionId = newChatSessionId()
        messages.clear()
        messages.add(
            ChatBubble(
                text = DEFAULT_WELCOME_MESSAGE,
                isUser = false,
                timestamp = "Vừa xong",
            ),
        )
        quickReplies = DEFAULT_QUICK_REPLIES
        composerResetKey++
        haptics.performHapticFeedback(HapticFeedbackType.LongPress)
    }

    fun startNewConversation() {
        if (isLiveAgentMode) {
            showResetConfirmDialog = true
        } else {
            resetConversationState()
        }
    }

    fun connectToLiveAgent() {
        if (isConnectingLiveAgent || isLiveAgentMode) return
        isConnectingLiveAgent = true
        scope.launch {
            val historyPayload = messages.map {
                ChatHistoryMessageDto(
                    role = if (it.isUser) "user" else "assistant",
                    content = it.text,
                )
            }
            when (val res = chatRepository.handoverToLiveAgent(historyPayload)) {
                is AppResult.Success -> {
                    seenLiveIds.clear()
                    seenLiveIds.addAll(res.data.existingMessageIds)
                    liveTicketId = res.data.ticketId
                    isLiveAgentMode = true
                    isConnectingLiveAgent = false
                    realtimeClient?.subscribeSupportTicket(res.data.ticketId)
                    val shortId = res.data.ticketId.take(8)
                    messages.add(
                        ChatBubble(
                            text = "Đã kết nối phòng hỗ trợ trực tuyến #$shortId. Chuyên viên CSKH của Sen Hồng Bank đã nhận hồ sơ của bạn!",
                            isUser = false,
                            timestamp = "Vừa xong",
                        ),
                    )
                    scrollToBottom()
                }
                is AppResult.Failure -> {
                    isConnectingLiveAgent = false
                    Toast.makeText(
                        context,
                        "Không thể kết nối CSKH trực tuyến: ${res.error.message}",
                        Toast.LENGTH_SHORT,
                    ).show()
                }
            }
        }
    }

    fun loadChatHistory() {
        showHistorySheet = true
        isLoadingSessions = true
        scope.launch {
            when (val res = chatRepository.getChatSessions(30)) {
                is AppResult.Success -> {
                    sessions.clear()
                    sessions.addAll(res.data)
                }
                is AppResult.Failure -> Unit
            }
            isLoadingSessions = false
        }
    }

    fun openHistorySession(summary: ChatSessionSummary) {
        if (openingSessionId != null) return
        openingSessionId = summary.sessionId
        scope.launch {
            when (val res = chatRepository.getChatSessionDetail(summary.sessionId)) {
                is AppResult.Success -> {
                    val turns = res.data
                    isLiveAgentMode = false
                    isConnectingLiveAgent = false
                    liveTicketId = null
                    seenLiveIds.clear()
                    isAgentTyping = false
                    sessionId = summary.sessionId
                    messages.clear()
                    if (turns.isEmpty()) {
                        messages.add(
                            ChatBubble(
                                text = DEFAULT_WELCOME_MESSAGE,
                                isUser = false,
                                timestamp = "Vừa xong",
                            ),
                        )
                    } else {
                        turns.forEach { turn ->
                            val tLabel = turn.createdAt.takeIf { it.length >= 16 }?.substring(11, 16) ?: "Đã lưu"
                            if (turn.question.isNotBlank()) {
                                messages.add(
                                    ChatBubble(
                                        text = turn.question,
                                        isUser = true,
                                        timestamp = tLabel,
                                    ),
                                )
                            }
                            if (turn.answer.isNotBlank()) {
                                messages.add(
                                    ChatBubble(
                                        text = turn.answer,
                                        isUser = false,
                                        timestamp = tLabel,
                                        interactionId = turn.interactionId,
                                        feedback = turn.feedback,
                                        suggestedAction = turn.suggestedAction,
                                        uiCards = turn.uiCards,
                                    ),
                                )
                            }
                        }
                        val lastQuick = turns.lastOrNull()?.quickReplies.orEmpty()
                        if (lastQuick.isNotEmpty()) {
                            quickReplies = lastQuick
                        }
                    }
                    showHistorySheet = false
                    scrollToBottom()
                }
                is AppResult.Failure -> {
                    Toast.makeText(
                        context,
                        "Không thể tải chi tiết phiên trò chuyện này.",
                        Toast.LENGTH_SHORT,
                    ).show()
                }
            }
            openingSessionId = null
        }
    }

    fun sendFeedback(bubble: ChatBubble, value: Int) {
        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
        val idx = messages.indexOfFirst { it.id == bubble.id }
        if (idx >= 0) {
            messages[idx] = messages[idx].copy(feedback = value)
        }
        val iid = bubble.interactionId
        if (!iid.isNullOrBlank()) {
            scope.launch { chatRepository.submitFeedback(iid, value) }
        }
    }

    fun addFallbackMessage(timeStr: String) {
        isAgentTyping = false
        messages.add(
            ChatBubble(
                text = "Dạ hệ thống AI đang cập nhật dữ liệu trực tuyến. Quý khách có thể xem thông tin biểu phí và lãi suất trong Trung tâm Trợ giúp, hoặc liên hệ Tổng đài CSKH Sen Hồng 1900-SENHONG (1900 736 466) để được hỗ trợ tức thì 24/7 ạ!",
                isUser = false,
                timestamp = timeStr,
                suggestedAction = ChatActionDto(
                    type = "NAVIGATE",
                    label = "Trung tâm trợ giúp",
                    route = "/support/help-center",
                ),
            ),
        )
        scrollToBottom()
    }

    fun send(text: String) {
        val clean = text.trim()
        if (clean.isEmpty() || isAgentTyping) return

        val timeStr = currentTimeLabel()
        messages.add(ChatBubble(text = clean, isUser = true, timestamp = timeStr))
        scrollToBottom()

        val activeLiveTicketId = liveTicketId?.takeIf { isLiveAgentMode && it.isNotBlank() }
        if (activeLiveTicketId != null) {
            scope.launch {
                when (val res = chatRepository.sendLiveTicketMessage(activeLiveTicketId, clean)) {
                    is AppResult.Success -> {
                        res.data?.takeIf { it.isNotBlank() }?.let { seenLiveIds.add(it) }
                    }
                    is AppResult.Failure -> {
                        Toast.makeText(
                            context,
                            "Không gửi được tin nhắn CSKH: ${res.error.message}",
                            Toast.LENGTH_SHORT,
                        ).show()
                    }
                }
            }
            return
        }

        isAgentTyping = true
        scrollToBottom()

        scope.launch {
            val pastMessages = if (messages.size > 1) messages.dropLast(1) else emptyList()
            val recentHistory = pastMessages.takeLast(6).map {
                ChatHistoryMessageDto(
                    role = if (it.isUser) "user" else "assistant",
                    content = it.text,
                )
            }

            var streamBubbleId: String? = null
            val acc = StringBuilder()
            var receivedDone = false
            var streamFailed = false

            chatRepository.streamMessage(
                message = clean,
                sessionId = sessionId,
                history = recentHistory,
            ).collect { event ->
                when (event) {
                    is ChatStreamEvent.Token -> {
                        event.sessionId?.let { sessionId = it }
                        isAgentTyping = false
                        acc.append(event.chunk)
                        if (streamBubbleId == null) {
                            val newId = UUID.randomUUID().toString()
                            streamBubbleId = newId
                            messages.add(
                                ChatBubble(
                                    id = newId,
                                    text = acc.toString(),
                                    isUser = false,
                                    timestamp = timeStr,
                                ),
                            )
                        } else {
                            val idx = messages.indexOfLast { it.id == streamBubbleId }
                            if (idx >= 0) {
                                messages[idx] = messages[idx].copy(text = acc.toString())
                            }
                        }
                        scrollToBottom(coalesce = true)
                    }
                    is ChatStreamEvent.Done -> {
                        receivedDone = true
                        isAgentTyping = false
                        val p = event.payload
                        p.sessionId?.let { sessionId = it }
                        if (p.quickReplies.isNotEmpty()) {
                            quickReplies = p.quickReplies
                        }
                        val doneBubble = ChatBubble(
                            id = streamBubbleId ?: UUID.randomUUID().toString(),
                            text = p.answer,
                            isUser = false,
                            timestamp = timeStr,
                            interactionId = p.interactionId,
                            suggestedAction = p.suggestedAction,
                            uiCards = p.uiCards,
                        )
                        val idx = streamBubbleId?.let { sid -> messages.indexOfLast { it.id == sid } } ?: -1
                        if (idx >= 0) {
                            messages[idx] = doneBubble
                        } else {
                            messages.add(doneBubble)
                        }
                        scrollToBottom()
                    }
                    ChatStreamEvent.Completed -> {
                        isAgentTyping = false
                    }
                    is ChatStreamEvent.Failed -> {
                        android.util.Log.w("SenHongAiChat", "SSE stream failed: ${event.message}")
                        streamFailed = true
                    }
                }
            }

            if (!receivedDone && (streamFailed || acc.isEmpty())) {
                when (
                    val fallback = chatRepository.sendOnce(
                        message = clean,
                        sessionId = sessionId,
                        history = recentHistory,
                    )
                ) {
                    is AppResult.Success -> {
                        isAgentTyping = false
                        val p = fallback.data
                        p.sessionId?.let { sessionId = it }
                        if (p.quickReplies.isNotEmpty()) {
                            quickReplies = p.quickReplies
                        }
                        val idx = streamBubbleId?.let { sid -> messages.indexOfLast { it.id == sid } } ?: -1
                        val completed = ChatBubble(
                            id = streamBubbleId ?: UUID.randomUUID().toString(),
                            text = p.answer,
                            isUser = false,
                            timestamp = timeStr,
                            interactionId = p.interactionId,
                            suggestedAction = p.suggestedAction,
                            uiCards = p.uiCards,
                        )
                        if (idx >= 0) {
                            messages[idx] = completed
                        } else {
                            messages.add(completed)
                        }
                        scrollToBottom()
                    }
                    is AppResult.Failure -> {
                        android.util.Log.w("SenHongAiChat", "Chat fallback failed: ${fallback.error.message}")
                        if (streamBubbleId == null) {
                            addFallbackMessage(timeStr)
                        } else {
                            isAgentTyping = false
                        }
                    }
                }
            } else {
                isAgentTyping = false
            }
        }
    }

    val chatBackdrop = rememberGlassBackdrop()
    val statusTop = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    val navBottom = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
    val hasUserMessages by remember {
        derivedStateOf { messages.any { it.isUser } }
    }
    val hasStartedChat = hasUserMessages || isLiveAgentMode || isAgentTyping
    val listTopPadding = statusTop + if (showNoticeStrip) 124.dp else 68.dp
    val listBottomPadding = navBottom + if (!hasStartedChat && quickReplies.isNotEmpty()) 134.dp else 86.dp

    Box(modifier = Modifier.fillMaxSize()) {
        // Layer 1: Backdrop (LUÔN fillMaxSize, KHÔNG gắn imePadding() để GPU không cấp phát lại texture khi bàn phím trượt lên)
        val maxBubbleWidth = LocalConfiguration.current.screenWidthDp.dp * 0.78f
        Box(
            modifier = Modifier
                .fillMaxSize()
                .graphicsLayer()
                .glassBackdrop(chatBackdrop),
        ) {
            ThemeMeshBackground(animate = false)

            LazyColumn(
                state = listState,
                modifier = Modifier
                    .fillMaxSize()
                    .scrollEdgeEffect(style = ScrollEdgeEffectStyle.Soft),
                contentPadding = PaddingValues(
                    start = 16.dp,
                    top = listTopPadding,
                    end = 16.dp,
                    bottom = listBottomPadding,
                ),
            ) {
                items(
                    items = messages,
                    key = { it.id },
                    contentType = { msg ->
                        when {
                            msg.isUser -> "user"
                            msg.uiCards.isNotEmpty() || msg.suggestedAction != null -> "bot_rich"
                            else -> "bot_text"
                        }
                    },
                ) { msg ->
                    ChatMessageRow(
                        msg = msg,
                        maxBubbleWidth = maxBubbleWidth,
                        tokens = tokens,
                        transferRepository = transferRepository,
                        ekycAiRepository = ekycAiRepository,
                        walletRepository = walletRepository,
                        deviceId = deviceId,
                        onLongPressCopy = {
                            if (msg.text.isNotBlank()) {
                                copyToClipboard(context, msg.text)
                                haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                                Toast.makeText(context, "Đã sao chép nội dung tin nhắn", Toast.LENGTH_SHORT).show()
                            }
                        },
                        onFeedback = { valNum -> sendFeedback(msg, valNum) },
                        onActionTap = { route ->
                            haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                            onNavigateRoute(route.ifBlank { "/more" })
                        },
                        onTransferCardCompleted = { originalCard, receiptCard ->
                            val idx = messages.indexOfFirst { it.id == msg.id }
                            if (idx >= 0) {
                                val updatedCards = messages[idx].uiCards.map { c ->
                                    if (c == originalCard) {
                                        buildJsonObject {
                                            c.forEach { (k, v) -> put(k, v) }
                                            put("_executed", JsonPrimitive(true))
                                        }
                                    } else {
                                        c
                                    }
                                }
                                messages[idx] = messages[idx].copy(uiCards = updatedCards)
                            }
                            messages.add(
                                ChatBubble(
                                    text = "Giao dịch chuyển tiền đã hoàn tất và được ghi nhận vào sổ cái Core Banking.",
                                    isUser = false,
                                    timestamp = currentTimeLabel(),
                                    uiCards = listOf(receiptCard),
                                ),
                            )
                            onBalanceChanged()
                            scrollToBottom()
                        },
                    )
                }

                if (isAgentTyping) {
                    item(key = "typing_indicator", contentType = "typing") {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(bottom = 12.dp),
                            verticalAlignment = Alignment.Top,
                        ) {
                            AiGlowingOrbAvatar(size = 32.dp, tokens = tokens)
                            Spacer(modifier = Modifier.width(10.dp))
                            Row(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(18.dp))
                                    .background(tokens.surfaceGlass)
                                    .border(0.8.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(18.dp))
                                    .padding(horizontal = 14.dp, vertical = 11.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Text(
                                    text = "Trợ lý AI đang suy nghĩ...",
                                    fontSize = 12.5.sp,
                                    fontStyle = FontStyle.Italic,
                                    color = tokens.textSecondary,
                                )
                                Spacer(modifier = Modifier.width(8.dp))
                                CircularProgressIndicator(
                                    modifier = Modifier.size(13.dp),
                                    strokeWidth = 2.dp,
                                    color = tokens.brandPrimary,
                                )
                            }
                        }
                    }
                }

                // Spacer IME độc lập trong LazyColumn giúp không recompose toàn màn hình khi bàn phím trượt lên
                item(key = "ime_bottom_spacer", contentType = "ime_spacer") {
                    Spacer(modifier = Modifier.windowInsetsBottomHeight(WindowInsets.ime))
                }
            }
        }

        // Layer 2 (Top Floating Overlay): Cụm Top Bar Glass.Regular + Notice Card tách composable độc lập
        AiChatTopOverlay(
            chatBackdrop = chatBackdrop,
            tokens = tokens,
            isLiveAgentMode = isLiveAgentMode,
            showNoticeStrip = showNoticeStrip,
            isConnectingLiveAgent = isConnectingLiveAgent,
            staffOnlineCount = livePresence?.staffOnlineCount ?: 0,
            onBack = {
                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                onBack()
            },
            onOpenOptions = {
                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                showOptionsSheet = true
            },
            onConnectLiveAgent = { connectToLiveAgent() },
            onDismissNotice = {
                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                showNoticeStrip = false
            },
            modifier = Modifier.align(Alignment.TopCenter),
        )

        // Layer 3 (Bottom Floating Overlay): Quick Replies (LazyRow) + Input Composer (chỉ recompose cục bộ khi gõ chữ)
        AiChatBottomOverlay(
            chatBackdrop = chatBackdrop,
            tokens = tokens,
            quickReplies = quickReplies,
            hasStartedChat = hasStartedChat,
            isAgentTyping = isAgentTyping,
            resetKey = composerResetKey,
            onSend = { text -> send(text) },
            modifier = Modifier.align(Alignment.BottomCenter),
        )
    }

    // =========================================================================
    // MODALS: Tùy chọn / Lịch sử / Hotline / Xác nhận làm mới
    // =========================================================================
    if (showOptionsSheet) {
        ModalBottomSheet(
            onDismissRequest = { showOptionsSheet = false },
            containerColor = if (tokens.isDark) Color(0xFF14161D) else Color.White,
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = 20.dp, vertical = 10.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Text(
                    text = "Tùy chọn hỗ trợ Sen Hồng AI",
                    fontSize = 15.sp,
                    fontWeight = FontWeight.Bold,
                    color = tokens.textPrimary,
                    modifier = Modifier.padding(bottom = 4.dp),
                )
                ChatOptionRow(
                    icon = Icons.Rounded.History,
                    label = "Lịch sử trò chuyện",
                    tokens = tokens,
                    onClick = {
                        showOptionsSheet = false
                        loadChatHistory()
                    },
                )
                ChatOptionRow(
                    icon = Icons.Rounded.Refresh,
                    label = "Cuộc trò chuyện mới",
                    tokens = tokens,
                    onClick = {
                        showOptionsSheet = false
                        startNewConversation()
                    },
                )
                ChatOptionRow(
                    icon = Icons.Rounded.PhoneInTalk,
                    label = "Gọi Tổng đài CSKH 1900 736 466",
                    tokens = tokens,
                    onClick = {
                        showOptionsSheet = false
                        showHotlineSheet = true
                    },
                )
                if (!isLiveAgentMode) {
                    val presenceSuffix = livePresence?.let { p ->
                        if (p.staffOnlineCount > 0) " (${p.staffOnlineCount} online)" else ""
                    }.orEmpty()
                    ChatOptionRow(
                        icon = Icons.Rounded.SupportAgent,
                        label = "Kết nối Chuyên viên CSKH trực tuyến$presenceSuffix",
                        tokens = tokens,
                        onClick = {
                            showOptionsSheet = false
                            connectToLiveAgent()
                        },
                    )
                }
                Spacer(modifier = Modifier.height(6.dp))
                TextButton(
                    onClick = { showOptionsSheet = false },
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Text("Đóng", fontWeight = FontWeight.SemiBold, color = tokens.textSecondary)
                }
            }
        }
    }

    if (showHistorySheet) {
        ModalBottomSheet(
            onDismissRequest = { showHistorySheet = false },
            containerColor = if (tokens.isDark) Color(0xFF101015) else Color.White,
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(max = 520.dp)
                    .navigationBarsPadding(),
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(start = 18.dp, top = 4.dp, end = 14.dp, bottom = 12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Box(
                        modifier = Modifier
                            .size(38.dp)
                            .clip(CircleShape)
                            .background(tokens.brandPrimary.copy(alpha = 0.14f))
                            .border(0.8.dp, tokens.brandPrimary.copy(alpha = 0.4f), CircleShape),
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.History,
                            contentDescription = null,
                            tint = tokens.brandPrimary,
                            modifier = Modifier.size(18.dp),
                        )
                    }
                    Spacer(modifier = Modifier.width(12.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = "Lịch sử trò chuyện",
                            fontSize = 16.sp,
                            fontWeight = FontWeight.Bold,
                            color = tokens.textPrimary,
                        )
                        Text(
                            text = "Xem lại & tiếp tục các phiên tư vấn AI",
                            fontSize = 12.sp,
                            color = tokens.textSecondary,
                        )
                    }
                    Row(
                        modifier = Modifier
                            .clip(RoundedCornerShape(14.dp))
                            .background(tokens.brandPrimary.copy(alpha = 0.16f))
                            .border(0.8.dp, tokens.brandPrimary.copy(alpha = 0.45f), RoundedCornerShape(14.dp))
                            .clickable {
                                showHistorySheet = false
                                resetConversationState()
                            }
                            .padding(horizontal = 12.dp, vertical = 8.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.Add,
                            contentDescription = null,
                            tint = tokens.brandPrimaryText,
                            modifier = Modifier.size(15.dp),
                        )
                        Spacer(modifier = Modifier.width(4.dp))
                        Text(
                            text = "Mới",
                            fontSize = 12.5.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = tokens.brandPrimaryText,
                        )
                    }
                }

                HorizontalDivider(color = tokens.surfaceHairlineBorder)

                when {
                    isLoadingSessions -> {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(vertical = 48.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                        ) {
                            CircularProgressIndicator(
                                modifier = Modifier.size(24.dp),
                                strokeWidth = 2.2.dp,
                                color = tokens.brandPrimary,
                            )
                            Spacer(modifier = Modifier.height(12.dp))
                            Text(
                                text = "Đang tải lịch sử trò chuyện...",
                                fontSize = 13.sp,
                                color = tokens.textSecondary,
                            )
                        }
                    }
                    sessions.isEmpty() -> {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 24.dp, vertical = 36.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                        ) {
                            Text(
                                text = "Chưa có lịch sử trò chuyện",
                                fontSize = 15.sp,
                                fontWeight = FontWeight.SemiBold,
                                color = tokens.textPrimary,
                            )
                            Spacer(modifier = Modifier.height(6.dp))
                            Text(
                                text = "Các câu hỏi và tư vấn với Trợ lý AI Sen Hồng sẽ được lưu tự động để bạn xem lại bất cứ lúc nào.",
                                fontSize = 12.5.sp,
                                textAlign = TextAlign.Center,
                                color = tokens.textSecondary,
                            )
                        }
                    }
                    else -> {
                        LazyColumn(
                            contentPadding = PaddingValues(16.dp),
                            verticalArrangement = Arrangement.spacedBy(10.dp),
                        ) {
                            items(
                                items = sessions,
                                key = { it.sessionId },
                                contentType = { "chat_session" },
                            ) { s ->
                                val isActive = s.sessionId == sessionId
                                val isOpening = openingSessionId == s.sessionId
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clip(RoundedCornerShape(16.dp))
                                        .background(tokens.surfaceGlass)
                                        .border(
                                            width = if (isActive) 1.dp else 0.7.dp,
                                            color = if (isActive) tokens.brandPrimary.copy(alpha = 0.6f) else tokens.surfaceHairlineBorder,
                                            shape = RoundedCornerShape(16.dp),
                                        )
                                        .clickable { openHistorySession(s) }
                                        .padding(start = 14.dp, top = 12.dp, end = 8.dp, bottom = 12.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Column(
                                        modifier = Modifier.weight(1f),
                                        verticalArrangement = Arrangement.spacedBy(4.dp),
                                    ) {
                                        Text(
                                            text = s.title,
                                            fontSize = 13.5.sp,
                                            fontWeight = FontWeight.SemiBold,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis,
                                            color = tokens.textPrimary,
                                        )
                                        if (s.preview.isNotBlank()) {
                                            Text(
                                                text = s.preview,
                                                fontSize = 12.sp,
                                                maxLines = 1,
                                                overflow = TextOverflow.Ellipsis,
                                                color = tokens.textSecondary,
                                            )
                                        }
                                        Text(
                                            text = "${s.messageCount} lượt hỏi",
                                            fontSize = 11.sp,
                                            color = tokens.textSecondary,
                                        )
                                    }
                                    if (isOpening) {
                                        CircularProgressIndicator(
                                            modifier = Modifier
                                                .padding(8.dp)
                                                .size(18.dp),
                                            strokeWidth = 2.dp,
                                            color = tokens.brandPrimary,
                                        )
                                    } else {
                                        IconButton(
                                            onClick = {
                                                sessions.removeAll { it.sessionId == s.sessionId }
                                                scope.launch { chatRepository.deleteChatSession(s.sessionId) }
                                            },
                                        ) {
                                            Icon(
                                                imageVector = Icons.Rounded.DeleteOutline,
                                                contentDescription = "Xóa phiên",
                                                tint = tokens.textSecondary,
                                                modifier = Modifier.size(18.dp),
                                            )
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

    if (showHotlineSheet) {
        ModalBottomSheet(
            onDismissRequest = { showHotlineSheet = false },
            containerColor = if (tokens.isDark) Color(0xFF14161D) else Color(0xFFF8FAFC),
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = 20.dp, vertical = 16.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(
                        modifier = Modifier
                            .size(40.dp)
                            .clip(CircleShape)
                            .background(tokens.buttonSecondaryBg),
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.SupportAgent,
                            contentDescription = null,
                            tint = tokens.brandPrimary,
                            modifier = Modifier.size(22.dp),
                        )
                    }
                    Spacer(modifier = Modifier.width(12.dp))
                    Column {
                        Text(
                            text = "Tổng Đài CSKH 24/7",
                            fontSize = 16.sp,
                            fontWeight = FontWeight.Bold,
                            color = tokens.textPrimary,
                        )
                        Text(
                            text = "Ngân hàng Số Sen Hồng • Phục vụ toàn quốc",
                            fontSize = 12.sp,
                            color = tokens.textSecondary,
                        )
                    }
                }

                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(14.dp))
                        .background(tokens.surfaceGlass)
                        .border(0.8.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(14.dp))
                        .padding(14.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                    ) {
                        Text("Hotline CSKH (Miễn cước):", fontSize = 13.sp, color = tokens.textSecondary)
                        Text("1900 736 466", fontSize = 15.sp, fontWeight = FontWeight.Bold, color = tokens.brandPrimaryText)
                    }
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                    ) {
                        Text("Khóa thẻ / Sự cố khẩn cấp:", fontSize = 13.sp, color = tokens.textSecondary)
                        Text("(028) 3822 6688", fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = tokens.textPrimary)
                    }
                }

                Button(
                    onClick = {
                        showHotlineSheet = false
                        copyToClipboard(context, "1900736466")
                        Toast.makeText(context, "Đã sao chép số Hotline 1900 736 466", Toast.LENGTH_SHORT).show()
                    },
                    colors = ButtonDefaults.buttonColors(
                        containerColor = tokens.buttonPrimaryBg,
                        contentColor = Color.White,
                    ),
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(48.dp),
                ) {
                    Icon(Icons.Rounded.PhoneInTalk, contentDescription = null, modifier = Modifier.size(18.dp))
                    Spacer(modifier = Modifier.width(8.dp))
                    Text("Sao chép & Gọi 1900 736 466", fontWeight = FontWeight.Bold)
                }
            }
        }
    }

    if (showResetConfirmDialog) {
        AlertDialog(
            onDismissRequest = { showResetConfirmDialog = false },
            title = { Text("Cuộc trò chuyện mới", fontWeight = FontWeight.Bold) },
            text = {
                Text(
                    "Quý khách có chắc chắn muốn làm mới và bắt đầu một phiên hỗ trợ mới cùng Trợ lý AI Sen Hồng không?",
                    fontSize = 13.5.sp,
                )
            },
            dismissButton = {
                TextButton(onClick = { showResetConfirmDialog = false }) {
                    Text("Hủy")
                }
            },
            confirmButton = {
                Button(
                    onClick = {
                        showResetConfirmDialog = false
                        resetConversationState()
                    },
                    colors = ButtonDefaults.buttonColors(containerColor = tokens.buttonPrimaryBg),
                ) {
                    Text("Xác nhận")
                }
            },
        )
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun ChatMessageRow(
    msg: ChatBubble,
    maxBubbleWidth: Dp,
    tokens: SenThemeTokens,
    transferRepository: TransferRepository?,
    ekycAiRepository: EkycAiRepository?,
    walletRepository: WalletRepository?,
    deviceId: String?,
    onLongPressCopy: () -> Unit,
    onFeedback: (Int) -> Unit,
    onActionTap: (String) -> Unit,
    onTransferCardCompleted: (JsonObject, JsonObject) -> Unit,
) {
    val bubbleShape = RoundedCornerShape(18.dp)

    if (msg.isUser) {
        val userBubbleBrush = remember(tokens.buttonPrimaryBg, tokens.brandPrimaryDark) {
            Brush.linearGradient(
                colors = listOf(
                    tokens.buttonPrimaryBg,
                    tokens.brandPrimaryDark,
                ),
            )
        }
        val formattedUserText = remember(msg.text, tokens.isDark, tokens.brandPrimaryText) {
            formatInlineMarkdown(
                text = msg.text,
                isUser = true,
                tokens = tokens,
            )
        }
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .padding(bottom = 14.dp),
            contentAlignment = Alignment.CenterEnd,
        ) {
            Column(
                modifier = Modifier
                    .widthIn(max = maxBubbleWidth)
                    .clip(bubbleShape)
                    .background(userBubbleBrush)
                    .border(0.8.dp, tokens.surfaceHairlineBorder, bubbleShape)
                    .combinedClickable(
                        onClick = {},
                        onLongClick = onLongPressCopy,
                    )
                    .padding(start = 15.dp, top = 13.dp, end = 15.dp, bottom = 11.dp),
            ) {
                Text(
                    text = formattedUserText,
                    fontSize = 14.sp,
                    lineHeight = 20.3.sp,
                    color = Color.White,
                )
                Spacer(modifier = Modifier.height(8.dp))
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.End,
                ) {
                    Text(
                        text = msg.timestamp,
                        fontSize = 10.5.sp,
                        color = Color.White.copy(alpha = 0.72f),
                        style = TextStyle(fontFeatureSettings = "tnum"),
                    )
                }
            }
        }
        return
    }

    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(bottom = 14.dp),
        verticalAlignment = Alignment.Top,
    ) {
        AiGlowingOrbAvatar(size = 32.dp, tokens = tokens)
        Spacer(modifier = Modifier.width(10.dp))

        LiquidGlassSurface(
            modifier = Modifier
                .widthIn(max = maxBubbleWidth)
                .combinedClickable(
                    onClick = {},
                    onLongClick = onLongPressCopy,
                ),
            shape = bubbleShape,
        ) {
            val formattedBotText = remember(msg.text, tokens.isDark, tokens.brandPrimaryText) {
                formatInlineMarkdown(
                    text = msg.text,
                    isUser = false,
                    tokens = tokens,
                )
            }
            Column(
                modifier = Modifier.padding(start = 15.dp, top = 13.dp, end = 15.dp, bottom = 11.dp),
            ) {
                Text(
                    text = formattedBotText,
                    fontSize = 14.sp,
                    lineHeight = 20.3.sp,
                    color = tokens.textPrimary,
                )

                if (msg.uiCards.isNotEmpty()) {
                    Spacer(modifier = Modifier.height(10.dp))
                    msg.uiCards.forEach { card ->
                        ChatUiCardRenderer(
                            card = card,
                            tokens = tokens,
                            transferRepository = transferRepository,
                            ekycAiRepository = ekycAiRepository,
                            walletRepository = walletRepository,
                            deviceId = deviceId,
                            onTransferCompleted = onTransferCardCompleted,
                        )
                        Spacer(modifier = Modifier.height(8.dp))
                    }
                }

                val action = msg.suggestedAction
                if (action != null && action.route.isNotBlank()) {
                    Spacer(modifier = Modifier.height(10.dp))
                    Row(
                        modifier = Modifier
                            .clip(RoundedCornerShape(10.dp))
                            .background(tokens.brandPrimary.copy(alpha = 0.14f))
                            .border(0.8.dp, tokens.brandPrimary.copy(alpha = 0.45f), RoundedCornerShape(10.dp))
                            .clickable { onActionTap(action.route) }
                            .padding(horizontal = 12.dp, vertical = 8.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.NorthEast,
                            contentDescription = null,
                            tint = tokens.brandPrimaryText,
                            modifier = Modifier.size(15.dp),
                        )
                        Spacer(modifier = Modifier.width(6.dp))
                        Text(
                            text = action.label.ifBlank { "Xem chi tiết" },
                            fontSize = 12.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = tokens.textPrimary,
                        )
                    }
                }

                Spacer(modifier = Modifier.height(8.dp))

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        FeedbackChip(
                            icon = Icons.Rounded.ThumbUp,
                            label = "Hữu ích",
                            active = msg.feedback == 1,
                            activeColor = tokens.financialCredit,
                            tokens = tokens,
                            onClick = { onFeedback(1) },
                        )
                        FeedbackChip(
                            icon = Icons.Rounded.ThumbDown,
                            label = "Chưa đạt",
                            active = msg.feedback == -1,
                            activeColor = tokens.financialDebit,
                            tokens = tokens,
                            onClick = { onFeedback(-1) },
                        )
                    }
                    Spacer(modifier = Modifier.width(8.dp))
                    Text(
                        text = msg.timestamp,
                        fontSize = 10.5.sp,
                        color = tokens.textSecondary,
                        style = TextStyle(fontFeatureSettings = "tnum"),
                    )
                }
            }
        }
    }
}

@Composable
private fun AiChatTopOverlay(
    chatBackdrop: GlassBackdrop,
    tokens: SenThemeTokens,
    isLiveAgentMode: Boolean,
    showNoticeStrip: Boolean,
    isConnectingLiveAgent: Boolean,
    staffOnlineCount: Int = 0,
    onBack: () -> Unit,
    onOpenOptions: () -> Unit,
    onConnectLiveAgent: () -> Unit,
    onDismissNotice: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val topGlass = remember { Glass.Regular }
    val topInteractiveGlass = remember { Glass.Regular.interactive() }
    val titleGlassState = rememberGlassEffectState()

    Column(
        modifier = modifier
            .fillMaxWidth()
            .statusBarsPadding(),
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 8.dp)
                .glassEffectContainer(spacing = 8.5.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            CircleThemeIconButton(
                icon = Icons.AutoMirrored.Rounded.ArrowBack,
                contentDescription = "Quay lại",
                backdrop = chatBackdrop,
                glass = topInteractiveGlass,
                onClick = onBack,
            )

            Spacer(modifier = Modifier.width(10.dp))

            Box(
                modifier = Modifier.weight(1f),
                contentAlignment = Alignment.Center,
            ) {
                Row(
                    modifier = Modifier
                        .glassEffect(
                            backdrop = chatBackdrop,
                            glass = topGlass,
                            shape = RoundedCornerShape(24.dp),
                            state = titleGlassState,
                        )
                        .padding(start = 5.dp, top = 5.dp, end = 14.dp, bottom = 5.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    AiGlowingOrbAvatar(size = 32.dp, tokens = tokens)
                    Spacer(modifier = Modifier.width(9.dp))
                    Text(
                        text = if (isLiveAgentMode) "CSKH Trực Tuyến" else "Trợ Lý AI Sen Hồng",
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        fontFamily = BeVietnamProFontFamily,
                        fontSize = 14.sp,
                        fontWeight = FontWeight.SemiBold,
                        letterSpacing = (-0.1).sp,
                        color = titleGlassState.contentColor,
                    )
                }
            }

            Spacer(modifier = Modifier.width(10.dp))

            CircleThemeIconButton(
                icon = Icons.Rounded.MoreVert,
                contentDescription = "Tùy chọn",
                backdrop = chatBackdrop,
                glass = topInteractiveGlass,
                onClick = onOpenOptions,
            )
        }

        AnimatedVisibility(visible = showNoticeStrip) {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 16.dp, end = 16.dp, bottom = 6.dp),
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(14.dp))
                        .background(if (tokens.isDark) Color(0xE6181116) else Color.White.copy(alpha = 0.92f))
                        .border(0.8.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(14.dp))
                        .padding(horizontal = 12.dp, vertical = 8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(
                        imageVector = Icons.Rounded.Info,
                        contentDescription = null,
                        tint = tokens.brandPrimaryText,
                        modifier = Modifier.size(15.dp),
                    )
                    Spacer(modifier = Modifier.width(8.dp))
                    Text(
                        text = when {
                            isLiveAgentMode -> "Đang kết nối 2 chiều với Chuyên viên CSKH (Realtime)."
                            staffOnlineCount > 0 -> "$staffOnlineCount chuyên viên CSKH đang trực tuyến. Bấm \"Gặp CSKH\" để chat realtime."
                            else -> "Kênh Trợ Lý AI Sen Hồng. Bấm \"Gặp CSKH\" để chat trực tiếp thời gian thực."
                        },
                        fontSize = 12.sp,
                        lineHeight = 16.sp,
                        color = tokens.textSecondary,
                        modifier = Modifier.weight(1f),
                    )
                    if (!isLiveAgentMode) {
                        Spacer(modifier = Modifier.width(6.dp))
                        Box(
                            modifier = Modifier
                                .heightIn(min = 32.dp)
                                .clip(RoundedCornerShape(10.dp))
                                .background(tokens.brandPrimary.copy(alpha = 0.14f))
                                .border(0.7.dp, tokens.brandPrimary.copy(alpha = 0.45f), RoundedCornerShape(10.dp))
                                .clickable(enabled = !isConnectingLiveAgent, onClick = onConnectLiveAgent)
                                .padding(horizontal = 10.dp, vertical = 6.dp),
                            contentAlignment = Alignment.Center,
                        ) {
                            Text(
                                text = if (isConnectingLiveAgent) "Đang nối..." else "Gặp CSKH",
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                                fontSize = 11.5.sp,
                                fontWeight = FontWeight.Bold,
                                color = tokens.brandPrimaryText,
                            )
                        }
                    }
                    Spacer(modifier = Modifier.width(6.dp))
                    Box(
                        modifier = Modifier
                            .clip(CircleShape)
                            .background(tokens.textPrimary.copy(alpha = 0.08f))
                            .clickable(onClick = onDismissNotice)
                            .padding(5.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.Close,
                            contentDescription = "Đóng",
                            tint = tokens.textPrimary,
                            modifier = Modifier.size(13.dp),
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun AiChatBottomOverlay(
    chatBackdrop: GlassBackdrop,
    tokens: SenThemeTokens,
    quickReplies: List<String>,
    hasStartedChat: Boolean,
    isAgentTyping: Boolean,
    resetKey: Int,
    onSend: (String) -> Unit,
    modifier: Modifier = Modifier,
) {
    val context = LocalContext.current
    val haptics = LocalHapticFeedback.current
    val density = LocalDensity.current
    val imeInsets = WindowInsets.ime
    val isImeVisible by remember(imeInsets, density) {
        derivedStateOf { imeInsets.getBottom(density) > 0 }
    }
    var input by rememberSaveable { mutableStateOf("") }
    LaunchedEffect(resetKey) {
        if (resetKey > 0) input = ""
    }

    val quickChipGlass = remember { Glass.Regular.interactive() }
    val composerGlassState = rememberGlassEffectState()
    val sendGlassState = rememberGlassEffectState()
    val sendInteraction = remember { MutableInteractionSource() }
    val showQuickReplies = quickReplies.isNotEmpty() && !hasStartedChat && !isImeVisible

    Column(
        modifier = modifier
            .fillMaxWidth()
            .navigationBarsPadding()
            .imePadding(),
    ) {
        AnimatedVisibility(visible = showQuickReplies) {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .glassEffectContainer(spacing = 0.dp),
            ) {
                LazyRow(
                    modifier = Modifier.fillMaxWidth(),
                    contentPadding = PaddingValues(horizontal = 16.dp, vertical = 6.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    items(
                        items = quickReplies,
                        key = { it },
                        contentType = { "quick_reply" },
                    ) { qr ->
                        val chipInteraction = remember(qr) { MutableInteractionSource() }
                        val chipState = rememberGlassEffectState()
                        Row(
                            modifier = Modifier
                                .glassEffect(
                                    backdrop = chatBackdrop,
                                    glass = quickChipGlass,
                                    shape = RoundedCornerShape(18.dp),
                                    state = chipState,
                                    interactionSource = chipInteraction,
                                )
                                .clickable(
                                    interactionSource = chipInteraction,
                                    indication = null,
                                ) {
                                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                    onSend(qr)
                                }
                                .padding(horizontal = 12.dp, vertical = 8.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.AutoAwesome,
                                contentDescription = null,
                                tint = if (tokens.isDark || chipState.appearance == GlassAppearance.Dark) {
                                    tokens.accentGlow
                                } else {
                                    tokens.brandPrimary
                                },
                                modifier = Modifier.size(13.dp),
                            )
                            Spacer(modifier = Modifier.width(6.dp))
                            Text(
                                text = qr,
                                fontSize = 12.sp,
                                fontWeight = FontWeight.Medium,
                                color = chipState.contentColor,
                            )
                        }
                    }
                }
            }
        }

        // Composer Pill + Nút Gửi trong 1 glassEffectContainer (1 pass GPU, không lồng/đè shader)
        val canSend = !isAgentTyping && input.isNotBlank()
        val sendTint = if (canSend) tokens.buttonPrimaryBg else tokens.buttonPrimaryBg.copy(alpha = 0.55f)
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(start = 16.dp, top = 4.dp, end = 16.dp, bottom = 12.dp)
                .glassEffectContainer(spacing = 8.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalAlignment = Alignment.Bottom,
        ) {
            Row(
                modifier = Modifier
                    .weight(1f)
                    .heightIn(min = 52.dp, max = 120.dp)
                    .glassEffect(
                        backdrop = chatBackdrop,
                        glass = Glass.Regular,
                        shape = RoundedCornerShape(26.dp),
                        state = composerGlassState,
                    )
                    .padding(start = 8.dp, top = 4.dp, end = 12.dp, bottom = 4.dp),
                verticalAlignment = Alignment.Bottom,
            ) {
                Box(
                    modifier = Modifier
                        .padding(bottom = 4.dp)
                        .clip(CircleShape)
                        .clickable {
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            Toast.makeText(
                                context,
                                "Đã chọn tệp đính kèm hóa đơn/biên lai",
                                Toast.LENGTH_SHORT,
                            ).show()
                        }
                        .padding(8.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(
                        imageVector = Icons.Rounded.AttachFile,
                        contentDescription = "Đính kèm",
                        tint = composerGlassState.contentColor.copy(alpha = 0.72f),
                        modifier = Modifier.size(18.dp),
                    )
                }

                Box(
                    modifier = Modifier
                        .weight(1f)
                        .padding(horizontal = 6.dp, vertical = 11.dp),
                    contentAlignment = Alignment.CenterStart,
                ) {
                    if (input.isEmpty()) {
                        Text(
                            text = "Hỏi bất cứ điều gì...",
                            fontSize = 14.sp,
                            color = composerGlassState.contentColor.copy(alpha = 0.58f),
                        )
                    }
                    BasicTextField(
                        value = input,
                        onValueChange = { input = it },
                        minLines = 1,
                        maxLines = 4,
                        textStyle = TextStyle(
                            fontFamily = BeVietnamProFontFamily,
                            fontSize = 14.sp,
                            fontWeight = FontWeight.Medium,
                            color = composerGlassState.contentColor,
                        ),
                        cursorBrush = SolidColor(tokens.brandPrimary),
                        modifier = Modifier.fillMaxWidth(),
                    )
                }
            }

            Box(
                modifier = Modifier
                    .size(52.dp)
                    .glassEffect(
                        backdrop = chatBackdrop,
                        glass = Glass.Regular.tint(sendTint).interactive(),
                        shape = CircleShape,
                        state = sendGlassState,
                        interactionSource = sendInteraction,
                    )
                    .clickable(
                        interactionSource = sendInteraction,
                        indication = null,
                        enabled = canSend,
                    ) {
                        val outgoing = input
                        input = ""
                        haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                        onSend(outgoing)
                    },
                contentAlignment = Alignment.Center,
            ) {
                if (isAgentTyping) {
                    CircularProgressIndicator(
                        modifier = Modifier.size(16.dp),
                        strokeWidth = 2.dp,
                        color = Color.White,
                    )
                } else {
                    Icon(
                        imageVector = Icons.AutoMirrored.Rounded.ArrowForward,
                        contentDescription = "Gửi",
                        tint = Color.White.copy(alpha = if (canSend) 1f else 0.72f),
                        modifier = Modifier.size(19.dp),
                    )
                }
            }
        }
    }
}

@Composable
private fun AiGlowingOrbAvatar(
    size: Dp,
    tokens: SenThemeTokens,
) {
    val orbBrush = remember(tokens.brandPrimaryLight, tokens.brandPrimary, tokens.brandPrimaryDark) {
        Brush.radialGradient(
            colors = listOf(
                tokens.brandPrimaryLight,
                tokens.brandPrimary,
                tokens.brandPrimaryDark,
            ),
        )
    }
    Box(
        modifier = Modifier
            .size(size)
            .clip(CircleShape)
            .background(orbBrush)
            .border(0.8.dp, Color.White.copy(alpha = 0.32f), CircleShape),
        contentAlignment = Alignment.Center,
    ) {
        Icon(
            imageVector = Icons.Rounded.AutoAwesome,
            contentDescription = null,
            tint = Color.White,
            modifier = Modifier.size(size * 0.48f),
        )
    }
}

@Composable
private fun CircleThemeIconButton(
    icon: ImageVector,
    contentDescription: String,
    backdrop: GlassBackdrop,
    glass: Glass,
    onClick: () -> Unit,
) {
    val interactionSource = remember { MutableInteractionSource() }
    val glassState = rememberGlassEffectState()
    Box(
        modifier = Modifier
            .size(44.dp)
            .glassEffect(
                backdrop = backdrop,
                glass = glass,
                shape = CircleShape,
                state = glassState,
                interactionSource = interactionSource,
            )
            .clickable(
                interactionSource = interactionSource,
                indication = null,
                onClick = onClick,
            ),
        contentAlignment = Alignment.Center,
    ) {
        Icon(
            imageVector = icon,
            contentDescription = contentDescription,
            tint = glassState.contentColor,
            modifier = Modifier.size(20.dp),
        )
    }
}

@Composable
private fun FeedbackChip(
    icon: ImageVector,
    label: String,
    active: Boolean,
    activeColor: Color,
    tokens: SenThemeTokens,
    onClick: () -> Unit,
) {
    Row(
        modifier = Modifier
            .clip(RoundedCornerShape(14.dp))
            .background(
                if (active) activeColor.copy(alpha = 0.16f) else tokens.textPrimary.copy(alpha = 0.06f),
            )
            .border(
                width = 0.6.dp,
                color = if (active) activeColor.copy(alpha = 0.55f) else tokens.surfaceHairlineBorder,
                shape = RoundedCornerShape(14.dp),
            )
            .clickable(onClick = onClick)
            .padding(horizontal = 8.dp, vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(
            imageVector = icon,
            contentDescription = label,
            tint = if (active) activeColor else tokens.textSecondary,
            modifier = Modifier.size(13.dp),
        )
        Spacer(modifier = Modifier.width(4.dp))
        Text(
            text = label,
            fontSize = 11.sp,
            fontWeight = if (active) FontWeight.SemiBold else FontWeight.Normal,
            color = if (active) activeColor else tokens.textSecondary,
        )
    }
}

@Composable
private fun ChatOptionRow(
    icon: ImageVector,
    label: String,
    tokens: SenThemeTokens,
    onClick: () -> Unit,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(14.dp))
            .background(tokens.surfaceGlass)
            .border(0.8.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(14.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 14.dp, vertical = 13.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, contentDescription = null, tint = tokens.brandPrimary, modifier = Modifier.size(19.dp))
        Spacer(modifier = Modifier.width(12.dp))
        Text(label, fontSize = 14.sp, fontWeight = FontWeight.Medium, color = tokens.textPrimary)
    }
}

private val MARKDOWN_REGEX = Regex("""(\*\*[^*]+\*\*|`[^`]+`|\*[^*]+\*)""")
private val DIGIT_REGEX = Regex("""\d""")

private fun formatInlineMarkdown(
    text: String,
    isUser: Boolean,
    tokens: SenThemeTokens,
): AnnotatedString {
    val baseColor = if (isUser) Color.White else tokens.textPrimary
    return buildAnnotatedString {
        var lastIndex = 0
        for (match in MARKDOWN_REGEX.findAll(text)) {
            if (match.range.first > lastIndex) {
                withStyle(SpanStyle(color = baseColor)) {
                    append(text.substring(lastIndex, match.range.first))
                }
            }
            val token = match.value
            when {
                token.startsWith("**") && token.endsWith("**") -> {
                    val inner = token.substring(2, token.length - 2)
                    val isFinancial = inner.contains("VNĐ") ||
                        inner.contains("đ") ||
                        inner.contains("%") ||
                        inner.contains("triệu") ||
                        inner.contains("tỷ") ||
                        inner.contains("đồng") ||
                        inner.contains("miễn phí", ignoreCase = true) ||
                        inner.contains("bước", ignoreCase = true) ||
                        inner.contains("mã", ignoreCase = true) ||
                        inner.contains("SEN", ignoreCase = true) ||
                        inner.contains("VOUCHER", ignoreCase = true) ||
                        DIGIT_REGEX.containsMatchIn(inner)
                    withStyle(
                        SpanStyle(
                            color = when {
                                isUser -> Color.White
                                isFinancial -> tokens.brandPrimaryText
                                else -> tokens.textPrimary
                            },
                            fontWeight = FontWeight.Bold,
                        ),
                    ) {
                        append(inner)
                    }
                }
                token.startsWith("`") && token.endsWith("`") -> {
                    val inner = token.substring(1, token.length - 1)
                    withStyle(
                        SpanStyle(
                            fontFamily = FontFamily.Monospace,
                            fontSize = 12.5.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = if (isUser) Color.White else tokens.brandPrimaryText,
                            background = (if (isUser) Color.White else tokens.textPrimary).copy(alpha = 0.12f),
                        ),
                    ) {
                        append(inner)
                    }
                }
                token.startsWith("*") && token.endsWith("*") -> {
                    val inner = token.substring(1, token.length - 1)
                    withStyle(
                        SpanStyle(
                            fontStyle = FontStyle.Italic,
                            color = baseColor.copy(alpha = 0.85f),
                        ),
                    ) {
                        append(inner)
                    }
                }
            }
            lastIndex = match.range.last + 1
        }
        if (lastIndex < text.length) {
            withStyle(SpanStyle(color = baseColor)) {
                append(text.substring(lastIndex))
            }
        }
    }
}

private fun copyToClipboard(context: Context, text: String) {
    val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager ?: return
    cm.setPrimaryClip(ClipData.newPlainText("SenHongChat", text))
}
