import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:sen_hong_bank/core/constants/api_constants.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/constants/backend_capabilities.dart';
import 'package:sen_hong_bank/core/network/dio_client.dart';
import 'package:sen_hong_bank/core/network/realtime_notification_service.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/core/utils/chat_icon_mapper.dart';
import 'package:sen_hong_bank/core/utils/navigation_utils.dart';
import 'package:sen_hong_bank/data/datasources/chat_history_store.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/data/datasources/remote/support_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/widgets/chat_history_sheet.dart';
import 'package:sen_hong_bank/presentation/widgets/chat_ui_cards.dart';

class LiveChatScreen extends StatefulWidget {
  final String? originScreen;
  const LiveChatScreen({super.key, this.originScreen});

  @override
  State<LiveChatScreen> createState() => _LiveChatScreenState();
}

class _LiveChatScreenState extends State<LiveChatScreen> {
  final TextEditingController _msgCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  bool _isAgentTyping = false;
  bool _showAssistantNotice = true;
  bool _isLiveAgentMode = false;
  bool _isConnectingLiveAgent = false;
  String? _liveTicketId;
  StreamSubscription<Map<String, dynamic>>? _liveWsSub;
  Timer? _livePollTimer;
  final Set<String> _seenLiveMsgIds = {};
  late String _sessionId;
  final ChatHistoryStore _historyStore = ChatHistoryStore.instance;

  static const Color _bgDark = Color(0xFF070709);
  static const Color _surfaceGlassDark = Color(0xD9141418);
  static const Color _crimsonGlow = Color(0xFFEF1A1A);
  static const Color _crimsonSoftText = Color(0xFFFCA5A5);

  @override
  void initState() {
    super.initState();
    _sessionId = ChatHistoryStore.newSessionId();
    unawaited(_restoreLatestSessionIfAvailable());
  }

  Future<void> _restoreLatestSessionIfAvailable() async {
    final sessions = await _historyStore.fetchSessionsMerged();
    if (!mounted || _messages.length > 1 || _isLiveAgentMode || sessions.isEmpty) {
      return;
    }
    final detail = await _historyStore.loadSessionDetail(sessions.first.sessionId);
    if (!mounted || _messages.length > 1 || _isLiveAgentMode || detail == null || detail.messages.isEmpty) {
      return;
    }
    setState(() {
      _sessionId = sessions.first.sessionId;
      _messages
        ..clear()
        ..addAll(detail.messages);
      _quickReplies = detail.quickReplies;
    });
    _scrollToBottom();
  }

  void _persistCurrentSession() {
    unawaited(
      _historyStore.saveLocalSession(
        sessionId: _sessionId,
        messages: _messages,
        quickReplies: _quickReplies,
      ),
    );
  }

  @override
  void dispose() {
    _liveWsSub?.cancel();
    _livePollTimer?.cancel();
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  final List<Map<String, dynamic>> _messages = ChatHistoryStore.defaultWelcomeMessages();

  List<String> _quickReplies = ChatHistoryStore.defaultQuickReplies();

  Future<void> _connectToLiveAgent() async {
    if (_isConnectingLiveAgent || _isLiveAgentMode) return;
    if (!BackendCapabilities.liveChatRealtime) return;
    setState(() => _isConnectingLiveAgent = true);
    try {
      final historyPayload = _messages
          .map((m) => <String, dynamic>{
                'role': m['sender'] == 'user' ? 'user' : 'assistant',
                'content': m['text']?.toString() ?? '',
              })
          .toList();
      final res = await SupportRemoteDataSource().handoverToLiveAgent(
        subject: 'Tư vấn trực tuyến CSKH Sen Hồng',
        history: historyPayload,
      );
      final ticket = res['ticket'] is Map ? Map<String, dynamic>.from(res['ticket'] as Map) : <String, dynamic>{};
      final ticketId = ticket['id']?.toString();
      if (ticketId == null || ticketId.isEmpty) {
        throw Exception('Không khởi tạo được phòng chat trực tuyến');
      }

      final token = await AppSecureStorage.safeRead(AppSecureStorage.instance, key: AppConstants.keyAccessToken);
      if (token != null && token.isNotEmpty) {
        RealtimeNotificationService().subscribeSupportTicket(ticketId);
        if (!RealtimeNotificationService().isConnected) {
          unawaited(RealtimeNotificationService().connect(accessToken: token));
        }
      }

      _liveWsSub?.cancel();
      _liveWsSub = RealtimeNotificationService().notificationStream.listen((payload) {
        if (!mounted || !_isLiveAgentMode) return;
        if (payload['ticketId']?.toString() == _liveTicketId) {
          _appendLiveMessageIfNew(payload);
        }
      });

      _livePollTimer?.cancel();
      _livePollTimer = Timer.periodic(const Duration(seconds: 4), (_) {
        _syncLiveTicketMessages();
      });

      if (!mounted) return;
      final existingMsgs = res['messages'] is List ? res['messages'] as List : const [];
      for (final m in existingMsgs) {
        if (m is Map && m['id'] != null) {
          _seenLiveMsgIds.add(m['id'].toString());
        }
      }
      setState(() {
        _isLiveAgentMode = true;
        _isConnectingLiveAgent = false;
        _liveTicketId = ticketId;
        _messages.add({
          'sender': 'agent',
          'name': 'Chuyên viên CSKH (Realtime)',
          'text': 'Đã kết nối phòng hỗ trợ trực tuyến #${ticketId.substring(0, ticketId.length.clamp(0, 8))}. Chuyên viên CSKH của Sen Hồng Bank đã nhận hồ sơ của bạn!',
          'time': 'Vừa xong',
        });
      });
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isConnectingLiveAgent = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.error,
          content: Text(
              'Không thể kết nối CSKH trực tuyến: ${extractErrorMessage(e)}'),
        ),
      );
    }
  }

  Future<void> _syncLiveTicketMessages() async {
    final tid = _liveTicketId;
    if (tid == null || !_isLiveAgentMode) return;
    try {
      final detail = await SupportRemoteDataSource().getTicketDetail(tid);
      final msgs = detail['messages'];
      if (msgs is List) {
        for (final m in msgs) {
          if (m is Map) {
            _appendLiveMessageIfNew(Map<String, dynamic>.from(m));
          }
        }
      }
    } catch (_) {}
  }

  void _appendLiveMessageIfNew(Map<String, dynamic> raw) {
    final msgId = raw['id']?.toString() ?? '';
    final senderType = raw['senderType']?.toString().toUpperCase() ?? 'USER';
    final content = raw['content']?.toString() ?? '';
    if (content.isEmpty) return;
    if (msgId.isNotEmpty && _seenLiveMsgIds.contains(msgId)) return;
    if (msgId.isNotEmpty) _seenLiveMsgIds.add(msgId);
    if (senderType == 'USER' || senderType == 'AI_BOT') return;

    final now = DateTime.now();
    final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    if (!mounted) return;
    setState(() {
      _messages.add({
        'sender': 'agent',
        'name': 'Chuyên viên CSKH Sen Hồng',
        'text': content,
        'time': timeStr,
      });
    });
    _scrollToBottom();
  }

  Future<void> _sendMessage(String text) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty || _isAgentTyping) return;

    final now = DateTime.now();
    final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    setState(() {
      _messages.add({
        'sender': 'user',
        'name': 'Tôi',
        'text': cleanText,
        'time': timeStr,
      });
      _isAgentTyping = !_isLiveAgentMode;
      _msgCtrl.clear();
    });
    _persistCurrentSession();

    _scrollToBottom();

    if (_isLiveAgentMode && _liveTicketId != null) {
      try {
        final sent = await SupportRemoteDataSource().addMessage(
          ticketId: _liveTicketId!,
          content: cleanText,
        );
        if (sent['id'] != null) {
          _seenLiveMsgIds.add(sent['id'].toString());
        }
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content:
                Text('Không gửi được tin nhắn CSKH: ${extractErrorMessage(e)}'),
          ),
        );
      }
      return;
    }

    try {
      final dio = DioClient.instance.dio;
      final pastMessages = _messages.take(_messages.length - 1).toList();
      final recentHistory = pastMessages.length > 6
          ? pastMessages.sublist(pastMessages.length - 6)
          : pastMessages;
      final historyPayload = recentHistory.map((m) => {
        'role': m['sender'] == 'user' ? 'user' : 'assistant',
        'content': m['text'] ?? '',
      }).toList();

      final requestPayload = {
        'question': cleanText,
        'history': historyPayload,
        'session_id': _sessionId,
        'client_context': {
          'platform': 'flutter_mobile',
          'current_screen': widget.originScreen ?? '/support/live-chat',
          'app_version': '3.2.0',
          'timestamp': DateTime.now().toIso8601String(),
        },
      };

      bool streamedOk = false;
      try {
        streamedOk = await _sendStreamingChatRequest(dio, requestPayload, timeStr);
      } catch (_) {
        streamedOk = false;
      }

      if (!streamedOk) {
        final response = await dio.post(
          ApiConstants.chat,
          data: requestPayload,
        );

        if (!mounted) return;

        if (response.statusCode == 200 && response.data != null) {
          _applyCompletedChatPayload(Map<String, dynamic>.from(response.data as Map), timeStr);
        } else {
          _handleChatFallback(timeStr);
        }
      }
    } catch (e) {
      if (!mounted) return;
      _handleChatFallback(timeStr);
    }

    _scrollToBottom();
  }

  Future<bool> _sendStreamingChatRequest(
    Dio dio,
    Map<String, dynamic> requestPayload,
    String timeStr,
  ) async {
    final response = await dio.post<ResponseBody>(
      ApiConstants.chatStream,
      data: requestPayload,
      options: Options(
        responseType: ResponseType.stream,
        headers: {'Accept': 'text/event-stream'},
      ),
    );
    if (response.statusCode != 200 || response.data == null) return false;

    int? streamingMsgIndex;
    String accumulated = '';
    String currentEvent = 'message';
    var lineBuffer = '';
    var doneReceived = false;

    await for (final chunk in response.data!.stream.cast<List<int>>().transform(utf8.decoder)) {
      if (!mounted) return true;
      lineBuffer += chunk;
      final lines = lineBuffer.split('\n');
      lineBuffer = lines.removeLast();

      for (final rawLine in lines) {
        final line = rawLine.trimRight();
        if (line.isEmpty) continue;
        if (line.startsWith('event:')) {
          currentEvent = line.substring(6).trim();
          continue;
        }
        if (!line.startsWith('data:')) continue;
        final dataStr = line.substring(5).trim();
        if (dataStr.isEmpty) continue;

        final parsed = jsonDecode(dataStr);
        if (parsed is! Map) continue;
        final payload = Map<String, dynamic>.from(parsed);

        if (currentEvent == 'delta') {
          final delta = payload['text']?.toString() ?? '';
          if (delta.isEmpty) continue;
          accumulated += delta;
          setState(() {
            _isAgentTyping = false;
            if (streamingMsgIndex == null) {
              _messages.add({
                'sender': 'agent',
                'name': 'Trợ Lý AI Sen Hồng',
                'text': accumulated,
                'time': timeStr,
                'feedback': null,
              });
              streamingMsgIndex = _messages.length - 1;
            } else {
              _messages[streamingMsgIndex!]['text'] = accumulated;
            }
          });
          _scrollToBottom();
        } else if (currentEvent == 'done') {
          doneReceived = true;
          _applyCompletedChatPayload(payload, timeStr, replaceIndex: streamingMsgIndex);
        } else if (currentEvent == 'error') {
          return false;
        }
      }
    }
    return doneReceived || streamingMsgIndex != null;
  }

  void _applyCompletedChatPayload(
    Map<String, dynamic> data,
    String timeStr, {
    int? replaceIndex,
  }) {
    final interactionId = data['interaction_id']?.toString();
    final answer = data['answer']?.toString() ?? 'Dạ em đã nhận được yêu cầu của quý khách.';
    final rawSources = data['sources'];
    final sources = rawSources is List ? rawSources.map((e) => e.toString()).toList() : <String>[];
    final rawQuick = data['quick_replies'];
    final newQuickReplies = rawQuick is List ? rawQuick.map((e) => e.toString()).toList() : <String>[];
    final rawAction = data['suggested_action'];
    final Map<String, dynamic>? suggestedAction =
        rawAction is Map ? Map<String, dynamic>.from(rawAction) : null;
    final rawCards = data['ui_cards'];
    final uiCards = rawCards is List
        ? rawCards.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];

    final entry = <String, dynamic>{
      'sender': 'agent',
      'name': 'Trợ Lý AI Sen Hồng',
      'text': answer,
      'time': timeStr,
      'interaction_id': interactionId,
      'feedback': null,
      'sources': sources,
      'action': suggestedAction,
      'ui_cards': uiCards,
    };

    setState(() {
      _isAgentTyping = false;
      if (replaceIndex != null && replaceIndex >= 0 && replaceIndex < _messages.length) {
        _messages[replaceIndex] = entry;
      } else {
        _messages.add(entry);
      }
      if (newQuickReplies.isNotEmpty) {
        _quickReplies = newQuickReplies;
      }
    });
    _persistCurrentSession();
  }

  void _handleInChatTransferCompleted(
    Map<String, dynamic> originalCard,
    Map<String, dynamic> receiptCard,
  ) {
    final now = DateTime.now();
    final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    setState(() {
      originalCard['_executed'] = true;
      _messages.add({
        'sender': 'agent',
        'name': 'Trợ Lý AI Sen Hồng',
        'text':
            'Dạ giao dịch chuyển **${receiptCard['fmt_amount']}** tới **${receiptCard['recipient_name']}** đã hoàn tất thành công! Dưới đây là biên lai chi tiết của Quý khách ạ.',
        'time': timeStr,
        'feedback': null,
        'sources': ['Hệ thống Chuyển tiền Sen Hồng'],
        'ui_cards': [receiptCard],
        'action': <String, dynamic>{
          'type': 'NAVIGATE',
          'label': 'Xem lịch sử giao dịch',
          'route': '/history',
        },
      });
    });
    _persistCurrentSession();
    _scrollToBottom();
  }

  Future<void> _sendChatFeedback(Map<String, dynamic> msg, int value) async {
    HapticFeedback.selectionClick();
    setState(() {
      msg['feedback'] = value;
    });
    _persistCurrentSession();
    final interactionId = msg['interaction_id']?.toString();
    if (interactionId == null || interactionId.isEmpty) return;
    try {
      await DioClient.instance.dio.post(
        ApiConstants.chatFeedback,
        data: {
          'interaction_id': interactionId,
          'feedback': value,
        },
      );
    } catch (_) {
      // Bỏ qua lỗi mạng nhẹ khi gửi feedback ngầm
    }
  }

  void _handleChatFallback(String timeStr) {
    setState(() {
      _isAgentTyping = false;
      _messages.add({
        'sender': 'agent',
        'name': 'Trợ Lý AI Sen Hồng',
        'text':
            'Dạ hệ thống AI đang cập nhật dữ liệu trực tuyến. Quý khách có thể xem thông tin biểu phí và lãi suất trong Trung tâm Trợ giúp, hoặc liên hệ Tổng đài CSKH Sen Hồng 1900-SENHONG (1900 736 466) để được hỗ trợ tức thì 24/7 ạ!',
        'time': timeStr,
        'action': <String, dynamic>{
          'type': 'NAVIGATE',
          'label': 'Trung tâm trợ giúp',
          'route': '/support/help-center',
        },
      });
    });
    _persistCurrentSession();
  }

  void _showHotlineDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surfaceLight,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final tokens = SenThemeTokens.of(ctx);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: tokens.buttonSecondaryBg,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.support_agent_rounded,
                          color: tokens.brandPrimary, size: 22),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Tổng Đài CSKH 24/7',
                              style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimaryLight)),
                          Text('Ngân hàng Số Sen Hồng • Phục vụ toàn quốc',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondaryLight)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.borderLight, width: 0.8),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Hotline CSKH (Miễn cước):',
                              style: TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondaryLight)),
                          Text('1900 736 466',
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: tokens.brandPrimaryText)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Khóa thẻ / Sự cố khẩn cấp:',
                              style: TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondaryLight)),
                          Text('(028) 3822 6688',
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimaryLight)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      Clipboard.setData(
                          const ClipboardData(text: '1900736466'));
                      HapticFeedback.mediumImpact();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Row(
                            children: [
                              Icon(Icons.phone_in_talk,
                                  color: Colors.white, size: 18),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text('Đã sao chép Hotline: 1900 736 466'),
                              ),
                            ],
                          ),
                          backgroundColor: tokens.brandPrimaryDark,
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text('Sao chép Hotline 1900 736 466',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: tokens.resolvedElevatedBg,
                      foregroundColor: tokens.resolvedElevatedFg,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showResetConfirmDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.refresh_rounded,
                color: SenThemeTokens.of(ctx).brandPrimary, size: 22),
            const SizedBox(width: 8),
            const Expanded(
              child: Text('Làm mới cuộc trò chuyện',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimaryLight)),
            ),
          ],
        ),
        content: const Text(
          'Quý khách có chắc chắn muốn làm mới và bắt đầu một phiên hỗ trợ mới cùng Trợ lý AI Sen Hồng không?',
          style: TextStyle(
              fontSize: 13, color: AppColors.textSecondaryLight, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy',
                style: TextStyle(color: AppColors.textSecondaryLight)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _resetConversationState();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: SenThemeTokens.of(ctx).resolvedElevatedBg,
              foregroundColor: SenThemeTokens.of(ctx).resolvedElevatedFg,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _resetConversationState() {
    _liveWsSub?.cancel();
    _livePollTimer?.cancel();
    setState(() {
      _isLiveAgentMode = false;
      _isConnectingLiveAgent = false;
      _liveTicketId = null;
      _seenLiveMsgIds.clear();
      _isAgentTyping = false;
      _sessionId = ChatHistoryStore.newSessionId();
      _messages
        ..clear()
        ..addAll(ChatHistoryStore.defaultWelcomeMessages());
      _quickReplies = ChatHistoryStore.defaultQuickReplies();
    });
    HapticFeedback.mediumImpact();
  }

  void _startNewConversation() {
    if (_isLiveAgentMode) {
      _showResetConfirmDialog(context);
      return;
    }
    _persistCurrentSession();
    _resetConversationState();
  }

  Future<void> _openChatHistorySheet(BuildContext context) async {
    _persistCurrentSession();
    final selection = await ChatHistorySheet.show(
      context,
      currentSessionId: _sessionId,
      store: _historyStore,
    );
    if (selection == null || !mounted) return;
    _liveWsSub?.cancel();
    _livePollTimer?.cancel();
    setState(() {
      _isLiveAgentMode = false;
      _isConnectingLiveAgent = false;
      _liveTicketId = null;
      _seenLiveMsgIds.clear();
      _isAgentTyping = false;
      _sessionId = selection.sessionId;
      _messages
        ..clear()
        ..addAll(selection.messages);
      _quickReplies = selection.quickReplies.isNotEmpty
          ? selection.quickReplies
          : ChatHistoryStore.defaultQuickReplies();
    });
    _scrollToBottom();
  }

  void _showChatOptionsSheet(BuildContext context) {
    HapticFeedback.selectionClick();
    showCupertinoModalPopup<void>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('Tùy chọn hỗ trợ Sen Hồng AI'),
        actions: [
          CupertinoActionSheetAction(
            key: const Key('chat_history_menu_action'),
            onPressed: () {
              Navigator.pop(ctx);
              _openChatHistorySheet(context);
            },
            child: const Text('Lịch sử trò chuyện'),
          ),
          CupertinoActionSheetAction(
            key: const Key('new_chat_menu_action'),
            onPressed: () {
              Navigator.pop(ctx);
              _startNewConversation();
            },
            child: const Text('Cuộc trò chuyện mới'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              _showHotlineDialog(context);
            },
            child: const Text('Gọi Tổng đài CSKH 1900 736 466'),
          ),
          if (!_isLiveAgentMode)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.pop(ctx);
                _connectToLiveAgent();
              },
              child: const Text('Kết nối Chuyên viên CSKH trực tuyến'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Đóng'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    return Scaffold(
      backgroundColor: _bgDark,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: ColoredBox(
          color: _bgDark,
          child: Stack(
            children: [
              // Ánh sáng đỏ crimson rực nhẹ từ góc phải dưới như ảnh mẫu
              const Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _CrimsonChatGlowBackdropPainter(),
                    ),
                  ),
                ),
              ),
              SafeArea(
                bottom: false,
                child: Stack(
                  children: [
                    Column(
                      children: [
                        // Top Floating Pill Header: [ <- ]  [ (sparkle) Trợ Lý AI Sen Hồng ]  [ ... ]
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                          child: Row(
                            children: [
                              _CircleDarkIconButton(
                                icon: LucideIcons.arrowLeft,
                                tooltip: 'Quay lại',
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  safePopOrGo(context);
                                },
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Center(
                                  child: Container(
                                    padding: const EdgeInsets.fromLTRB(
                                        5, 5, 14, 5),
                                    decoration: BoxDecoration(
                                      color: _surfaceGlassDark,
                                      borderRadius: BorderRadius.circular(24),
                                      border: Border.all(
                                        color: Colors.white
                                            .withValues(alpha: 0.12),
                                        width: 0.8,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const _AiGlowingOrbAvatar(size: 32),
                                        const SizedBox(width: 9),
                                        Flexible(
                                          child: Text(
                                            _isLiveAgentMode
                                                ? 'CSKH Trực Tuyến'
                                                : 'Trợ Lý AI Sen Hồng',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: -0.1,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              _CircleDarkIconButton(
                                icon: LucideIcons.ellipsisVertical,
                                tooltip: 'Tùy chọn',
                                onTap: () => _showChatOptionsSheet(context),
                              ),
                            ],
                          ),
                        ),

                        if (_showAssistantNotice)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xCC141418),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.10),
                                  width: 0.8,
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(LucideIcons.info,
                                      size: 15, color: _crimsonSoftText),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _isLiveAgentMode
                                          ? 'Đang kết nối 2 chiều với Chuyên viên CSKH (Realtime).'
                                          : 'Kênh Trợ Lý AI Sen Hồng. Bấm "Gặp CSKH" để chat trực tiếp thời gian thực.',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color:
                                            Colors.white.withValues(alpha: 0.80),
                                      ),
                                    ),
                                  ),
                                  if (!_isLiveAgentMode) ...[
                                    const SizedBox(width: 6),
                                    TextButton(
                                      onPressed: _isConnectingLiveAgent
                                          ? null
                                          : _connectToLiveAgent,
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 4),
                                        minimumSize: const Size(44, 32),
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        backgroundColor: const Color(0x33EF1A1A),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          side: BorderSide(
                                            color: _crimsonGlow
                                                .withValues(alpha: 0.45),
                                            width: 0.7,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        _isConnectingLiveAgent
                                            ? 'Đang nối...'
                                            : 'Gặp CSKH',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(width: 6),
                                  GestureDetector(
                                    key: const Key(
                                        'dismiss_assistant_notice_button'),
                                    onTap: () {
                                      HapticFeedback.lightImpact();
                                      setState(() {
                                        _showAssistantNotice = false;
                                      });
                                    },
                                    behavior: HitTestBehavior.opaque,
                                    child: Container(
                                      padding: const EdgeInsets.all(5),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color:
                                            Colors.white.withValues(alpha: 0.08),
                                      ),
                                      child: const Icon(
                                        LucideIcons.x,
                                        size: 13,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                        Expanded(
                          child: ListView.builder(
                            controller: _scrollCtrl,
                            physics: const BouncingScrollPhysics(
                              parent: AlwaysScrollableScrollPhysics(),
                            ),
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: EdgeInsets.fromLTRB(
                              16,
                              10,
                              16,
                              138 + MediaQuery.paddingOf(context).bottom,
                            ),
                            itemCount:
                                _messages.length + (_isAgentTyping ? 1 : 0),
                            itemBuilder: (context, idx) {
                              if (idx == _messages.length) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const _AiGlowingOrbAvatar(size: 32),
                                      const SizedBox(width: 10),
                                      Flexible(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 14, vertical: 11),
                                          decoration: BoxDecoration(
                                            color: _surfaceGlassDark,
                                            borderRadius:
                                                BorderRadius.circular(18),
                                            border: Border.all(
                                              color: Colors.white
                                                  .withValues(alpha: 0.10),
                                              width: 0.8,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                'Trợ lý AI đang suy nghĩ...',
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  color: Colors.white
                                                      .withValues(alpha: 0.82),
                                                  fontStyle: FontStyle.italic,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              const SizedBox(
                                                width: 13,
                                                height: 13,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: _crimsonSoftText,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }

                              final msg = _messages[idx];
                              final isUser = msg['sender'] == 'user';
                              final messageText = msg['text']?.toString() ?? '';

                              final bubbleWidget = GestureDetector(
                                onLongPress: () {
                                  if (messageText.isNotEmpty) {
                                    Clipboard.setData(
                                        ClipboardData(text: messageText));
                                    HapticFeedback.mediumImpact();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: const Row(
                                          children: [
                                            Icon(Icons.check_circle_outline,
                                                color: Colors.white, size: 18),
                                            SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                  'Đã sao chép nội dung tin nhắn'),
                                            ),
                                          ],
                                        ),
                                        behavior: SnackBarBehavior.floating,
                                        backgroundColor:
                                            const Color(0xFF1F1F24),
                                        duration: const Duration(seconds: 2),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(10)),
                                      ),
                                    );
                                  }
                                },
                                child: Container(
                                  constraints: BoxConstraints(
                                    maxWidth:
                                        MediaQuery.sizeOf(context).width *
                                            (isUser ? 0.78 : 0.78),
                                  ),
                                  padding: const EdgeInsets.fromLTRB(
                                      15, 13, 15, 11),
                                  decoration: BoxDecoration(
                                    gradient: isUser
                                        ? const LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [
                                              Color(0xD91D1619),
                                              Color(0xE03A141A),
                                            ],
                                          )
                                        : null,
                                    color: isUser ? null : _surfaceGlassDark,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.10),
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _buildMessageContent(
                                          messageText, isUser, tokens),
                                      if (!isUser &&
                                          msg['ui_cards'] is List &&
                                          (msg['ui_cards'] as List)
                                              .isNotEmpty) ...[
                                        const SizedBox(height: 10),
                                        ChatUiCardsList(
                                          cards: (msg['ui_cards'] as List)
                                              .whereType<Map>()
                                              .map((e) =>
                                                  Map<String, dynamic>.from(e))
                                              .toList(),
                                          tokens: tokens,
                                          darkSurface: true,
                                          onTransferSuccess:
                                              _handleInChatTransferCompleted,
                                        ),
                                      ],
                                      if (!isUser && msg['action'] != null) ...[
                                        const SizedBox(height: 10),
                                        GestureDetector(
                                          onTap: () {
                                            HapticFeedback.mediumImpact();
                                            final route = msg['action']
                                                    ['route']
                                                ?.toString();
                                            if (route != null &&
                                                route.isNotEmpty) {
                                              try {
                                                context.push(route);
                                              } catch (_) {
                                                try {
                                                  context.push('/more');
                                                } catch (_) {}
                                              }
                                            }
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 12, vertical: 8),
                                            decoration: BoxDecoration(
                                              color: const Color(0x2CEF1A1A),
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              border: Border.all(
                                                color: _crimsonGlow
                                                    .withValues(alpha: 0.45),
                                                width: 0.8,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  LucideIcons.arrowUpRight,
                                                  size: 15,
                                                  color: _crimsonSoftText,
                                                ),
                                                const SizedBox(width: 6),
                                                Flexible(
                                                  child: Text(
                                                    msg['action']['label']
                                                            ?.toString() ??
                                                        'Xem chi tiết',
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 8),
                                      Row(
                                        mainAxisAlignment: isUser
                                            ? MainAxisAlignment.end
                                            : MainAxisAlignment.spaceBetween,
                                        children: [
                                          if (!isUser &&
                                              msg['sender'] == 'agent')
                                            Flexible(
                                              child: Wrap(
                                                spacing: 6,
                                                runSpacing: 6,
                                                children: [
                                                  _DarkFeedbackChip(
                                                    icon: LucideIcons.thumbsUp,
                                                    label: 'Hữu ích',
                                                    active:
                                                        msg['feedback'] == 1,
                                                    activeColor:
                                                        const Color(0xFF6EE7B7),
                                                    onTap: () =>
                                                        _sendChatFeedback(
                                                            msg, 1),
                                                  ),
                                                  _DarkFeedbackChip(
                                                    icon:
                                                        LucideIcons.thumbsDown,
                                                    label: 'Chưa đạt',
                                                    active:
                                                        msg['feedback'] == -1,
                                                    activeColor:
                                                        _crimsonSoftText,
                                                    onTap: () =>
                                                        _sendChatFeedback(
                                                            msg, -1),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          if (!isUser &&
                                              msg['sender'] == 'agent')
                                            const SizedBox(width: 8),
                                          Text(
                                            msg['time']?.toString() ?? '',
                                            style: TextStyle(
                                              color: Colors.white
                                                  .withValues(alpha: 0.62),
                                              fontSize: 10.5,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );

                              if (isUser) {
                                return Align(
                                  alignment: Alignment.centerRight,
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 14),
                                    child: bubbleWidget,
                                  ),
                                );
                              }

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const _AiGlowingOrbAvatar(size: 32),
                                    const SizedBox(width: 10),
                                    Flexible(child: bubbleWidget),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),

                    // Dải gợi ý nhanh + Thanh nhập viên thuốc nổi ở đáy
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 6),
                            child: Row(
                              children: _quickReplies.map((qr) {
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: Material(
                                    color: const Color(0xD915151A),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                      side: BorderSide(
                                        color: Colors.white
                                            .withValues(alpha: 0.14),
                                        width: 0.8,
                                      ),
                                    ),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(18),
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        _sendMessage(qr);
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 8),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              LucideIcons.sparkles,
                                              size: 13,
                                              color: _crimsonSoftText,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              qr,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              16,
                              4,
                              16,
                              12 + MediaQuery.paddingOf(context).bottom,
                            ),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: const Color(0xD9121216),
                                borderRadius: BorderRadius.circular(30),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  width: 0.9,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.35),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                                child: Material(
                                  type: MaterialType.transparency,
                                  borderRadius: BorderRadius.circular(30),
                                  clipBehavior: Clip.antiAlias,
                                  child: Container(
                                    constraints: const BoxConstraints(
                                        minHeight: 54, maxHeight: 120),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 5),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          borderRadius:
                                              BorderRadius.circular(20),
                                          onTap: () {
                                            HapticFeedback.lightImpact();
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                    'Đã chọn tệp đính kèm hóa đơn/biên lai'),
                                                duration: Duration(seconds: 1),
                                              ),
                                            );
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.all(8.0),
                                            child: Icon(
                                              LucideIcons.paperclip,
                                              size: 18,
                                              color: Colors.white
                                                  .withValues(alpha: 0.72),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 4),
                                        child: TextField(
                                          controller: _msgCtrl,
                                          maxLines: 4,
                                          minLines: 1,
                                          keyboardType: TextInputType.multiline,
                                          textInputAction:
                                              TextInputAction.newline,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            color: Colors.white,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          decoration: InputDecoration(
                                            filled: false,
                                            fillColor: Colors.transparent,
                                            isDense: true,
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                    horizontal: 6, vertical: 8),
                                            hintText: 'Hỏi bất cứ điều gì...',
                                            hintStyle: TextStyle(
                                              fontSize: 14,
                                              color: Colors.white
                                                  .withValues(alpha: 0.58),
                                            ),
                                            border: InputBorder.none,
                                            enabledBorder: InputBorder.none,
                                            focusedBorder: InputBorder.none,
                                            disabledBorder: InputBorder.none,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.only(
                                          bottom: 2, right: 2),
                                      child: GestureDetector(
                                        onTap: () {
                                          if (!_isAgentTyping) {
                                            HapticFeedback.mediumImpact();
                                            _sendMessage(_msgCtrl.text);
                                          }
                                        },
                                        child: Container(
                                          width: 42,
                                          height: 42,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: const Color(0xFF0A0A0D),
                                            border: Border.all(
                                              color: Colors.white
                                                  .withValues(alpha: 0.18),
                                              width: 0.9,
                                            ),
                                          ),
                                          child: _isAgentTyping
                                              ? const SizedBox(
                                                  width: 16,
                                                  height: 16,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    color: Colors.white,
                                                  ),
                                                )
                                              : const Icon(
                                                  LucideIcons.arrowRight,
                                                  size: 18,
                                                  color: Colors.white,
                                                ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessageContent(
      String text, bool isUser, SenThemeTokens tokens) {
    const baseColor = Colors.white;
    final lines = text.split('\n');
    final spans = <InlineSpan>[];

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.isEmpty) {
        if (i < lines.length - 1) {
          spans.add(const TextSpan(text: '\n'));
        }
        continue;
      }

      final inlineSpans =
          _parseInlineMarkdown(line, baseColor, isUser, tokens);
      spans.addAll(inlineSpans);

      if (i < lines.length - 1) {
        spans.add(const TextSpan(text: '\n'));
      }
    }

    return Text.rich(
      TextSpan(children: spans),
      style: const TextStyle(
        color: baseColor,
        fontSize: 14,
        height: 1.45,
      ),
    );
  }

  List<InlineSpan> _parseInlineMarkdown(
      String line, Color baseColor, bool isUser, SenThemeTokens tokens) {
    final spans = <InlineSpan>[];
    final regex = RegExp(r'(\*\*[^*]+\*\*|`[^`]+`|\*[^*]+\*)');
    int lastMatchEnd = 0;

    for (final match in regex.allMatches(line)) {
      if (match.start > lastMatchEnd) {
        _appendTextWithEmojiIcons(
          spans,
          line.substring(lastMatchEnd, match.start),
          TextStyle(color: baseColor),
          isUser: isUser,
        );
      }

      final matchedText = match.group(0)!;
      if (matchedText.startsWith('**') && matchedText.endsWith('**')) {
        final inner = matchedText.substring(2, matchedText.length - 2);
        final isFinancialHighlight = inner.contains('VNĐ') ||
            inner.contains('đ') ||
            inner.contains('%') ||
            inner.contains('triệu') ||
            inner.contains('tỷ') ||
            inner.contains('đồng') ||
            inner.toLowerCase().contains('miễn phí') ||
            inner.toLowerCase().contains('bước') ||
            inner.toLowerCase().contains('mã') ||
            inner.toUpperCase().contains('SEN') ||
            inner.toUpperCase().contains('VOUCHER') ||
            RegExp(r'\d').hasMatch(inner);
        _appendTextWithEmojiIcons(
          spans,
          inner,
          TextStyle(
            color: isUser
                ? Colors.white
                : (isFinancialHighlight ? _crimsonSoftText : Colors.white),
            fontWeight: FontWeight.bold,
          ),
          isUser: isUser,
        );
      } else if (matchedText.startsWith('`') && matchedText.endsWith('`')) {
        final inner = matchedText.substring(1, matchedText.length - 1);
        spans.add(WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              inner,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: _crimsonSoftText,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ));
      } else if (matchedText.startsWith('*') && matchedText.endsWith('*')) {
        final inner = matchedText.substring(1, matchedText.length - 1);
        _appendTextWithEmojiIcons(
          spans,
          inner,
          TextStyle(
            color: Colors.white.withValues(alpha: 0.82),
            fontStyle: FontStyle.italic,
          ),
          isUser: isUser,
        );
      }
      lastMatchEnd = match.end;
    }

    if (lastMatchEnd < line.length) {
      _appendTextWithEmojiIcons(
        spans,
        line.substring(lastMatchEnd),
        TextStyle(color: baseColor),
        isUser: isUser,
      );
    }

    return spans;
  }

  /// Thay thế mọi emoji thô trong thẻ phản hồi AI bằng icon Lucide chuẩn ứng dụng.
  void _appendTextWithEmojiIcons(
    List<InlineSpan> spans,
    String segment,
    TextStyle style, {
    required bool isUser,
  }) {
    if (isUser || segment.isEmpty) {
      spans.add(TextSpan(text: segment, style: style));
      return;
    }

    int lastEnd = 0;
    for (final match in ChatIconMapper.emojiPattern.allMatches(segment)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(
          text: segment.substring(lastEnd, match.start),
          style: style,
        ));
      }
      final emoji = match.group(0)!;
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: ChatIconMapper.buildInlineBadge(emoji),
      ));
      lastEnd = match.end;
    }

    if (lastEnd < segment.length) {
      spans.add(TextSpan(
        text: segment.substring(lastEnd),
        style: style,
      ));
    }
  }
}

class _CircleDarkIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _CircleDarkIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: const Color(0xCC141418),
        shape: CircleBorder(
          side: BorderSide(
            color: Colors.white.withValues(alpha: 0.12),
            width: 0.8,
          ),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, size: 20, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

class _AiGlowingOrbAvatar extends StatelessWidget {
  final double size;

  const _AiGlowingOrbAvatar({this.size = 32});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(
          center: Alignment(-0.25, -0.25),
          radius: 0.9,
          colors: [
            Color(0xFFEF4444),
            Color(0xFF991B1B),
            Color(0xFF28080A),
          ],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.16),
          width: 0.7,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFEF1A1A).withValues(alpha: 0.45),
            blurRadius: 12,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Center(
        child: Icon(
          LucideIcons.sparkles,
          size: size * 0.48,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _DarkFeedbackChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final Color activeColor;
  final VoidCallback onTap;

  const _DarkFeedbackChip({
    required this.icon,
    required this.label,
    required this.active,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: active
              ? activeColor.withValues(alpha: 0.16)
              : Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: active
                ? activeColor.withValues(alpha: 0.55)
                : Colors.white.withValues(alpha: 0.10),
            width: 0.6,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color:
                  active ? activeColor : Colors.white.withValues(alpha: 0.72),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                color:
                    active ? activeColor : Colors.white.withValues(alpha: 0.78),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CrimsonChatGlowBackdropPainter extends CustomPainter {
  const _CrimsonChatGlowBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final primaryGlow = Paint()
      ..shader = const RadialGradient(
        center: Alignment(0.95, 0.88),
        radius: 1.05,
        colors: [
          Color(0xD9E11D1D),
          Color(0x887F1D1D),
          Color(0x00070709),
        ],
        stops: [0.0, 0.45, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, primaryGlow);

    final subtleTopGlow = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.2, -0.85),
        radius: 0.75,
        colors: [
          Color(0x28991B1B),
          Color(0x00070709),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, subtleTopGlow);
  }

  @override
  bool shouldRepaint(covariant _CrimsonChatGlowBackdropPainter oldDelegate) =>
      false;
}
