import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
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
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/data/datasources/remote/support_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/widgets/app_bar_seam_fade.dart';
import 'package:sen_hong_bank/presentation/widgets/chat_ui_cards.dart';
import 'package:sen_hong_bank/presentation/widgets/chatbot_lottie_avatar.dart';
import '../../widgets/glass_back_button.dart';
import '../../widgets/theme_mesh_background.dart';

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

  // Thông số quang học đồng bộ 100% với GlassTabBar.bottom ở MainTabsScreen
  // (Apple Glass.clear: giữ nguyên khúc xạ paraxial + viền Fresnel/rim của ios26Light).
  static final LiquidGlassSettings _composerGlassSettings =
      LiquidGlassSettings.ios26Light.copyWith(
    bodyMode: GlassBodyMode.clear,
    frost: 0,
    frostOpacity: 0,
    glassColor: const Color(0x4DFBFBFF),
  );

  @override
  void dispose() {
    _liveWsSub?.cancel();
    _livePollTimer?.cancel();
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  final List<Map<String, dynamic>> _messages = [
    {
      'sender': 'agent',
      'name': 'Trợ Lý AI Sen Hồng',
      'text':
          'Xin chào quý khách! Em là Trợ lý AI Tài chính Thông minh 24/7 của Ngân hàng Số Sen Hồng. Em có thể giải đáp ngay mọi thông tin về biểu phí, lãi suất tiết kiệm, hạn mức giao dịch hay quản lý thẻ Visa ạ!',
      'time': 'Vừa xong',
    },
  ];

  List<String> _quickReplies = [
    'Tổng quan tài chính của tôi',
    'Kiểm tra số dư ví',
    'Thẻ Visa của tôi',
    'Sổ tiết kiệm của tôi',
    'Khoản vay của tôi',
    'Thông tin eKYC của tôi',
    'Biểu phí chuyển tiền Napas 247',
    'Lãi suất tiết kiệm online',
    'Quy định sinh trắc học QĐ 2345',
    'Cách mở thẻ Visa miễn phí',
  ];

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
        'session_id': 'mobile-${widget.originScreen ?? "support"}',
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
    _scrollToBottom();
  }

  Future<void> _sendChatFeedback(Map<String, dynamic> msg, int value) async {
    HapticFeedback.selectionClick();
    setState(() {
      msg['feedback'] = value;
    });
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
              setState(() {
                _messages.clear();
                _messages.add({
                  'sender': 'agent',
                  'name': 'Trợ Lý AI Sen Hồng',
                  'text':
                      'Xin chào quý khách! Em là Trợ lý AI Tài chính Thông minh 24/7 của Ngân hàng Số Sen Hồng. Em có thể giải đáp ngay mọi thông tin về biểu phí, lãi suất tiết kiệm, hạn mức giao dịch hay quản lý thẻ Visa ạ!',
                  'time': 'Vừa xong',
                });
                _quickReplies = [
                  'Tổng quan tài chính của tôi',
                  'Kiểm tra số dư ví',
                  'Thẻ Visa của tôi',
                  'Sổ tiết kiệm của tôi',
                  'Khoản vay của tôi',
                  'Thông tin eKYC của tôi',
                  'Biểu phí chuyển tiền Napas 247',
                  'Lãi suất tiết kiệm online',
                  'Quy định sinh trắc học QĐ 2345',
                  'Cách mở thẻ Visa miễn phí',
                ];
              });
              HapticFeedback.mediumImpact();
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

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    return GlassPage(
      transitionCornerRadius:
          defaultTargetPlatform == TargetPlatform.iOS ? null : 0.0,
      background: const ThemeMeshBackground(),
      statusBarStyle: GlassStatusBarStyle.dark,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          leading: const GlassBackButton(),
          elevation: 0,
          scrolledUnderElevation: 0,
          backgroundColor: Colors.transparent,
          flexibleSpace: const AppBarSeamFade(),
          systemOverlayStyle: SystemUiOverlayStyle.dark,
          iconTheme: const IconThemeData(color: AppColors.textPrimaryLight),
          title: Row(
            children: [
              Stack(
                children: [
                  const SizedBox(
                    width: 50,
                    height: 50,
                    child: ChatbotLottieAvatar(
                      size: 50,
                      fit: BoxFit.contain,
                    ),
                  ),
                  Positioned(
                    bottom: 2,
                    right: 2,
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: AppColors.emeraldGreen,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('CSKH Sen Hồng',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimaryLight)),
                    Text(
                      'Trực tuyến 24/7 • Phản hồi tức thì',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 11,
                          color: AppColors.successTextLight,
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Center(
                child: GlassBackdropGroup(
                  child: GlassButtonGroup.icons(
                    quality: GlassQuality.premium,
                    useOwnLayer: true,
                    settings: _composerGlassSettings,
                    borderRadius: 22.0,
                    iconSize: 19.0,
                    itemPadding: const EdgeInsets.symmetric(
                        horizontal: 11, vertical: 11),
                    items: [
                      GlassButtonGroupItem(
                        icon: Icon(
                          LucideIcons.phoneCall,
                          color: tokens.brandPrimaryText,
                        ),
                        label: 'Gọi Tổng đài CSKH 1900-SENHONG',
                        onTap: () {
                          HapticFeedback.lightImpact();
                          _showHotlineDialog(context);
                        },
                      ),
                      GlassButtonGroupItem(
                        icon: const Icon(
                          LucideIcons.rotateCcw,
                          color: AppColors.textSecondaryLight,
                        ),
                        label: 'Làm mới cuộc trò chuyện',
                        onTap: () {
                          HapticFeedback.lightImpact();
                          _showResetConfirmDialog(context);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              Column(
                children: [
                  if (_showAssistantNotice)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.85),
                        border: const Border(
                          bottom: BorderSide(
                            color: AppColors.borderLight,
                            width: 0.8,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(LucideIcons.info,
                              size: 15, color: tokens.brandPrimary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _isLiveAgentMode
                                  ? 'Đang kết nối 2 chiều với Chuyên viên CSKH (Elixir Phoenix Realtime).'
                                  : 'Kênh Trợ Lý AI Sen Hồng. Bấm "Gặp CSKH" để chat trực tiếp thời gian thực.',
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondaryLight),
                            ),
                          ),
                          if (!_isLiveAgentMode) ...[
                            const SizedBox(width: 6),
                            TextButton(
                              onPressed: _isConnectingLiveAgent ? null : _connectToLiveAgent,
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                backgroundColor: tokens.buttonSecondaryBg,
                              ),
                              child: Text(
                                _isConnectingLiveAgent ? 'Đang nối...' : 'Gặp CSKH',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  color: tokens.brandPrimaryText,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(width: 8),
                          GestureDetector(
                            key: const Key('dismiss_assistant_notice_button'),
                            onTap: () {
                              HapticFeedback.lightImpact();
                              setState(() {
                                _showAssistantNotice = false;
                              });
                            },
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.black.withValues(alpha: 0.05),
                              ),
                              child: const Icon(
                                LucideIcons.x,
                                size: 13,
                                color: AppColors.textSecondaryLight,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: ListView.builder(
                      controller: _scrollCtrl,
                      physics: const AlwaysScrollableScrollPhysics(),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      // Chừa khoảng đệm đáy 136dp + bottom inset để tin nhắn cuối cuộn thoáng trên
                      // dải gợi ý & thanh nhập Liquid Glass nổi, đồng thời nội dung
                      // khi cuộn đi qua phía sau thanh nhập được khúc xạ giống Bottom Bar.
                      padding: EdgeInsets.fromLTRB(
                        16,
                        16,
                        16,
                        136 + MediaQuery.paddingOf(context).bottom,
                      ),
                      itemCount: _messages.length + (_isAgentTyping ? 1 : 0),
                      itemBuilder: (context, idx) {
                        if (idx == _messages.length) {
                          return Align(
                            alignment: Alignment.centerLeft,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 10),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.94),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: Colors.black.withValues(alpha: 0.06),
                                    width: 0.8,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.04),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text(
                                      'Trợ lý AI đang suy nghĩ...',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondaryLight,
                                          fontStyle: FontStyle.italic),
                                    ),
                                    const SizedBox(width: 8),
                                    SizedBox(
                                      width: 12,
                                      height: 12,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: tokens.brandPrimary),
                                    ),
                                  ],
                                ),
                              ),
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
                                  backgroundColor: tokens.brandPrimaryDark,
                                  duration: const Duration(seconds: 2),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10)),
                                ),
                              );
                            }
                          },
                          child: Container(
                            constraints: BoxConstraints(
                                maxWidth:
                                    MediaQuery.sizeOf(context).width * 0.85),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(
                              gradient: isUser
                                  ? LinearGradient(
                                      colors: [
                                        tokens.brandPrimaryDark,
                                        tokens.brandPrimary,
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    )
                                  : null,
                              color: isUser
                                  ? null
                                  : Colors.white.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(18),
                              border: isUser
                                  ? null
                                  : Border.all(
                                      color:
                                          Colors.black.withValues(alpha: 0.06),
                                      width: 0.8,
                                    ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black
                                      .withValues(alpha: isUser ? 0.08 : 0.04),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: isUser
                                  ? CrossAxisAlignment.end
                                  : CrossAxisAlignment.start,
                              children: [
                                if (!isUser)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 5),
                                    child: Text(
                                      msg['name']!,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: tokens.brandPrimaryText,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                _buildMessageContent(
                                    msg['text']!, isUser, tokens),
                                if (!isUser &&
                                    msg['ui_cards'] is List &&
                                    (msg['ui_cards'] as List).isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  ChatUiCardsList(
                                    cards: (msg['ui_cards'] as List)
                                        .whereType<Map>()
                                        .map((e) => Map<String, dynamic>.from(e))
                                        .toList(),
                                    tokens: tokens,
                                    onTransferSuccess: _handleInChatTransferCompleted,
                                  ),
                                ],
                                if (!isUser && msg['action'] != null) ...[
                                  const SizedBox(height: 10),
                                  GestureDetector(
                                    onTap: () {
                                      HapticFeedback.mediumImpact();
                                      final route =
                                          msg['action']['route']?.toString();
                                      if (route != null && route.isNotEmpty) {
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
                                        color: tokens.buttonSecondaryBg,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: tokens.buttonOutlinedBorder
                                              .withValues(alpha: 0.35),
                                          width: 0.8,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            LucideIcons.arrowUpRight,
                                            size: 15,
                                            color: tokens.brandPrimaryText,
                                          ),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: Text(
                                              msg['action']['label']
                                                      ?.toString() ??
                                                  'Xem chi tiết',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: tokens.brandPrimaryText,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      msg['time']!,
                                      style: TextStyle(
                                        color: isUser
                                            ? Colors.white.withValues(alpha: 0.88)
                                            : AppColors.textSecondaryLight,
                                        fontSize: 10,
                                      ),
                                    ),
                                    if (!isUser && msg['sender'] == 'agent') ...[
                                      const SizedBox(width: 4),
                                      InkWell(
                                        borderRadius: BorderRadius.circular(14),
                                        onTap: () => _sendChatFeedback(msg, 1),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: msg['feedback'] == 1
                                                ? tokens.brandPrimaryText.withValues(alpha: 0.14)
                                                : Colors.black.withValues(alpha: 0.04),
                                            borderRadius: BorderRadius.circular(14),
                                            border: Border.all(
                                              color: msg['feedback'] == 1
                                                  ? tokens.brandPrimaryText.withValues(alpha: 0.5)
                                                  : Colors.black.withValues(alpha: 0.08),
                                              width: 0.5,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                LucideIcons.thumbsUp,
                                                size: 13,
                                                color: msg['feedback'] == 1
                                                    ? tokens.brandPrimaryText
                                                    : AppColors.textSecondaryLight,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                'Hữu ích',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: msg['feedback'] == 1 ? FontWeight.w600 : FontWeight.w400,
                                                  color: msg['feedback'] == 1
                                                      ? tokens.brandPrimaryText
                                                      : AppColors.textSecondaryLight,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      InkWell(
                                        borderRadius: BorderRadius.circular(14),
                                        onTap: () => _sendChatFeedback(msg, -1),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: msg['feedback'] == -1
                                                ? AppColors.error.withValues(alpha: 0.12)
                                                : Colors.black.withValues(alpha: 0.04),
                                            borderRadius: BorderRadius.circular(14),
                                            border: Border.all(
                                              color: msg['feedback'] == -1
                                                  ? AppColors.error.withValues(alpha: 0.5)
                                                  : Colors.black.withValues(alpha: 0.08),
                                              width: 0.5,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                LucideIcons.thumbsDown,
                                                size: 13,
                                                color: msg['feedback'] == -1
                                                    ? AppColors.error
                                                    : AppColors.textSecondaryLight,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                'Chưa đạt',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: msg['feedback'] == -1 ? FontWeight.w600 : FontWeight.w400,
                                                  color: msg['feedback'] == -1
                                                      ? AppColors.error
                                                      : AppColors.textSecondaryLight,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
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
                              padding: const EdgeInsets.only(bottom: 12),
                              child: bubbleWidget,
                            ),
                          );
                        }

                        return Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: bubbleWidget,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),

              // Cụm gợi ý nhanh + Thanh nhập Liquid Glass nổi ở đáy (khúc xạ giống 100% Bottom Bar)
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
                            child: ActionChip(
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.90),
                              side: const BorderSide(
                                color: AppColors.borderSubtle,
                                width: 0.8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              avatar: Icon(
                                LucideIcons.sparkles,
                                size: 13,
                                color: tokens.brandPrimaryText,
                              ),
                              label: Text(
                                qr,
                                style: const TextStyle(
                                  color: AppColors.textPrimaryLight,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                _sendMessage(qr);
                              },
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
                      child: AdaptiveLiquidGlassLayer(
                        quality: GlassQuality.premium,
                        settings: _composerGlassSettings,
                        child: GlassGlow(
                          clipper: const ShapeBorderClipper(
                            shape: LiquidRoundedRectangle(borderRadius: 28),
                          ),
                          glowColor: const Color(0x1FFFFFFF),
                          child: Stack(
                            children: [
                              // Layer 1: Kính mờ + khúc xạ paraxial + viền Fresnel/rim giống 100% GlassTabBar.bottom
                              Positioned.fill(
                                child: RepaintBoundary(
                                  child: AdaptiveGlass.grouped(
                                    quality: GlassQuality.premium,
                                    shape: const LiquidRoundedRectangle(
                                        borderRadius: 28),
                                    child: const SizedBox.expand(),
                                  ),
                                ),
                              ),
                              // Layer 2: Nội dung nhập liệu nằm tách biệt bên trên, sắc nét 100%
                              Container(
                                constraints: const BoxConstraints(
                                    minHeight: 54, maxHeight: 120),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 4),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    // Attachment / Clip Button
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
                                          child: const Padding(
                                            padding: EdgeInsets.all(8.0),
                                            child: Icon(
                                              LucideIcons.paperclip,
                                              size: 18,
                                              color:
                                                  AppColors.textSecondaryLight,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Stretched Multiline TextField across the glass pill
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
                                            color: AppColors.textPrimaryLight,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          decoration: const InputDecoration(
                                            isDense: true,
                                            contentPadding:
                                                EdgeInsets.symmetric(
                                                    horizontal: 6, vertical: 8),
                                            hintText: 'Nhập tin nhắn hỗ trợ...',
                                            hintStyle: TextStyle(
                                              fontSize: 13.5,
                                              color:
                                                  AppColors.textSecondaryLight,
                                            ),
                                            border: InputBorder.none,
                                            enabledBorder: InputBorder.none,
                                            focusedBorder: InputBorder.none,
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Circular Send Button with Upward Arrow
                                    Padding(
                                      padding: const EdgeInsets.only(
                                          bottom: 3, right: 2),
                                      child: GestureDetector(
                                        onTap: () {
                                          if (!_isAgentTyping) {
                                            HapticFeedback.mediumImpact();
                                            _sendMessage(_msgCtrl.text);
                                          }
                                        },
                                        child: Container(
                                          width: 38,
                                          height: 38,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            gradient: LinearGradient(
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                              colors: [
                                                tokens.brandPrimaryDark,
                                                tokens.brandPrimary,
                                              ],
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: tokens.brandPrimary
                                                    .withValues(alpha: 0.25),
                                                blurRadius: 8,
                                                offset: const Offset(0, 2),
                                              ),
                                            ],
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
                                                  LucideIcons.arrowUp,
                                                  size: 18,
                                                  color: Colors.white,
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
    final baseColor = isUser ? Colors.white : AppColors.textPrimaryLight;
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
      style: TextStyle(
        color: baseColor,
        fontSize: 14,
        height: 1.4,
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
                : (isFinancialHighlight
                    ? tokens.brandPrimaryText
                    : AppColors.textPrimaryLight),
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
              color: isUser
                  ? Colors.white.withValues(alpha: 0.2)
                  : tokens.buttonSecondaryBg,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              inner,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: isUser ? Colors.white : tokens.brandPrimaryText,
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
            color: isUser
                ? Colors.white.withValues(alpha: 0.92)
                : AppColors.textSecondaryLight,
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
