import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:stomp_dart_client/stomp_dart_client.dart';
import '../constants/api_constants.dart';
import '../constants/app_constants.dart';
import '../storage/app_secure_storage.dart';
import '../../data/datasources/remote/promotion_remote_datasource.dart';
import 'dio_client.dart';

class RealtimeNotificationService {
  static final RealtimeNotificationService _instance = RealtimeNotificationService._internal();
  factory RealtimeNotificationService() => _instance;
  RealtimeNotificationService._internal();

  StompClient? _stompClient;
  final StreamController<Map<String, dynamic>> _notificationController = StreamController<Map<String, dynamic>>.broadcast();
  final Set<String> _activeSubscribedTopics = {};
  final Set<String> _activeSupportTickets = {};

  /// Chống trùng khi cùng 1 giao dịch được đẩy qua nhiều topic/consumer
  /// (wallet topic + user topic, Rabbit + Kafka). Key = txId|status|walletId.
  final Map<String, int> _recentDeliveries = {};
  static const int _dedupeWindowMs = 30000;

  String? _currentWalletId;
  String? _currentUserId;

  Stream<Map<String, dynamic>> get notificationStream => _notificationController.stream;
  bool get isConnected => _stompClient?.connected ?? false;

  void dispatch(Map<String, dynamic> payload) {
    _emit(payload);
  }

  void _emit(Map<String, dynamic> payload) {
    final txId = (payload['transactionId'] ?? payload['id'] ?? '').toString();
    final status = (payload['status'] ?? '').toString();
    final walletId = (payload['walletId'] ?? '').toString();
    final key = '$txId|$status|$walletId';
    final now = DateTime.now().millisecondsSinceEpoch;
    _recentDeliveries.removeWhere((_, ts) => now - ts > _dedupeWindowMs);

    if (txId.isNotEmpty && _recentDeliveries.containsKey(key)) {
      debugPrint('[WebSocket STOMP] Bỏ qua thông báo trùng: $key');
      return;
    }
    if (txId.isNotEmpty) _recentDeliveries[key] = now;

    if (!_notificationController.isClosed) {
      _notificationController.add(payload);
    }
  }

  Future<void> connect({
    String? walletId,
    String? userId,
    required String accessToken,
  }) async {
    const storage = AppSecureStorage.instance;

    // 1. Xác định walletId: Tham số truyền vào -> Cache secure storage -> Gọi API GET /wallets/me
    var targetWalletId = walletId;
    if (targetWalletId == null || targetWalletId.isEmpty) {
      targetWalletId = await AppSecureStorage.safeRead(storage, key: AppConstants.keyWalletId);
    }
    if (targetWalletId == null || targetWalletId.isEmpty) {
      try {
        final dio = DioClient().dio;
        final res = await dio.get(
          ApiConstants.walletMe,
          options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
        );
        final json = Map<String, dynamic>.from(res.data as Map);
        final data = json['data'] as Map<String, dynamic>?;
        targetWalletId = data?['id']?.toString();
        if (targetWalletId != null && targetWalletId.isNotEmpty) {
          await AppSecureStorage.safeWrite(storage, key: AppConstants.keyWalletId, value: targetWalletId);
        }
      } catch (e) {
        debugPrint('[WebSocket STOMP] Chưa lấy được walletId từ /wallets/me: $e');
      }
    }
    _currentWalletId = targetWalletId;

    // 2. Xác định userId
    var targetUserId = userId;
    if (targetUserId == null || targetUserId.isEmpty) {
      targetUserId = await AppSecureStorage.safeRead(storage, key: AppConstants.keyUserId);
    }
    _currentUserId = targetUserId;

    // 3. Nếu StompClient đã kết nối từ trước, đăng ký ngay lập tức các topic mới
    if (_stompClient != null && _stompClient!.connected) {
      _subscribeAllActiveTopics();
      return;
    }

    _stompClient = StompClient(
      config: StompConfig(
        url: DioClient.activeWsUrl,
        onConnect: (StompFrame frame) {
          debugPrint('[WebSocket STOMP] Đã kết nối thành công tới: ${DioClient.activeWsUrl}');
          _activeSubscribedTopics.clear();
          _subscribeAllActiveTopics();
        },
        onWebSocketError: (dynamic error) {
          debugPrint('[WebSocket STOMP] Lỗi kết nối WebSocket: $error');
        },
        onStompError: (StompFrame frame) {
          debugPrint('[WebSocket STOMP] Lỗi khung STOMP: ${frame.body}');
        },
        onDisconnect: (StompFrame frame) {
          debugPrint('[WebSocket STOMP] Đã ngắt kết nối WebSocket');
          _activeSubscribedTopics.clear();
        },
        stompConnectHeaders: {
          'Authorization': 'Bearer $accessToken',
        },
        webSocketConnectHeaders: {
          'Authorization': 'Bearer $accessToken',
          'X-Requested-With': 'XMLHttpRequest',
          'X-Tunnel-Skip-AntiPhishing-Page': 'true',
        },
        reconnectDelay: const Duration(seconds: 5),
        heartbeatIncoming: const Duration(seconds: 10),
        heartbeatOutgoing: const Duration(seconds: 10),
      ),
    );

    _stompClient?.activate();
  }

  /// Đăng ký tất cả các topic cần lắng nghe
  void _subscribeAllActiveTopics() {
    if (_stompClient == null || !_stompClient!.connected) return;

    // 1. Subscribe theo ví: /topic/wallets/{walletId}/notifications
    if (_currentWalletId != null && _currentWalletId!.isNotEmpty) {
      final walletTopic = '/topic/wallets/$_currentWalletId/notifications';
      _subscribeTopic(walletTopic);
    }

    // 2. Subscribe theo người dùng: /topic/users/{userId}/notifications
    // Nhờ cơ chế chống trùng _recentDeliveries trong _emit, việc subscribe cả 2 topic
    // đảm bảo nhận 100% biến động số dư và thông báo hệ thống mà không sợ bị lặp.
    if (_currentUserId != null && _currentUserId!.isNotEmpty) {
      final userTopic = '/topic/users/$_currentUserId/notifications';
      _subscribeTopic(userTopic);
    }

    // 3. Subscribe kênh cập nhật Banner CMS công khai để làm mới ngay khi Web Admin chỉnh sửa
    _subscribeTopic('/topic/public/promotions');

    // 4. Subscribe các phiên Live Chat CSKH đang mở
    for (final ticketId in _activeSupportTickets) {
      _subscribeTopic(ApiConstants.supportTicketTopic(ticketId));
    }
  }

  /// Đăng ký nhận tin nhắn 2 chiều thời gian thực cho một phiên CSKH Live Chat (Elixir Phoenix PubSub)
  void subscribeSupportTicket(String ticketId) {
    if (ticketId.isEmpty) return;
    _activeSupportTickets.add(ticketId);
    final topic = ApiConstants.supportTicketTopic(ticketId);
    if (_stompClient != null && _stompClient!.connected) {
      _subscribeTopic(topic);
    }
  }

  void _subscribeTopic(String destination) {
    if (_activeSubscribedTopics.contains(destination)) return;
    _activeSubscribedTopics.add(destination);
    debugPrint('[WebSocket STOMP] Đang subscribe: $destination');

    _stompClient?.subscribe(
      destination: destination,
      callback: (StompFrame frame) {
        if (frame.body != null && frame.body!.isNotEmpty) {
          try {
            final payload = jsonDecode(frame.body!) as Map<String, dynamic>;
            debugPrint('[WebSocket STOMP] Nhận thông báo từ [$destination]: $payload');
            if (destination == '/topic/public/promotions' ||
                payload['type'] == 'PROMOTIONS_UPDATED') {
              PromotionRemoteDataSource.invalidateCampaignsCache();
              return;
            }
            _emit(payload);
          } catch (e) {
            debugPrint('[WebSocket STOMP] Lỗi giải mã tin nhắn từ [$destination]: $e');
          }
        }
      },
    );
  }

  void disconnect() {
    _stompClient?.deactivate();
    _stompClient = null;
    _activeSubscribedTopics.clear();
    _currentWalletId = null;
    _currentUserId = null;
  }

  void dispose() {
    disconnect();
    _notificationController.close();
  }
}