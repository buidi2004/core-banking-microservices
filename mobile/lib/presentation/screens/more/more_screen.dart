import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_motion.dart';
import 'package:sen_hong_bank/core/theme/app_typography.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sen_hong_bank/data/datasources/auth_local_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/auth_remote_datasource.dart';
import 'package:sen_hong_bank/core/storage/app_session.dart';
import 'package:sen_hong_bank/presentation/widgets/animated_service_icon.dart';
import 'package:sen_hong_bank/presentation/widgets/app_bar_seam_fade.dart';
import 'package:sen_hong_bank/presentation/widgets/motion_effects.dart';

class _MoreCatalogItem {
  const _MoreCatalogItem({
    required this.id,
    required this.title,
    required this.sub,
    required this.icon,
    required this.category,
    required this.keywords,
    required this.route,
  });

  final String id;
  final String title;
  final String sub;
  final IconData icon;
  final String category;
  final List<String> keywords;
  final String route;

  bool matches(String query) {
    if (title.toLowerCase().contains(query) ||
        sub.toLowerCase().contains(query)) {
      return true;
    }
    return keywords.any((k) => k.contains(query));
  }
}

class _MoreQuickAction {
  const _MoreQuickAction({
    required this.label,
    required this.icon,
    required this.motion,
    required this.route,
  });

  final String label;
  final IconData icon;
  final ServiceIconMotion motion;
  final String route;
}

class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key});

  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ValueNotifier<String> _searchQueryNotifier = ValueNotifier<String>('');
  int _easterEggTapCount = 0;

  @override
  void dispose() {
    _searchQueryNotifier.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  static const List<_MoreCatalogItem> _catalog = [
    // 1. Quản lý thẻ
    _MoreCatalogItem(
      id: 'cards',
      title: 'Quản lý thẻ Sen Hồng (Visa / Napas)',
      sub: 'Khóa/mở thẻ, hạn mức thanh toán, đổi PIN thẻ',
      icon: LucideIcons.creditCard,
      category: 'Tài chính & Nguồn tiền',
      keywords: [
        'the',
        'thẻ',
        'visa',
        'napas',
        'khoa the',
        'pin the',
        'the tin dung',
        'the ghi no'
      ],
      route: '/cards',
    ),
    // 2. Tiết kiệm
    _MoreCatalogItem(
      id: 'savings',
      title: 'Tiết kiệm Sen Lộc Phát Online',
      sub: 'Lãi suất dẫn đầu tới 7.4%/năm, tất toán 24/7',
      icon: LucideIcons.landmark,
      category: 'Tài chính & Nguồn tiền',
      keywords: [
        'tiet kiem',
        'tiết kiệm',
        'lai suat',
        'lãi suất',
        'sen loc phat',
        'gui tien',
        'so tiet kiem'
      ],
      route: '/bills/savings',
    ),
    // 3. Hạn mức & KYC
    _MoreCatalogItem(
      id: 'kyc-level',
      title: 'Hạn mức giao dịch & Cấp độ eKYC',
      sub: '100 triệu/ngày • Nâng cấp Cấp 3 không giới hạn',
      icon: LucideIcons.barChart2,
      category: 'Tài chính & Nguồn tiền',
      keywords: [
        'han muc',
        'hạn mức',
        'kyc',
        'cap do',
        'nang cap',
        'dinh danh',
        'level'
      ],
      route: '/profile/kyc-level',
    ),
    // 4. Hồ sơ CCCD
    _MoreCatalogItem(
      id: 'identity',
      title: 'Hồ sơ CCCD & Sinh trắc học',
      sub: 'Đối soát chip C06 Quyết định 2345/QĐ-NHNN',
      icon: LucideIcons.fileText,
      category: 'Tài chính & Nguồn tiền',
      keywords: [
        'cccd',
        'can cuoc',
        'sinh trac hoc',
        'c06',
        'qd 2345',
        'khuon mat',
        'khuôn mặt'
      ],
      route: '/profile/identity-document',
    ),
    // 5. Vay tiêu dùng
    _MoreCatalogItem(
      id: 'quick-loan',
      title: 'Vay tiêu dùng siêu tốc',
      sub: 'Hạn mức duyệt sẵn đến 50 triệu giải ngân 5 phút',
      icon: LucideIcons.zap,
      category: 'Tài chính & Nguồn tiền',
      keywords: [
        'vay',
        'vay tieu dung',
        'tin chap',
        'tin chấp',
        'lai suat',
        'muon tien',
        'loan'
      ],
      route: '/bills/quick-loan',
    ),
    // 6. Ngân hàng liên kết
    _MoreCatalogItem(
      id: 'bank-cards',
      title: 'Tài khoản ngân hàng liên kết',
      sub: 'Nạp rút tiền nhanh 24/7 qua Napas & VietQR',
      icon: LucideIcons.building2,
      category: 'Tài chính & Nguồn tiền',
      keywords: [
        'ngan hang',
        'ngân hàng',
        'lien ket',
        'nap',
        'rut',
        'tai khoan',
        'napas',
        'vietqr'
      ],
      route: '/bank-cards',
    ),
    // 7. Danh bạ thụ hưởng
    _MoreCatalogItem(
      id: 'beneficiaries',
      title: 'Danh bạ người thụ hưởng',
      sub: 'Quản lý tài khoản chuyển tiền đã lưu',
      icon: LucideIcons.users,
      category: 'Tài chính & Nguồn tiền',
      keywords: [
        'danh ba',
        'danh bạ',
        'thu huong',
        'thụ hưởng',
        'nguoi quen',
        'so tai khoan'
      ],
      route: '/beneficiaries',
    ),
    // 8. Vé số Vietlott
    _MoreCatalogItem(
      id: 'lottery',
      title: 'Vé số Vietlott Online',
      sub: 'Mega 6/45, Power 6/55, Keno trúng thưởng tự động',
      icon: LucideIcons.ticket,
      category: 'Dịch vụ & Tiện ích đời sống',
      keywords: [
        've so',
        'vé số',
        'vietlott',
        'mega',
        'power',
        'keno',
        'so so',
        'xổ số'
      ],
      route: '/bills/lottery',
    ),
    // 9. Nạp tiền điện thoại
    _MoreCatalogItem(
      id: 'phone-recharge',
      title: 'Nạp tiền điện thoại (Top-up)',
      sub: 'Chiết khấu tới 3% cho Viettel, VinaPhone, MobiFone',
      icon: LucideIcons.smartphone,
      category: 'Dịch vụ & Tiện ích đời sống',
      keywords: [
        'nap tien dien thoai',
        'nạp tiền',
        'the cao',
        'topup',
        'viettel',
        'vinaphone',
        'mobifone',
        'data 4g'
      ],
      route: '/bills/phone-recharge',
    ),
    // 10. Thanh toán hóa đơn
    _MoreCatalogItem(
      id: 'bills',
      title: 'Thanh toán hóa đơn thiết yếu',
      sub: 'Điện EVN, Nước sinh hoạt, Internet, Truyền hình cáp',
      icon: LucideIcons.receipt,
      category: 'Dịch vụ & Tiện ích đời sống',
      keywords: [
        'hoa don',
        'hóa đơn',
        'dien',
        'điện',
        'nuoc',
        'nước',
        'internet',
        'evn',
        'truyen hinh'
      ],
      route: '/bills',
    ),
    // 11. Giới thiệu bạn bè
    _MoreCatalogItem(
      id: 'referral',
      title: 'Giới thiệu bạn bè nhận thưởng',
      sub: 'Nhận 50.000đ khi mời bạn mới đăng ký thành công',
      icon: LucideIcons.gift,
      category: 'Dịch vụ & Tiện ích đời sống',
      keywords: [
        'gioi thieu',
        'giới thiệu',
        'ban be',
        'hoa hong',
        'thuong',
        'qua tang',
        'referral'
      ],
      route: '/referral',
    ),
    // 12. Cài đặt bảo mật & Smart OTP
    _MoreCatalogItem(
      id: 'security',
      title: 'Cài đặt bảo mật & Smart OTP',
      sub: 'Xác thực sinh trắc học FaceID, PIN 6 số, PKI',
      icon: LucideIcons.badgeCheck,
      category: 'Bảo mật & Cấu hình ứng dụng',
      keywords: [
        'bao mat',
        'bảo mật',
        'smart otp',
        'faceid',
        'biometric',
        'pki',
        'chu ky so'
      ],
      route: '/settings/security',
    ),
    // 13. Đổi mã PIN giao dịch
    _MoreCatalogItem(
      id: 'change-pin',
      title: 'Đổi mã PIN giao dịch bảo mật',
      sub: 'Cập nhật mã PIN 6 số với bàn phím số xáo trộn',
      icon: LucideIcons.keyRound,
      category: 'Bảo mật & Cấu hình ứng dụng',
      keywords: [
        'doi pin',
        'đổi pin',
        'ma pin',
        'mat khau',
        'giao dich',
        'passcode'
      ],
      route: '/settings/change-pin',
    ),
    // 14. Xác thực Chip CCCD qua NFC
    _MoreCatalogItem(
      id: 'nfc',
      title: 'Xác thực Chip CCCD (NFC)',
      sub: 'Quét chip đối soát căn cước chuẩn QĐ 2345/QĐ-NHNN',
      icon: LucideIcons.nfc,
      category: 'Bảo mật & Cấu hình ứng dụng',
      keywords: ['nfc', 'quet chip', 'cccd gắn chip', 'xac thuc chip', 'c06'],
      route: '/profile/nfc-reader',
    ),
    // 15. Cài đặt thông báo
    _MoreCatalogItem(
      id: 'notifications-settings',
      title: 'Cài đặt thông báo & Chuông Ting Ting',
      sub: 'Quản lý thông báo OTT, SMS biến động số dư',
      icon: LucideIcons.bell,
      category: 'Bảo mật & Cấu hình ứng dụng',
      keywords: [
        'thong bao',
        'thông báo',
        'ting ting',
        'sms',
        'ott',
        'bien dong so du'
      ],
      route: '/notifications/settings',
    ),
    // 16. Quản lý thiết bị đăng nhập
    _MoreCatalogItem(
      id: 'devices',
      title: 'Quản lý phiên & Thiết bị đăng nhập',
      sub: 'Kiểm soát các điện thoại đăng nhập, đăng xuất từ xa',
      icon: LucideIcons.smartphone,
      category: 'Bảo mật & Cấu hình ứng dụng',
      keywords: [
        'thiet bi',
        'thiết bị',
        'dang nhap',
        'dang xuat tu xa',
        'phien',
        'device'
      ],
      route: '/settings/devices',
    ),
    // 17. Tùy biến giao diện Liquid Glass
    _MoreCatalogItem(
      id: 'theme',
      title: 'Giao diện Liquid Glass & Hiệu ứng',
      sub: 'Tùy biến bảng màu đại dương và độ mờ kính thủy tinh',
      icon: LucideIcons.palette,
      category: 'Bảo mật & Cấu hình ứng dụng',
      keywords: [
        'giao dien',
        'giao diện',
        'hinh nen',
        'hero',
        'banner',
        'anh bia',
        'ảnh bìa',
        'liquid glass',
        'dark mode',
        'theme',
        'mau sac'
      ],
      route: '/settings',
    ),
    // 18. Hotline & Help Center
    _MoreCatalogItem(
      id: 'help-center',
      title: 'Trung tâm trợ giúp & Hotline 24/7',
      sub: 'Tổng đài 1900 6688 • Khóa thẻ và tài khoản khẩn cấp',
      icon: LucideIcons.phoneCall,
      category: 'Trợ giúp & Pháp lý ngân hàng',
      keywords: [
        'tro giup',
        'trợ giúp',
        'hotline',
        'tong dai',
        'khoa the',
        'khẩn cấp',
        'support',
        'cskh'
      ],
      route: '/support/help-center',
    ),
    // 19. Live Chat & Trợ lý AI
    _MoreCatalogItem(
      id: 'live-chat',
      title: 'Trợ lý AI & Hỗ trợ trực tuyến',
      sub: 'Tư vấn tài chính 24/7, tra cứu số dư & biểu phí tức thì',
      icon: LucideIcons.bot,
      category: 'Trợ giúp & Pháp lý ngân hàng',
      keywords: [
        'ai',
        'tro ly',
        'live chat',
        'chat',
        'tu van',
        'chuyen vien',
        'ho tro',
        'tin nhan'
      ],
      route: '/support/live-chat',
    ),
    // 20. Điều khoản dịch vụ
    _MoreCatalogItem(
      id: 'terms',
      title: 'Điều khoản dịch vụ & Giấy phép NHNN',
      sub: 'Quy chế sử dụng dịch vụ ngân hàng số và quyền riêng tư',
      icon: LucideIcons.fileText,
      category: 'Trợ giúp & Pháp lý ngân hàng',
      keywords: [
        'dieu khoan',
        'điều khoản',
        'phap ly',
        'giay phep',
        'nhnn',
        'chinh sach',
        'nghi dinh 13'
      ],
      route: '/auth/terms',
    ),
  ];

  static final List<_MoreCatalogItem> _financeItems = List.unmodifiable(
    _catalog.where((i) => i.category == 'Tài chính & Nguồn tiền'),
  );
  static final List<_MoreCatalogItem> _lifestyleItems = List.unmodifiable(
    _catalog.where((i) => i.category == 'Dịch vụ & Tiện ích đời sống'),
  );
  static final List<_MoreCatalogItem> _securityItems = List.unmodifiable(
    _catalog.where((i) => i.category == 'Bảo mật & Cấu hình ứng dụng'),
  );
  static final List<_MoreCatalogItem> _supportItems = List.unmodifiable(
    _catalog.where((i) => i.category == 'Trợ giúp & Pháp lý ngân hàng'),
  );

  static const List<_MoreQuickAction> _quickActions = [
    _MoreQuickAction(
      label: 'Thẻ Sen Hồng',
      icon: LucideIcons.creditCard,
      motion: ServiceIconMotion.tiltRight,
      route: '/cards',
    ),
    _MoreQuickAction(
      label: 'Tiết Kiệm',
      icon: LucideIcons.landmark,
      motion: ServiceIconMotion.coinSpin,
      route: '/bills/savings',
    ),
    _MoreQuickAction(
      label: 'Vay Siêu Tốc',
      icon: LucideIcons.zap,
      motion: ServiceIconMotion.flightTakeoff,
      route: '/bills/quick-loan',
    ),
    _MoreQuickAction(
      label: 'Hóa Đơn',
      icon: LucideIcons.receipt,
      motion: ServiceIconMotion.bounceLift,
      route: '/bills',
    ),
    _MoreQuickAction(
      label: 'Nạp ĐT (Top-up)',
      icon: LucideIcons.smartphone,
      motion: ServiceIconMotion.pulsePop,
      route: '/bills/phone-recharge',
    ),
    _MoreQuickAction(
      label: 'Vé Vietlott',
      icon: LucideIcons.ticket,
      motion: ServiceIconMotion.coinSpin,
      route: '/bills/lottery',
    ),
    _MoreQuickAction(
      label: 'Liên Kết NH',
      icon: LucideIcons.building2,
      motion: ServiceIconMotion.bounceLift,
      route: '/bank-cards',
    ),
    _MoreQuickAction(
      label: 'Danh Bạ',
      icon: LucideIcons.users,
      motion: ServiceIconMotion.pulsePop,
      route: '/beneficiaries',
    ),
  ];

  void _showDeveloperDiagnosticsModal() {
    showCupertinoModalPopup<void>(
      context: context,
      builder: (BuildContext ctx) {
        final tokens = SenThemeTokens.of(ctx);
        return CupertinoActionSheet(
          title: const Text('Công Cụ Phát Triển & Chẩn Đoán Hệ Thống',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          message: const Text(
              'Các tùy chọn dành cho kiểm thử viên và kỹ sư hệ thống Sen Hồng'),
          actions: <CupertinoActionSheetAction>[
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.pop(ctx);
                context.push('/splash');
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(CupertinoIcons.sparkles,
                      color: tokens.brandPrimaryText, size: 20),
                  const SizedBox(width: 8),
                  const Text('Trải nghiệm màn mở đầu Hoa Sen Nở (/splash)'),
                ],
              ),
            ),
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.pop(ctx);
                context.push('/settings/config');
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(CupertinoIcons.antenna_radiowaves_left_right,
                      color: tokens.brandPrimaryText, size: 20),
                  const SizedBox(width: 8),
                  const Text(
                      'Cấu hình Gateway & Server Backend (/settings/config)'),
                ],
              ),
            ),
          ],
          cancelButton: CupertinoActionSheetAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đóng',
                style: TextStyle(
                    color: AppColors.textPrimaryLight,
                    fontWeight: FontWeight.bold)),
          ),
        );
      },
    );
  }

  void _handleLogout() {
    HapticFeedback.mediumImpact();
    showCupertinoModalPopup<void>(
      context: context,
      builder: (ctx) {
        final tokens = SenThemeTokens.of(ctx);
        return CupertinoActionSheet(
          title: const Text(
            'Đăng Xuất Tài Khoản?',
            style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimaryLight),
          ),
          message: const Text(
            'Bạn có chắc chắn muốn đăng xuất khỏi tài khoản Sen Hồng Bank trên thiết bị này?',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondaryLight),
          ),
          actions: [
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () async {
                HapticFeedback.mediumImpact();
                Navigator.pop(ctx);
                AppSession.unlocked = false;
                try {
                  final prefs = await SharedPreferences.getInstance();
                  final localAuth = AuthLocalDataSourceImpl(prefs: prefs);
                  final authRemote = AuthRemoteDataSource(local: localAuth);
                  await authRemote.logoutImmediate();
                } catch (e) {
                  debugPrint('[MoreScreen] Logout error: $e');
                }
                if (mounted) {
                  context.go('/auth/login');
                }
              },
              child: const Text('Đăng Xuất',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
          cancelButton: CupertinoActionSheetAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(ctx),
            child:
                Text('Hủy', style: TextStyle(color: tokens.brandPrimaryText)),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final searchBarSliver = SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      sliver: SliverToBoxAdapter(child: _buildSearchBar()),
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Tiện Ích & Dịch Vụ'),
        backgroundColor: Colors.transparent,
        flexibleSpace: const AppBarSeamFade(),
        actions: [
          IconButton(
            tooltip: 'Thông báo',
            icon: Icon(LucideIcons.bell,
                color: SenThemeTokens.of(context).pageTextPrimary, size: 20),
            onPressed: () {
              HapticFeedback.selectionClick();
              context.push('/notifications');
            },
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: ValueListenableBuilder<String>(
          valueListenable: _searchQueryNotifier,
          child: searchBarSliver,
          builder: (context, query, pinnedSearchSliver) {
            final List<Widget> bodySlivers;
            if (query.isEmpty) {
              bodySlivers = _buildDefaultSlivers(context);
            } else {
              final filtered = _catalog
                  .where((item) => item.matches(query))
                  .toList(growable: false);
              bodySlivers = _buildSearchResultSlivers(filtered, query);
            }

            return CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                pinnedSearchSliver!,
                ...bodySlivers,
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 110 + MediaQuery.paddingOf(context).bottom,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _buildDefaultSlivers(BuildContext context) {
    return [
      ..._buildQuickActionsSlivers(context),
      ..._buildGroupedSectionSlivers(
        sectionTitle: 'Tài chính & Nguồn tiền',
        items: _financeItems,
        topSpacing: 20,
      ),
      ..._buildGroupedSectionSlivers(
        sectionTitle: 'Tiện ích đời sống',
        items: _lifestyleItems,
        topSpacing: 16,
      ),
      ..._buildGroupedSectionSlivers(
        sectionTitle: 'Cài đặt chung',
        items: _securityItems,
        topSpacing: 16,
      ),
      ..._buildGroupedSectionSlivers(
        sectionTitle: 'Hỗ trợ & Hợp tác',
        items: _supportItems,
        topSpacing: 16,
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
        sliver: SliverToBoxAdapter(child: _buildLogoutButton()),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
        sliver: SliverToBoxAdapter(child: _buildBankingFooter()),
      ),
    ];
  }

  Widget _buildSearchBar() {
    final tokens = SenThemeTokens.of(context);
    return Container(
      decoration: BoxDecoration(
        color: tokens.isDark
            ? tokens.cardSurface
            : Colors.white.withOpacity(0.85),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: tokens.isDark
              ? tokens.cardBorder
              : Colors.white.withOpacity(0.5),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: CupertinoSearchTextField(
        controller: _searchCtrl,
        placeholder: 'Tìm kiếm tiện ích, dịch vụ, hóa đơn, bảo mật...',
        style: TextStyle(fontSize: 14, color: tokens.pageTextPrimary),
        placeholderStyle:
            TextStyle(fontSize: 13, color: tokens.pageTextMuted),
        backgroundColor: Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        onChanged: (val) {
          final normalized = val.trim().toLowerCase();
          if (normalized != _searchQueryNotifier.value) {
            _searchQueryNotifier.value = normalized;
          }
        },
        onSuffixTap: () {
          HapticFeedback.lightImpact();
          _searchCtrl.clear();
          _searchQueryNotifier.value = '';
        },
      ),
    );
  }

  List<Widget> _buildSearchResultSlivers(
      List<_MoreCatalogItem> filtered, String searchQuery) {
    final tokens = SenThemeTokens.of(context);
    if (filtered.isEmpty) {
      return [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
              alignment: Alignment.center,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: tokens.buttonSecondaryBg,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color:
                            tokens.buttonOutlinedBorder.withValues(alpha: 0.30),
                      ),
                    ),
                    child: Icon(LucideIcons.search,
                        size: 36, color: tokens.brandPrimary),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Không tìm thấy tiện ích',
                    style: AppTypography.titleMedium(
                            color: tokens.pageTextPrimary)
                        .copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Không có dịch vụ nào khớp với từ khóa "$searchQuery". Hãy thử tìm: thẻ, tiết kiệm, vay, hóa đơn, pin...',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 12,
                        color: tokens.pageTextSecondary,
                        height: 1.4),
                  ),
                ],
              ),
            ),
          ),
        ),
      ];
    }

    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
        sliver: SliverToBoxAdapter(
          child: Text(
            'KẾT QUẢ TÌM KIẾM (${filtered.length})',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: AppColors.textSecondaryLight,
            ),
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList.builder(
          itemCount: filtered.length,
          itemBuilder: (context, idx) {
            final item = filtered[idx];
            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  context.push(item.route);
                },
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                  child: Row(
                    children: [
                      Icon(
                        item.icon,
                        size: 22,
                        color: const Color(0xFF616161),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              item.title,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1F2937),
                                letterSpacing: -0.2,
                                height: 1.3,
                              ),
                            ),
                            if (item.sub.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                item.sub,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w400,
                                  color: AppColors.textSecondaryLight,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        LucideIcons.chevronRight,
                        size: 16,
                        color: Color(0xFF9E9E9E),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ];
  }

  List<Widget> _buildQuickActionsSlivers(BuildContext context) {
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
        sliver: SliverToBoxAdapter(
          child: Text(
            'Tiện ích trọng tâm',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: SenThemeTokens.of(context).pageTextPrimary,
              letterSpacing: -0.3,
            ),
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            mainAxisSpacing: 12,
            crossAxisSpacing: 8,
            childAspectRatio: 0.95,
          ),
          delegate: SliverChildBuilderDelegate(
            (ctx, index) {
              final item = _quickActions[index];
              final t = SenThemeTokens.of(ctx);
              return SoftPressScale(
                pressedScale: 0.94,
                spring: AppMotion.bouncySpring,
                child: InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    context.push(item.route);
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedServiceIcon(
                        motion: item.motion,
                        child: Icon(
                          item.icon,
                          color: t.isDark
                              ? t.accentGlow
                              : const Color(0xFF616161),
                          size: 24,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.label,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: t.pageTextPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
            childCount: _quickActions.length,
          ),
        ),
      ),
    ];
  }

  List<Widget> _buildGroupedSectionSlivers({
    required String sectionTitle,
    required List<_MoreCatalogItem> items,
    double topSpacing = 16,
  }) {
    return [
      SliverPadding(
        padding: EdgeInsets.fromLTRB(20, 20 + topSpacing, 20, 8),
        sliver: SliverToBoxAdapter(
          child: Text(
            sectionTitle,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: SenThemeTokens.of(context).pageTextPrimary,
              letterSpacing: -0.3,
            ),
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList.builder(
          itemCount: items.length,
          itemBuilder: (context, idx) {
            final item = items[idx];
            final tokens = SenThemeTokens.of(context);
            return SoftPressScale(
              pressedScale: 0.975,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    context.push(item.route);
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                    child: Row(
                      children: [
                        // Icon nét đơn độc lập (Bare Icon)
                        AnimatedServiceIcon(
                          motion: ServiceIconMotion.bounceLift,
                          child: Icon(
                            item.icon,
                            size: 22,
                            color: tokens.isDark
                                ? tokens.brandPrimaryText
                                : const Color(0xFF616161),
                          ),
                        ),
                        const SizedBox(width: 16),
                        // Khối văn bản Tiêu đề & Chú thích chuẩn Typography
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                item.title,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w600,
                                  color: tokens.pageTextPrimary,
                                  letterSpacing: -0.2,
                                  height: 1.3,
                                ),
                              ),
                              if (item.sub.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  item.sub,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w400,
                                    color: tokens.pageTextSecondary,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Mũi tên điều hướng mảnh
                        Icon(
                          LucideIcons.chevronRight,
                          size: 16,
                          color: tokens.isDark
                              ? Colors.white54
                              : const Color(0xFF9E9E9E),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ];
  }

  Widget _buildLogoutButton() {
    final tokens = SenThemeTokens.of(context);
    final dangerColor =
        tokens.isDark ? const Color(0xFFFF6B73) : AppColors.errorText;
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton.icon(
        onPressed: _handleLogout,
        icon: Icon(LucideIcons.logOut, color: dangerColor, size: 18),
        label: Text(
          'Đăng xuất tài khoản',
          style: AppTypography.titleSmall(color: dangerColor)
              .copyWith(fontWeight: FontWeight.w600),
        ),
        style: OutlinedButton.styleFrom(
          backgroundColor: tokens.isDark
              ? const Color(0xFF280D12)
              : Colors.white.withOpacity(0.85),
          side: BorderSide(color: dangerColor.withOpacity(0.45)),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
    );
  }

  Widget _buildBankingFooter() {
    final tokens = SenThemeTokens.of(context);
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(CupertinoIcons.suit_diamond_fill,
                size: 13, color: tokens.brandPrimaryText),
            const SizedBox(width: 6),
            Text(
              'SEN HỒNG DIGITAL BANK',
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                  color: tokens.pageTextPrimary,
                  letterSpacing: 0.8),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Giấy phép hoạt động số 88/GP-NHNN do Ngân hàng Nhà nước cấp\n'
          'Bảo hiểm tiền gửi Việt Nam (DIV) bảo trợ theo Luật các TCTD\n'
          'Hotline 24/7: 1900 6688 • contact@senbank.vn',
          textAlign: TextAlign.center,
          style: TextStyle(
              fontSize: 10, color: tokens.pageTextSecondary, height: 1.4),
        ),
        const SizedBox(height: 6),
        GestureDetector(
          onTap: () {
            _easterEggTapCount++;
            if (_easterEggTapCount >= 5) {
              _easterEggTapCount = 0;
              HapticFeedback.heavyImpact();
              _showDeveloperDiagnosticsModal();
            } else if (_easterEggTapCount >= 2) {
              HapticFeedback.selectionClick();
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: tokens.isDark
                  ? tokens.cardSurface
                  : Colors.white.withOpacity(0.55),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: tokens.isDark
                    ? tokens.cardBorder
                    : Colors.white.withOpacity(0.4),
                width: 0.5,
              ),
            ),
            child: Text(
              'Phiên bản 2.4.0 (Build 2026.10.21)',
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: tokens.pageTextMuted),
            ),
          ),
        ),
      ],
    );
  }
}
