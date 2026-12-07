import 'dart:convert';
import 'package:dio/dio.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/utils/background_decoder.dart';
import '../../../core/utils/notification_parser.dart';
import 'api_response.dart';

class NotificationRemoteDataSource {
  final Dio _dio;

  static final Map<String, Future<Map<String, dynamic>>> _inFlightPages = {};
  static final Map<String, Future<Map<String, dynamic>>> _inFlightPublicPages = {};
  static Future<int>? _inFlightUnreadCount;

  NotificationRemoteDataSource({Dio? dio}) : _dio = dio ?? DioClient().dio;

  Future<List<Map<String, dynamic>>> getNotifications(String type, {int page = 0, int size = 20}) async {
    final res = await getNotificationsPage(type: type, page: page, size: size);
    return res['items'] as List<Map<String, dynamic>>;
  }

  Future<int> getUnreadCount() async {
    final useCoalescing = identical(_dio, DioClient.sharedDio);
    if (useCoalescing && _inFlightUnreadCount != null) {
      return await _inFlightUnreadCount!;
    }
    final future = _fetchUnreadCount();
    if (!useCoalescing) {
      return await future;
    }
    _inFlightUnreadCount = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlightUnreadCount, future)) {
        _inFlightUnreadCount = null;
      }
    }
  }

  Future<int> _fetchUnreadCount() async {
    final response = await _dio.get('${ApiConstants.notifications}/unread-count');
    final json = response.data is Map<String, dynamic>
        ? response.data as Map<String, dynamic>
        : Map<String, dynamic>.from(response.data as Map);
    final data = json['data'] as Map?;
    return (data?['unread'] as num?)?.toInt() ?? 0;
  }

  Future<Map<String, dynamic>> getNotificationsPage({
    required String type,
    int page = 0,
    int size = 20,
  }) async {
    final useCoalescing = identical(_dio, DioClient.sharedDio);
    final key = '${type.trim().toUpperCase()}|$page|$size';
    if (useCoalescing) {
      final existing = _inFlightPages[key];
      if (existing != null) return await existing;
    }
    final future = _fetchNotificationsPage(type: type, page: page, size: size);
    if (!useCoalescing) {
      return await future;
    }
    _inFlightPages[key] = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlightPages[key], future)) {
        _inFlightPages.remove(key);
      }
    }
  }

  Future<Map<String, dynamic>> _fetchNotificationsPage({
    required String type,
    required int page,
    required int size,
  }) async {
    final response = await _dio.get(
      ApiConstants.notifications,
      queryParameters: {'type': type, 'page': page, 'size': size},
    );
    return _parseNotificationsPageResponse(
      response.data,
      defaultType: type,
      page: page,
      size: size,
    );
  }

  /// Lấy thông báo công khai (PROMOTION / SYSTEM) không yêu cầu đăng nhập.
  Future<List<Map<String, dynamic>>> getPublicNotifications({
    String? type,
    int page = 0,
    int size = 20,
  }) async {
    final res = await getPublicNotificationsPage(
      type: type,
      page: page,
      size: size,
    );
    return res['items'] as List<Map<String, dynamic>>;
  }

  Future<Map<String, dynamic>> getPublicNotificationsPage({
    String? type,
    int page = 0,
    int size = 20,
  }) async {
    final normalizedType =
        (type != null && type.trim().isNotEmpty) ? type.trim().toUpperCase() : null;
    final useCoalescing = identical(_dio, DioClient.sharedDio);
    final key = '${normalizedType ?? 'ALL'}|$page|$size';
    if (useCoalescing) {
      final existing = _inFlightPublicPages[key];
      if (existing != null) return await existing;
    }
    final future = _fetchPublicNotificationsPage(
      normalizedType: normalizedType,
      page: page,
      size: size,
    );
    if (!useCoalescing) {
      return await future;
    }
    _inFlightPublicPages[key] = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlightPublicPages[key], future)) {
        _inFlightPublicPages.remove(key);
      }
    }
  }

  Future<Map<String, dynamic>> _fetchPublicNotificationsPage({
    String? normalizedType,
    required int page,
    required int size,
  }) async {
    final response = await _dio.get(
      ApiConstants.publicNotifications,
      queryParameters: {
        if (normalizedType != null) 'type': normalizedType,
        'page': page,
        'size': size,
      },
      options: Options(extra: const {'skipAuth': true}),
    );
    return _parseNotificationsPageResponse(
      response.data,
      defaultType: normalizedType ?? 'SYSTEM',
      page: page,
      size: size,
    );
  }

  Future<Map<String, dynamic>> _parseNotificationsPageResponse(
    dynamic rawResponse, {
    required String defaultType,
    required int page,
    required int size,
  }) async {
    final json = rawResponse is Map<String, dynamic>
        ? rawResponse
        : Map<String, dynamic>.from(rawResponse as Map);
    final data = json['data'];
    List rawList = [];
    bool isLast = false;
    int totalElements = 0;
    int totalPages = 1;

    if (data is List) {
      rawList = data;
      isLast = rawList.length < size;
      totalElements = rawList.length;
    } else if (data is Map) {
      if (data['content'] is List) {
        rawList = data['content'] as List;
      }
      isLast = (data['last'] ?? data['isLast'] ?? (rawList.length < size)) == true;
      totalElements = (data['totalElements'] as num?)?.toInt() ?? rawList.length;
      totalPages = (data['totalPages'] as num?)?.toInt() ?? 1;
    } else if (json['success'] != true) {
      throw apiException(json);
    }

    final normalizedRows = rawList
        .map((item) => item is Map<String, dynamic>
            ? item
            : Map<String, dynamic>.from(item as Map))
        .toList(growable: false);

    final rawPayloads = <String>[];
    var totalPayloadChars = 0;
    for (final row in normalizedRows) {
      final raw = row['dataPayload'] ?? row['metadata'];
      if (raw is String && raw.isNotEmpty) {
        rawPayloads.add(raw);
        totalPayloadChars += raw.length;
      } else {
        rawPayloads.add('');
      }
    }

    final List<Map<String, dynamic>>? offThreadDecoded =
        totalPayloadChars > 0
            ? await BackgroundDecoder.decodeJsonMapBatch(
                rawPayloads,
                totalChars: totalPayloadChars,
              )
            : null;

    final items = List<Map<String, dynamic>>.generate(
      normalizedRows.length,
      (index) {
        final value = normalizedRows[index];

        // BE trả `dataPayload` (jsonb -> String JSON). Giữ tương thích với các key cũ
        // (`metadata`, `data`) để không vỡ dữ liệu lịch sử.
        Map<String, dynamic> metadata = const <String, dynamic>{};
        final rawPayload = value['dataPayload'] ?? value['metadata'];
        if (rawPayload is String && rawPayload.isNotEmpty) {
          if (offThreadDecoded != null) {
            metadata = offThreadDecoded[index];
          } else {
            try {
              final decoded = jsonDecode(rawPayload);
              if (decoded is Map<String, dynamic>) {
                metadata = decoded;
              } else if (decoded is Map) {
                metadata = Map<String, dynamic>.from(decoded);
              }
            } catch (_) {}
          }
        } else if (rawPayload is Map<String, dynamic>) {
          metadata = rawPayload;
        } else if (rawPayload is Map) {
          metadata = Map<String, dynamic>.from(rawPayload);
        } else if (value['data'] is Map<String, dynamic>) {
          metadata = value['data'] as Map<String, dynamic>;
        } else if (value['data'] is Map) {
          metadata = Map<String, dynamic>.from(value['data'] as Map);
        }

        final content = (value['content'] ?? value['body'] ?? value['message'] ?? '').toString();
        final isRead = (value['isRead'] ?? value['read'] ?? false) == true;
        final payloadType = (metadata['type'] ?? value['type'] ?? '').toString().toUpperCase();

        // M-02, M-03: Chuẩn hóa parse qua NotificationParser
        final amount = NotificationParser.parseAmount(
          metadata: metadata,
          body: content,
          type: payloadType,
        );
        final balanceRaw = NotificationParser.parseEndingBalance(
          metadata: metadata,
          body: content,
        );
        final accountNumber = NotificationParser.parseAccountNumber(
          metadata: metadata,
          body: content,
        );
        final note = NotificationParser.parseNote(
          metadata: metadata,
          body: content,
        );

        return <String, dynamic>{
          'id': value['id']?.toString() ?? '',
          'userId': value['userId']?.toString() ?? '',
          'title': value['title']?.toString() ?? '',
          'body': content,
          'content': content,
          'message': content,
          'type': payloadType.isNotEmpty ? payloadType : defaultType,
          'time': value['createdAt']?.toString() ?? value['timestamp']?.toString() ?? metadata['timestamp']?.toString() ?? '',
          'isRead': isRead,
          'read': isRead,
          'txId': (metadata['transactionId'] ?? value['transactionId'])?.toString() ?? '',
          'amount': amount,
          'accountNumber': accountNumber,
          'endingBalance': balanceRaw,
          'transactionTime': metadata['timestamp']?.toString() ?? value['createdAt']?.toString(),
          'note': note,
          'metadata': metadata,
        };
      },
      growable: false,
    );

    return {
      'items': items,
      'isLast': isLast,
      'page': page,
      'totalElements': totalElements,
      'totalPages': totalPages,
    };
  }

  Future<void> markRead(String id) async {
    final response = await _dio.patch(ApiConstants.readNotification(id));
    _check(response.data);
  }

  Future<void> markAllRead({String? type}) async {
    final response = await _dio.patch(
      ApiConstants.readAllNotifications,
      queryParameters: {if (type != null) 'type': type},
    );
    _check(response.data);
  }

  Future<void> updateSettings({
    required bool transactionEnabled,
    required bool promoEnabled,
  }) async {
    final response = await _dio.put(
      ApiConstants.notificationSettings,
      queryParameters: {
        'transactionEnabled': transactionEnabled,
        'promoEnabled': promoEnabled,
      },
    );
    _check(response.data);
  }

  void _check(dynamic raw) {
    final json = Map<String, dynamic>.from(raw as Map);
    if (json['success'] != true) throw apiException(json);
  }
}