import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_typography.dart';
import 'package:sen_hong_bank/presentation/widgets/app_bar_seam_fade.dart';

class TermsOfServiceScreen extends StatefulWidget {
  final bool isRegistrationGate;

  const TermsOfServiceScreen({
    super.key,
    this.isRegistrationGate = false,
  });

  @override
  State<TermsOfServiceScreen> createState() => _TermsOfServiceScreenState();
}

class _TermsOfServiceScreenState extends State<TermsOfServiceScreen> {
  final ScrollController _scrollController = ScrollController();
  bool _hasReachedBottom = false;
  double _scrollProgress = 0.0;
  bool _isAgreed = true;
  int _selectedCategoryIndex = 0;

  @override
  void initState() {
    super.initState();
    // Nếu là bước bắt buộc đăng ký, yêu cầu người dùng phải cuộn xuống đáy
    _hasReachedBottom = !widget.isRegistrationGate;
    _isAgreed = !widget.isRegistrationGate;
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncScrollState());
  }

  void _syncScrollState() {
    if (!mounted || !_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    if (maxScroll <= 40 && widget.isRegistrationGate && !_hasReachedBottom) {
      setState(() {
        _hasReachedBottom = true;
        _isAgreed = true;
        _scrollProgress = 1.0;
      });
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final current = _scrollController.position.pixels;
    if (maxScroll > 0) {
      final p = (current / maxScroll).clamp(0.0, 1.0);
      if ((p - _scrollProgress).abs() > 0.02) {
        setState(() => _scrollProgress = p);
      }
    }
    if (current >= maxScroll - 40) {
      if (!_hasReachedBottom) {
        setState(() {
          _hasReachedBottom = true;
          _isAgreed = true;
          _scrollProgress = 1.0;
        });
        HapticFeedback.mediumImpact();
      }
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  final List<String> _categories = const [
    'Toàn bộ điều khoản',
    'Bảo vệ dữ liệu (NĐ 13)',
    'Sinh trắc học (QĐ 2345)',
    'Hạn mức & Biểu phí',
    'Tra soát & Khiếu nại',
  ];

  void _downloadTermsPdf() {
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: AppColors.emeraldGreen,
        behavior: SnackBarBehavior.floating,
        content: Text(
            'Đang tải văn bản Điều khoản & Chính sách bảo mật (PDF, 2.4 MB)...'),
      ),
    );
  }

  void _contactLegalSupport() {
    HapticFeedback.selectionClick();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: AppColors.borderSubtle,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(CupertinoIcons.phone_circle_fill,
                        color: AppColors.primaryText, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Text('Phòng Pháp Chế & CSKH',
                      style:
                          AppTypography.titleLarge(color: AppColors.primaryText)),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'Nếu quý khách có thắc mắc hoặc yêu cầu giải thích về điều khoản sử dụng, chính sách xử lý dữ liệu cá nhân hay thủ tục tra soát khiếu nại, vui lòng liên hệ:',
                style: TextStyle(
                  fontSize: 13.5,
                  color: AppColors.textSecondaryLight,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 14),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(CupertinoIcons.phone_fill,
                    color: AppColors.successText),
                title: const Text('Hotline Pháp Lý 24/7',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                subtitle: const Text('1900 6868 (1.000đ/phút) • Nhánh 3'),
                trailing: ElevatedButton(
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        behavior: SnackBarBehavior.floating,
                        content: Text(
                            'Đang gọi Tổng đài Hỗ trợ Pháp lý Sen Hồng 1900 6868...'),
                      ),
                    );
                  },
                  child: const Text('Gọi ngay'),
                ),
              ),
              const Divider(height: 1, color: AppColors.dividerLight),
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading:
                    Icon(CupertinoIcons.mail, color: AppColors.primaryText),
                title: Text('Hộp Thư Tiếp Nhận Khiếu Nại',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                subtitle: Text('legal@senhongbank.vn'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _scrollToBottom() {
    HapticFeedback.selectionClick();
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(widget.isRegistrationGate
            ? 'Điều Khoản Mở Tài Khoản'
            : 'Điều Khoản Dịch Vụ'),
        backgroundColor: Colors.transparent,
        flexibleSpace: const AppBarSeamFade(),
        actions: [
          IconButton(
            tooltip: 'Tải văn bản PDF',
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            icon: const Icon(CupertinoIcons.arrow_down_doc_fill,
                color: AppColors.primaryText),
            onPressed: _downloadTermsPdf,
          ),
          IconButton(
            tooltip: 'Liên hệ pháp lý',
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            icon: const Icon(CupertinoIcons.question_circle_fill,
                color: AppColors.primaryText),
            onPressed: _contactLegalSupport,
          ),
        ],
      ),
      bottomNavigationBar:
          widget.isRegistrationGate ? _buildStickyBottomBar() : null,
      body: SafeArea(
        child: SingleChildScrollView(
          controller: _scrollController,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: EdgeInsets.fromLTRB(
              20, 12, 20, widget.isRegistrationGate ? 32 : 110),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.isRegistrationGate) ...[
                // Banner bắt buộc đọc điều khoản (WCAG AA contrast)
                Container(
                  padding: const EdgeInsets.all(14),
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: AppColors.successBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.successBorder,
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: const BoxDecoration(
                          color: AppColors.successText,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          CupertinoIcons.shield_lefthalf_fill,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'BƯỚC 1 • XÁC NHẬN THỎA THUẬN NGÂN HÀNG SỐ',
                              style: TextStyle(
                                color: AppColors.successText,
                                fontWeight: FontWeight.w700,
                                fontSize: 11.5,
                                letterSpacing: 0.3,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Theo Nghị định 13/2023/NĐ-CP & Thông tư 17/2024/TT-NHNN, quý khách vui lòng đọc và cuộn xuống cuối trang để chấp thuận điều khoản trước khi mở tài khoản ví.',
                              style: AppTypography.bodySmall(
                                color: AppColors.textPrimaryLight,
                              ).copyWith(height: 1.45),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Header Notice Card (tối giản, không trùng nút AppBar)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: const LinearGradient(
                    colors: [AppColors.deepNavy, AppColors.cardNavy],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.12),
                    width: 0.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: AppColors.bottomBarCyan.withOpacity(0.18),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(CupertinoIcons.shield_lefthalf_fill,
                              color: AppColors.bottomBarCyan, size: 18),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'CƠ SỞ PHÁP LÝ & AN NINH TÀI CHÍNH',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Hệ thống Ví điện tử và Dịch vụ Ngân hàng số Sen Hồng tuân thủ nghiêm ngặt theo Giấy phép Hoạt động Cung ứng Dịch vụ Trung gian Thanh toán do Ngân hàng Nhà nước Việt Nam cấp, Nghị định 13/2023/NĐ-CP và Quyết định 2345/QĐ-NHNN.',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _buildMetaBadge('Phiên bản 2.4'),
                        _buildMetaBadge('Hiệu lực 01/01/2026'),
                        _buildMetaBadge('QĐ 108/2026/QĐ-SHB'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Category filter pills
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: List.generate(_categories.length, (idx) {
                    final isSelected = _selectedCategoryIndex == idx;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedCategoryIndex = idx);
                            WidgetsBinding.instance
                                .addPostFrameCallback((_) => _syncScrollState());
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            constraints: const BoxConstraints(minHeight: 38),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primary
                                  : Colors.white.withOpacity(0.9),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.primary
                                    : Colors.black.withOpacity(0.08),
                                width: 0.8,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                _categories[idx],
                                style: TextStyle(
                                  color: isSelected
                                      ? Colors.white
                                      : AppColors.textPrimaryLight,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 16),

              // Terms Content Card
              GlassCard(
                quality: GlassQuality.minimal,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ĐIỀU KHOẢN & ĐIỀU KIỆN SỬ DỤNG VÍ ĐIỆN TỬ SEN HỒNG',
                        style:
                            AppTypography.titleLarge(color: AppColors.primaryText)
                                .copyWith(
                          fontWeight: FontWeight.w700,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Phiên bản 2.4 • Cập nhật: 01/01/2026 • Ban hành kèm Quyết định số 108/2026/QĐ-SHB',
                        style: AppTypography.bodySmall(
                            color: AppColors.textMutedLight),
                      ),
                      const Divider(
                          height: 24, color: AppColors.cardBorderLight),
                      if (_selectedCategoryIndex == 0)
                        _buildSection(
                          'Chương I: Định nghĩa & Quy định chung',
                          '1.1. "Ví Sen Hồng" là tài khoản thanh toán điện tử mở trên hệ sinh thái ứng dụng của Công ty Cổ phần Tài chính Sen Hồng, được kết nối liên thông với tài khoản thanh toán tại các Ngân hàng thương mại được cấp phép tại Việt Nam.\n'
                              '1.2. "Khách hàng" (Chủ tài khoản) là cá nhân từ đủ 15 tuổi trở lên có đầy đủ năng lực hành vi dân sự hoặc đại diện hợp pháp của tổ chức đăng ký sử dụng dịch vụ.\n'
                              '1.3. Bằng việc bấm nút "Đăng ký" hoặc "Đồng ý", khách hàng thừa nhận đã nghiên cứu kỹ lưỡng, hiểu rõ và cam kết tuân thủ không điều kiện toàn bộ quy định trong bản Thỏa thuận này.',
                        ),
                      if (_selectedCategoryIndex == 0 ||
                          _selectedCategoryIndex == 1)
                        _buildSection(
                          'Chương II: Bảo vệ Dữ liệu Cá nhân (Nghị định 13/2023/NĐ-CP)',
                          '2.1. Sen Hồng cam kết thu thập và xử lý dữ liệu cá nhân cơ bản (Họ tên, ngày sinh, số CCCD, hình ảnh chân dung, số điện thoại, địa chỉ email) và dữ liệu cá nhân nhạy cảm (dữ liệu sinh trắc học khuôn mặt, thông tin tài chính, lịch sử giao dịch) hoàn toàn đúng theo quy định tại Nghị định số 13/2023/NĐ-CP.\n'
                              '2.2. Mục đích xử lý dữ liệu: Để thực hiện định danh khách hàng điện tử (eKYC), thẩm định phòng chống rửa tiền (AML/CFT), thực thi xác thực sinh trắc học và phát hiện gian lận giao dịch.\n'
                              '2.3. Quyền của chủ thể dữ liệu: Khách hàng có quyền yêu cầu xem, chỉnh sửa, trích xuất hoặc rút lại sự đồng ý đối với dữ liệu cá nhân của mình bằng cách gửi yêu cầu qua email legal@senhongbank.vn hoặc mục "Hồ sơ cá nhân" trên ứng dụng.',
                        ),
                      if (_selectedCategoryIndex == 0 ||
                          _selectedCategoryIndex == 2)
                        _buildSection(
                          'Chương III: Xác thực Sinh Trắc Học & Quyết Định 2345/QĐ-NHNN',
                          '3.1. Tuân thủ Quyết định 2345/QĐ-NHNN của Thống đốc Ngân hàng Nhà nước, mọi giao dịch chuyển tiền giá trị trên 10.000.000 VNĐ/lần hoặc tổng lũy kế giao dịch trong ngày vượt 20.000.000 VNĐ BẮT BUỘC phải xác thực bằng nhận diện khuôn mặt (Face Match) khớp với dữ liệu sinh trắc học lưu trong chip vi mạch của thẻ CCCD đã thu thập qua eKYC.\n'
                              '3.2. Sen Hồng áp dụng tiêu chuẩn mã hóa khóa công khai PKI (Sen Smart OTP) nhằm chống giả mạo SIM và ngăn chặn mã độc đánh cắp tin nhắn SMS OTP.',
                        ),
                      if (_selectedCategoryIndex == 0 ||
                          _selectedCategoryIndex == 3)
                        _buildSection(
                          'Chương IV: Hạn Mức Giao Dịch & Biểu Phí Dịch Vụ',
                          '4.1. Hạn mức giao dịch được phân theo cấp độ định danh:\n'
                              '• Cấp 1 (Chưa định danh eKYC): Tối đa 5.000.000 VNĐ/ngày, không hỗ trợ chuyển liên ngân hàng.\n'
                              '• Cấp 2 (Đã KYC CCCD gắn chip): Tối đa 100.000.000 VNĐ/ngày.\n'
                              '• Cấp 3 (Định danh nâng cao): Tối đa 500.000.000 VNĐ/ngày.\n'
                              '4.2. Miễn 100% phí chuyển tiền nội bộ giữa các ví Sen Hồng và thanh toán hóa đơn thiết yếu (Điện, Nước, Internet, Viện phí, Học phí).\n'
                              '4.3. Giao dịch chuyển tiền liên ngân hàng NAPAS 24/7 được thông báo biểu phí công khai, minh bạch trên màn hình trước khi khách hàng ký lệnh chuyển tiền.',
                        ),
                      if (_selectedCategoryIndex == 0 ||
                          _selectedCategoryIndex == 4)
                        _buildSection(
                          'Chương V: Quy Trình Xử Lý Khiếu Nại, Tra Soát & SLA',
                          '5.1. Thời hạn tiếp nhận khiếu nại: Khách hàng có quyền gửi tra soát trong vòng 60 ngày kể từ ngày phát sinh giao dịch tranh chấp.\n'
                              '5.2. Cam kết thời gian xử lý (SLA):\n'
                              '• Lỗi giao dịch nội bộ Sen Hồng: Xử lý và hoàn tiền trong vòng tối đa 24 giờ làm việc.\n'
                              '• Lỗi chuyển liên ngân hàng NAPAS 24/7: Phối hợp ngân hàng thụ hưởng giải quyết trong 3 đến 5 ngày làm việc.\n'
                              '5.3. Trường hợp hai bên không thể thương lượng hòa giải, tranh chấp sẽ được đưa ra giải quyết tại Trung tâm Trọng tài Quốc tế Việt Nam (VIAC) theo Quy tắc tố tụng trọng tài của Trung tâm này.',
                        ),
                      if (_selectedCategoryIndex == 0)
                        _buildSection(
                          'Chương VI: Trách Nhiệm Bảo Mật Của Khách Hàng',
                          'Khách hàng cam kết giữ bí mật tuyệt đối mật khẩu, mã PIN giao dịch 6 số và mã OTP. Tuyệt đối không chia sẻ mã bảo mật, không nhấp vào đường link lạ giả mạo nhân viên ngân hàng. Sen Hồng không chịu trách nhiệm đối với các tổn thất phát sinh do lỗi bất cẩn làm lộ thông tin bảo mật từ phía người dùng.',
                          isLast: true,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Agreement Checkbox (toàn bộ thẻ đều chạm được >= 48dp)
              GlassCard(
                quality: GlassQuality.minimal,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _isAgreed = !_isAgreed);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 44,
                          height: 44,
                          child: Checkbox(
                            value: _isAgreed,
                            activeColor: AppColors.primary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(5),
                            ),
                            onChanged: (v) {
                              HapticFeedback.selectionClick();
                              setState(() => _isAgreed = v ?? true);
                            },
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'Tôi xác nhận đã đọc, hiểu rõ toàn bộ nội dung và đồng ý chịu ràng buộc bởi các Điều khoản & Chính sách bảo mật trên.',
                            style: AppTypography.bodySmall(
                              color: AppColors.textPrimaryLight,
                            ).copyWith(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              if (!widget.isRegistrationGate) ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _isAgreed
                        ? () {
                            HapticFeedback.mediumImpact();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                backgroundColor: AppColors.emeraldGreen,
                                behavior: SnackBarBehavior.floating,
                                content: Text(
                                    'Xác nhận đồng ý Điều khoản & Điều kiện thành công!'),
                              ),
                            );
                            if (context.canPop()) {
                              context.pop();
                            } else {
                              context.go('/');
                            }
                          }
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(CupertinoIcons.checkmark_seal_fill, size: 18),
                    label: const Text(
                      'Tôi Đã Đọc Và Hoàn Toàn Đồng Ý',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                GlassCard(
                  quality: GlassQuality.minimal,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 6),
                    child: _buildRouterTile(
                      icon: CupertinoIcons.phone_circle_fill,
                      label: 'Trung tâm trợ giúp & Pháp lý CSKH 24/7',
                      onTap: () {
                        HapticFeedback.selectionClick();
                        context.push('/support/help-center');
                      },
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetaBadge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withOpacity(0.18),
          width: 0.5,
        ),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  void _proceedToRegister() {
    if (!_isAgreed) {
      HapticFeedback.lightImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text('Vui lòng đánh dấu đồng ý điều khoản để tiếp tục.'),
        ),
      );
      return;
    }
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: AppColors.emeraldGreen,
        behavior: SnackBarBehavior.floating,
        content:
            Text('Đã chấp thuận Điều khoản dịch vụ! Bắt đầu đăng ký tài khoản.'),
        duration: Duration(seconds: 2),
      ),
    );
    context.pushReplacement('/auth/register', extra: {'termsAccepted': true});
  }

  Widget _buildStickyBottomBar() {
    final canConfirm = _hasReachedBottom && _isAgreed;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: EdgeInsets.fromLTRB(
              20, 12, 20, MediaQuery.of(context).padding.bottom + 12),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.88),
            border: Border(
              top: BorderSide(
                color: Colors.black.withOpacity(0.08),
                width: 0.5,
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!_hasReachedBottom) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(CupertinoIcons.arrow_down_circle_fill,
                            size: 15, color: AppColors.warning),
                        const SizedBox(width: 6),
                        Text(
                          'Cuộn xuống cuối để mở khóa',
                          style: AppTypography.bodySmall(
                              color: AppColors.textSecondaryLight),
                        ),
                      ],
                    ),
                    Text(
                      '${(_scrollProgress * 100).toInt()}%',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: _scrollProgress,
                    minHeight: 4,
                    backgroundColor: AppColors.borderLight,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.emeraldGreen),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: _hasReachedBottom ? _proceedToRegister : _scrollToBottom,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: canConfirm
                        ? AppColors.primary
                        : AppColors.surfaceLight,
                    foregroundColor: canConfirm
                        ? Colors.white
                        : AppColors.textSecondaryLight,
                    elevation: 0,
                    side: canConfirm
                        ? BorderSide.none
                        : BorderSide(
                            color: Colors.black.withOpacity(0.1),
                            width: 0.8,
                          ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: Icon(
                    canConfirm
                        ? CupertinoIcons.checkmark_seal_fill
                        : CupertinoIcons.arrow_down,
                    size: 18,
                  ),
                  label: Text(
                    !_hasReachedBottom
                        ? 'Cuộn xuống cuối để chấp nhận (${(_scrollProgress * 100).toInt()}%)'
                        : (_isAgreed
                            ? 'Chấp Nhận Điều Khoản & Mở Tài Khoản'
                            : 'Vui lòng đánh dấu đồng ý ở trên'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSection(String title, String content, {bool isLast = false}) {
    final paragraphs =
        content.split('\n').where((line) => line.trim().isNotEmpty).toList();
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 3.5,
                height: 16,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style:
                      AppTypography.titleSmall(color: AppColors.textPrimaryLight)
                          .copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...paragraphs.map(
            (p) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                p,
                style:
                    AppTypography.bodySmall(color: AppColors.textSecondaryLight)
                        .copyWith(fontSize: 13.5, height: 1.55),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRouterTile({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Icon(icon, color: AppColors.primaryText, size: 18),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style:
                      AppTypography.bodySmall(color: AppColors.textPrimaryLight)
                          .copyWith(fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ),
              const Icon(CupertinoIcons.chevron_forward,
                  color: AppColors.textMutedLight, size: 14),
            ],
          ),
        ),
      ),
    );
  }
}
