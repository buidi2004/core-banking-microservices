import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sen_hong_bank/core/constants/api_constants.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/network/dio_client.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';

/// Một phiên trò chuyện với Trợ lý AI Sen Hồng (lưu cục bộ + đồng bộ Backend).
class ChatHistorySession {
  final String sessionId;
  final String title;
  final String preview;
  final int messageCount;
  final DateTime updatedAt;
  final bool syncedFromServer;
  final List<Map<String, dynamic>> messages;
  final List<String> quickReplies;

  const ChatHistorySession({
    required this.sessionId,
    required this.title,
    required this.preview,
    required this.messageCount,
    required this.updatedAt,
    this.syncedFromServer = false,
    this.messages = const [],
    this.quickReplies = const [],
  });

  ChatHistorySession copyWith({
    String? title,
    String? preview,
    int? messageCount,
    DateTime? updatedAt,
    bool? syncedFromServer,
    List<Map<String, dynamic>>? messages,
    List<String>? quickReplies,
  }) {
    return ChatHistorySession(
      sessionId: sessionId,
      title: title ?? this.title,
      preview: preview ?? this.preview,
      messageCount: messageCount ?? this.messageCount,
      updatedAt: updatedAt ?? this.updatedAt,
      syncedFromServer: syncedFromServer ?? this.syncedFromServer,
      messages: messages ?? this.messages,
      quickReplies: quickReplies ?? this.quickReplies,
    );
  }

  Map<String, dynamic> toJson() => {
        'session_id': sessionId,
        'title': title,
        'preview': preview,
        'message_count': messageCount,
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'synced_from_server': syncedFromServer,
        'messages': messages,
        'quick_replies': quickReplies,
      };

  factory ChatHistorySession.fromJson(Map<String, dynamic> json) {
    final rawMsgs = json['messages'];
    final parsedMsgs = rawMsgs is List
        ? rawMsgs
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : <Map<String, dynamic>>[];

    final rawQuick = json['quick_replies'];
    final parsedQuick = rawQuick is List
        ? rawQuick.map((e) => e.toString()).toList()
        : <String>[];

    final rawTime = json['updated_at']?.toString();
    final parsedTime =
        (rawTime != null ? DateTime.tryParse(rawTime) : null) ?? DateTime.now();

    return ChatHistorySession(
      sessionId: json['session_id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Cuộc trò chuyện với Trợ lý AI',
      preview: (json['preview'] ?? json['last_message_preview'] ?? '').toString(),
      messageCount: (json['message_count'] as num?)?.toInt() ?? 0,
      updatedAt: parsedTime.toLocal(),
      syncedFromServer: json['synced_from_server'] == true,
      messages: parsedMsgs,
      quickReplies: parsedQuick,
    );
  }
}

/// Quản lý lưu trữ lịch sử trò chuyện AI (Hybrid: SharedPreferences + Backend API).
class ChatHistoryStore {
  ChatHistoryStore._internal({
    Dio? dio,
    Future<String?> Function()? userIdProvider,
    Future<String?> Function()? tokenProvider,
  })  : _dioOverride = dio,
        _userIdProvider = userIdProvider,
        _tokenProvider = tokenProvider;

  factory ChatHistoryStore.forTesting({
    Dio? dio,
    Future<String?> Function()? userIdProvider,
    Future<String?> Function()? tokenProvider,
  }) {
    return ChatHistoryStore._internal(
      dio: dio,
      userIdProvider: userIdProvider,
      tokenProvider: tokenProvider,
    );
  }

  static final ChatHistoryStore instance = ChatHistoryStore._internal();

  static const int maxSavedSessions = 30;
  static const String _storageKeyPrefix = 'ai_chat_sessions_v1_';

  final Dio? _dioOverride;
  final Future<String?> Function()? _userIdProvider;
  final Future<String?> Function()? _tokenProvider;

  Dio get _dio => _dioOverride ?? DioClient.instance.dio;

  static const String welcomeMessageText =
      'Xin chào quý khách! Em là Trợ lý AI Tài chính Thông minh 24/7 của Ngân hàng Số Sen Hồng. Em có thể giải đáp ngay mọi thông tin về biểu phí, lãi suất tiết kiệm, hạn mức giao dịch hay quản lý thẻ Visa ạ!';

  static List<Map<String, dynamic>> defaultWelcomeMessages() => [
        {
          'sender': 'agent',
          'name': 'Trợ Lý AI Sen Hồng',
          'text': welcomeMessageText,
          'time': 'Vừa xong',
        },
      ];

  static List<String> defaultQuickReplies() => [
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

  static String newSessionId() {
    final now = DateTime.now();
    final suffix = (now.microsecondsSinceEpoch % 100000).toString().padLeft(5, '0');
    return 'mobile-${now.millisecondsSinceEpoch}-$suffix';
  }

  Future<String> _resolveUserBucket() async {
    try {
      final uid = _userIdProvider != null
          ? await _userIdProvider()
          : await AppSecureStorage.safeRead(
              AppSecureStorage.instance,
              key: AppConstants.keyUserId,
            );
      final clean = (uid ?? '').trim();
      return clean.isEmpty ? 'guest' : clean;
    } catch (_) {
      return 'guest';
    }
  }

  Future<bool> _hasAuthToken() async {
    try {
      final token = _tokenProvider != null
          ? await _tokenProvider()
          : await AppSecureStorage.safeRead(
              AppSecureStorage.instance,
              key: AppConstants.keyAccessToken,
            );
      return token != null && token.trim().isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<String> _storageKey() async => '$_storageKeyPrefix${await _resolveUserBucket()}';

  static String _deriveTitle(List<Map<String, dynamic>> messages) {
    for (final m in messages) {
      if (m['sender'] == 'user') {
        final raw = (m['text']?.toString() ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
        if (raw.isNotEmpty) {
          return raw.length <= 72 ? raw : '${raw.substring(0, 69).trimRight()}...';
        }
      }
    }
    return 'Cuộc trò chuyện với Trợ lý AI';
  }

  static String _derivePreview(List<Map<String, dynamic>> messages) {
    for (final m in messages.reversed) {
      final raw = (m['text']?.toString() ?? '')
          .replaceAll('**', '')
          .replaceAll('`', '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (raw.isNotEmpty) {
        return raw.length <= 110 ? raw : '${raw.substring(0, 107).trimRight()}...';
      }
    }
    return '';
  }

  static String _formatIsoTime(String? isoStr) {
    if (isoStr == null || isoStr.isEmpty) return 'Đã lưu';
    final dt = DateTime.tryParse(isoStr)?.toLocal();
    if (dt == null) return 'Đã lưu';
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _writeLocalSessions(List<ChatHistorySession> sessions) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = await _storageKey();
      final capped = sessions.take(maxSavedSessions).map((s) => s.toJson()).toList();
      await prefs.setString(key, jsonEncode(capped));
    } catch (_) {
      // Bỏ qua nếu môi trường test không mock SharedPreferences
    }
  }

  Future<List<ChatHistorySession>> loadLocalSessions() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = await _storageKey();
      final raw = prefs.getString(key);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      final list = decoded
          .whereType<Map>()
          .map((e) => ChatHistorySession.fromJson(Map<String, dynamic>.from(e)))
          .where((s) => s.sessionId.isNotEmpty)
          .toList();
      list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return list;
    } catch (_) {
      return [];
    }
  }

  Future<void> saveLocalSession({
    required String sessionId,
    required List<Map<String, dynamic>> messages,
    required List<String> quickReplies,
    bool syncedFromServer = false,
    DateTime? updatedAt,
  }) async {
    final userTurnCount = messages.where((m) => m['sender'] == 'user').length;
    if (userTurnCount == 0 || sessionId.trim().isEmpty) return;

    final existing = await loadLocalSessions();
    final idx = existing.indexWhere((s) => s.sessionId == sessionId);
    final sanitizedMessages = jsonDecode(jsonEncode(messages)) as List<dynamic>;
    final safeMessages = sanitizedMessages
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    final entry = ChatHistorySession(
      sessionId: sessionId,
      title: _deriveTitle(safeMessages),
      preview: _derivePreview(safeMessages),
      messageCount: userTurnCount,
      updatedAt: updatedAt ?? DateTime.now(),
      syncedFromServer:
          syncedFromServer || (idx >= 0 && existing[idx].syncedFromServer),
      messages: safeMessages,
      quickReplies: List<String>.from(quickReplies),
    );

    if (idx >= 0) {
      existing.removeAt(idx);
    }
    existing.insert(0, entry);
    await _writeLocalSessions(existing);
  }

  /// Tải và hợp nhất danh sách phiên chat từ Backend và bộ nhớ cục bộ.
  Future<List<ChatHistorySession>> fetchSessionsMerged() async {
    final local = await loadLocalSessions();
    final byId = <String, ChatHistorySession>{
      for (final s in local) s.sessionId: s,
    };

    if (await _hasAuthToken() || _dioOverride != null) {
      try {
        final res = await _dio.get(
          ApiConstants.chatSessions,
          queryParameters: {'limit': maxSavedSessions},
        );
        final data = res.data;
        if (res.statusCode == 200 && data is Map && data['sessions'] is List) {
          for (final item in (data['sessions'] as List)) {
            if (item is! Map) continue;
            final remote = ChatHistorySession.fromJson({
              ...Map<String, dynamic>.from(item),
              'synced_from_server': true,
            });
            if (remote.sessionId.isEmpty) continue;
            final cached = byId[remote.sessionId];
            if (cached != null) {
              byId[remote.sessionId] = remote.copyWith(
                messages: cached.messages,
                quickReplies: cached.quickReplies,
                syncedFromServer: true,
              );
            } else {
              byId[remote.sessionId] = remote;
            }
          }
        }
      } catch (_) {
        // Fallback giữ nguyên danh sách local khi offline / chưa đồng bộ được server
      }
    }

    final merged = byId.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return merged;
  }

  /// Tải toàn bộ tin nhắn của một phiên chat (ưu tiên server nếu có, fallback local).
  Future<({List<Map<String, dynamic>> messages, List<String> quickReplies})?>
      loadSessionDetail(String sessionId) async {
    final local = await loadLocalSessions();
    final localMatch = local.where((s) => s.sessionId == sessionId).firstOrNull;

    if (await _hasAuthToken() || _dioOverride != null) {
      try {
        final res = await _dio.get(ApiConstants.chatSessionDetail(sessionId));
        final data = res.data;
        if (res.statusCode == 200 && data is Map && data['messages'] is List) {
          final turns = (data['messages'] as List).whereType<Map>().toList();
          if (turns.isNotEmpty) {
            final converted = <Map<String, dynamic>>[
              ...defaultWelcomeMessages(),
            ];
            List<String> lastQuick = defaultQuickReplies();

            for (final rawTurn in turns) {
              final turn = Map<String, dynamic>.from(rawTurn);
              final timeStr = _formatIsoTime(turn['created_at']?.toString());
              final question = turn['question']?.toString() ?? '';
              final answer = turn['answer']?.toString() ?? '';
              if (question.isNotEmpty) {
                converted.add({
                  'sender': 'user',
                  'name': 'Tôi',
                  'text': question,
                  'time': timeStr,
                });
              }
              final rawSources = turn['sources'];
              final sources = rawSources is List
                  ? rawSources.map((e) => e.toString()).toList()
                  : <String>[];
              final rawCards = turn['ui_cards'];
              final uiCards = rawCards is List
                  ? rawCards
                      .whereType<Map>()
                      .map((e) => Map<String, dynamic>.from(e))
                      .toList()
                  : <Map<String, dynamic>>[];
              final rawAction = turn['suggested_action'];
              final action =
                  rawAction is Map ? Map<String, dynamic>.from(rawAction) : null;
              final rawQuick = turn['quick_replies'];
              if (rawQuick is List && rawQuick.isNotEmpty) {
                lastQuick = rawQuick.map((e) => e.toString()).toList();
              }

              converted.add({
                'sender': 'agent',
                'name': 'Trợ Lý AI Sen Hồng',
                'text': answer,
                'time': timeStr,
                'interaction_id': turn['interaction_id']?.toString(),
                'feedback': turn['feedback'],
                'sources': sources,
                'action': action,
                'ui_cards': uiCards,
              });
            }

            await saveLocalSession(
              sessionId: sessionId,
              messages: converted,
              quickReplies: lastQuick,
              syncedFromServer: true,
              updatedAt: localMatch?.updatedAt ?? DateTime.now(),
            );
            return (messages: converted, quickReplies: lastQuick);
          }
        }
      } catch (_) {
        // Fallback sang bản local bên dưới
      }
    }

    if (localMatch != null && localMatch.messages.isNotEmpty) {
      return (
        messages: localMatch.messages
            .map((e) => Map<String, dynamic>.from(e))
            .toList(),
        quickReplies: localMatch.quickReplies.isNotEmpty
            ? List<String>.from(localMatch.quickReplies)
            : defaultQuickReplies(),
      );
    }
    return null;
  }

  /// Xóa một phiên chat khỏi bộ nhớ cục bộ và Backend.
  Future<void> deleteSession(String sessionId) async {
    final existing = await loadLocalSessions();
    existing.removeWhere((s) => s.sessionId == sessionId);
    await _writeLocalSessions(existing);

    if (await _hasAuthToken() || _dioOverride != null) {
      try {
        await _dio.delete(ApiConstants.chatSessionDetail(sessionId));
      } catch (_) {
        // Bỏ qua nếu phiên chỉ lưu cục bộ hoặc mạng tạm gián đoạn
      }
    }
  }
}
