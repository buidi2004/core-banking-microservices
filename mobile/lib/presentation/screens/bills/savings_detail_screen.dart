import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/utils/navigation_utils.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/core/constants/backend_capabilities.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/core/utils/currency_formatter.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/data/datasources/remote/profile_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/savings_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/widgets/feature_unavailable.dart';
import '../../widgets/glass_back_button.dart';

class SavingsDetailScreen extends StatefulWidget {
  final Map<String, dynamic>? passbook;

  const SavingsDetailScreen({super.key, this.passbook});

  @override
  State<SavingsDetailScreen> createState() => _SavingsDetailScreenState();
}

class _SavingsDetailScreenState extends State<SavingsDetailScreen> {
  late Map<String, dynamic> _data;
  String _userName = 'NGUYỄN VĂN AN';
  String _userCccd = '079204001234';
  String _userPhone = '0901234567';
  int _rolloverChoice = 0; // 0: Goc + Lai, 1: Chi Goc, 2: Tat toan ve vi
  bool _isSettling = false;

  @override
  void initState() {
    super.initState();
    _data = widget.passbook ??
        {
          'code': 'STK2026-088192',
          'product': 'Tiết Kiệm Phát Lộc Online',
          'principal': 50000000.0,
          'term': '12 tháng (7.2%/năm)',
          'rate': 7.2,
          'months': 12,
          'openDate': '15/01/2026',
          'maturityDate': '15/01/2027',
          'expectedInterest': 3600000.0,
          'accruedInterest': 591780.0,
          'rollover': 'Tự động tái tục Gốc + Lãi',
          'status': 'ĐANG SINH LỜI',
          'canWithdrawPart': true,
        };
    _loadUserInfo();
  }

  Future<void> _loadUserInfo() async {
    try {
      final cached = await AppSecureStorage.safeReadMany(
        AppSecureStorage.instance,
        [AppConstants.keyFullName, AppConstants.keyPhoneNumber],
      );
      final name = cached[AppConstants.keyFullName];
      final phone = cached[AppConstants.keyPhoneNumber];
      if (mounted) {
        setState(() {
          if (name != null && name.isNotEmpty) _userName = name;
          if (phone != null && phone.isNotEmpty) _userPhone = phone;
        });
      }
      final me = await ProfileRemoteDataSource().getMe();
      final n = me['fullName'] as String? ?? me['name'] as String? ?? '';
      final p = me['phoneNumber'] as String? ?? '';
      final cccd =
          me['idNumber'] as String? ?? me['citizenId'] as String? ?? '';
      if (mounted) {
        setState(() {
          if (n.isNotEmpty) _userName = n;
          if (p.isNotEmpty) _userPhone = p;
          if (cccd.isNotEmpty) _userCccd = cccd;
        });
      }
    } catch (_) {}
  }

  Color _darkCanvas(SenThemeTokens tokens) =>
      Color.lerp(tokens.brandPrimaryDark, const Color(0xFF07090F), 0.72)!;

  Color _darkSurface(SenThemeTokens tokens) =>
      Color.lerp(tokens.brandPrimaryDark, const Color(0xFF0D111A), 0.58)!;

  Color _darkAccent(SenThemeTokens tokens) =>
      Color.lerp(tokens.accentGlow, Colors.white, 0.28)!;

  void _showRolloverDialog() {
    HapticFeedback.lightImpact();
    final tokens = SenThemeTokens.of(context);
    final darkSurface = _darkSurface(tokens);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              decoration: BoxDecoration(
                color: darkSurface,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
              ),
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Thay đổi chỉ thị tái tục đáo hạn',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Chọn phương án xử lý tiền gốc & lãi khi sổ đến ngày đáo hạn (${_data['maturityDate']})',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.65),
                      height: 1.3,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _buildRolloverOption(
                    title: 'Tự động tái tục cả Gốc và Lãi',
                    subtitle:
                        'Toàn bộ gốc + lãi nhập vào kỳ hạn mới 12 tháng sinh lời tối đa',
                    value: 0,
                    groupVal: _rolloverChoice,
                    onTap: () => setModalState(() => _rolloverChoice = 0),
                  ),
                  const SizedBox(height: 12),
                  _buildRolloverOption(
                    title: 'Tái tục Gốc, Lãi chuyển vào Ví',
                    subtitle:
                        'Gốc chuyển sang kỳ hạn mới, tiền lãi tự động rót về Ví SenBank',
                    value: 1,
                    groupVal: _rolloverChoice,
                    onTap: () => setModalState(() => _rolloverChoice = 1),
                  ),
                  const SizedBox(height: 12),
                  _buildRolloverOption(
                    title: 'Tất toán toàn bộ về Ví SenBank',
                    subtitle:
                        'Không tái tục, thanh toán cả gốc & lãi về tài khoản chính',
                    value: 2,
                    groupVal: _rolloverChoice,
                    onTap: () => setModalState(() => _rolloverChoice = 2),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: tokens.resolvedElevatedBg,
                        foregroundColor: tokens.resolvedElevatedFg,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () {
                        setState(() {
                          if (_rolloverChoice == 0) {
                            _data['rollover'] = 'Tự động tái tục Gốc + Lãi';
                          } else if (_rolloverChoice == 1) {
                            _data['rollover'] =
                                'Tái tục Gốc, Lãi về ví $_userPhone';
                          } else {
                            _data['rollover'] =
                                'Tất toán toàn bộ về ví khi đáo hạn';
                          }
                        });
                        Navigator.pop(ctx);
                        HapticFeedback.mediumImpact();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Đã cập nhật chỉ thị tái tục: ${_data['rollover']}',
                              style: const TextStyle(color: Colors.white),
                            ),
                            backgroundColor: tokens.brandPrimaryDark,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                      child: const Text(
                        'Xác nhận thay đổi',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildRolloverOption({
    required String title,
    required String subtitle,
    required int value,
    required int groupVal,
    required VoidCallback onTap,
  }) {
    final isSelected = value == groupVal;
    final darkAccent = _darkAccent(SenThemeTokens.of(context));
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected
              ? darkAccent.withValues(alpha: 0.12)
              : Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color:
                isSelected ? darkAccent : Colors.white.withValues(alpha: 0.1),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isSelected
                  ? CupertinoIcons.checkmark_circle_fill
                  : CupertinoIcons.circle,
              color: isSelected ? darkAccent : Colors.white54,
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _handleSettlement() {
    HapticFeedback.heavyImpact();
    final tokens = SenThemeTokens.of(context);
    final darkSurface = _darkSurface(tokens);
    final darkAccent = _darkAccent(tokens);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: darkSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Row(
          children: [
            Icon(CupertinoIcons.exclamationmark_triangle_fill,
                color: darkAccent, size: 24),
            const SizedBox(width: 10),
            const Text(
              'Tất toán sổ trước hạn?',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sổ tiết kiệm ${_data['code']} chưa đến ngày đáo hạn (${_data['maturityDate']}).',
              style: const TextStyle(color: Colors.white70, height: 1.3),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Gốc hoàn trả:',
                          style:
                              TextStyle(color: Colors.white60, fontSize: 13)),
                      Text(
                          CurrencyFormatter.formatVND(
                              (_data['principal'] as num?)?.toDouble() ?? 0.0),
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Lãi không kỳ hạn (0.2%):',
                          style:
                              TextStyle(color: Colors.white60, fontSize: 13)),
                      Text('+ 16.438 đ',
                          style: TextStyle(
                              color: AppColors.emeraldGreen,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Bạn có chắc chắn muốn tất toán và nhận tiền về ví SenBank ngay bây giờ?',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child:
                const Text('Hủy bỏ', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              if (!BackendCapabilities.savings) {
                await showFeatureUnavailable(
                  context,
                  feature: 'Tất toán sổ tiết kiệm',
                  reason: 'Hệ thống tất toán sổ tiết kiệm đang bảo trì.',
                );
                return;
              }
              setState(() => _isSettling = true);
              try {
                final id =
                    _data['id']?.toString() ?? _data['code']?.toString() ?? '';
                final res = await SavingsRemoteDataSource().settleSavings(id);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(res['message']?.toString() ??
                          'Tất toán thành công! Tiền đã được chuyển vào Ví SenBank.'),
                      backgroundColor: AppColors.emeraldGreen,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                  safePopOrGo(context, fallback: '/bills/savings');
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(extractErrorMessage(e)),
                      backgroundColor: AppColors.error,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              } finally {
                if (mounted) setState(() => _isSettling = false);
              }
            },
            child: const Text('Xác nhận tất toán',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _handlePartialWithdrawal() {
    HapticFeedback.mediumImpact();
    final tokens = SenThemeTokens.of(context);
    final darkSurface = _darkSurface(tokens);
    final darkAccent = _darkAccent(tokens);
    final currentPrincipal = (_data['principal'] as num?)?.toDouble() ?? 0.0;
    final controller = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
            return Container(
              decoration: BoxDecoration(
                color: darkSurface,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
              ),
              padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + bottomInset),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Row(
                    children: [
                      Icon(CupertinoIcons.arrow_down_circle_fill,
                          color: AppColors.emeraldGreen, size: 24),
                      SizedBox(width: 10),
                      Text(
                        'Rút Gốc Từng Phần (TT 04/2022)',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Số dư gốc hiện tại: ${CurrencyFormatter.formatVND(currentPrincipal)}\n'
                    'Phần gốc còn lại (tối thiểu 500.000 đ) vẫn giữ nguyên lãi suất ${_data['rate'] ?? 7.2}%/năm đến khi đáo hạn.',
                    style: const TextStyle(
                        color: Colors.white70, fontSize: 13, height: 1.4),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: controller,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold),
                    decoration: InputDecoration(
                      labelText: 'Số tiền muốn rút (VNĐ)',
                      labelStyle: const TextStyle(color: Colors.white60),
                      hintText: 'Tối thiểu 100.000 đ',
                      hintStyle: const TextStyle(color: Colors.white30),
                      suffixText: 'đ',
                      suffixStyle: TextStyle(
                          color: darkAccent,
                          fontWeight: FontWeight.bold),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.05),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: tokens.resolvedElevatedBg,
                        foregroundColor: tokens.resolvedElevatedFg,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: () async {
                        final val = double.tryParse(controller.text
                                .replaceAll(RegExp(r'[^0-9]'), '')) ??
                            0.0;
                        if (val < 100000) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content:
                                    Text('Số tiền rút tối thiểu là 100.000 đ')),
                          );
                          return;
                        }
                        if (currentPrincipal - val < 500000) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text(
                                    'Số dư gốc còn lại tối thiểu phải là 500.000 đ theo quy định')),
                          );
                          return;
                        }
                        Navigator.pop(ctx);
                        setState(() => _isSettling = true);
                        final messenger = ScaffoldMessenger.of(context);
                        try {
                          final id = _data['id']?.toString() ??
                              _data['code']?.toString() ??
                              '';
                          final res =
                              await SavingsRemoteDataSource().withdrawPartial(
                            id: id,
                            amount: val,
                          );
                          if (!mounted) return;
                          setState(() {
                            _data['principal'] = currentPrincipal - val;
                          });
                          if (!messenger.mounted) return;
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(res['message']?.toString() ??
                                  'Rút gốc từng phần thành công!'),
                              backgroundColor: AppColors.emeraldGreen,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        } catch (e) {
                          if (!messenger.mounted) return;
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(extractErrorMessage(e)),
                              backgroundColor: AppColors.error,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        } finally {
                          if (mounted) setState(() => _isSettling = false);
                        }
                      },
                      child: const Text('Xác nhận rút gốc',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16)),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _shareCertificate() {
    HapticFeedback.lightImpact();
    final tokens = SenThemeTokens.of(context);
    final darkAccent = _darkAccent(tokens);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(CupertinoIcons.share_up, color: darkAccent, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Đang xuất Chứng chỉ tiền gửi điện tử ${_data['code']} (PDF/QR)...',
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
        backgroundColor: tokens.brandPrimaryDark,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final principal = (_data['principal'] as num).toDouble();
    final expectedInterest = (_data['expectedInterest'] as num).toDouble();
    final accruedInterest = (_data['accruedInterest'] as num).toDouble();
    final rate = (_data['rate'] as num).toDouble();

    return Scaffold(
      backgroundColor: _darkCanvas(tokens),
      body: Stack(
        children: [
          // Background ambient glows
          Positioned(
            top: -100,
            left: -80,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    tokens.brandPrimary.withValues(alpha: 0.28),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 200,
            right: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    tokens.accentGlow.withValues(alpha: 0.16),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _buildAppBar(tokens),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 14),
                    children: [
                      _buildCertificateCard(principal, rate, tokens),
                      const SizedBox(height: 20),
                      _buildGrowthProgressCard(
                          principal, accruedInterest, expectedInterest, tokens),
                      const SizedBox(height: 20),
                      _buildContractDetailsCard(tokens),
                      const SizedBox(height: 20),
                      _buildLegalNoticeCard(),
                      const SizedBox(height: 28),
                      _buildActionButtons(tokens),
                      SizedBox(
                        height: 40 + MediaQuery.paddingOf(context).bottom,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppBar(SenThemeTokens tokens) {
    final darkAccent = _darkAccent(tokens);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: _darkCanvas(tokens).withValues(alpha: 0.78),
        border: Border(
          bottom: BorderSide(
            color: Colors.white.withValues(alpha: 0.08),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          GlassBackButton(
            iconColor: Colors.white,
            onTap: () {
              HapticFeedback.lightImpact();
              safePopOrGo(context, fallback: '/bills/savings');
            },
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Chứng chỉ Tiết kiệm',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 19,
                  ),
                ),
                Text(
                  _data['code'] as String,
                  style: TextStyle(
                    color: darkAccent,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: _shareCertificate,
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
              ),
              child: const Icon(
                CupertinoIcons.share,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCertificateCard(
      double principal, double rate, SenThemeTokens tokens) {
    final darkAccent = _darkAccent(tokens);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          colors: [
            Color.lerp(
                tokens.balanceCardColors[0], const Color(0xFF0A0D16), 0.35)!,
            Color.lerp(
                tokens.brandPrimaryDark, const Color(0xFF070910), 0.62)!,
            Color.lerp(
                tokens.brandPrimaryDark, const Color(0xFF04060B), 0.80)!,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: darkAccent.withValues(alpha: 0.4),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: darkAccent.withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: darkAccent.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        CupertinoIcons.sparkles,
                        color: darkAccent,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SENBANK E-CERTIFICATE',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: darkAccent,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                              letterSpacing: 1.2,
                            ),
                          ),
                          Text(
                            _data['product'] as String,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.emeraldGreen.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.emeraldGreen.withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: AppColors.emeraldGreen,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _data['status'] as String,
                      style: const TextStyle(
                        color: AppColors.emeraldGreen,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Text(
            'Số tiền gửi gốc',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  CurrencyFormatter.formatVND(principal).replaceAll(' ₫', ''),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 32,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'VND',
                  style: TextStyle(
                    color: darkAccent,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Lãi suất áp dụng',
                          style:
                              TextStyle(color: Colors.white54, fontSize: 11)),
                      const SizedBox(height: 2),
                      Text('$rate% / năm',
                          style: TextStyle(
                              color: darkAccent,
                              fontWeight: FontWeight.bold,
                              fontSize: 15)),
                    ],
                  ),
                  Container(height: 24, width: 1, color: Colors.white12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Kỳ hạn gửi',
                          style:
                              TextStyle(color: Colors.white54, fontSize: 11)),
                      const SizedBox(height: 2),
                      Text('${_data['months']} tháng',
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 15)),
                    ],
                  ),
                  Container(height: 24, width: 1, color: Colors.white12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Ngày đáo hạn',
                          style:
                              TextStyle(color: Colors.white54, fontSize: 11)),
                      const SizedBox(height: 2),
                      Text(_data['maturityDate'] as String,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 15)),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Chủ tài khoản: $_userName',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 12,
                      fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'CCCD: $_userCccd',
                style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.5), fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGrowthProgressCard(double principal, double accruedInterest,
      double expectedInterest, SenThemeTokens tokens) {
    final darkAccent = _darkAccent(tokens);
    final totalExpected = principal + expectedInterest;
    return GlassCard(
      quality: GlassQuality.standard,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(CupertinoIcons.chart_bar_alt_fill,
                    color: AppColors.emeraldGreen, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Tiến trình Tích lũy Lợi nhuận',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Lãi tạm tính đến hôm nay',
                          style:
                              TextStyle(color: Colors.white54, fontSize: 12)),
                      const SizedBox(height: 4),
                      Text(
                        '+ ${CurrencyFormatter.formatVND(accruedInterest)}',
                        style: const TextStyle(
                          color: AppColors.emeraldGreen,
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text('Tổng lãi khi đáo hạn',
                          style:
                              TextStyle(color: Colors.white54, fontSize: 12)),
                      const SizedBox(height: 4),
                      Text(
                        CurrencyFormatter.formatVND(expectedInterest),
                        style: TextStyle(
                          color: darkAccent,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: (accruedInterest /
                        (expectedInterest > 0 ? expectedInterest : 1))
                    .clamp(0.05, 1.0),
                backgroundColor: Colors.white.withValues(alpha: 0.1),
                valueColor:
                    const AlwaysStoppedAnimation<Color>(AppColors.emeraldGreen),
                minHeight: 8,
              ),
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Gửi ngày: ${_data['openDate']}',
                      style: const TextStyle(
                          color: AppColors.textSecondaryDark,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500)),
                  const SizedBox(width: 16),
                  Text('Đáo hạn: ${_data['maturityDate']}',
                      style: const TextStyle(
                          color: AppColors.textSecondaryDark,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500)),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: tokens.brandPrimaryDark.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    flex: 5,
                    child: Text('Tổng tiền thực nhận khi đáo hạn:',
                        style: TextStyle(color: Colors.white70, fontSize: 13)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 6,
                    child: Text(
                      CurrencyFormatter.formatVND(totalExpected),
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: darkAccent,
                          fontWeight: FontWeight.w800,
                          fontSize: 15),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContractDetailsCard(SenThemeTokens tokens) {
    final darkAccent = _darkAccent(tokens);
    return GlassCard(
      quality: GlassQuality.standard,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(CupertinoIcons.doc_plaintext, color: darkAccent, size: 20),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Chi tiết Hợp đồng Điện tử',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildDetailRow('Số hợp đồng / Sổ:', _data['code'] as String),
            _buildDetailRow(
                'Hình thức trả lãi:', 'Trả lãi cuối kỳ vào ngày đáo hạn'),
            _buildDetailRow(
                'Tài khoản nhận gốc & lãi:', 'Ví SenBank ($_userPhone)'),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Chỉ thị khi đáo hạn:',
                            style:
                                TextStyle(color: Colors.white60, fontSize: 13)),
                        const SizedBox(height: 2),
                        Text(
                          _data['rollover'] as String,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: _showRolloverDialog,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: darkAccent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: darkAccent.withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(CupertinoIcons.pencil,
                              color: darkAccent, size: 14),
                          const SizedBox(width: 4),
                          Text('Thay đổi',
                              style: TextStyle(
                                  color: darkAccent,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _buildDetailRow(
                'Bảo hiểm tiền gửi:', 'Được bảo hiểm bởi DIV & NHNN'),
            _buildDetailRow(
                'Chữ ký số ngân hàng:', 'SENBANK-CA-SHA256-VERIFIED'),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            flex: 5,
            child: Text(label,
                style: const TextStyle(color: Colors.white60, fontSize: 13)),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegalNoticeCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.emeraldGreen.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border:
            Border.all(color: AppColors.emeraldGreen.withValues(alpha: 0.25)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(CupertinoIcons.lock_circle_fill,
              color: AppColors.emeraldGreen, size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Áp dụng Thông tư 04/2022/TT-NHNN: Khách hàng có thể rút gốc từng phần trước hạn. Số tiền gốc còn lại trong sổ vẫn được hưởng trọn vẹn mức lãi suất kỳ hạn 7.2%/năm ban đầu.',
              style:
                  TextStyle(color: Colors.white70, fontSize: 12, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(SenThemeTokens tokens) {
    final darkAccent = _darkAccent(tokens);
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: darkAccent.withValues(alpha: 0.15),
              foregroundColor: darkAccent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: darkAccent.withValues(alpha: 0.5)),
              ),
              elevation: 0,
            ),
            onPressed: _showRolloverDialog,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(CupertinoIcons.arrow_2_squarepath,
                      color: darkAccent, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    'Đổi phương thức tái tục',
                    style: TextStyle(
                        color: darkAccent,
                        fontWeight: FontWeight.w700,
                        fontSize: 15),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.emeraldGreen.withValues(alpha: 0.15),
              foregroundColor: AppColors.emeraldGreen,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                    color: AppColors.emeraldGreen.withValues(alpha: 0.5)),
              ),
              elevation: 0,
            ),
            onPressed: _isSettling ? null : _handlePartialWithdrawal,
            child: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(CupertinoIcons.arrow_down_circle,
                      color: AppColors.emeraldGreen, size: 18),
                  SizedBox(width: 8),
                  Text(
                    'Rút gốc một phần (TT 04/2022)',
                    style: TextStyle(
                        color: AppColors.emeraldGreen,
                        fontWeight: FontWeight.w700,
                        fontSize: 15),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFC62828),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: _isSettling ? null : _handleSettlement,
            child: _isSettling
                ? const CupertinoActivityIndicator(color: Colors.white)
                : const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(CupertinoIcons.money_dollar_circle,
                            color: Colors.white, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Tất toán sổ về Ví SenBank',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 15),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}
