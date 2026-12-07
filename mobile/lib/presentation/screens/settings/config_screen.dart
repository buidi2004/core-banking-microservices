import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sen_hong_bank/core/network/dio_client.dart';
import 'package:sen_hong_bank/core/network/realtime_notification_service.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/presentation/widgets/app_bar_seam_fade.dart';
import 'package:sen_hong_bank/presentation/widgets/sen_action_button.dart';
import '../../widgets/glass_back_button.dart';

class ConfigScreen extends StatefulWidget {
  const ConfigScreen({super.key});

  @override
  State<ConfigScreen> createState() => _ConfigScreenState();
}

class _ConfigScreenState extends State<ConfigScreen> {
  final TextEditingController _apiUrlCtrl =
      TextEditingController(text: DioClient.sharedDio.options.baseUrl);
  final TextEditingController _wsUrlCtrl =
      TextEditingController(text: DioClient.activeWsUrl);

  int _selectedGatewayIdx = 0;
  bool _isTesting = false;
  bool _showPacketLogs = false;
  int _pingMs = 24;
  double _timeoutSeconds = 15;
  bool _sslPinningEnabled = true;
  bool _http2Enabled = true;
  bool _quicEnabled = false;
  bool _idempotencyLogEnabled = true;

  final List<Map<String, dynamic>> _gateways = [
    {
      'name': 'Ngrok Public Tunnel (Internet Core)',
      'url': 'https://drove-bats-joyous.ngrok-free.dev/api/v1',
      'ws': 'wss://drove-bats-joyous.ngrok-free.dev/ws-native',
      'ping': 25,
      'status': 'INTERNET SẴN SÀNG',
      'isPrimary': true,
    },
    {
      'name': 'Localhost / ADB Reverse (Cổng 8080)',
      'url': 'http://localhost:8080/api/v1',
      'ws': 'ws://localhost:8080/ws-native',
      'ping': 12,
      'status': 'MẶC ĐỊNH LOCAL',
      'isPrimary': false,
    },
    {
      'name': 'Android Emulator Bridge (10.0.2.2)',
      'url': 'http://10.0.2.2:8080/api/v1',
      'ws': 'ws://10.0.2.2:8080/ws-native',
      'ping': 18,
      'status': 'MÁY ẢO ANDROID',
      'isPrimary': false,
    },
    {
      'name': 'GitHub Codespaces Cloud (Public 8080)',
      'url':
          'https://solid-eureka-695rvv97vwjjh5wjq-8080.app.github.dev/api/v1',
      'ws':
          'wss://solid-eureka-695rvv97vwjjh5wjq-8080.app.github.dev/ws-native',
      'ping': 45,
      'status': 'CLOUD DEMO',
      'isPrimary': false,
    },
  ];

  final List<Map<String, dynamic>> _packetLogs = [
    {
      'method': 'GET',
      'path': '/wallet/my-wallet',
      'status': 200,
      'time': '14:28:10.120',
      'duration': '22ms',
    },
    {
      'method': 'POST',
      'path': '/auth/verify-pin',
      'status': 200,
      'time': '14:28:09.450',
      'duration': '35ms',
    },
    {
      'method': 'WS',
      'path': '/topic/notifications/balance',
      'status': 101,
      'time': '14:28:05.000',
      'duration': 'CONNECTED',
    },
    {
      'method': 'GET',
      'path': '/profile/me',
      'status': 200,
      'time': '14:27:58.210',
      'duration': '19ms',
    },
  ];

  @override
  void initState() {
    super.initState();
    final activeApi = DioClient.sharedDio.options.baseUrl;
    final activeWs = DioClient.activeWsUrl;
    if (activeApi.contains('.app.github.dev')) {
      _selectedGatewayIdx = 2;
      _gateways[2]['url'] = activeApi;
      _gateways[2]['ws'] = activeWs;
      _gateways[2]['status'] = 'ĐANG KẾT NỐI CLOUD';
    } else if (activeApi.contains('10.0.2.2')) {
      _selectedGatewayIdx = 1;
    }
  }

  @override
  void dispose() {
    _apiUrlCtrl.dispose();
    _wsUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    HapticFeedback.mediumImpact();
    var normApi = DioClient.normalizeApiUrl(_apiUrlCtrl.text);
    var normWs = DioClient.deriveWsUrl(normApi, customWsUrl: _wsUrlCtrl.text);
    setState(() {
      _isTesting = true;
      _apiUrlCtrl.text = normApi;
      _wsUrlCtrl.text = normWs;
    });
    await DioClient.updateBaseUrl(normApi, newWsUrl: normWs);

    final sw = Stopwatch()..start();
    bool reachable = await DioClient.probeGatewayReachable(normApi);
    if (!reachable && normApi.contains('.app.github.dev')) {
      final siblingApi = DioClient.siblingCodespaceApiUrl(normApi);
      if (siblingApi != null &&
          await DioClient.probeGatewayReachable(siblingApi)) {
        normApi = siblingApi;
        normWs = DioClient.deriveWsUrl(normApi);
        await DioClient.updateBaseUrl(normApi, newWsUrl: normWs);
        reachable = true;
      }
    }
    sw.stop();

    if (!mounted) return;
    HapticFeedback.lightImpact();
    setState(() {
      _isTesting = false;
      _apiUrlCtrl.text = normApi;
      _wsUrlCtrl.text = normWs;
      _pingMs = sw.elapsedMilliseconds.clamp(5, 9999);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor:
            reachable ? AppColors.emeraldGreen : Colors.orange.shade800,
        content: Text(
          reachable
              ? 'Kết nối Gateway thành công ($normApi)! Độ trễ: $_pingMs ms'
              : 'Đã lưu URL ($normApi) nhưng cổng chưa phản hồi JSON ($_pingMs ms)',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _pasteCodespacesUrl() async {
    HapticFeedback.selectionClick();
    final data = await Clipboard.getData('text/plain');
    final pasted = data?.text?.trim() ?? '';
    String? targetApi;
    if (pasted.isNotEmpty &&
        (pasted.contains('.app.github.dev') ||
            pasted.startsWith('http://') ||
            pasted.startsWith('https://'))) {
      targetApi = DioClient.normalizeApiUrl(pasted);
    } else {
      targetApi = await DioClient.syncFromCloudRegistry();
    }
    if (targetApi == null || targetApi.isEmpty) return;
    final normApi = DioClient.normalizeApiUrl(targetApi);
    final normWs = DioClient.deriveWsUrl(normApi);
    setState(() {
      _apiUrlCtrl.text = normApi;
      _wsUrlCtrl.text = normWs;
      _gateways[2]['url'] = normApi;
      _gateways[2]['ws'] = normWs;
      _selectedGatewayIdx = 2;
    });
    await DioClient.updateBaseUrl(normApi, newWsUrl: normWs);
    RealtimeNotificationService().disconnect();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.emeraldGreen,
        content: Text('Đã đồng bộ & cấu hình Cloud: $normApi'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _selectGateway(int idx) async {
    HapticFeedback.selectionClick();
    if (idx == 2 && (_gateways[2]['url'] as String).contains('xxx-8080')) {
      final synced = await DioClient.syncFromCloudRegistry();
      if (synced != null && synced.isNotEmpty) {
        _gateways[2]['url'] = synced;
        _gateways[2]['ws'] = DioClient.activeWsUrl;
        _gateways[2]['status'] = 'ĐÃ ĐỒNG BỘ TỪ GITHUB';
      }
    }
    if (!mounted) return;
    setState(() {
      _selectedGatewayIdx = idx;
      _apiUrlCtrl.text = _gateways[idx]['url'] as String;
      _wsUrlCtrl.text = _gateways[idx]['ws'] as String;
      _pingMs = _gateways[idx]['ping'] as int;
    });
    await DioClient.updateBaseUrl(_apiUrlCtrl.text, newWsUrl: _wsUrlCtrl.text);
    RealtimeNotificationService().disconnect();
    if (!mounted) return;
    final tokens = SenThemeTokens.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: tokens.brandPrimaryDark,
        content: Text('Đã chuyển sang Gateway: ${_gateways[idx]['name']}'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _saveConfig() async {
    HapticFeedback.mediumImpact();
    final normApi = DioClient.normalizeApiUrl(_apiUrlCtrl.text);
    final normWs = DioClient.deriveWsUrl(normApi);
    setState(() {
      _apiUrlCtrl.text = normApi;
      _wsUrlCtrl.text = normWs;
    });
    await DioClient.updateBaseUrl(normApi, newWsUrl: normWs);
    RealtimeNotificationService().disconnect();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.emeraldGreen,
        content: Text(
            'Đã lưu & áp dụng Gateway: ${DioClient.sharedDio.options.baseUrl}'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        leading: const GlassBackButton(),
        title: const Text('Cấu Hình Server & Mạng'),
        backgroundColor: Colors.transparent,
        flexibleSpace: const AppBarSeamFade(),
        actions: [
          Builder(builder: (context) {
            final isDark = tokens.isDark;
            final badgeFg =
                isDark ? const Color(0xFF34D399) : AppColors.successText;
            return Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0E2920) : AppColors.successBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDark
                      ? badgeFg.withValues(alpha: 0.45)
                      : AppColors.successBorder,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: badgeFg,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'ONLINE',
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
        child: ListView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(
            20,
            10,
            20,
            MediaQuery.paddingOf(context).bottom + 32,
          ),
          children: [
            _buildNetworkHealthCard(tokens),
            const SizedBox(height: 20),
            _buildSectionHeader('CỤM MÁY CHỦ GATEWAY ĐA VÙNG', tokens),
            const SizedBox(height: 10),
            _buildGatewaysList(tokens),
            const SizedBox(height: 18),
            _buildSectionHeader('TÙY CHỈNH ĐỊA CHỈ KẾT NỐI TRỰC TIẾP', tokens),
            const SizedBox(height: 10),
            _buildEndpointsInputCard(tokens),
            const SizedBox(height: 20),
            _buildSectionHeader('GIAO THỨC & BẢO MẬT MÃ HÓA', tokens),
            const SizedBox(height: 10),
            _buildProtocolsCard(tokens),
            const SizedBox(height: 20),
            _buildLivePacketLogsSection(tokens),
            const SizedBox(height: 24),
            SenPrimaryButton(
              height: 52,
              borderRadius: 16,
              icon: CupertinoIcons.checkmark_seal_fill,
              label: 'Lưu cấu hình Gateway',
              textStyle: AppTheme.font(
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
              onPressed: _saveConfig,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNetworkHealthCard(SenThemeTokens tokens) {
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
                CupertinoIcons.waveform_path_ecg,
                color: tokens.brandPrimaryText,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Trạng Thái Đường Truyền Realtime',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.pageTextPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: _testConnection,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 36),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: isDark ? tokens.cardElevatedSurface : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: tokens.buttonOutlinedBorder.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_isTesting)
                        SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: tokens.brandPrimary,
                          ),
                        )
                      else
                        Icon(
                          CupertinoIcons.arrow_clockwise,
                          color: tokens.brandPrimaryText,
                          size: 13.5,
                        ),
                      const SizedBox(width: 5),
                      Text(
                        'Đo lại Ping',
                        style: TextStyle(
                          color: tokens.brandPrimaryText,
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildMetricCol(
                  'Độ trễ (RTT)',
                  '$_pingMs ms',
                  successFg,
                  tokens,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMetricCol(
                  'Mất gói (Loss)',
                  '0.0 %',
                  successFg,
                  tokens,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMetricCol(
                  'Băng thông',
                  '1.2 Gbps',
                  tokens.brandPrimaryText,
                  tokens,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (_pingMs / 100).clamp(0.1, 1.0),
              backgroundColor:
                  isDark ? tokens.cardElevatedSurface : Colors.white,
              valueColor: AlwaysStoppedAnimation<Color>(tokens.brandPrimary),
              minHeight: 6,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Kết nối ổn định với tiêu chuẩn mã hóa ngân hàng, đáp ứng chuyển tiền tức thì.',
            style: TextStyle(
              color: tokens.pageTextSecondary,
              fontSize: 11.5,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCol(
      String label, String val, Color valColor, SenThemeTokens tokens) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: tokens.pageTextSecondary,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          val,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: valColor,
            fontWeight: FontWeight.w800,
            fontSize: 17,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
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

  Widget _buildGatewaysList(SenThemeTokens tokens) {
    final isDark = tokens.isDark;
    final successFg =
        isDark ? const Color(0xFF34D399) : AppColors.successText;
    return Column(
      children: List.generate(_gateways.length, (idx) {
        final g = _gateways[idx];
        final isSelected = _selectedGatewayIdx == idx;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: isSelected
                ? tokens.buttonSecondaryBg
                : tokens.cardSurface,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: () => _selectGateway(idx),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isSelected
                        ? tokens.brandPrimary
                        : tokens.cardBorder,
                    width: isSelected ? 1.5 : 0.8,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      isSelected
                          ? CupertinoIcons.checkmark_circle_fill
                          : CupertinoIcons.circle,
                      color: isSelected
                          ? tokens.brandPrimary
                          : tokens.pageTextMuted,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            g['name'] as String,
                            style: TextStyle(
                              color: isSelected
                                  ? tokens.brandPrimaryText
                                  : tokens.pageTextPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            g['url'] as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: tokens.pageTextSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? (isDark
                                ? const Color(0xFF0E2920)
                                : AppColors.successBg)
                            : tokens.tileIconPlate,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSelected
                              ? (isDark
                                  ? successFg.withValues(alpha: 0.45)
                                  : AppColors.successBorder)
                              : tokens.tileIconBorder,
                        ),
                      ),
                      child: Text(
                        '${g['ping']} ms',
                        style: TextStyle(
                          color: isSelected
                              ? successFg
                              : tokens.pageTextSecondary,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildEndpointsInputCard(SenThemeTokens tokens) {
    final isDark = tokens.isDark;
    final fieldFill =
        isDark ? tokens.cardElevatedSurface : AppColors.surfaceLight;
    final fieldBorder = tokens.cardBorder;
    return GlassCard(
      quality: GlassQuality.standard,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'REST API Base URL (Dán link cổng 8080)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.pageTextPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: _pasteCodespacesUrl,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.buttonSecondaryBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color:
                            tokens.buttonOutlinedBorder.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          CupertinoIcons.doc_on_clipboard_fill,
                          color: tokens.brandPrimaryText,
                          size: 12,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Dán nhanh',
                          style: TextStyle(
                            color: tokens.brandPrimaryText,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _apiUrlCtrl,
              onChanged: (val) => _wsUrlCtrl.text = DioClient.deriveWsUrl(val),
              style: TextStyle(
                color: tokens.pageTextPrimary,
                fontSize: 13,
                fontFamily: 'monospace',
              ),
              decoration: InputDecoration(
                hintText: 'https://xxx-8080.app.github.dev/api/v1',
                hintStyle: TextStyle(
                  color: tokens.pageTextMuted,
                  fontSize: 12,
                ),
                filled: true,
                fillColor: fieldFill,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: fieldBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: fieldBorder),
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'WebSocket STOMP URL (Tự đồng bộ từ REST URL)',
              style: TextStyle(
                color: tokens.pageTextPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _wsUrlCtrl,
              style: TextStyle(
                color: tokens.pageTextPrimary,
                fontSize: 13,
                fontFamily: 'monospace',
              ),
              decoration: InputDecoration(
                filled: true,
                fillColor: fieldFill,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: fieldBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: fieldBorder),
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProtocolsCard(SenThemeTokens tokens) {
    return GlassCard(
      quality: GlassQuality.standard,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            _buildToggleRow(
              title: 'HTTP/2 Multiplexing',
              subtitle: 'Gộp luồng nhiều request cùng lúc, giảm độ trễ 40%',
              val: _http2Enabled,
              tokens: tokens,
              onChanged: (v) => setState(() => _http2Enabled = v),
            ),
            _buildDivider(),
            _buildToggleRow(
              title: 'Giao thức HTTP/3 (QUIC/UDP)',
              subtitle: 'Chuyển mạch mạng không gián đoạn giữa Wifi và 4G/5G',
              val: _quicEnabled,
              tokens: tokens,
              onChanged: (v) => setState(() => _quicEnabled = v),
            ),
            _buildDivider(),
            _buildToggleRow(
              title: 'Khóa ghim chứng chỉ SSL Pinning',
              subtitle: 'Ngăn chặn tấn công Man-In-The-Middle (Bắt buộc bật)',
              val: _sslPinningEnabled,
              tokens: tokens,
              onChanged: (v) => setState(() => _sslPinningEnabled = v),
            ),
            _buildDivider(),
            _buildToggleRow(
              title: 'Idempotency Key chống trùng lệnh',
              subtitle: 'Ngăn chặn trừ tiền 2 lần khi mạng chập chờn',
              val: _idempotencyLogEnabled,
              tokens: tokens,
              onChanged: (v) => setState(() => _idempotencyLogEnabled = v),
            ),
            _buildDivider(),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Thời gian chờ kết nối (Timeout)',
                        style: TextStyle(
                          color: tokens.pageTextPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_timeoutSeconds.toInt()} giây (Mặc định: 15s)',
                        style: TextStyle(
                          color: tokens.pageTextSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 120,
                  child: Slider(
                    value: _timeoutSeconds,
                    min: 5,
                    max: 30,
                    divisions: 5,
                    activeColor: tokens.brandPrimary,
                    inactiveColor: tokens.subtleDivider,
                    onChanged: (v) => setState(() => _timeoutSeconds = v),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToggleRow({
    required String title,
    required String subtitle,
    required bool val,
    required SenThemeTokens tokens,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: tokens.pageTextPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  color: tokens.pageTextSecondary,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        CupertinoSwitch(
          value: val,
          activeTrackColor: tokens.brandPrimary,
          onChanged: (next) {
            HapticFeedback.selectionClick();
            onChanged(next);
          },
        ),
      ],
    );
  }

  Widget _buildDivider() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Divider(
        color: SenThemeTokens.of(context).subtleDivider,
        height: 1,
      ),
    );
  }

  Widget _buildLivePacketLogsSection(SenThemeTokens tokens) {
    final postTint = Color.lerp(tokens.brandPrimaryLight, Colors.white, 0.38)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _showPacketLogs = !_showPacketLogs);
          },
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'NHẬT KÝ GÓI TIN MẠNG (LIVE LOGS)',
                    style: AppTheme.font(
                      color: tokens.brandPrimaryText,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      fontSize: 12,
                    ),
                  ),
                ),
                Text(
                  _showPacketLogs ? 'Thu gọn' : 'Mở xem (${_packetLogs.length})',
                  style: TextStyle(
                    color: tokens.brandPrimaryText,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  _showPacketLogs
                      ? CupertinoIcons.chevron_up
                      : CupertinoIcons.chevron_down,
                  size: 14,
                  color: tokens.brandPrimaryText,
                ),
              ],
            ),
          ),
        ),
        if (_showPacketLogs) ...[
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
            ),
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: _packetLogs.map((p) {
                final isOk =
                    (p['status'] as int) == 200 || (p['status'] as int) == 101;
                final badgeAccent =
                    p['method'] == 'POST' ? postTint : tokens.accentGlow;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: badgeAccent.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: badgeAccent.withValues(alpha: 0.35),
                            width: 0.5,
                          ),
                        ),
                        child: Text(
                          p['method'] as String,
                          style: TextStyle(
                            color: badgeAccent,
                            fontWeight: FontWeight.bold,
                            fontSize: 10,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          p['path'] as String,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            fontFamily: 'monospace',
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        p['duration'] as String,
                        style: TextStyle(
                          color: isOk
                              ? const Color(0xFF34D399)
                              : Colors.redAccent,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ],
    );
  }
}
