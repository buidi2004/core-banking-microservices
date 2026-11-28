import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/constants/backend_capabilities.dart';
import 'package:sen_hong_bank/core/network/realtime_notification_service.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_typography.dart';
import 'package:sen_hong_bank/core/utils/currency_formatter.dart';
import 'package:sen_hong_bank/core/utils/notification_parser.dart';
import 'package:sen_hong_bank/data/datasources/auth_local_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/notification_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/wallet_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/presentation/widgets/app_alerts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sen_hong_bank/presentation/widgets/app_bar_seam_fade.dart';
import '../../widgets/glass_back_button.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  int _selectedTab = 0; // 0: Biến động số dư, 1: Khuyến mãi, 2: Hệ thống
  bool _isLoading = true;
  bool _isLoggedIn = true;

  // Dữ liệu thực tế 100% từ Backend — KHÔNG DÙNG MOCK DATA
  final List<Map<String, dynamic>> _balanceNotifs = [];
  final List<Map<String, dynamic>> _promoNotifs = [];
  final List<Map<String, dynamic>> _systemNotifs = [];

  StreamSubscription? _notifSub;
  Timer? _reconcileTimer;

  void _scheduleReconcile() {
    _reconcileTimer?.cancel();
    _reconcileTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) _loadNotifications(silent: true);
    });
  }

  @override
  void initState() {
    super.initState();
    _loadNotifications();
    _initRealtime();
  }

  void _initRealtime() async {
    final prefs = await SharedPreferences.getInstance();
    final local = AuthLocalDataSourceImpl(prefs: prefs);
    final token = await local.getAccessToken();
    const secureStorage = FlutterSecureStorage();
    final userId = await secureStorage.read(key: AppConstants.keyUserId);
    var walletId = await secureStorage.read(key: AppConstants.keyWalletId);
    if (walletId == null || walletId.isEmpty) {
      try {
        final wallet = await WalletRemoteDataSource().getMyWallet();
        walletId = wallet.walletId;
      } catch (_) {}
    }

    if (token != null) {
      RealtimeNotificationService().connect(
        walletId: walletId,
        userId: userId,
        accessToken: token,
      );
      _notifSub =
          RealtimeNotificationService().notificationStream.listen((data) {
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
          setState(() {
            _balanceNotifs[existingIndex]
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
          });
          return;
        }

        setState(() {
          _balanceNotifs.insert(0, {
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
          });
        });

        // Đồng bộ lại từ server sau khi notification đã được persist,
        // để lấy id thật (mark-as-read) và trạng thái chuẩn.
        _scheduleReconcile();
      });
    }
  }

  @override
  void dispose() {
    _reconcileTimer?.cancel();
    _notifSub?.cancel();
    super.dispose();
  }

  Future<void> _loadNotifications({bool silent = false}) async {
    if (!mounted) return;
    if (!silent) setState(() => _isLoading = true);

    final prefs = await SharedPreferences.getInstance();
    final token = await AuthLocalDataSourceImpl(prefs: prefs).getAccessToken();
    if (token == null || token.isEmpty) {
      if (!mounted) return;
      setState(() {
        _isLoggedIn = false;
        _isLoading = false;
      });
      return;
    }

    _isLoggedIn = true;
    try {
      final api = NotificationRemoteDataSource();
      if (!BackendCapabilities.promoAndSystemNotifications) {
        // M-01: Backend chỉ có producer cho BALANCE, không gọi 2 endpoint PROMOTION và SYSTEM trả rỗng
        final balanceResults = await api.getNotifications('BALANCE');
        if (!mounted) return;
        setState(() {
          _balanceNotifs
            ..clear()
            ..addAll(balanceResults);
          _promoNotifs.clear();
          _systemNotifs.clear();
          _isLoading = false;
        });
      } else {
        final results = await Future.wait([
          api.getNotifications('BALANCE'),
          api.getNotifications('PROMOTION'),
          api.getNotifications('SYSTEM'),
        ]);

        if (!mounted) return;
        setState(() {
          _balanceNotifs
            ..clear()
            ..addAll(results[0]);
          _promoNotifs
            ..clear()
            ..addAll(results[1]);
          _systemNotifs
            ..clear()
            ..addAll(results[2]);
          _isLoading = false;
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      AppAlerts.showError(
        context,
        extractErrorMessage(error),
        title: 'Lỗi tải thông báo',
      );
    }
  }

  String _formatNotifTime(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    try {
      final dt = DateTime.tryParse(raw);
      if (dt != null) {
        final local = dt.toLocal();
        return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')} ${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
      }
    } catch (_) {}
    return raw;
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
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: child,
                ),
                child: KeyedSubtree(
                  key: ValueKey('tab_${_selectedTab}_loading_$_isLoading'),
                  child: _buildContent(currentList),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(List<Map<String, dynamic>> currentList) {
    // M-01: Tab Khuyến mãi & Hệ thống chưa có backend producer (BE-REQ-PROMO)
    if ((_selectedTab == 1 || _selectedTab == 2) &&
        !BackendCapabilities.promoAndSystemNotifications) {
      final tabName = _selectedTab == 1 ? 'Khuyến mãi' : 'Hệ thống';
      return RefreshIndicator(
        onRefresh: _loadNotifications,
        color: AppColors.primary,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
          children: [
            SizedBox(height: MediaQuery.of(context).size.height * 0.15),
            Center(
              child: GlassContainer.card(
                shape: const LiquidRoundedSuperellipse(borderRadius: 24),
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                settings: kGlassCardClearMaterial,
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
                            color: AppColors.textPrimaryLight),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Kênh thông báo $tabName sẽ sớm được cập nhật. Quý khách vui lòng quay lại sau.',
                        style: AppTypography.bodySmall(
                            color: AppColors.textSecondaryLight),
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

    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primaryText),
      );
    }

    if (!_isLoggedIn) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: GlassContainer.card(
            shape: const LiquidRoundedSuperellipse(borderRadius: 24),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            settings: kGlassCardClearMaterial,
            useOwnLayer: true,
            quality: GlassQuality.premium,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(CupertinoIcons.lock,
                    size: 48, color: AppColors.primaryText),
                const SizedBox(height: 16),
                Text('Đăng nhập để xem thông báo',
                    style: AppTypography.titleMedium(
                        color: AppColors.textPrimaryLight)),
                const SizedBox(height: 8),
                Text(
                  'Xem biến động số dư, ưu đãi và tin tức hệ thống từ ngân hàng',
                  style: AppTypography.bodySmall(
                      color: AppColors.textSecondaryLight),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () => context.push('/auth/login'),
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
        onRefresh: _loadNotifications,
        color: AppColors.primary,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(height: MediaQuery.of(context).size.height * 0.25),
            Center(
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
                        : 'Chưa có thông báo nào trong mục này',
                    style: AppTypography.bodyMedium(
                        color: AppColors.textMutedLight),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Kéo xuống để cập nhật từ máy chủ',
                    style: AppTypography.bodySmall(
                        color: AppColors.textMutedLight.withOpacity(0.6)),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadNotifications,
      color: AppColors.primary,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
        itemCount: currentList.length,
        itemBuilder: (context, idx) {
          final item = currentList[idx];
          final isRead = (item['isRead'] ?? item['read'] ?? false) == true;
          final isBalance = _selectedTab == 0;
          final amount = (item['amount'] as num?)?.toDouble() ?? 0.0;
          final bodyStr =
              (item['content'] ?? item['body'] ?? item['message'] ?? '')
                  .toString();
          final titleStr = (item['title'] ?? '').toString();
          final timeStr = (item['time'] ?? '').toString();
          final txIdStr = (item['txId'] ?? '').toString();
          final isPositive = amount > 0 || bodyStr.contains('PS: +');

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: GlassContainer.card(
              shape: const LiquidRoundedSuperellipse(borderRadius: 20),
              padding: const EdgeInsets.all(6),
              clipBehavior: Clip.antiAlias,
              settings: kGlassCardClearMaterial,
              useOwnLayer: true,
              quality: GlassQuality.premium,
              child: Material(
                type: MaterialType.transparency,
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() {
                      item['isRead'] = true;
                      item['read'] = true;
                    });
                    final id = item['id']?.toString();
                    if (id != null &&
                        id.isNotEmpty &&
                        !id.startsWith('live-')) {
                      NotificationRemoteDataSource().markRead(id);
                    }
                    if (isBalance) {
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
                    } else if (_selectedTab == 1) {
                      context.push('/promotions');
                    } else {
                      context.push('/settings/security');
                    }
                  },
                  leading: isBalance
                      ? null
                      : Stack(
                          children: [
                            CircleAvatar(
                              backgroundColor:
                                  AppColors.primary.withOpacity(0.18),
                              child: Icon(
                                _selectedTab == 1
                                    ? CupertinoIcons.gift_fill
                                    : CupertinoIcons.bell_fill,
                                color: AppColors.primary,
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
                                  decoration: const BoxDecoration(
                                    color: AppColors.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                          ],
                        ),
                  title: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          titleStr,
                          style: AppTypography.titleMedium(
                            color: isRead
                                ? AppColors.textSecondaryLight
                                : AppColors.textPrimaryLight,
                          ).copyWith(
                              fontWeight:
                                  isRead ? FontWeight.w500 : FontWeight.bold,
                              fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isBalance && amount != 0)
                        Text(
                          '${isPositive ? "+" : "-"}${CurrencyFormatter.formatVND(amount.abs())}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isPositive
                                ? AppColors.successTextLight
                                : AppColors.errorText,
                          ),
                        ),
                    ],
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 6),
                      Text(
                        bodyStr,
                        style: AppTypography.bodySmall(
                          color: isRead
                              ? AppColors.textMutedLight
                              : AppColors.textSecondaryLight,
                        ).copyWith(height: 1.35),
                      ),
                      if (isBalance &&
                          item['endingBalance'] != null &&
                          item['endingBalance'].toString().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: AppColors.primary.withOpacity(0.15)),
                          ),
                          child: Text(
                            'Số dư sau GD: ${CurrencyFormatter.formatVND(double.tryParse(item['endingBalance'].toString()) ?? 0)}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primaryText,
                              fontFeatures: [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _formatNotifTime(timeStr),
                            style: const TextStyle(
                                fontSize: 11, color: AppColors.textMutedLight),
                          ),
                          const Text('Xem chi tiết ›',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.primaryText,
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTab(int index, String label) {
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
                color: isSelected ? Colors.white : AppColors.textPrimaryLight,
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
            setState(() => _selectedTab = index);
          }
        },
        backgroundColor: Colors.white.withValues(alpha: 0.92),
        selectedColor: AppColors.primary,
        side: BorderSide(
          color: isSelected
              ? AppColors.primary
              : Colors.black.withValues(alpha: 0.06),
          width: isSelected ? 1.2 : 0.6,
        ),
        shadowColor: AppColors.primary.withValues(alpha: 0.25),
        elevation: isSelected ? 2 : 0,
      ),
    );
  }
}
