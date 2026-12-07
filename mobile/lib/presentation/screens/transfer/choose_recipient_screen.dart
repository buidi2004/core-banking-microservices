import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/core/utils/smart_transfer_parser.dart';
import 'package:sen_hong_bank/data/datasources/remote/beneficiary_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/transfer_remote_datasource.dart';
import '../../widgets/glass_back_button.dart';

/// Màn hình Siêu Chuyển Tiền SenBank
/// Bố cục và tính năng 100% chuẩn giao diện mẫu:
/// - 5 ô tính năng vuông bo góc: Số tài khoản, Số điện thoại, Số thẻ, Mẫu chuyển, Quốc tế
/// - Hộp Siêu trợ lý SenAI với Chụp ảnh, Tải ảnh, Dán thông minh
/// - 2 thẻ phân nhánh: Gần đây (+8 logo) & Ví điện tử đối tác (+3)
/// - Money Chat danh bạ giao dịch gần đây
class ChooseRecipientScreen extends StatefulWidget {
  final String? initialQuery;
  const ChooseRecipientScreen({super.key, this.initialQuery});

  @override
  State<ChooseRecipientScreen> createState() => _ChooseRecipientScreenState();
}

class _LookupViewState {
  final bool isLookingUp;
  final Map<String, dynamic>? recipient;
  final String? error;

  const _LookupViewState({
    this.isLookingUp = false,
    this.recipient,
    this.error,
  });

  static const idle = _LookupViewState();
}

class _MoneyChatContact {
  final String name;
  final String account;
  final String subtitle;
  final String bank;
  final String walletId;
  final String? logoAsset;

  const _MoneyChatContact({
    required this.name,
    required this.account,
    required this.subtitle,
    required this.bank,
    required this.walletId,
    required this.logoAsset,
  });
}

class _ChooseRecipientScreenState extends State<ChooseRecipientScreen> {
  static final RegExp _separatorRegex = RegExp(r'[\s\.\-]');
  // Dùng vật liệu kính mờ nhẹ tắt blur đa pass (blur: 0, frost: 0) & bỏ shadow
  // clip even-odd trên nhánh GlassQuality.minimal để triệt tiêu 16 BackdropFilterLayer,
  // 16 GeometryTransformTrackingLayer và 16 _InverseShapeClipper mỗi frame cuộn/gõ.
  static const LiquidGlassSettings _kScrollGlassMaterial = LiquidGlassSettings(
    bodyMode: GlassBodyMode.clear,
    glassColor: Color(0x58FBFBFF),
    frost: 0,
    frostOpacity: 0,
    blur: 0,
    saturation: 1.0,
    thickness: 16,
    lightIntensity: 0,
    fresnelStrength: 0,
    edgeAbsorption: 0,
    rimShade: 0,
    rimLight: 0,
    shadow: <BoxShadow>[],
  );

  static final BoxDecoration _kFrostedRimDecoration = BoxDecoration(
    borderRadius: BorderRadius.circular(16),
    border: Border.all(
      color: Colors.white.withValues(alpha: 0.80),
      width: 0.85,
    ),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.035),
        blurRadius: 8,
        offset: const Offset(0, 2),
      ),
    ],
  );

  late final TextEditingController _searchController;
  final ValueNotifier<int> _serviceModeNotifier = ValueNotifier<int>(
      0); // 0: Số TK, 1: SĐT, 2: Số thẻ, 3: Mẫu chuyển, 4: Quốc tế

  Timer? _debounceTimer;
  final ValueNotifier<_LookupViewState> _lookupNotifier =
      ValueNotifier<_LookupViewState>(_LookupViewState.idle);

  final ValueNotifier<List<_MoneyChatContact>> _beneficiariesNotifier =
      ValueNotifier<List<_MoneyChatContact>>(const []);

  String _myPhoneNumber = '';

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.initialQuery ?? '');
    _loadMyPhone();
    _loadBeneficiaries();
    _searchController.addListener(_onSearchChanged);
    if (widget.initialQuery != null && widget.initialQuery!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _onSearchChanged();
      });
    }
  }

  Future<void> _loadMyPhone() async {
    try {
      final phone = await AppSecureStorage.safeRead(
        AppSecureStorage.instance,
        key: AppConstants.keyPhoneNumber,
      );
      if (phone != null && mounted) {
        _myPhoneNumber = phone.replaceAll(_separatorRegex, '');
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _serviceModeNotifier.dispose();
    _lookupNotifier.dispose();
    _beneficiariesNotifier.dispose();
    super.dispose();
  }

  static String? _resolveBankLogoAsset(String bank) {
    final b = bank.toUpperCase();
    if (b.contains('MB')) return 'assets/icons/bank_mb.png';
    if (b.contains('VCB') || b.contains('VIETCOM')) {
      return 'assets/icons/bank_vcb.png';
    }
    if (b.contains('TCB') || b.contains('TECHCOM')) {
      return 'assets/icons/bank_tcb.png';
    }
    if (b.contains('AGRI')) return 'assets/icons/bank_agri.png';
    return null;
  }

  Future<void> _loadBeneficiaries() async {
    try {
      final items = await BeneficiaryRemoteDataSource().getAll();
      if (!mounted) return;
      final contacts = <_MoneyChatContact>[];
      for (final item in items) {
        final rawName =
            (item['name'] ?? item['fullName'] ?? item['nickname'] ?? '')
                .toString()
                .trim();
        final account =
            (item['accountNumber'] ?? item['phoneNumber'] ?? '').toString();
        if (rawName.isEmpty || account.isEmpty) continue;
        final bank = (item['bankCode'] ?? 'Ví Sen Hồng').toString();
        contacts.add(
          _MoneyChatContact(
            name: rawName.toUpperCase(),
            account: account,
            subtitle: '$account | $bank',
            bank: bank,
            walletId: (item['walletId'] ?? '').toString(),
            logoAsset: _resolveBankLogoAsset(bank),
          ),
        );
        if (contacts.length >= 8) break;
      }
      _beneficiariesNotifier.value = List.unmodifiable(contacts);
    } catch (_) {}
  }

  void _onSearchChanged() {
    final text = _searchController.text.trim();
    _debounceTimer?.cancel();
    if (text.isEmpty) {
      if (mounted &&
          (_lookupNotifier.value.isLookingUp ||
              _lookupNotifier.value.recipient != null ||
              _lookupNotifier.value.error != null)) {
        _lookupNotifier.value = _LookupViewState.idle;
      }
      return;
    }

    final clean = text.replaceAll(_separatorRegex, '');
    if (clean.length >= 8) {
      _debounceTimer = Timer(const Duration(milliseconds: 350), () {
        _lookupRecipient(clean);
      });
    } else {
      if (_lookupNotifier.value.recipient != null ||
          _lookupNotifier.value.error != null) {
        _lookupNotifier.value = _LookupViewState.idle;
      }
    }
  }

  Future<void> _lookupRecipient(String query) async {
    final clean = query.trim().replaceAll(_separatorRegex, '');
    if (clean.isEmpty) return;

    final phoneClean = clean.startsWith('+84')
        ? '0${clean.substring(3)}'
        : (clean.startsWith('84') && clean.length == 11)
            ? '0${clean.substring(2)}'
            : clean;

    if (_myPhoneNumber.isNotEmpty && phoneClean == _myPhoneNumber) {
      _lookupNotifier.value = const _LookupViewState(
        error: 'Không thể chuyển tiền vào chính tài khoản của bạn',
      );
      return;
    }

    _lookupNotifier.value = const _LookupViewState(isLookingUp: true);

    try {
      final info = await TransferRemoteDataSource().getRecipient(clean);
      if (!mounted) return;
      _lookupNotifier.value = _LookupViewState(recipient: info);
    } catch (e) {
      if (!mounted) return;
      _lookupNotifier.value = const _LookupViewState(
        error: 'Không tìm thấy tài khoản SenBank với SĐT/STK này',
      );
    }
  }

  void _continueToAmount() async {
    final text = _searchController.text.trim();
    final clean = text.replaceAll(_separatorRegex, '');
    if (clean.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('Vui lòng nhập SĐT, mã ví hoặc số tài khoản người nhận')),
      );
      return;
    }

    final existingRecipient = _lookupNotifier.value.recipient;
    if (existingRecipient != null) {
      _navigateToAmount(
        recipient: existingRecipient['fullName']?.toString() ?? text,
        phone: existingRecipient['phoneNumber']?.toString() ?? text,
        walletId: existingRecipient['walletId']?.toString() ?? '',
      );
      return;
    }

    _lookupNotifier.value = const _LookupViewState(isLookingUp: true);
    try {
      final info = await TransferRemoteDataSource().getRecipient(text);
      if (!mounted) return;
      _lookupNotifier.value = _LookupViewState(recipient: info);
      _navigateToAmount(
        recipient: info['fullName']?.toString() ?? text,
        phone: info['phoneNumber']?.toString() ?? text,
        walletId: info['walletId']?.toString() ?? '',
      );
    } catch (e) {
      if (!mounted) return;
      _lookupNotifier.value = const _LookupViewState(
        error: 'Không tìm thấy tài khoản SenBank với SĐT/STK này',
      );
      _navigateToAmount(recipient: text);
    }
  }

  void _navigateToAmount(
      {required String recipient,
      String? phone,
      String? walletId,
      String? amount,
      String? note}) {
    _debounceTimer?.cancel();
    final uri = Uri(
      path: '/transfer/amount',
      queryParameters: {
        'recipient': recipient,
        if (phone != null && phone.isNotEmpty) 'phoneNumber': phone,
        if (walletId != null && walletId.isNotEmpty) 'walletId': walletId,
        if (amount != null && amount.isNotEmpty) 'amount': amount,
        if (note != null && note.isNotEmpty) 'note': note,
      },
    );
    context.push(uri.toString());
  }

  Future<void> _pasteFromClipboard() async {
    HapticFeedback.selectionClick();
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bộ nhớ tạm đang trống')),
      );
      return;
    }
    _searchController.text = text;
    final parsed = SmartTransferParser.parse(text);
    if (parsed.hasTransferInfo && parsed.accountNumber != null) {
      final cleanAccount = parsed.accountNumber!.replaceAll(RegExp(r'\s+'), '');
      _lookupRecipient(cleanAccount);
      if (parsed.amount != null && parsed.amount! > 0) {
        _navigateToAmount(
          recipient: parsed.recipientName ?? cleanAccount,
          phone: cleanAccount,
          amount: parsed.amount!.toInt().toString(),
          note: parsed.note,
        );
      }
    } else {
      _lookupRecipient(text);
    }
  }

  Future<void> _scanFromImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final XFile? file = await picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (file == null) return;

      _lookupNotifier.value = const _LookupViewState(isLookingUp: true);
      final controller = MobileScannerController();
      try {
        final BarcodeCapture? capture =
            await controller.analyzeImage(file.path);

        if (capture != null && capture.barcodes.isNotEmpty) {
          String? rawValue;
          for (final b in capture.barcodes) {
            if (b.rawValue != null && b.rawValue!.trim().isNotEmpty) {
              rawValue = b.rawValue!.trim();
              break;
            }
          }
          if (rawValue != null && rawValue.isNotEmpty) {
            final parsed = SmartTransferParser.parse(rawValue);
            _lookupNotifier.value = _LookupViewState.idle;
            if (parsed.accountNumber != null) {
              _searchController.text = parsed.accountNumber!;
              _lookupRecipient(parsed.accountNumber!);
              if (parsed.amount != null && parsed.amount! > 0) {
                _navigateToAmount(
                  recipient: parsed.recipientName ?? parsed.accountNumber!,
                  phone: parsed.accountNumber!,
                  amount: parsed.amount!.toInt().toString(),
                  note: parsed.note,
                );
              }
            } else {
              _searchController.text = rawValue;
              _lookupRecipient(rawValue);
            }
            return;
          }
        }
        _lookupNotifier.value = _LookupViewState.idle;
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Không tìm thấy mã QR trong ảnh được chọn')),
        );
      } finally {
        await controller.dispose();
      }
    } catch (e) {
      if (mounted) {
        _lookupNotifier.value = _LookupViewState.idle;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi quét ảnh: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final topHeaderSliver = SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Tiêu đề lớn "Siêu chuyển tiền"
          Text(
            'Siêu chuyển tiền',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: tokens.brandPrimaryText,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 18),

          // 2. Cụm 5 icon tròn + 3. Khung SenAI gộp vào 1 AdaptiveLiquidGlassLayer
          // tối giản (blur: 0, 0 TransformTracking) bọc RepaintBoundary để giữ kính
          // sáng sạch mà không tạo offscreen BackdropFilter pass khi cuộn/nhập.
          RepaintBoundary(
            child: AdaptiveLiquidGlassLayer(
              settings: _kScrollGlassMaterial,
              quality: GlassQuality.minimal,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildCircularServiceModesRow(),
                  const SizedBox(height: 18),
                  _buildAiSmartTransferCard(),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Realtime Recipient Card (cô lập bằng ValueListenableBuilder)
          ValueListenableBuilder<_LookupViewState>(
            valueListenable: _lookupNotifier,
            builder: (context, lookup, _) {
              final hasSlot = lookup.isLookingUp ||
                  lookup.recipient != null ||
                  lookup.error != null;
              if (!hasSlot) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (lookup.isLookingUp) _buildLookingUpIndicator(),
                  if (lookup.recipient != null)
                    _buildRecipientVerifiedCard(lookup.recipient!),
                  if (lookup.error != null)
                    _buildLookupErrorCard(lookup.error!),
                  const SizedBox(height: 14),
                ],
              );
            },
          ),

          // 4. Hai thẻ phân nhánh: Gần đây & Ví điện tử đối tác
          RepaintBoundary(child: _buildSplitShortcutsRow()),
          const SizedBox(height: 22),

          // 5. Tiêu đề Money Chat
          _buildMoneyChatHeader(tokens),
          const SizedBox(height: 10),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        backgroundColor: Colors.transparent,
        leading: GlassBackButton(
          onTap: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              context.go('/');
            }
          },
        ),
        actions: [
          IconButton(
            tooltip: 'Thông báo',
            icon: Icon(CupertinoIcons.bell,
                color: tokens.brandPrimaryText, size: 22),
            onPressed: () => context.push('/notifications'),
          ),
          IconButton(
            tooltip: 'Trang chủ',
            icon: Icon(CupertinoIcons.house,
                color: tokens.brandPrimaryText, size: 22),
            onPressed: () => context.go('/'),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await _loadBeneficiaries();
          await _loadMyPhone();
        },
        color: tokens.brandPrimary,
        child: CustomScrollView(
          cacheExtent: 260,
          physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics()),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
              sliver: SliverMainAxisGroup(
                slivers: [
                  topHeaderSliver,
                  ValueListenableBuilder<List<_MoneyChatContact>>(
                    valueListenable: _beneficiariesNotifier,
                    builder: (context, contacts, _) =>
                        _buildMoneyChatSliver(tokens, contacts),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 10)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // WIDGETS CON THEO CHUẨN GIAO DIỆN MẪU
  // ===========================================================================

  /// Cụm 5 ô vuông bo góc (rounded tile): Số tài khoản, Số điện thoại, Số thẻ, Mẫu chuyển, Quốc tế
  Widget _buildCircularServiceModesRow() {
    final tokens = SenThemeTokens.of(context);
    const modes = [
      (
        title: 'Số\ntài khoản',
        asset: 'assets/icons/mode_account.png',
        index: 0,
      ),
      (
        title: 'Số\nđiện thoại',
        asset: 'assets/icons/mode_phone.png',
        index: 1,
      ),
      (
        title: 'Số thẻ',
        asset: 'assets/icons/mode_card.png',
        index: 2,
      ),
      (
        title: 'Mẫu\nchuyển',
        asset: 'assets/icons/mode_template.png',
        index: 3,
      ),
      (
        title: 'Thẻ &\nquốc tế',
        asset: 'assets/icons/mode_international.png',
        index: 4,
      ),
    ];

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: modes
          .map(
            (m) => Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: _ServiceModeTile(
                  index: m.index,
                  title: m.title,
                  asset: m.asset,
                  serviceModeNotifier: _serviceModeNotifier,
                  tokens: tokens,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _serviceModeNotifier.value = m.index;
                    if (m.index == 3) {
                      context.push('/beneficiaries');
                    } else if (m.index == 4) {
                      context.push('/international-transfer');
                    }
                  },
                ),
              ),
            ),
          )
          .toList(growable: false),
    );
  }

  /// Khung SenAI: Nhập thông tin chuyển tiền + Chụp ảnh / Tải ảnh / Dán
  Widget _buildAiSmartTransferCard() {
    final tokens = SenThemeTokens.of(context);
    return RepaintBoundary(
      child: CustomPaint(
        foregroundPainter: _GradientBorderPainter(
          radius: 18,
          strokeWidth: 1.4,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF00E5FF),
              const Color(0xFF00E676),
              const Color(0xFF2979FF),
              tokens.brandPrimary,
            ],
          ),
        ),
        child: GlassContainer(
          shape: const LiquidRoundedSuperellipse(borderRadius: 18),
          padding: EdgeInsets.zero,
          useOwnLayer: false,
          quality: GlassQuality.minimal,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top row: SenAI badge + nút quét VietQR
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      gradient: tokens.primaryGradient,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(CupertinoIcons.sparkles,
                            color: tokens.buttonPrimaryFg, size: 12),
                        const SizedBox(width: 4),
                        Text(
                          'SenAI',
                          style: TextStyle(
                            color: tokens.buttonPrimaryFg,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(11),
                      color: Colors.white.withValues(alpha: 0.45),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.65),
                        width: 0.8,
                      ),
                    ),
                    child: IconButton(
                      tooltip: 'Quét mã VietQR',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      icon: Icon(
                        CupertinoIcons.qrcode_viewfinder,
                        color: tokens.brandPrimaryText,
                        size: 20,
                      ),
                      onPressed: () => context.push('/scan-qr'),
                    ),
                  ),
                ],
              ),
            ),

            // Input field nhập, dán thông tin chuyển tiền (bọc RepaintBoundary riêng
            // để con trỏ nhấp nháy & từng phím gõ không repaint khung kính SenAI)
            RepaintBoundary(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: ValueListenableBuilder<int>(
                  valueListenable: _serviceModeNotifier,
                  builder: (context, mode, _) => TextField(
                    controller: _searchController,
                    keyboardType: mode == 0
                        ? TextInputType.number
                        : mode == 1
                            ? TextInputType.phone
                            : TextInputType.text,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: tokens.brandPrimaryText,
                    ),
                    decoration: InputDecoration(
                      hintText: mode == 0
                          ? 'Nhập, dán thông tin chuyển tiền'
                          : mode == 1
                              ? 'Nhập số điện thoại ví Sen Hồng'
                              : mode == 2
                                  ? 'Nhập số thẻ ngân hàng (16-19 số)'
                                  : 'Nhập, dán thông tin chuyển tiền',
                      hintStyle: TextStyle(
                        color: AppColors.textPrimaryLight.withValues(alpha: 0.72),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                      filled: false,
                      fillColor: Colors.transparent,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    onSubmitted: (_) => _continueToAmount(),
                  ),
                ),
              ),
            ),

            const Divider(height: 1, color: Color(0x55FFFFFF)),

            // 3 Nút tương tác AI: Chụp ảnh | Tải ảnh | Dán
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => _scanFromImage(ImageSource.camera),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Icon(CupertinoIcons.camera,
                                    size: 16, color: tokens.brandPrimaryText),
                                Positioned(
                                  top: -4,
                                  right: -5,
                                  child: Icon(CupertinoIcons.sparkles,
                                      size: 10, color: tokens.brandPrimaryText),
                                ),
                              ],
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                                child: Text(
                              'Chụp ảnh',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: tokens.brandPrimaryText,
                              ),
                              overflow: TextOverflow.ellipsis,
                            )),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Container(
                      height: 16, width: 1, color: const Color(0xFFE2E8F0)),
                  Expanded(
                    child: InkWell(
                      onTap: () => _scanFromImage(ImageSource.gallery),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Icon(CupertinoIcons.photo,
                                    size: 16, color: tokens.brandPrimaryText),
                                Positioned(
                                  top: -4,
                                  right: -5,
                                  child: Icon(CupertinoIcons.sparkles,
                                      size: 10, color: tokens.brandPrimaryText),
                                ),
                              ],
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                                child: Text(
                              'Tải ảnh',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: tokens.brandPrimaryText,
                              ),
                              overflow: TextOverflow.ellipsis,
                            )),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Container(
                      height: 16, width: 1, color: const Color(0xFFE2E8F0)),
                  Expanded(
                    child: InkWell(
                      onTap: _pasteFromClipboard,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Icon(CupertinoIcons.doc_on_clipboard,
                                    size: 16, color: tokens.brandPrimaryText),
                                Positioned(
                                  top: -4,
                                  right: -5,
                                  child: Icon(CupertinoIcons.sparkles,
                                      size: 10, color: tokens.brandPrimaryText),
                                ),
                              ],
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                                child: Text(
                              'Dán',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: tokens.brandPrimaryText,
                              ),
                              overflow: TextOverflow.ellipsis,
                            )),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }

  /// Hai thẻ phân nhánh song song: Gần đây (+8 logo) & Ví điện tử đối tác (+3)
  Widget _buildSplitShortcutsRow() {
    final tokens = SenThemeTokens.of(context);
    return AdaptiveLiquidGlassLayer(
      settings: _kScrollGlassMaterial,
      quality: GlassQuality.minimal,
      child: Row(
        children: [
          // Thẻ trái: Gần đây >
          Expanded(
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                context.push('/beneficiaries');
              },
              borderRadius: BorderRadius.circular(16),
              child: DecoratedBox(
                decoration: _kFrostedRimDecoration,
                child: GlassContainer(
                  shape: const LiquidRoundedSuperellipse(borderRadius: 16),
                  padding: const EdgeInsets.all(12),
                  useOwnLayer: false,
                  quality: GlassQuality.minimal,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Gần đây',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: tokens.brandPrimaryText,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(CupertinoIcons.chevron_forward,
                              size: 12, color: tokens.brandPrimaryText),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _buildBankMiniBadge('TCB'),
                          const SizedBox(width: 5),
                          _buildBankMiniBadge('AGRI'),
                          const SizedBox(width: 5),
                          Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.5),
                              borderRadius:
                                  const BorderRadius.all(Radius.circular(8)),
                            ),
                            child: Center(
                              child: Text(
                                '+8',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: tokens.brandPrimaryText,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Thẻ phải: Ví điện tử & đối tác >
          Expanded(
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text(
                          'Chuyển tiền liên ví điện tử & đối tác sẵn sàng 24/7')),
                );
              },
              borderRadius: BorderRadius.circular(16),
              child: DecoratedBox(
                decoration: _kFrostedRimDecoration,
                child: GlassContainer(
                  shape: const LiquidRoundedSuperellipse(borderRadius: 16),
                  padding: const EdgeInsets.all(12),
                  useOwnLayer: false,
                  quality: GlassQuality.minimal,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Ví điện tử & đối tác',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: tokens.brandPrimaryText,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(CupertinoIcons.chevron_forward,
                              size: 12, color: tokens.brandPrimaryText),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _buildBankMiniBadge('VTL'),
                          const SizedBox(width: 5),
                          _buildBankMiniBadge('ZALO'),
                          const SizedBox(width: 5),
                          _buildBankMiniBadge('MOMO'),
                          const SizedBox(width: 5),
                          Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.5),
                              borderRadius:
                                  const BorderRadius.all(Radius.circular(8)),
                            ),
                            child: Center(
                              child: Text(
                                '+3',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: tokens.brandPrimaryText,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMoneyChatHeader(SenThemeTokens tokens) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            'Money Chat',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: tokens.brandPrimaryText,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Row(
          children: [
            IconButton(
              tooltip: 'Tìm kiếm danh bạ',
              icon: Icon(CupertinoIcons.search,
                  size: 20, color: tokens.brandPrimaryText),
              onPressed: () {
                HapticFeedback.selectionClick();
                context.push('/beneficiaries');
              },
            ),
            InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                context.push('/beneficiaries');
              },
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: tokens.resolvedElevatedBg,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(CupertinoIcons.plus,
                        size: 13, color: tokens.resolvedElevatedFg),
                    const SizedBox(width: 4),
                    Text(
                      'Chat mới',
                      style: TextStyle(
                        color: tokens.resolvedElevatedFg,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Danh sách Money Chat dạng sliver lazy để không ép render eager hoặc lồng BackdropFilter lớn khi cuộn
  Widget _buildMoneyChatSliver(
    SenThemeTokens tokens,
    List<_MoneyChatContact> contacts,
  ) {
    if (contacts.isEmpty) {
      return SliverToBoxAdapter(
        child: DecoratedBox(
          decoration: _kFrostedRimDecoration,
          child: const GlassCard(
            settings: _kScrollGlassMaterial,
            quality: GlassQuality.minimal,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 18),
              child: Row(
                children: [
                  Icon(CupertinoIcons.person_crop_circle,
                      size: 22, color: AppColors.textMutedLight),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Chưa có người nhận gần đây',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondaryLight,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return SliverList.builder(
      addAutomaticKeepAlives: false,
      addRepaintBoundaries: false,
      itemCount: contacts.length,
      itemBuilder: (context, index) {
        final contact = contacts[index];
        return RepaintBoundary(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: DecoratedBox(
              decoration: _kFrostedRimDecoration,
              child: GlassCard(
                settings: _kScrollGlassMaterial,
                quality: GlassQuality.minimal,
                child: Material(
                  type: MaterialType.transparency,
                  child: ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      _navigateToAmount(
                        recipient: contact.name,
                        phone: contact.account,
                        walletId: contact.walletId,
                      );
                    },
                    leading: _buildContactAvatar(
                      contact.bank,
                      contact.logoAsset,
                    ),
                    title: Text(
                      contact.name,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: tokens.brandPrimaryText,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      contact.subtitle,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textSecondaryLight,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(
                      CupertinoIcons.chevron_forward,
                      size: 14,
                      color: AppColors.textMutedLight,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Avatar người dùng hoặc logo ngân hàng chuẩn ảnh chân thật 100%
  Widget _buildContactAvatar(String bank, String? logoAsset) {
    final tokens = SenThemeTokens.of(context);

    if (logoAsset != null) {
      return Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 5,
              offset: const Offset(0, 1.5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.asset(
            logoAsset,
            width: 44,
            height: 44,
            fit: BoxFit.contain,
            cacheWidth: 132,
            cacheHeight: 132,
          ),
        ),
      );
    }

    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: Colors.white,
        border: Border.all(
            color: tokens.brandPrimary.withValues(alpha: 0.15), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Center(
        child: _buildBankMiniBadge(bank),
      ),
    );
  }

  /// Huy hiệu logo ngân hàng / ví điện tử chuẩn hình ảnh nhận diện thực tế
  Widget _buildBankMiniBadge(String bankCode) {
    final tokens = SenThemeTokens.of(context);
    String? assetPath;
    switch (bankCode.toUpperCase()) {
      case 'TCB':
      case 'TECHCOMBANK':
        assetPath = 'assets/icons/bank_tcb.png';
        break;
      case 'AGRI':
      case 'AGRIBANK':
        assetPath = 'assets/icons/bank_agri.png';
        break;
      case 'MB':
      case 'MBBANK':
        assetPath = 'assets/icons/bank_mb.png';
        break;
      case 'VCB':
      case 'VIETCOMBANK':
        assetPath = 'assets/icons/bank_vcb.png';
        break;
      case 'VTL':
      case 'VIETTEL':
      case 'VIETTELMONEY':
        assetPath = 'assets/icons/wallet_viettel.png';
        break;
      case 'ZALO':
      case 'ZALOPAY':
        assetPath = 'assets/icons/wallet_zalopay.png';
        break;
      case 'MOMO':
        assetPath = 'assets/icons/wallet_momo.png';
        break;
    }

    if (assetPath != null) {
      return Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.asset(
            assetPath,
            width: 26,
            height: 26,
            fit: BoxFit.cover,
            cacheWidth: 84,
            cacheHeight: 84,
          ),
        ),
      );
    }

    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: tokens.buttonPrimaryBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: tokens.buttonPrimaryBg.withValues(alpha: 0.35),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Center(
        child: Text(
          bankCode.length > 3 ? bankCode.substring(0, 3) : bankCode,
          style: TextStyle(
            color: tokens.buttonPrimaryFg,
            fontSize: 7.5,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }

  Widget _buildLookingUpIndicator() {
    final tokens = SenThemeTokens.of(context);
    return RepaintBoundary(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: tokens.buttonSecondaryBg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: tokens.brandPrimaryText)),
            const SizedBox(width: 10),
            Text(
              'SenAI đang tự động nhận diện tên chủ tài khoản...',
              style: TextStyle(
                  fontSize: 12,
                  color: tokens.brandPrimaryText,
                  fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecipientVerifiedCard(Map<String, dynamic> recipient) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.emeraldGreen.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: AppColors.emeraldGreen.withOpacity(0.3), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: AppColors.emeraldGreen.withOpacity(0.12),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: AppColors.emeraldGreen.withOpacity(0.15),
            ),
            child: const Icon(CupertinoIcons.checkmark_seal_fill,
                color: AppColors.successTextLight, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (recipient['fullName'] ?? recipient['maskedName'] ?? '')
                      .toString()
                      .toUpperCase(),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.successTextLight,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'SĐT/STK: ${recipient['phoneNumber'] ?? ''} • Ví Sen Hồng',
                  style: const TextStyle(
                      fontSize: 11.5, color: AppColors.textSecondaryLight),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: _continueToAmount,
            style: ElevatedButton.styleFrom(
              backgroundColor: SenThemeTokens.of(context).resolvedElevatedBg,
              foregroundColor: SenThemeTokens.of(context).resolvedElevatedFg,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            child: const Text('Chuyển ngay',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildLookupErrorCard(String lookupError) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.error.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.error.withOpacity(0.25)),
      ),
      child: Row(
        children: [
          const Icon(CupertinoIcons.info_circle_fill,
              color: AppColors.errorText, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              lookupError,
              style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.errorText,
                  fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

class _GradientBorderPainter extends CustomPainter {
  const _GradientBorderPainter({
    required this.radius,
    required this.strokeWidth,
    required this.gradient,
  });

  final double radius;
  final double strokeWidth;
  final Gradient gradient;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(strokeWidth / 2),
      Radius.circular(radius),
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = gradient.createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _GradientBorderPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.gradient != gradient;
}

class _ServiceModeTile extends StatefulWidget {
  const _ServiceModeTile({
    required this.index,
    required this.title,
    required this.asset,
    required this.serviceModeNotifier,
    required this.tokens,
    required this.onTap,
  });

  final int index;
  final String title;
  final String asset;
  final ValueNotifier<int> serviceModeNotifier;
  final SenThemeTokens tokens;
  final VoidCallback onTap;

  @override
  State<_ServiceModeTile> createState() => _ServiceModeTileState();
}

class _ServiceModeTileState extends State<_ServiceModeTile> {
  late bool _isSelected;

  @override
  void initState() {
    super.initState();
    _isSelected = widget.serviceModeNotifier.value == widget.index;
    widget.serviceModeNotifier.addListener(_onModeChanged);
  }

  void _onModeChanged() {
    final nextSelected = widget.serviceModeNotifier.value == widget.index;
    if (nextSelected != _isSelected && mounted) {
      setState(() => _isSelected = nextSelected);
    }
  }

  @override
  void didUpdateWidget(covariant _ServiceModeTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.serviceModeNotifier != widget.serviceModeNotifier) {
      oldWidget.serviceModeNotifier.removeListener(_onModeChanged);
      widget.serviceModeNotifier.addListener(_onModeChanged);
      _isSelected = widget.serviceModeNotifier.value == widget.index;
    }
  }

  @override
  void dispose() {
    widget.serviceModeNotifier.removeListener(_onModeChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isSelected = _isSelected;
    final tokens = widget.tokens;
    return RepaintBoundary(
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: Colors.white.withValues(alpha: isSelected ? 0.90 : 0.72),
                  width: isSelected ? 1.0 : 0.8,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: tokens.brandPrimary.withValues(alpha: 0.16),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : null,
              ),
              child: GlassContainer(
                shape: const LiquidRoundedSuperellipse(borderRadius: 17),
                padding: const EdgeInsets.all(12),
                useOwnLayer: false,
                quality: GlassQuality.minimal,
                child: Center(
                  child: Image.asset(
                    widget.asset,
                    fit: BoxFit.contain,
                    cacheWidth: 96,
                    color: isSelected
                        ? tokens.brandPrimary
                        : tokens.brandPrimaryText,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 7),
            SizedBox(
              height: 32,
              child: Text(
                widget.title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: tokens.brandPrimaryText,
                  height: 1.25,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
