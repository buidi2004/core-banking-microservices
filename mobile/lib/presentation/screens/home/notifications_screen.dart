import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/constants/backend_capabilities.dart';
import 'package:sen_hong_bank/core/network/realtime_notification_service.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/core/storage/app_session.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_typography.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/core/utils/currency_formatter.dart';
import 'package:sen_hong_bank/core/utils/notification_parser.dart';
import 'package:sen_hong_bank/data/datasources/remote/notification_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/wallet_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/presentation/widgets/app_alerts.dart';
import 'package:sen_hong_bank/presentation/widgets/app_bar_seam_fade.dart';
import 'package:sen_hong_bank/presentation/widgets/sen_skeleton.dart';
import '../../widgets/glass_back_button.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({
    super.key,
    this.initialTab,
    this.remoteDataSource,
  });

  final int? initialTab;
  final NotificationRemoteDataSource? remoteDataSource;

  @visibleForTesting
  static void resetCacheForTest() =>
      _NotificationsScreenState.resetCacheForTest();

  /// Nạp sẵn thông báo biến động số dư vào RAM nền khi người dùng vừa vào Trang chủ
  /// để khi mở màn Thông Báo hiển thị tức thì (0ms spinner).
  static Future<void> prefetchBalanceNotifications() =>
      _NotificationsScreenState.prefetchBalanceNotifications();

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static String? _cachedTokenSignature;
  static List<Map<String, dynamic>>? _cachedBalanceNotifs;
  static List<Map<String, dynamic>>? _cachedPromoNotifs;
  static List<Map<String, dynamic>>? _cachedSystemNotifs;
  static List<Map<String, dynamic>>? _cachedPublicPromoNotifs;
  static List<Map<String, dynamic>>? _cachedPublicSystemNotifs;
  static final Map<String, String> _formattedTimeCache = <String, String>{};
  static Future<void>? _prefetchBalanceInFlight;

  static String _tokenSigOf(String token) =>
      token.length > 24 ? token.substring(token.length - 24) : token;

  static void resetCacheForTest() {
    _cachedTokenSignature = null;
    _cachedBalanceNotifs = null;
    _cachedPromoNotifs = null;
    _cachedSystemNotifs = null;
    _cachedPublicPromoNotifs = null;
    _cachedPublicSystemNotifs = null;
    _prefetchBalanceInFlight = null;
    _formattedTimeCache.clear();
  }

  static Future<void> prefetchBalanceNotifications() {
    final existing = _prefetchBalanceInFlight;
    if (existing != null) return existing;
    final future = _runPrefetchBalance().whenComplete(() {
      _prefetchBalanceInFlight = null;
    });
    _prefetchBalanceInFlight = future;
    return future;
  }

  static Future<void> _runPrefetchBalance() async {
    try {
      String? token;
      if (AppSecureStorage.isKeyKnown(AppConstants.keyAccessToken)) {
        token = AppSecureStorage.readCached(AppConstants.keyAccessToken);
      } else {
        token = await AppSecureStorage.safeRead(
          AppSecureStorage.instance,
          key: AppConstants.keyAccessToken,
        );
      }
      if (token == null || token.isEmpty) return;
      final tokenSig = _tokenSigOf(token);
      if (_cachedTokenSignature == tokenSig &&
          _cachedBalanceNotifs != null &&
          _cachedBalanceNotifs!.isNotEmpty) {
        return;
      }
      final items =
          await NotificationRemoteDataSource().getNotifications('BALANCE');
      final prepared = _prepareItemsStatic(items);
      _cachedTokenSignature = tokenSig;
      _cachedBalanceNotifs = List<Map<String, dynamic>>.from(prepared);
    } catch (_) {}
  }

  int _selectedTab = 0; // 0: Biến động số dư, 1: Khuyến mãi, 2: Hệ thống
  bool _userSelectedTab = false;
  final Set<int> _loadingTabs = <int>{};
  final Set<int> _loadedTabs = <int>{};
  bool _isLoggedIn = true;
  String? _publicLoadError;

  // Dữ liệu thực tế 100% từ Backend — KHÔNG DÙNG MOCK DATA
  final List<Map<String, dynamic>> _balanceNotifs = [];
  final List<Map<String, dynamic>> _promoNotifs = [];
  final List<Map<String, dynamic>> _systemNotifs = [];

  StreamSubscription? _notifSub;
  Timer? _reconcileTimer;
  Future<void>? _pendingTransitionWait;

  void _scheduleReconcile() {
    _reconcileTimer?.cancel();
    _reconcileTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) _loadNotifications(silent: true, targetTab: 0);
    });
  }

  List<Map<String, dynamic>> _listForTab(int tab) {
    if (tab == 0) return _balanceNotifs;
    if (tab == 1) return _promoNotifs;
    return _systemNotifs;
  }

  void _restoreWarmCacheSync() {
    if (widget.remoteDataSource != null) return;
    if (!AppSecureStorage.isKeyKnown(AppConstants.keyAccessToken)) return;
    final cachedToken =
        AppSecureStorage.readCached(AppConstants.keyAccessToken);
    if (cachedToken != null && cachedToken.isNotEmpty) {
      _isLoggedIn = true;
      final tokenSig = cachedToken.length > 24
          ? cachedToken.substring(cachedToken.length - 24)
          : cachedToken;
      if (_cachedTokenSignature != tokenSig) return;
      if (_cachedBalanceNotifs != null && _cachedBalanceNotifs!.isNotEmpty) {
        _balanceNotifs.addAll(_cachedBalanceNotifs!);
      }
      if (_cachedPromoNotifs != null && _cachedPromoNotifs!.isNotEmpty) {
        _promoNotifs.addAll(_cachedPromoNotifs!);
      }
      if (_cachedSystemNotifs != null && _cachedSystemNotifs!.isNotEmpty) {
        _systemNotifs.addAll(_cachedSystemNotifs!);
      }
    } else if (!AppSession.unlocked) {
      _isLoggedIn = false;
      if (_cachedPublicPromoNotifs != null &&
          _cachedPublicPromoNotifs!.isNotEmpty) {
        _promoNotifs.addAll(_cachedPublicPromoNotifs!);
      }
      if (_cachedPublicSystemNotifs != null &&
          _cachedPublicSystemNotifs!.isNotEmpty) {
        _systemNotifs.addAll(_cachedPublicSystemNotifs!);
      }
    }
  }

  void _ensureTabLoaded(int tab) {
    if (_loadedTabs.contains(tab) || _loadingTabs.contains(tab)) return;
    if (!_isLoggedIn && tab == 0) return;
    if (!BackendCapabilities.promoAndSystemNotifications && tab != 0) return;
    _loadNotifications(
      silent: _listForTab(tab).isNotEmpty,
      targetTab: tab,
    );
  }

  @override
  void initState() {
    super.initState();
    final hasKnownToken = AppSecureStorage.isKeyKnown(
            AppConstants.keyAccessToken) &&
        (AppSecureStorage.readCached(AppConstants.keyAccessToken)?.isNotEmpty ??
            false);
    final requestedTab = widget.initialTab;
    if (requestedTab != null && requestedTab >= 0 && requestedTab <= 2) {
      _selectedTab = requestedTab;
    } else if (!AppSession.unlocked &&
        AppSecureStorage.isKeyKnown(AppConstants.keyAccessToken) &&
        !hasKnownToken) {
      // Chỉ chuyển sang tab Hệ thống công khai khi thiết bị chưa có token phiên lưu sẵn
      _selectedTab = 2;
    }
    _restoreWarmCacheSync();
    final activeHasData = _listForTab(_selectedTab).isNotEmpty;
    if (!activeHasData &&
        (_isLoggedIn || _selectedTab != 0) &&
        (BackendCapabilities.promoAndSystemNotifications ||
            _selectedTab == 0)) {
      _loadingTabs.add(_selectedTab);
    }
    _loadNotifications(silent: activeHasData, targetTab: _selectedTab);
    _initRealtime();
  }

  void _initRealtime() async {
    try {
      if (!AppSession.unlocked) return;
      final service = RealtimeNotificationService();
      void subscribeStream() {
        _notifSub?.cancel();
        _notifSub = service.notificationStream.listen((data) {
          if (!mounted) return;
          final title = (data['title'] ?? 'Biến động số dư').toString();
          final body = (data['body'] ?? data['content'] ?? data['message'] ?? '')
              .toString();
          final type = (data['type'] ?? '').toString().toUpperCase();

          // M-02, M-03: Sử dụng NotificationParser thống nhất
          final amount = NotificationParser.parseAmount(
            metadata: data,
            body: body,
            type: type,
          );
          final endingBalance = NotificationParser.parseEndingBalance(
            metadata: data,
            body: body,
          );
          final accountNumber = NotificationParser.parseAccountNumber(
            metadata: data,
            body: body,
          );
          final note = NotificationParser.parseNote(
            metadata: data,
            body: body,
          );
          final txId = (data['transactionId'] ?? data['id'] ?? '').toString();

          // Chống trùng: cùng 1 giao dịch có thể được đẩy từ wallet topic + user topic,
          // hoặc từ Rabbit + Kafka. Nếu đã có trong danh sách thì chỉ cập nhật.
          final existingIndex = txId.isEmpty
              ? -1
              : _balanceNotifs
                  .indexWhere((n) => (n['txId']?.toString() ?? '') == txId);
          if (existingIndex >= 0) {
            final updated = Map<String, dynamic>.from(_balanceNotifs[existingIndex])
              ..['title'] = title
              ..['body'] = body
              ..['content'] = body
              ..['message'] = body
              ..['amount'] = amount
              ..['endingBalance'] = endingBalance ??
                  _balanceNotifs[existingIndex]['endingBalance']
              ..['accountNumber'] = accountNumber ??
                  _balanceNotifs[existingIndex]['accountNumber']
              ..['note'] = note ?? _balanceNotifs[existingIndex]['note'];
            _prepareNotificationItem(updated);
            setState(() {
              _balanceNotifs[existingIndex] = updated;
              if (_cachedBalanceNotifs != null &&
                  existingIndex < _cachedBalanceNotifs!.length) {
                _cachedBalanceNotifs![existingIndex] = updated;
              }
            });
            return;
          }

          final liveItem = <String, dynamic>{
            // `id` là id của bản ghi notification (dùng cho API mark-as-read).
            // Bản realtime chưa có id DB nên dùng id tạm; sau khi đồng bộ sẽ thay bằng id thật.
            'id': 'live-$txId',
            'title': title,
            'body': body,
            'content': body,
            'message': body,
            'type': type,
            'time': (data['timestamp'] ?? DateTime.now().toIso8601String())
                .toString(),
            'isRead': false,
            'read': false,
            'txId': txId,
            'amount': amount,
            'endingBalance': endingBalance,
            'accountNumber': accountNumber,
            'note': note,
            'metadata': data,
          };
          _prepareNotificationItem(liveItem);

          setState(() {
            _balanceNotifs.insert(0, liveItem);
            _cachedBalanceNotifs = List<Map<String, dynamic>>.from(_balanceNotifs);
          });

          // Đồng bộ lại từ server sau khi notification đã được persist,
          // để lấy id thật (mark-as-read) và trạng thái chuẩn.
          _scheduleReconcile();
        });
      }

      if (service.isConnected) {
        subscribeStream();
        return;
      }

      // Lắng nghe Stream ngay lập tức để không bỏ lỡ thông báo đến trong lúc route đang trượt vào.
      subscribeStream();

      // Tránh đọc storage/gọi API ví/kết nối STOMP trong lúc route đang trượt vào.
      await _waitRouteTransitionIfActive();
      if (!mounted) return;

      const secureStorage = AppSecureStorage.instance;
      final token = AppSecureStorage.isKeyKnown(AppConstants.keyAccessToken)
          ? AppSecureStorage.readCached(AppConstants.keyAccessToken)
          : await AppSecureStorage.safeRead(secureStorage,
              key: AppConstants.keyAccessToken);
      if (token == null || token.isEmpty) return;

      final cachedKeys = await AppSecureStorage.safeReadMany(
        secureStorage,
        const [
          AppConstants.keyUserId,
          AppConstants.keyWalletId,
        ],
      );
      final userId = cachedKeys[AppConstants.keyUserId];
      var walletId = cachedKeys[AppConstants.keyWalletId];
      if (walletId == null || walletId.isEmpty) {
        try {
          final wallet = await WalletRemoteDataSource().getMyWallet();
          walletId = wallet.walletId;
        } catch (_) {}
      }

      if (AppSession.unlocked && !service.isConnected) {
        service.connect(
          walletId: walletId,
          userId: userId,
          accessToken: token,
        );
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _reconcileTimer?.cancel();
    _notifSub?.cancel();
    super.dispose();
  }

  Future<void> _waitRouteTransitionIfActive() async {
    if (!mounted) return;
    final anim = ModalRoute.of(context)?.animation;
    if (anim == null ||
        anim.status != AnimationStatus.forward ||
        anim.value >= 0.65) {
      return;
    }
    if (_pendingTransitionWait != null) {
      await _pendingTransitionWait;
      return;
    }
    final completer = Completer<void>();
    _pendingTransitionWait = completer.future;
    void listener(AnimationStatus status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        anim.removeStatusListener(listener);
        if (!completer.isCompleted) completer.complete();
      }
    }

    anim.addStatusListener(listener);
    await completer.future.timeout(
      const Duration(milliseconds: 140),
      onTimeout: () {
        anim.removeStatusListener(listener);
      },
    );
    _pendingTransitionWait = null;
  }

  static void _prepareNotificationItemStatic(Map<String, dynamic> item) {
    final amount = (item['amount'] as num?)?.toDouble() ?? 0.0;
    final bodyStr =
        (item['content'] ?? item['body'] ?? item['message'] ?? '').toString();
    final timeStr = (item['time'] ?? '').toString();
    final isPositive = amount > 0 || bodyStr.contains('PS: +');
    item['_isPositive'] = isPositive;
    item['_bodyStr'] = bodyStr;
    item['_titleStr'] = (item['title'] ?? '').toString();
    item['_timeStr'] = timeStr;
    item['_txIdStr'] = (item['txId'] ?? '').toString();
    item['_formattedTime'] = _formatNotifTimeStatic(timeStr);
    item['_formattedAmount'] = amount != 0
        ? '${isPositive ? "+" : "-"}${CurrencyFormatter.formatVND(amount.abs())}'
        : '';
    final rawEnding = item['endingBalance']?.toString();
    if (rawEnding != null && rawEnding.isNotEmpty) {
      final endingVal = double.tryParse(rawEnding) ?? 0;
      item['_formattedEndingBalance'] =
          'Số dư sau GD: ${CurrencyFormatter.formatVND(endingVal)}';
    } else {
      item['_formattedEndingBalance'] = null;
    }
  }

  static List<Map<String, dynamic>> _prepareItemsStatic(
      List<Map<String, dynamic>> raw) {
    for (final item in raw) {
      _prepareNotificationItemStatic(item);
    }
    return raw;
  }

  void _prepareNotificationItem(Map<String, dynamic> item) =>
      _prepareNotificationItemStatic(item);

  List<Map<String, dynamic>> _prepareItems(List<Map<String, dynamic>> raw) =>
      _prepareItemsStatic(raw);

  bool _areNotifListsEquivalent(
    List<Map<String, dynamic>> a,
    List<Map<String, dynamic>> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final ai = a[i];
      final bi = b[i];
      if (ai['id'] != bi['id'] ||
          ai['isRead'] != bi['isRead'] ||
          ai['read'] != bi['read'] ||
          ai['title'] != bi['title'] ||
          ai['content'] != bi['content']) {
        return false;
      }
    }
    return true;
  }

  Future<void> _loadNotifications({
    bool silent = false,
    int? targetTab,
  }) async {
    if (!mounted) return;
    final tab = (targetTab ?? _selectedTab).clamp(0, 2);
    final useStaticCache = widget.remoteDataSource == null;

    String? token;
    if (AppSecureStorage.isKeyKnown(AppConstants.keyAccessToken)) {
      token = AppSecureStorage.readCached(AppConstants.keyAccessToken);
    } else {
      try {
        token = await AppSecureStorage.safeRead(
          AppSecureStorage.instance,
          key: AppConstants.keyAccessToken,
        );
      } catch (_) {
        token = null;
      }
    }
    final hasSavedToken = token != null && token.isNotEmpty;
    final api = widget.remoteDataSource ?? NotificationRemoteDataSource();

    if (!hasSavedToken) {
      if (useStaticCache) {
        _cachedTokenSignature = null;
        _cachedBalanceNotifs = null;
        _cachedPromoNotifs = null;
        _cachedSystemNotifs = null;
      }
      _isLoggedIn = false;
      _balanceNotifs.clear();

      var effectiveTab = tab;
      if (widget.initialTab == null && !_userSelectedTab && tab == 0) {
        // Chưa từng đăng nhập / đã đăng xuất -> chuyển mượt sang tab Hệ thống công khai
        effectiveTab = 2;
        if (_selectedTab != 2 && mounted) {
          setState(() {
            _selectedTab = 2;
            _loadingTabs.remove(0);
          });
        }
      }

      if (!BackendCapabilities.promoAndSystemNotifications || effectiveTab == 0) {
        if (!mounted) return;
        setState(() {
          if (!BackendCapabilities.promoAndSystemNotifications) {
            _promoNotifs.clear();
            _systemNotifs.clear();
          }
          _publicLoadError = null;
          _loadingTabs.remove(effectiveTab);
        });
        return;
      }

      final targetList = _listForTab(effectiveTab);
      final publicType = effectiveTab == 1 ? 'PROMOTION' : 'SYSTEM';
      if (useStaticCache && targetList.isEmpty) {
        final cachedPublic = effectiveTab == 1
            ? _cachedPublicPromoNotifs
            : _cachedPublicSystemNotifs;
        if (cachedPublic != null && cachedPublic.isNotEmpty) {
          targetList.addAll(cachedPublic);
        }
      }

      if (!silent && targetList.isEmpty && mounted) {
        setState(() {
          _loadingTabs.add(effectiveTab);
          _publicLoadError = null;
        });
      }

      try {
        final prepared = _prepareItems(
          await api.getPublicNotifications(type: publicType),
        );
        if (!mounted) return;
        final isUnchanged = !_loadingTabs.contains(effectiveTab) &&
            _publicLoadError == null &&
            _areNotifListsEquivalent(targetList, prepared);
        if (isUnchanged) {
          _loadedTabs.add(effectiveTab);
          return;
        }
        await _waitRouteTransitionIfActive();
        if (!mounted) return;
        if (useStaticCache) {
          final snapshot = List<Map<String, dynamic>>.from(prepared);
          if (effectiveTab == 1) {
            _cachedPublicPromoNotifs = snapshot;
          } else {
            _cachedPublicSystemNotifs = snapshot;
          }
        }
        _loadedTabs.add(effectiveTab);
        final wasLoading = _loadingTabs.remove(effectiveTab);
        if (!wasLoading &&
            _publicLoadError == null &&
            _areNotifListsEquivalent(targetList, prepared)) {
          return;
        }
        setState(() {
          targetList
            ..clear()
            ..addAll(prepared);
          _publicLoadError = null;
        });
      } catch (error) {
        if (!mounted) return;
        setState(() {
          _publicLoadError = extractErrorMessage(error);
          _loadingTabs.remove(effectiveTab);
        });
      }
      return;
    }

    final tokenSig =
        token.length > 24 ? token.substring(token.length - 24) : token;
    if (useStaticCache && _cachedTokenSignature != tokenSig) {
      _cachedBalanceNotifs = null;
      _cachedPromoNotifs = null;
      _cachedSystemNotifs = null;
    }

    if (!BackendCapabilities.promoAndSystemNotifications && tab != 0) {
      if (!mounted) return;
      setState(() {
        _isLoggedIn = true;
        _promoNotifs.clear();
        _systemNotifs.clear();
        _loadingTabs.remove(tab);
      });
      return;
    }

    final targetList = _listForTab(tab);
    if (useStaticCache &&
        _cachedTokenSignature == tokenSig &&
        targetList.isEmpty) {
      final cachedTab = tab == 0
          ? _cachedBalanceNotifs
          : (tab == 1 ? _cachedPromoNotifs : _cachedSystemNotifs);
      if (cachedTab != null && cachedTab.isNotEmpty) {
        targetList.addAll(cachedTab);
      }
    }

    if (targetList.isNotEmpty && _loadingTabs.contains(tab)) {
      if (mounted) {
        setState(() {
          _isLoggedIn = true;
          _loadingTabs.remove(tab);
        });
      }
    } else if (!silent && targetList.isEmpty) {
      if (mounted) {
        setState(() {
          _isLoggedIn = true;
          _loadingTabs.add(tab);
        });
      }
    }

    _isLoggedIn = true;
    final notifType = tab == 0 ? 'BALANCE' : (tab == 1 ? 'PROMOTION' : 'SYSTEM');
    try {
      final prepared = _prepareItems(await api.getNotifications(notifType));
      if (!mounted) return;
      final isUnchanged = !_loadingTabs.contains(tab) &&
          _areNotifListsEquivalent(targetList, prepared);
      if (isUnchanged) {
        _loadedTabs.add(tab);
        return;
      }
      // Tránh setState dựng ListView nặng ngay giữa lúc màn hình đang trượt vào.
      await _waitRouteTransitionIfActive();
      if (!mounted) return;
      if (useStaticCache) {
        _cachedTokenSignature = tokenSig;
        final snapshot = List<Map<String, dynamic>>.from(prepared);
        if (tab == 0) {
          _cachedBalanceNotifs = snapshot;
        } else if (tab == 1) {
          _cachedPromoNotifs = snapshot;
        } else {
          _cachedSystemNotifs = snapshot;
        }
      }
      _loadedTabs.add(tab);
      final wasLoading = _loadingTabs.remove(tab);
      if (!wasLoading && _areNotifListsEquivalent(targetList, prepared)) {
        return;
      }
      setState(() {
        targetList
          ..clear()
          ..addAll(prepared);
        if (!BackendCapabilities.promoAndSystemNotifications) {
          _promoNotifs.clear();
          _systemNotifs.clear();
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadingTabs.remove(tab));
      // Nếu đọc thông báo ở trạng thái chưa mở khóa mà token vừa hết hạn -> rơi về chế độ công khai êm ái
      if (!AppSession.unlocked) {
        setState(() => _isLoggedIn = false);
        if (tab != 0) {
          unawaited(_loadNotifications(silent: true, targetTab: tab));
        }
        return;
      }
      AppAlerts.showError(
        context,
        extractErrorMessage(error),
        title: 'Lỗi tải thông báo',
      );
    }
  }

  static String _formatNotifTimeStatic(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    final cached = _formattedTimeCache[raw];
    if (cached != null) return cached;
    var formatted = raw;
    try {
      final dt = DateTime.tryParse(raw);
      if (dt != null) {
        final local = dt.toLocal();
        formatted =
            '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')} ${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
      }
    } catch (_) {}
    if (_formattedTimeCache.length > 500) {
      _formattedTimeCache.clear();
    }
    _formattedTimeCache[raw] = formatted;
    return formatted;
  }

  String _formatNotifTime(String? raw) => _formatNotifTimeStatic(raw);

  String _notificationItemKey(Map<String, dynamic> item, int index) {
    final txId = (item['_txIdStr'] ?? item['txId'] ?? '').toString();
    if (txId.isNotEmpty) return 'tx:$txId:$_selectedTab';
    final id = (item['id'] ?? '').toString();
    if (id.isNotEmpty) return 'id:$id:$_selectedTab';
    return 'idx:$index:$_selectedTab';
  }

  @override
  Widget build(BuildContext context) {
    List<Map<String, dynamic>> currentList;
    if (_selectedTab == 0) {
      currentList = _balanceNotifs;
    } else if (_selectedTab == 1) {
      currentList = _promoNotifs;
    } else {
      currentList = _systemNotifs;
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        leading: const GlassBackButton(),
        title: const Text('Thông Báo'),
        backgroundColor: Colors.transparent,
        flexibleSpace: const AppBarSeamFade(),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        shadowColor: Colors.transparent,
        forceMaterialTransparency: true,
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // 3 Tabs
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Row(
                children: [
                  _buildTab(0, 'Biến động số dư'),
                  const SizedBox(width: 8),
                  _buildTab(1, 'Khuyến mãi'),
                  const SizedBox(width: 8),
                  _buildTab(2, 'Hệ thống'),
                ],
              ),
            ),
            Expanded(
              // Bỏ AnimatedSwitcher/FadeTransition bọc ngoài GlassContainer:
              // tránh GPU saveLayer toàn màn và cho phép GlassBackdropGroup chia sẻ 1 backdrop read.
              child: _buildContent(currentList),
            ),
          ],
        ),
      ),
    );
  }

  void _navigateToLogin() {
    HapticFeedback.selectionClick();
    try {
      GoRouter.of(context).go('/auth/login');
    } catch (_) {
      Navigator.of(context).maybePop();
    }
  }

  void _showPublicNotificationDetail(
    Map<String, dynamic> item, {
    required int tabIndex,
  }) {
    final title = (item['_titleStr'] ?? item['title'] ?? '').toString();
    final body = (item['_bodyStr'] ??
            item['content'] ??
            item['body'] ??
            item['message'] ??
            '')
        .toString();
    final timeStr = (item['_formattedTime'] as String?) ??
        _formatNotifTime((item['time'] ?? '').toString());
    final metadata = item['metadata'] is Map
        ? Map<String, dynamic>.from(item['metadata'] as Map)
        : const <String, dynamic>{};
    final voucherCode = metadata['voucherCode']?.toString();
    final isBalance = tabIndex == 0;
    final isPromo = tabIndex == 1;
    final amount = (item['amount'] as num?)?.toDouble() ?? 0.0;
    final isPositive =
        (item['_isPositive'] as bool?) ?? (amount > 0 || body.contains('PS: +'));
    final formattedAmount = (item['_formattedAmount'] as String?) ??
        (amount != 0
            ? '${isPositive ? "+" : "-"}${CurrencyFormatter.formatVND(amount.abs())}'
            : '');
    final formattedEndingBalance = item['_formattedEndingBalance'] as String?;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        final tokens = SenThemeTokens.of(sheetCtx);
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isPromo
                              ? AppColors.accentGold.withValues(alpha: 0.12)
                              : tokens.buttonSecondaryBg,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: isPromo
                                ? AppColors.accentGold.withValues(alpha: 0.28)
                                : tokens.buttonOutlinedBorder
                                    .withValues(alpha: 0.30),
                            width: 0.6,
                          ),
                        ),
                        child: Text(
                          isBalance
                              ? 'Biến động số dư'
                              : (isPromo ? 'Khuyến mãi' : 'Thông báo hệ thống'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: isPromo
                                ? const Color(0xFFB45309)
                                : tokens.brandPrimaryText,
                          ),
                        ),
                      ),
                    ),
                    if (timeStr.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          timeStr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMutedLight,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  style:
                      AppTypography.titleMedium(color: AppColors.textPrimaryLight)
                          .copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 17,
                              height: 1.3),
                ),
                if (isBalance && formattedAmount.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    formattedAmount,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: isPositive
                          ? AppColors.successTextLight
                          : AppColors.errorText,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
                if (isBalance &&
                    formattedEndingBalance != null &&
                    formattedEndingBalance.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    formattedEndingBalance,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: tokens.brandPrimaryText,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.38,
                  ),
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Text(
                      body,
                      style: AppTypography.bodyMedium(
                              color: AppColors.textSecondaryLight)
                          .copyWith(height: 1.5, fontSize: 14.5),
                    ),
                  ),
                ),
                if (voucherCode != null && voucherCode.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: tokens.buttonSecondaryBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: tokens.buttonOutlinedBorder
                            .withValues(alpha: 0.30),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(CupertinoIcons.ticket_fill,
                            size: 18, color: tokens.brandPrimaryText),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Mã ưu đãi: $voucherCode',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                              color: tokens.brandPrimaryText,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: voucherCode));
                            HapticFeedback.selectionClick();
                            AppAlerts.showSuccess(
                              sheetCtx,
                              'Đã sao chép mã $voucherCode.',
                              title: 'Sao chép thành công',
                            );
                          },
                          child: const Text('Sao chép'),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(46),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text('Đóng'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(sheetCtx).pop();
                          if (AppSession.unlocked) {
                            context.push(isBalance
                                ? '/history'
                                : (isPromo
                                    ? '/promotions'
                                    : '/settings/security'));
                          } else {
                            _navigateToLogin();
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size.fromHeight(46),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          AppSession.unlocked
                              ? (isBalance
                                  ? 'Lịch sử GD'
                                  : (isPromo ? 'Xem ưu đãi' : 'Bảo mật'))
                              : 'Đăng nhập ngay',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildContent(List<Map<String, dynamic>> currentList) {
    final tokens = SenThemeTokens.of(context);
    // M-01: Tab Khuyến mãi & Hệ thống chưa có backend producer (BE-REQ-PROMO)
    if ((_selectedTab == 1 || _selectedTab == 2) &&
        !BackendCapabilities.promoAndSystemNotifications) {
      final tabName = _selectedTab == 1 ? 'Khuyến mãi' : 'Hệ thống';
      return RefreshIndicator(
        onRefresh: () => _loadNotifications(targetTab: _selectedTab),
        color: tokens.brandPrimary,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
          children: [
            SizedBox(height: MediaQuery.sizeOf(context).height * 0.15),
            Center(
              child: GlassContainer.card(
                shape: const LiquidRoundedSuperellipse(borderRadius: 24),
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                settings: tokens.isDark
                    ? kGlassDarkCardClearMaterial
                    : kGlassCardClearMaterial,
                useOwnLayer: true,
                quality: GlassQuality.premium,
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: (_selectedTab == 1
                                  ? AppColors.accentGold
                                  : AppColors.vividTeal)
                              .withOpacity(0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _selectedTab == 1
                              ? CupertinoIcons.gift_fill
                              : CupertinoIcons.bell_fill,
                          size: 40,
                          color: _selectedTab == 1
                              ? AppColors.accentGold
                              : AppColors.emeraldGreenLight,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Tính năng sắp ra mắt',
                        style: AppTypography.titleMedium(
                            color: tokens.pageTextPrimary),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Kênh thông báo $tabName sẽ sớm được cập nhật. Quý khách vui lòng quay lại sau.',
                        style: AppTypography.bodySmall(
                            color: tokens.pageTextSecondary),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
              ),
            ),
          ],
        ),
      );
    }

    if (_loadingTabs.contains(_selectedTab)) {
      return const SenListSkeleton(
        itemCount: 6,
        padding: EdgeInsets.fromLTRB(16, 12, 16, 100),
      );
    }

    // Bảo mật: Tab 0 (Biến động số dư cá nhân) luôn yêu cầu đăng nhập & mở khóa phiên
    if (!_isLoggedIn && _selectedTab == 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: GlassContainer.card(
            shape: const LiquidRoundedSuperellipse(borderRadius: 24),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            settings: tokens.isDark
                ? kGlassDarkCardClearMaterial
                : kGlassCardClearMaterial,
            useOwnLayer: true,
            quality: GlassQuality.premium,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(CupertinoIcons.lock_shield_fill,
                    size: 46, color: tokens.brandPrimaryText),
                const SizedBox(height: 16),
                Text('Đăng nhập để xem biến động số dư',
                    textAlign: TextAlign.center,
                    style: AppTypography.titleMedium(
                        color: tokens.pageTextPrimary)),
                const SizedBox(height: 8),
                Text(
                  'Thông báo khuyến mãi & hệ thống có thể xem ngay ở 2 mục bên cạnh. Để xem biến động số dư cá nhân, vui lòng đăng nhập tài khoản (chưa đăng xuất vẫn xem lại được từ màn hình khóa).',
                  style: AppTypography.bodySmall(
                      color: tokens.pageTextSecondary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: _navigateToLogin,
                  child: const Text('Đăng nhập ngay'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (currentList.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _loadNotifications(targetTab: _selectedTab),
        color: tokens.brandPrimary,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(height: MediaQuery.sizeOf(context).height * 0.22),
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _selectedTab == 0
                          ? CupertinoIcons.arrow_up_arrow_down_circle
                          : CupertinoIcons.bell_slash,
                      size: 56,
                      color: AppColors.textMutedLight.withOpacity(0.5),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      _selectedTab == 0
                          ? 'Chưa có biến động số dư nào'
                          : (_publicLoadError != null && !_isLoggedIn)
                              ? 'Không thể tải thông báo công khai'
                              : 'Chưa có thông báo nào trong mục này',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodyMedium(
                          color: AppColors.textMutedLight),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      (_publicLoadError != null && !_isLoggedIn)
                          ? 'Vui lòng kiểm tra kết nối mạng và kéo xuống thử lại'
                          : 'Kéo xuống để cập nhật từ máy chủ',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySmall(
                          color: AppColors.textMutedLight.withOpacity(0.65)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return GlassBackdropGroup(
      child: RefreshIndicator(
        onRefresh: () => _loadNotifications(targetTab: _selectedTab),
        color: tokens.brandPrimary,
        child: ListView.builder(
          cacheExtent: 220,
          addAutomaticKeepAlives: false,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: EdgeInsets.fromLTRB(
            20,
            10,
            20,
            32 + MediaQuery.paddingOf(context).bottom,
          ),
          itemCount: currentList.length + (!_isLoggedIn ? 1 : 0),
          itemBuilder: (context, idx) {
            if (!_isLoggedIn && idx == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.82),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: tokens.brandPrimary.withValues(alpha: 0.16),
                      width: 0.6,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(CupertinoIcons.info_circle_fill,
                          size: 18, color: tokens.brandPrimaryText),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Đang xem thông báo công khai từ SenBank',
                          style: AppTypography.bodySmall(
                            color: AppColors.textPrimaryLight,
                          ).copyWith(
                              fontWeight: FontWeight.w500, fontSize: 12.5),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: _navigateToLogin,
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: tokens.buttonPrimaryBg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Đăng nhập',
                            style: TextStyle(
                              color: tokens.buttonPrimaryFg,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }
            final itemIdx = !_isLoggedIn ? idx - 1 : idx;
            final item = currentList[itemIdx];
            return _NotificationListItem(
              key: ValueKey<String>(_notificationItemKey(item, itemIdx)),
              item: item,
              selectedTab: _selectedTab,
              isLoggedIn: _isLoggedIn,
              remoteDataSource: widget.remoteDataSource,
              onOpenPublicDetail: () => _showPublicNotificationDetail(
                item,
                tabIndex: _selectedTab,
              ),
              glassSettings: tokens.isDark
                  ? kGlassDarkCardClearMaterial
                  : kGlassCardClearMaterial,
              formatTimeFallback: _formatNotifTime,
            );
          },
        ),
      ),
    );
  }

  Widget _buildTab(int index, String label) {
    final tokens = SenThemeTokens.of(context);
    final isSelected = _selectedTab == index;
    return Expanded(
      child: ChoiceChip(
        showCheckmark: false,
        shape: const StadiumBorder(),
        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        label: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                color: isSelected
                    ? tokens.chipSelectedFg
                    : tokens.pageTextPrimary,
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
        selected: isSelected,
        onSelected: (val) {
          if (_selectedTab != index) {
            HapticFeedback.selectionClick();
            setState(() {
              _userSelectedTab = true;
              _selectedTab = index;
            });
            _ensureTabLoaded(index);
          }
        },
        backgroundColor: Colors.white.withValues(alpha: 0.92),
        selectedColor: tokens.chipSelectedBg,
        side: BorderSide(
          color: isSelected
              ? tokens.chipSelectedBorder
              : Colors.black.withValues(alpha: 0.06),
          width: isSelected ? 1.2 : 0.6,
        ),
        shadowColor: tokens.buttonShadow.withValues(alpha: 0.25),
        elevation: isSelected ? 2 : 0,
      ),
    );
  }
}

class _NotificationListItem extends StatefulWidget {
  const _NotificationListItem({
    super.key,
    required this.item,
    required this.selectedTab,
    required this.isLoggedIn,
    required this.glassSettings,
    required this.formatTimeFallback,
    required this.onOpenPublicDetail,
    this.remoteDataSource,
  });

  final Map<String, dynamic> item;
  final int selectedTab;
  final bool isLoggedIn;
  final LiquidGlassSettings glassSettings;
  final String Function(String? raw) formatTimeFallback;
  final VoidCallback onOpenPublicDetail;
  final NotificationRemoteDataSource? remoteDataSource;

  @override
  State<_NotificationListItem> createState() => _NotificationListItemState();
}

class _NotificationListItemState extends State<_NotificationListItem> {
  static const _kCardShape = LiquidRoundedSuperellipse(borderRadius: 20);
  static const _kTapRadius = BorderRadius.all(Radius.circular(16));
  static const _kTimeTextStyle = TextStyle(
    fontSize: 11,
    color: AppColors.textMutedLight,
  );

  late final ValueNotifier<bool> _isReadNotifier;

  bool _readFlag(Map<String, dynamic> item) =>
      (item['isRead'] ?? item['read'] ?? false) == true;

  @override
  void initState() {
    super.initState();
    _isReadNotifier = ValueNotifier<bool>(_readFlag(widget.item));
  }

  @override
  void didUpdateWidget(_NotificationListItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextRead = _readFlag(widget.item);
    if (_isReadNotifier.value != nextRead) {
      _isReadNotifier.value = nextRead;
    }
  }

  @override
  void dispose() {
    _isReadNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final isBalance = widget.selectedTab == 0;
    final amount = (item['amount'] as num?)?.toDouble() ?? 0.0;
    final bodyStr = (item['_bodyStr'] ??
            item['content'] ??
            item['body'] ??
            item['message'] ??
            '')
        .toString();
    final titleStr = (item['_titleStr'] ?? item['title'] ?? '').toString();
    final timeStr = (item['_timeStr'] ?? item['time'] ?? '').toString();
    final txIdStr = (item['_txIdStr'] ?? item['txId'] ?? '').toString();
    final isPositive =
        (item['_isPositive'] as bool?) ?? (amount > 0 || bodyStr.contains('PS: +'));
    final formattedTime = (item['_formattedTime'] as String?) ??
        widget.formatTimeFallback(timeStr);
    final formattedAmount = (item['_formattedAmount'] as String?) ??
        (amount != 0
            ? '${isPositive ? "+" : "-"}${CurrencyFormatter.formatVND(amount.abs())}'
            : '');
    String? formattedEndingBalance = item['_formattedEndingBalance'] as String?;
    if (formattedEndingBalance == null &&
        isBalance &&
        item['endingBalance'] != null &&
        item['endingBalance'].toString().isNotEmpty) {
      formattedEndingBalance =
          'Số dư sau GD: ${CurrencyFormatter.formatVND(double.tryParse(item['endingBalance'].toString()) ?? 0)}';
    }

    final tokens = SenThemeTokens.of(context);
    final staticFooter = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isBalance && formattedEndingBalance != null) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: tokens.buttonSecondaryBg,
              borderRadius: const BorderRadius.all(Radius.circular(10)),
              border: Border.all(
                color: tokens.buttonOutlinedBorder.withValues(alpha: 0.25),
              ),
            ),
            child: Text(
              formattedEndingBalance,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: tokens.brandPrimaryText,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                formattedTime,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _kTimeTextStyle,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Xem chi tiết ›',
              style: TextStyle(
                fontSize: 11,
                color: tokens.brandPrimaryText,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: RepaintBoundary(
        child: GlassContainer.card(
          shape: _kCardShape,
          padding: const EdgeInsets.all(6),
          clipBehavior: Clip.none,
          settings: widget.glassSettings,
          useOwnLayer: true,
          quality: GlassQuality.standard,
          child: Material(
          type: MaterialType.transparency,
          child: ValueListenableBuilder<bool>(
            valueListenable: _isReadNotifier,
            child: staticFooter,
            builder: (context, isRead, footerChild) {
              return InkWell(
                borderRadius: _kTapRadius,
                onTap: () {
                  HapticFeedback.lightImpact();
                  if (!isRead) {
                    item['isRead'] = true;
                    item['read'] = true;
                    _isReadNotifier.value = true;
                    final id = item['id']?.toString();
                    if (widget.isLoggedIn &&
                        id != null &&
                        id.isNotEmpty &&
                        !id.startsWith('live-')) {
                      (widget.remoteDataSource ?? NotificationRemoteDataSource())
                          .markRead(id)
                          .catchError((_) {});
                    }
                  }
                  if (isBalance) {
                    if (!AppSession.unlocked) {
                      widget.onOpenPublicDetail();
                      return;
                    }
                    final uri = Uri(
                      path: '/history/detail',
                      queryParameters: {
                        'id': txIdStr,
                        'title': titleStr,
                        'amount': amount.toString(),
                        'time': timeStr,
                        'note': bodyStr,
                      },
                    );
                    context.push(uri.toString());
                  } else {
                    widget.onOpenPublicDetail();
                  }
                },
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (!isBalance) ...[
                        SizedBox(
                          width: 40,
                          height: 40,
                          child: Stack(
                            children: [
                              CircleAvatar(
                                backgroundColor:
                                    tokens.brandPrimary.withValues(alpha: 0.16),
                                child: Icon(
                                  widget.selectedTab == 1
                                      ? CupertinoIcons.gift_fill
                                      : CupertinoIcons.bell_fill,
                                  color: tokens.brandPrimary,
                                  size: 20,
                                ),
                              ),
                              if (!isRead)
                                Positioned(
                                  top: 0,
                                  right: 0,
                                  child: Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: tokens.brandPrimary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    titleStr,
                                    style: AppTypography.titleMedium(
                                      color: isRead
                                          ? tokens.pageTextSecondary
                                          : tokens.pageTextPrimary,
                                    ).copyWith(
                                      fontWeight: isRead
                                          ? FontWeight.w500
                                          : FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (isBalance && formattedAmount.isNotEmpty)
                                  Text(
                                    formattedAmount,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: isPositive
                                          ? (tokens.isDark
                                              ? AppColors.emeraldGreenLight
                                              : AppColors.successTextLight)
                                          : (tokens.isDark
                                              ? const Color(0xFFFF6B73)
                                              : AppColors.errorText),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              bodyStr,
                              style: AppTypography.bodySmall(
                                color: isRead
                                    ? AppColors.textMutedLight
                                    : AppColors.textSecondaryLight,
                              ).copyWith(height: 1.35),
                            ),
                            if (footerChild != null) footerChild,
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        ),
      ),
    );
  }
}
