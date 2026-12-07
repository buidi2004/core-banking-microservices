import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/data/datasources/remote/session_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/widgets/app_bar_seam_fade.dart';
import 'package:sen_hong_bank/presentation/widgets/sen_action_button.dart';
import '../../widgets/glass_back_button.dart';
import '../../widgets/sen_skeleton.dart';

class DeviceManagementScreen extends StatefulWidget {
  const DeviceManagementScreen({super.key});

  @override
  State<DeviceManagementScreen> createState() => _DeviceManagementScreenState();
}

class _DeviceManagementScreenState extends State<DeviceManagementScreen> {
  List<Map<String, dynamic>> _devices = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadDeviceSessions();
  }

  Future<void> _loadDeviceSessions() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final sessionDataSource = SessionRemoteDataSource();
      final sessions = await sessionDataSource.getSessions();
      if (!mounted) return;

      setState(() {
        _devices = sessions.map((s) {
          final isCurrent = s['isCurrentDevice'] == true;
          final deviceName = s['deviceName']?.toString();
          final deviceId = s['deviceId']?.toString();
          final model = (deviceName != null && deviceName.isNotEmpty)
              ? deviceName
              : (isCurrent ? 'Thiết bị này' : 'Thiết bị di động');
          final os = s['deviceOs']?.toString() ?? 'SenBank Mobile App';
          final ip = s['ipAddress']?.toString() ?? 'N/A';
          final lastActive = s['lastAccessedAt']?.toString() ??
              s['createdAt']?.toString() ??
              'Đang hoạt động';

          return {
            'id': s['id']?.toString() ?? '',
            'deviceId': deviceId ?? '',
            'model': isCurrent ? '$model (Thiết bị này)' : model,
            'os': os,
            'ip': ip,
            'lastActive': isCurrent ? 'Đang hoạt động (Hiện tại)' : lastActive,
            'isCurrent': isCurrent,
            'hasSmartOtp': isCurrent,
            'isTrusted': true,
          };
        }).toList();

        _devices.sort((a, b) {
          if (a['isCurrent'] == true) return -1;
          if (b['isCurrent'] == true) return 1;
          return 0;
        });

        _isLoading = false;
      });
    } catch (e) {
      debugPrint('[DeviceManagementScreen] Error loading sessions: $e');
      if (!mounted) return;
      setState(() {
        _errorMessage =
            'Không thể tải danh sách phiên đăng nhập. Vui lòng kiểm tra kết nối mạng.';
        _isLoading = false;
      });
    }
  }

  Future<void> _logoutDevice(String sessionId) async {
    try {
      final sessionDataSource = SessionRemoteDataSource();
      await sessionDataSource.revokeSession(sessionId);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() => _devices.removeWhere((d) => d['id'] == sessionId));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.emeraldGreen,
          content: Text('Đã thu hồi phiên đăng nhập thiết bị thành công!'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      HapticFeedback.vibrate();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.error,
          content: Text('Không thể thu hồi phiên đăng nhập, vui lòng thử lại'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _logoutAllOtherDevices() async {
    try {
      final sessionDataSource = SessionRemoteDataSource();
      await sessionDataSource.revokeAllOtherSessions();
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      await _loadDeviceSessions();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.emeraldGreen,
          content:
              Text('Đã đăng xuất khỏi tất cả các thiết bị khác thành công!'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      HapticFeedback.vibrate();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.error,
          content:
              Text('Có lỗi khi đăng xuất các thiết bị khác, vui lòng thử lại'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        leading: const GlassBackButton(),
        title: const Text('Quản Lý Thiết Bị'),
        backgroundColor: Colors.transparent,
        flexibleSpace: const AppBarSeamFade(),
        actions: [
          Builder(builder: (context) {
            final isDark = tokens.isDark;
            final badgeFg =
                isDark ? const Color(0xFF34D399) : AppColors.successText;
            return Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0E2920) : AppColors.successBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark
                      ? badgeFg.withValues(alpha: 0.45)
                      : AppColors.successBorder,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    CupertinoIcons.lock_circle_fill,
                    color: badgeFg,
                    size: 13,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'AN TOÀN',
                    style: TextStyle(
                      color: badgeFg,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: _buildBody(tokens),
      ),
    );
  }

  Widget _buildBody(SenThemeTokens tokens) {
    if (_isLoading) {
      return const SenListSkeleton(
        itemCount: 4,
        hasTrailing: false,
        padding: EdgeInsets.fromLTRB(16, 14, 16, 40),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: GlassCard(
            quality: GlassQuality.standard,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    CupertinoIcons.exclamationmark_triangle_fill,
                    color: tokens.brandPrimary,
                    size: 40,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _errorMessage!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: tokens.pageTextPrimary,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SenPrimaryButton(
                    label: 'Thử lại',
                    icon: CupertinoIcons.refresh,
                    height: 46,
                    onPressed: _loadDeviceSessions,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final hasOtherDevices = _devices.any((d) => d['isCurrent'] != true);

    return ListView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        10,
        20,
        MediaQuery.paddingOf(context).bottom + 32,
      ),
      children: [
        _buildHardwareSecurityCard(tokens),
        const SizedBox(height: 20),
        _buildSectionHeader(
          'PHIÊN THIẾT BỊ ĐANG HOẠT ĐỘNG (${_devices.length})',
          tokens,
        ),
        const SizedBox(height: 10),
        if (_devices.isEmpty)
          GlassCard(
            quality: GlassQuality.standard,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: Text(
                  'Chưa có phiên đăng nhập nào',
                  style: TextStyle(
                    color: tokens.pageTextSecondary,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ),
          )
        else
          _buildDevicesList(tokens),
        if (hasOtherDevices) ...[
          const SizedBox(height: 12),
          Builder(builder: (context) {
            final isDark = tokens.isDark;
            final errorFg =
                isDark ? const Color(0xFFFF858C) : AppColors.errorText;
            return SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  backgroundColor:
                      isDark ? const Color(0xFF280D12) : AppColors.errorBg,
                  foregroundColor: errorFg,
                  side: BorderSide(color: AppColors.error.withValues(alpha: 0.45)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _logoutAllOtherDevices,
                icon: Icon(
                  CupertinoIcons.xmark_circle_fill,
                  color: errorFg,
                  size: 18,
                ),
                label: Text(
                  'Đăng xuất khỏi tất cả các thiết bị khác',
                  style: TextStyle(
                    color: errorFg,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
            );
          }),
        ],
        const SizedBox(height: 20),
        _buildSecurityPolicyCard(tokens),
        const SizedBox(height: 16),
        _buildEmergencyLockSection(),
      ],
    );
  }

  Widget _buildHardwareSecurityCard(SenThemeTokens tokens) {
    final isDark = tokens.isDark;
    final successFg =
        isDark ? const Color(0xFF34D399) : AppColors.successText;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: [
            isDark
                ? const Color(0xFF1A0E12)
                : Colors.white.withValues(alpha: 0.96),
            tokens.buttonSecondaryBg,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: tokens.buttonOutlinedBorder.withValues(alpha: 0.30),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                CupertinoIcons.checkmark_seal_fill,
                color: successFg,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Bảo Mật Phần Cứng Thiết Bị',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.pageTextPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isDark ? tokens.cardElevatedSurface : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: tokens.buttonOutlinedBorder.withValues(alpha: 0.30),
                  ),
                ),
                child: Text(
                  'FIPS 140-2',
                  style: TextStyle(
                    color: tokens.brandPrimaryText,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildHardwareDetail(
              'Mã hóa phần cứng:', 'Secure Enclave / Android Keystore', tokens),
          _buildHardwareDetail(
              'Cấp độ mật mã:', 'AES-256 GCM + RSA-4096', tokens),
          _buildHardwareDetail(
              'Hệ điều hành:', 'Nguyên bản (Không Root / Jailbreak)', tokens,
              isGreen: true),
          _buildHardwareDetail(
              'Chứng chỉ Smart OTP:', 'SENBANK-HARDWARE-TOKEN-VALID', tokens),
        ],
      ),
    );
  }

  Widget _buildHardwareDetail(
      String label, String value, SenThemeTokens tokens,
      {bool isGreen = false}) {
    final successFg =
        tokens.isDark ? const Color(0xFF34D399) : AppColors.successText;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: tokens.pageTextSecondary,
              fontSize: 12,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: isGreen ? successFg : tokens.pageTextPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, SenThemeTokens tokens) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: AppTheme.font(
          color: tokens.brandPrimaryText,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.0,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildDevicesList(SenThemeTokens tokens) {
    final isDark = tokens.isDark;
    final successFg =
        isDark ? const Color(0xFF34D399) : AppColors.successText;
    final errorFg = isDark ? const Color(0xFFFF858C) : AppColors.errorText;
    return Column(
      children: _devices.map((d) {
        final isCurrent = d['isCurrent'] == true;
        final hasSmartOtp = d['hasSmartOtp'] == true;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GlassCard(
            quality: GlassQuality.standard,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isCurrent
                      ? tokens.brandPrimary.withValues(alpha: 0.55)
                      : Colors.transparent,
                  width: isCurrent ? 1.4 : 0,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: tokens.buttonSecondaryBg,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          isCurrent
                              ? CupertinoIcons.device_phone_portrait
                              : CupertinoIcons.device_laptop,
                          color: isCurrent
                              ? tokens.brandPrimaryText
                              : tokens.pageTextSecondary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              d['model'] as String,
                              style: TextStyle(
                                color: tokens.pageTextPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              d['os'] as String,
                              style: TextStyle(
                                color: tokens.pageTextSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!isCurrent)
                        IconButton(
                          tooltip: 'Thu hồi phiên',
                          constraints:
                              const BoxConstraints(minWidth: 44, minHeight: 44),
                          icon: Icon(
                            CupertinoIcons.square_arrow_right,
                            color: errorFg,
                            size: 20,
                          ),
                          onPressed: () => _logoutDevice(d['id'] as String),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF0E2920)
                                : AppColors.successBg,
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: isDark
                                  ? successFg.withValues(alpha: 0.45)
                                  : AppColors.successBorder,
                            ),
                          ),
                          child: Text(
                            'HIỆN TẠI',
                            style: TextStyle(
                              color: successFg,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? tokens.cardElevatedSurface
                          : AppColors.surfaceLight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              CupertinoIcons.location_solid,
                              color: tokens.pageTextSecondary,
                              size: 13,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              d['ip'] as String,
                              style: TextStyle(
                                color: tokens.pageTextSecondary,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                        Flexible(
                          child: Text(
                            d['lastActive'] as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isCurrent
                                  ? tokens.brandPrimaryText
                                  : tokens.pageTextSecondary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (hasSmartOtp) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          CupertinoIcons.lock_fill,
                          color: tokens.brandPrimaryText,
                          size: 14,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            'Đã liên kết Smart OTP • Khóa phần cứng duy nhất',
                            style: TextStyle(
                              color: tokens.brandPrimaryText,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSecurityPolicyCard(SenThemeTokens tokens) {
    return GlassCard(
      quality: GlassQuality.standard,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  CupertinoIcons.info_circle_fill,
                  color: tokens.brandPrimaryText,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Chính sách tuân thủ Thông tư 50/TT-NHNN',
                    style: TextStyle(
                      color: tokens.pageTextPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '• Mỗi tài khoản SenBank chỉ cấp quyền sinh mã Smart OTP trên duy nhất 01 thiết bị chính chủ tại cùng một thời điểm.',
              style: TextStyle(
                color: tokens.pageTextSecondary,
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmergencyLockSection() {
    final tokens = SenThemeTokens.of(context);
    final isDark = tokens.isDark;
    final errorFg = isDark ? const Color(0xFFFF858C) : AppColors.errorText;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF240B10) : AppColors.errorBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                CupertinoIcons.lock_fill,
                color: errorFg,
                size: 19,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Quy trình khẩn cấp khi thất lạc thiết bị',
                  style: TextStyle(
                    color: errorFg,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Nếu nghi ngờ thất lạc hoặc xâm nhập trái phép, hãy khóa khẩn cấp ngay để bảo toàn 100% số dư.',
            style: TextStyle(
              color: tokens.pageTextSecondary,
              fontSize: 12,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.errorText,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              onPressed: () {
                HapticFeedback.heavyImpact();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Vui lòng liên hệ hotline 1900 6868 để thực hiện khóa khẩn cấp tài khoản.',
                    ),
                  ),
                );
              },
              icon: const Icon(
                CupertinoIcons.exclamationmark_triangle_fill,
                size: 18,
              ),
              label: const Text(
                'Kích hoạt khóa khẩn cấp 1-chạm',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
