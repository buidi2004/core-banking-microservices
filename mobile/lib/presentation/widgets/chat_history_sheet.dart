import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:sen_hong_bank/data/datasources/chat_history_store.dart';

/// Kết quả trả về khi người dùng chọn một phiên cũ hoặc tạo phiên mới.
class ChatHistorySelection {
  final String sessionId;
  final List<Map<String, dynamic>> messages;
  final List<String> quickReplies;
  final bool isNewSession;

  const ChatHistorySelection({
    required this.sessionId,
    required this.messages,
    required this.quickReplies,
    this.isNewSession = false,
  });
}

/// Bottom sheet hiển thị lịch sử các cuộc trò chuyện với Trợ lý AI Sen Hồng.
class ChatHistorySheet extends StatefulWidget {
  final String currentSessionId;
  final ChatHistoryStore? store;

  const ChatHistorySheet({
    super.key,
    required this.currentSessionId,
    this.store,
  });

  static Future<ChatHistorySelection?> show(
    BuildContext context, {
    required String currentSessionId,
    ChatHistoryStore? store,
  }) {
    return showModalBottomSheet<ChatHistorySelection>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ChatHistorySheet(
        currentSessionId: currentSessionId,
        store: store,
      ),
    );
  }

  @override
  State<ChatHistorySheet> createState() => _ChatHistorySheetState();
}

class _ChatHistorySheetState extends State<ChatHistorySheet> {
  static const Color _sheetBg = Color(0xFF101015);
  static const Color _cardBg = Color(0xFF181820);
  static const Color _crimsonGlow = Color(0xFFEF1A1A);
  static const Color _crimsonSoft = Color(0xFFFCA5A5);

  ChatHistoryStore get _store => widget.store ?? ChatHistoryStore.instance;

  bool _loading = true;
  String? _openingSessionId;
  List<ChatHistorySession> _sessions = [];

  @override
  void initState() {
    super.initState();
    _loadSessions();
  }

  Future<void> _loadSessions() async {
    final sessions = await _store.fetchSessionsMerged();
    if (!mounted) return;
    setState(() {
      _sessions = sessions;
      _loading = false;
    });
  }

  Future<void> _openSession(ChatHistorySession session) async {
    if (_openingSessionId != null) return;
    HapticFeedback.selectionClick();
    setState(() => _openingSessionId = session.sessionId);

    final detail = await _store.loadSessionDetail(session.sessionId);
    if (!mounted) return;

    if (detail == null) {
      setState(() => _openingSessionId = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể tải chi tiết phiên trò chuyện này.'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    Navigator.of(context).pop(
      ChatHistorySelection(
        sessionId: session.sessionId,
        messages: detail.messages,
        quickReplies: detail.quickReplies,
      ),
    );
  }

  Future<void> _deleteSession(ChatHistorySession session) async {
    HapticFeedback.mediumImpact();
    setState(() {
      _sessions.removeWhere((s) => s.sessionId == session.sessionId);
    });
    await _store.deleteSession(session.sessionId);
  }

  void _startNewSession() {
    HapticFeedback.mediumImpact();
    Navigator.of(context).pop(
      ChatHistorySelection(
        sessionId: ChatHistoryStore.newSessionId(),
        messages: ChatHistoryStore.defaultWelcomeMessages(),
        quickReplies: ChatHistoryStore.defaultQuickReplies(),
        isNewSession: true,
      ),
    );
  }

  String _formatSessionTime(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(dt.year, dt.month, dt.day);
    final hhmm =
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

    if (target == today) {
      return 'Hôm nay • $hhmm';
    }
    if (target == today.subtract(const Duration(days: 1))) {
      return 'Hôm qua • $hhmm';
    }
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    return '$dd/$mm • $hhmm';
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.78;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: BoxDecoration(
        color: _sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(
            color: Colors.white.withValues(alpha: 0.14),
            width: 0.8,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.24),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 14, 12),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _crimsonGlow.withValues(alpha: 0.18),
                    border: Border.all(
                      color: _crimsonGlow.withValues(alpha: 0.45),
                      width: 0.8,
                    ),
                  ),
                  child: const Icon(
                    LucideIcons.history,
                    size: 18,
                    color: _crimsonSoft,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Lịch sử trò chuyện',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Xem lại & tiếp tục các phiên tư vấn AI',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.62),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  key: const Key('history_new_chat_button'),
                  onPressed: _startNewSession,
                  style: TextButton.styleFrom(
                    backgroundColor: _crimsonGlow.withValues(alpha: 0.22),
                    foregroundColor: Colors.white,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    minimumSize: const Size(44, 38),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                        color: _crimsonGlow.withValues(alpha: 0.50),
                        width: 0.8,
                      ),
                    ),
                  ),
                  icon: const Icon(LucideIcons.plus, size: 15),
                  label: const Text(
                    'Mới',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            color: Colors.white.withValues(alpha: 0.08),
          ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: _crimsonSoft,
                    ),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Đang tải lịch sử trò chuyện...',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ],
              ),
            )
          else if (_sessions.isEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(24, 36, 24, 32 + bottomInset),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.06),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.10),
                        width: 0.8,
                      ),
                    ),
                    child: Icon(
                      LucideIcons.messageSquare,
                      size: 24,
                      color: Colors.white.withValues(alpha: 0.65),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Chưa có lịch sử trò chuyện',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Các câu hỏi và tư vấn với Trợ lý AI Sen Hồng sẽ được lưu tự động để bạn xem lại bất cứ lúc nào.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.62),
                      fontSize: 12.5,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            )
          else
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottomInset),
                itemCount: _sessions.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final session = _sessions[index];
                  final isActive = session.sessionId == widget.currentSessionId;
                  final isOpening = _openingSessionId == session.sessionId;

                  return Material(
                    color: _cardBg,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: isActive
                            ? _crimsonGlow.withValues(alpha: 0.55)
                            : Colors.white.withValues(alpha: 0.09),
                        width: isActive ? 1.0 : 0.7,
                      ),
                    ),
                    child: InkWell(
                      key: Key('chat_history_item_${session.sessionId}'),
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => _openSession(session),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          session.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      if (isActive) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: _crimsonGlow.withValues(
                                                alpha: 0.22),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            border: Border.all(
                                              color: _crimsonGlow.withValues(
                                                  alpha: 0.45),
                                              width: 0.6,
                                            ),
                                          ),
                                          child: const Text(
                                            'Đang mở',
                                            style: TextStyle(
                                              color: _crimsonSoft,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  if (session.preview.isNotEmpty) ...[
                                    const SizedBox(height: 5),
                                    Text(
                                      session.preview,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color:
                                            Colors.white.withValues(alpha: 0.66),
                                        fontSize: 12.5,
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Text(
                                        _formatSessionTime(session.updatedAt),
                                        style: TextStyle(
                                          color: Colors.white
                                              .withValues(alpha: 0.54),
                                          fontSize: 11,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6),
                                        child: Text(
                                          '•',
                                          style: TextStyle(
                                            color: Colors.white
                                                .withValues(alpha: 0.35),
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '${session.messageCount} lượt',
                                        style: TextStyle(
                                          color: Colors.white
                                              .withValues(alpha: 0.68),
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                      if (session.syncedFromServer) ...[
                                        const SizedBox(width: 8),
                                        Icon(
                                          LucideIcons.cloudCheck,
                                          size: 12.5,
                                          color: const Color(0xFF6EE7B7)
                                              .withValues(alpha: 0.85),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),
                            if (isOpening)
                              const Padding(
                                padding: EdgeInsets.all(12),
                                child: SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: _crimsonSoft,
                                  ),
                                ),
                              )
                            else
                              IconButton(
                                key: Key(
                                    'delete_chat_session_${session.sessionId}'),
                                tooltip: 'Xóa phiên trò chuyện',
                                constraints: const BoxConstraints(
                                  minWidth: 44,
                                  minHeight: 44,
                                ),
                                icon: Icon(
                                  LucideIcons.trash2,
                                  size: 17,
                                  color: Colors.white.withValues(alpha: 0.56),
                                ),
                                onPressed: () => _deleteSession(session),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
