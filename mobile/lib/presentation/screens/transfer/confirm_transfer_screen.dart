import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/utils/navigation_utils.dart';
import 'package:sen_hong_bank/core/constants/backend_capabilities.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_typography.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/core/utils/currency_formatter.dart';
import 'package:sen_hong_bank/presentation/widgets/sen_action_button.dart';
import 'package:sen_hong_bank/data/datasources/remote/beneficiary_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/transfer_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/wallet_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/wallet_transaction_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/presentation/widgets/app_alerts.dart';
import 'package:sen_hong_bank/presentation/widgets/app_bar_seam_fade.dart';
import 'package:sen_hong_bank/presentation/widgets/pin_auth_bottom_sheet.dart';
import 'package:sen_hong_bank/presentation/widgets/qd2345_biometric_helper.dart';
import 'package:sen_hong_bank/presentation/widgets/router_tile.dart';

import '../../widgets/glass_back_button.dart';

class ConfirmTransferScreen extends StatefulWidget {
  final String recipient;
  final String? phoneNumber;
  final String? walletId;
  final double amount;
  final String note;

  /// Trạng thái "Lưu vào danh bạ" người dùng đã chọn ở màn nhập số tiền
  /// (nếu không truyền thì mặc định bật — hành vi cũ của màn confirm).
  final bool initialSaveBeneficiary;

  /// Biệt danh người dùng nhập ở màn nhập số tiền; dùng khi lưu danh bạ.
  final String? initialAlias;

  const ConfirmTransferScreen({
    super.key,
    required this.recipient,
    this.phoneNumber,
    this.walletId,
    required this.amount,
    required this.note,
    this.initialSaveBeneficiary = true,
    this.initialAlias,
  });

  @override
  State<ConfirmTransferScreen> createState() => _ConfirmTransferScreenState();
}

class _ConfirmSummaryState {
  final double fee;
  final double walletBalance;
  final bool isLoadingWallet;
  final String recipientName;
  final String recipientPhone;

  const _ConfirmSummaryState({
    this.fee = 0.0,
    this.walletBalance = 0.0,
    this.isLoadingWallet = true,
    this.recipientName = '',
    this.recipientPhone = '',
  });

  _ConfirmSummaryState copyWith({
    double? fee,
    double? walletBalance,
    bool? isLoadingWallet,
    String? recipientName,
    String? recipientPhone,
  }) =>
      _ConfirmSummaryState(
        fee: fee ?? this.fee,
        walletBalance: walletBalance ?? this.walletBalance,
        isLoadingWallet: isLoadingWallet ?? this.isLoadingWallet,
        recipientName: recipientName ?? this.recipientName,
        recipientPhone: recipientPhone ?? this.recipientPhone,
      );
}

class _ConfirmTransferScreenState extends State<ConfirmTransferScreen> {
  final ValueNotifier<bool> _saveBeneficiaryNotifier = ValueNotifier<bool>(true);
  String _beneficiaryAlias = '';
  final ValueNotifier<String> _pinNotifier = ValueNotifier<String>('');
  final ValueNotifier<String?> _pinErrorNotifier = ValueNotifier<String?>(null);
  final ValueNotifier<bool> _isSubmittingNotifier = ValueNotifier<bool>(false);
  late final ValueNotifier<_ConfirmSummaryState> _summaryNotifier;
  bool _isPinSheetOpen = false;

  String _sourceWalletId = '';
  String _sourceUserId = '';
  String _targetWalletId = '';
  String _targetUserId = '';

  /// MOB-017: idempotency key sinh MỘT lần khi người dùng bắt đầu xác nhận.
  String? _idempotencyKey;

  @override
  void initState() {
    super.initState();
    _targetWalletId = widget.walletId ?? '';
    _saveBeneficiaryNotifier.value = widget.initialSaveBeneficiary;
    _beneficiaryAlias = widget.initialAlias?.trim() ?? '';
    _summaryNotifier = ValueNotifier<_ConfirmSummaryState>(
      _ConfirmSummaryState(
        recipientName: widget.recipient,
        recipientPhone: widget.phoneNumber ?? '',
      ),
    );
    _loadInitialData();
  }

  @override
  void dispose() {
    _saveBeneficiaryNotifier.dispose();
    _pinNotifier.dispose();
    _pinErrorNotifier.dispose();
    _isSubmittingNotifier.dispose();
    _summaryNotifier.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    await Future.wait([
      _loadFee(),
      _loadWalletAndRecipient(),
    ]);
  }

  Future<void> _loadWalletAndRecipient() async {
    try {
      final walletFuture = WalletRemoteDataSource().getMyWallet();
      final userIdFuture = AppSecureStorage.safeRead(
        AppSecureStorage.instance,
        key: AppConstants.keyUserId,
      );
      final wallet = await walletFuture;
      // MOB-014/OPT-01: lấy userId từ session/secure storage, fallback về ví.
      final storedUserId = await userIdFuture;
      if (mounted) {
        _sourceWalletId = wallet.walletId;
        _sourceUserId = (storedUserId != null && storedUserId.isNotEmpty)
            ? storedUserId
            : wallet.userId;
        _summaryNotifier.value = _summaryNotifier.value.copyWith(
          walletBalance: wallet.balance,
          isLoadingWallet: false,
        );
      }
    } catch (_) {
      if (mounted) {
        _summaryNotifier.value =
            _summaryNotifier.value.copyWith(isLoadingWallet: false);
      }
    }

    if (_targetWalletId.isEmpty || _targetUserId.isEmpty) {
      try {
        final curSummary = _summaryNotifier.value;
        final query = curSummary.recipientPhone.isNotEmpty
            ? curSummary.recipientPhone
            : (_targetWalletId.isNotEmpty ? _targetWalletId : widget.recipient);
        final info = await TransferRemoteDataSource().getRecipient(query);
        if (mounted) {
          final resolvedWalletId = (info['walletId'] ?? '').toString();
          if (resolvedWalletId.isNotEmpty) {
            _targetWalletId = resolvedWalletId;
          }
          // recipient-info trả ownerId => không cần GET /wallets/{id} nữa.
          _targetUserId = (info['ownerId'] ?? '').toString();
          _summaryNotifier.value = _summaryNotifier.value.copyWith(
            recipientName:
                (info['fullName'] ?? info['maskedName'] ?? widget.recipient)
                    .toString(),
            recipientPhone:
                (info['phoneNumber'] ?? curSummary.recipientPhone).toString(),
          );
        }
      } catch (_) {}
    }
  }

  Future<void> _loadFee() async {
    try {
      final fee = await TransferRemoteDataSource().estimateFee(widget.amount);
      if (mounted) {
        _summaryNotifier.value = _summaryNotifier.value.copyWith(fee: fee);
      }
    } catch (_) {
      // Keep the summary usable while the fee endpoint is unavailable.
    }
  }

  Future<void> _onPinEntered(String val) async {
    if (_isSubmittingNotifier.value) return;
    if (_pinErrorNotifier.value != null && val.isNotEmpty) {
      _pinErrorNotifier.value = null;
    }
    _pinNotifier.value = val;
    if (val.length == 6) {
      HapticFeedback.mediumImpact();
      _ensureIdempotencyKey();
      await _submitTransfer(val);
    }
  }

  void _closePinSheetIfOpen() {
    if (_isPinSheetOpen && mounted) {
      _isPinSheetOpen = false;
      Navigator.of(context).pop();
    }
  }

  void _openPinSheet() {
    if (_isPinSheetOpen || _isSubmittingNotifier.value || !mounted) return;
    HapticFeedback.selectionClick();
    _pinNotifier.value = '';
    _pinErrorNotifier.value = null;
    _isPinSheetOpen = true;
    final recipientName = _summaryNotifier.value.recipientName.toUpperCase();
    showPinAuthBottomSheet(
      context: context,
      pinListenable: _pinNotifier,
      isSubmittingListenable: _isSubmittingNotifier,
      errorListenable: _pinErrorNotifier,
      onPinChanged: _onPinEntered,
      onBiometricPressed: _onBiometricButtonPressed,
      onForgotPin: () {
        _closePinSheetIfOpen();
        context.push('/auth/forgot-pin');
      },
      title: 'Xác Thực PIN',
      prompt: 'Nhập mã PIN 6 số để duyệt chuyển tiền',
      subtitle: 'Bảo mật 2 lớp PCI-DSS • Ký số giao dịch',
      summaryText:
          '${CurrencyFormatter.formatVND(widget.amount)} → $recipientName',
      showBiometric: true,
    ).whenComplete(() {
      _isPinSheetOpen = false;
      if (mounted) {
        _pinNotifier.value = '';
        _pinErrorNotifier.value = null;
      }
    });
  }

  /// MOB-017: sinh idempotency key MỘT lần khi người dùng bắt đầu xác nhận;
  /// mọi retry mạng phải dùng lại đúng key này.
  void _ensureIdempotencyKey() {
    _idempotencyKey ??=
        'MOBILE-$_sourceUserId-$_targetUserId-${DateTime.now().microsecondsSinceEpoch}';
  }

  Future<void> _submitTransfer(String pin) async {
    if (_isSubmittingNotifier.value) return;

    final summary = _summaryNotifier.value;
    final totalRequired = widget.amount + summary.fee;
    if (!summary.isLoadingWallet && summary.walletBalance < totalRequired) {
      HapticFeedback.vibrate();
      final feeText = summary.fee > 0
          ? '(bao gồm phí ${CurrencyFormatter.formatVND(summary.fee)})'
          : '(Miễn phí chuyển tiền 100%)';
      AppAlerts.showError(
        context,
        'Số dư ví (${CurrencyFormatter.formatVND(summary.walletBalance)}) không đủ để chuyển ${CurrencyFormatter.formatVND(totalRequired)} $feeText. Vui lòng nạp thêm tiền.',
        title: 'Số dư không đủ',
        actionLabel: 'Nạp tiền',
        onAction: () => context.push('/deposit'),
      );
      return;
    }

    _ensureIdempotencyKey();
    _isSubmittingNotifier.value = true;
    try {
      final transferApi = TransferRemoteDataSource();

      // QĐ 2345/QĐ-NHNN & cấu hình người dùng:
      // - Bắt buộc quét mặt khi giao dịch >= 10.000.000 VND hoặc tổng chi tiêu ngày > 20.000.000 VND
      // - Hoặc khi người dùng bật ngưỡng thấp hơn (Mọi GD / >= 5.000.000 VND)
      double dailySpent = 0;
      String sourceUserId = _sourceUserId;
      try {
        final wallet = await WalletRemoteDataSource().getMyWallet();
        dailySpent = wallet.dailySpent;
        if (sourceUserId.isEmpty) sourceUserId = wallet.userId;
      } catch (_) {}
      final needFaceScan = await Qd2345BiometricHelper.isFaceScanRequired(
        amount: widget.amount,
        dailySpent: dailySpent,
      );

      // Chuẩn bị danh tính người gửi/nhận trước camera để sau khi cấp biometricToken
      // có thể khởi tạo giao dịch ngay, tránh để token 5 phút bị cũ vì các API tra cứu.
      if (sourceUserId.isEmpty) {
        final wallet = await WalletRemoteDataSource().getMyWallet();
        sourceUserId = wallet.userId;
      }
      String targetUserId = _targetUserId;
      final recipientPhone = _summaryNotifier.value.recipientPhone;
      final recipientName = _summaryNotifier.value.recipientName;
      if (targetUserId.isEmpty) {
        final query = recipientPhone.isNotEmpty
            ? recipientPhone
            : (_targetWalletId.isNotEmpty ? _targetWalletId : widget.recipient);
        final recipient = await transferApi.getRecipient(query);
        targetUserId = (recipient['ownerId'] ?? '').toString();
        final resolvedWalletId = (recipient['walletId'] ?? '').toString();
        if (_targetWalletId.isEmpty && resolvedWalletId.isNotEmpty) {
          _targetWalletId = resolvedWalletId;
        }
      }

      // Xác thực mã PIN trước khi mở camera sinh trắc học để nếu sai PIN
      // hoặc chưa cài PIN thì báo lỗi ngay, không bắt người dùng quét mặt vô ích.
      var pinToken = await WalletTransactionRemoteDataSource().verifyPin(pin);
      final pinVerifiedAt = DateTime.now();

      String? biometricToken;
      if (needFaceScan) {
        if (!mounted) return;
        biometricToken = await Qd2345BiometricHelper.verifyFace(context);
        // Nếu người dùng thao tác camera lâu (>= 4 phút), làm mới pinToken
        // để đảm bảo token 5 phút không hết hạn trước khi gọi initTransfer.
        if (DateTime.now().difference(pinVerifiedAt).inSeconds >= 240) {
          pinToken = await WalletTransactionRemoteDataSource().verifyPin(pin);
        }
      }

      final initialized = await transferApi.initTransfer(
        sourceUserId: sourceUserId,
        targetUserId: targetUserId,
        amount: widget.amount,
        note: widget.note,
        idempotencyKey: _idempotencyKey,
        sourceWalletId: _sourceWalletId,
        targetWalletId: _targetWalletId,
        pinToken: pinToken,
        biometricToken: biometricToken,
      );
      final transactionId =
          (initialized['transactionId'] ?? initialized['id'] ?? '').toString();
      final result = await transferApi.confirmTransfer(
        transactionId: transactionId,
        pin: pin,
        pinToken: pinToken,
      );

      final status = (result['status'] ?? '').toString().toUpperCase();
      if (status == 'FAILED') {
        final reason = (result['failureReason'] ??
                result['message'] ??
                'Số dư khả dụng không đủ')
            .toString();
        throw Exception(reason.contains('INSUFFICIENT') || reason.contains('<')
            ? 'Số dư khả dụng trong ví không đủ để thực hiện giao dịch này.'
            : reason);
      }

      if (_saveBeneficiaryNotifier.value &&
          recipientPhone.isNotEmpty &&
          BackendCapabilities.beneficiaries) {
        try {
          await BeneficiaryRemoteDataSource().add({
            'beneficiaryWalletId': _targetWalletId,
            'nickname': _beneficiaryAlias.isNotEmpty
                ? _beneficiaryAlias
                : recipientName,
            'bankCode': 'SENHONG',
            'accountNumber': recipientPhone,
          });
        } catch (_) {}
      }

      if (!mounted) return;
      _closePinSheetIfOpen();
      final uri = Uri(
        path: '/transfer/result',
        queryParameters: {
          'recipient': recipientName,
          'phoneNumber': recipientPhone,
          'amount': widget.amount.toString(),
          'note': widget.note,
          'transactionId': transactionId,
          'status': result['status']?.toString() ?? 'SUCCESS',
        },
      );
      context.go(uri.toString());
    } on BiometricCancelledException catch (e) {
      // Khách chủ động đóng camera: không coi là giao dịch thất bại, chỉ nhắc nhẹ.
      if (mounted) {
        _pinNotifier.value = '';
        const infoMsg =
            'Chưa hoàn tất xác thực khuôn mặt. Nhập lại mã PIN để thử lại khi sẵn sàng.';
        if (_isPinSheetOpen) {
          _pinErrorNotifier.value = '${e.message} Nhập lại mã PIN để thử lại.';
        } else {
          AppAlerts.showInfo(
            context,
            '${e.message} Nhập lại mã PIN để thử lại khi sẵn sàng.',
            title: 'Chưa xác thực khuôn mặt',
          );
        }
        assert(infoMsg.isNotEmpty);
      }
    } catch (error) {
      HapticFeedback.vibrate();
      if (mounted) {
        _pinNotifier.value = '';
        final msg = extractErrorMessage(error);
        final isPinNotSet = msg.contains('chưa thiết lập mã PIN');
        final isNeedsEkyc =
            msg.contains('eKYC') || msg.contains('chưa có dữ liệu khuôn mặt');
        final isLocked =
            msg.contains('khóa 15 phút') || msg.contains('temporarily locked');

        if (isLocked) {
          _closePinSheetIfOpen();
          _showAccountLockedDialog();
        } else if (_isPinSheetOpen) {
          _pinErrorNotifier.value = msg;
        } else {
          AppAlerts.showError(
            context,
            msg,
            title: 'Chuyển tiền thất bại',
            actionLabel: isPinNotSet
                ? 'Cài mã PIN'
                : (isNeedsEkyc ? 'Xác thực eKYC' : null),
            onAction: isPinNotSet
                ? () => context.push('/auth/forgot-pin')
                : (isNeedsEkyc ? () => context.push('/profile/ekyc') : null),
          );
        }
      }
    } finally {
      if (mounted) _isSubmittingNotifier.value = false;
    }
  }

  void _onBiometricButtonPressed() {
    if (_pinNotifier.value.length == 6) {
      _submitTransfer(_pinNotifier.value);
      return;
    }
    HapticFeedback.selectionClick();
    final msg = widget.amount >= 10000000
        ? 'Vui lòng nhập đủ mã PIN 6 số. Sau khi nhập PIN, hệ thống sẽ tự mở camera xác thực khuôn mặt theo QĐ 2345/QĐ-NHNN.'
        : 'Vui lòng nhập đủ mã PIN 6 số để xác nhận giao dịch.';
    if (_isPinSheetOpen) {
      _pinErrorNotifier.value = msg;
    } else {
      AppAlerts.showInfo(
        context,
        msg,
        title: 'Xác thực giao dịch',
      );
    }
  }

  void _showAccountLockedDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(CupertinoIcons.lock_fill, color: AppColors.error, size: 28),
            SizedBox(width: 10),
            Expanded(
                child: Text('Tài Khoản Tạm Khóa',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
          ],
        ),
        content: const Text(
          'Tài khoản đã bị tạm khóa 15 phút do nhập sai mã xác thực/PIN quá 3 lần liên tiếp.\n\nBạn có thể cấp lại mã PIN mới ngay lập tức qua OTP hoặc liên hệ tổng đài CSKH.',
          style: TextStyle(fontSize: 14, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.push('/support/help-center');
            },
            child: const Text('CSKH 24/7'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.push('/auth/forgot-pin');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: SenThemeTokens.of(ctx).resolvedElevatedBg,
              foregroundColor: SenThemeTokens.of(ctx).resolvedElevatedFg,
            ),
            child: const Text('Cấp lại mã PIN'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final routerHubCard = RepaintBoundary(
      child: GlassCard(
        quality: GlassQuality.standard,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            children: [
              RouterTile(
                icon: CupertinoIcons.lock_fill,
                label: 'Quên hoặc muốn đổi mã PIN thanh toán',
                onTap: () => context.push('/auth/forgot-pin'),
              ),
              const Divider(
                  height: 1, indent: 40, color: AppColors.cardBorderLight),
              RouterTile(
                icon: CupertinoIcons.lock_fill,
                label: 'Cài đặt an toàn bảo mật & Smart OTP',
                onTap: () => context.push('/settings/security'),
              ),
              const Divider(
                  height: 1, indent: 40, color: AppColors.cardBorderLight),
              RouterTile(
                icon: CupertinoIcons.phone_fill,
                label: 'Trung tâm trợ giúp khẩn cấp CSKH 24/7',
                onTap: () => context.push('/support/help-center'),
              ),
            ],
          ),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Xác Nhận Giao Dịch'),
        backgroundColor: Colors.transparent,
        flexibleSpace: const AppBarSeamFade(),
        leading: ValueListenableBuilder<bool>(
          valueListenable: _isSubmittingNotifier,
          builder: (_, isSubmitting, __) => GlassBackButton(
            onTap: isSubmitting
                ? null
                : () => safePopOrGo(context, fallback: '/transfer'),
          ),
        ),
      ),
      body: ValueListenableBuilder<bool>(
        valueListenable: _isSubmittingNotifier,
        builder: (context, isSubmitting, bodyChild) => PopScope(
          canPop: !isSubmitting,
          child: bodyChild!,
        ),
        child: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              32 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListenableBuilder(
                  listenable: Listenable.merge([
                    _summaryNotifier,
                    _saveBeneficiaryNotifier,
                    _isSubmittingNotifier,
                  ]),
                  builder: (context, _) {
                    final s = _summaryNotifier.value;
                    final isSubmitting = _isSubmittingNotifier.value;
                    final totalRequired = widget.amount + s.fee;
                    final isInsufficientBalance =
                        !s.isLoadingWallet && s.walletBalance < totalRequired;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Amount Summary
                        Center(
                          child: Column(
                            children: [
                              Text('Tổng tiền thanh toán',
                                  style: AppTypography.bodyMedium(
                                      color: AppColors.textSecondaryLight)),
                              const SizedBox(height: 6),
                              Text(
                                CurrencyFormatter.formatVND(widget.amount),
                                style: AppTypography.displayLarge(
                                        color: tokens.brandPrimaryText)
                                    .copyWith(
                                  fontWeight: FontWeight.bold,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 18),

                        if (isInsufficientBalance) ...[
                          InlineWarningBanner(
                            title: 'Số dư khả dụng không đủ',
                            message:
                                'Tổng số tiền cần thanh toán (${CurrencyFormatter.formatVND(totalRequired)}) vượt quá số dư ví hiện có (${CurrencyFormatter.formatVND(s.walletBalance)}). Vui lòng nạp thêm tiền để tiếp tục.',
                            type: AlertType.error,
                            actionLabel: 'Nạp tiền ngay',
                            onAction: () => context.push('/deposit'),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // Details Card (GlassCard bọc RepaintBoundary)
                        RepaintBoundary(
                          child: GlassCard(
                            quality: GlassQuality.standard,
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                children: [
                                  _buildInfoRow('Người nhận',
                                      s.recipientName.toUpperCase()),
                                  if (s.recipientPhone.isNotEmpty) ...[
                                    const Divider(
                                        height: 20,
                                        color: AppColors.cardBorderLight),
                                    _buildInfoRow(
                                        'Số tài khoản / SĐT', s.recipientPhone),
                                  ],
                                  const Divider(
                                      height: 20,
                                      color: AppColors.cardBorderLight),
                                  _buildInfoRow('Phương thức',
                                      'Ví Sen Hồng (Nội bộ 24/7)'),
                                  const Divider(
                                      height: 20,
                                      color: AppColors.cardBorderLight),
                                  _buildInfoRow(
                                      'Phí giao dịch',
                                      s.fee > 0
                                          ? CurrencyFormatter.formatVND(s.fee)
                                          : '0 đ (Miễn phí 100%)',
                                      valueColor: AppColors.successTextLight),
                                  const Divider(
                                      height: 20,
                                      color: AppColors.cardBorderLight),
                                  _buildInfoRow(
                                      'Nội dung',
                                      widget.note.isEmpty
                                          ? 'Chuyen tien'
                                          : widget.note),
                                  const Divider(
                                      height: 20,
                                      color: AppColors.cardBorderLight),
                                  _buildInfoRow(
                                    'Nguồn tiền',
                                    s.isLoadingWallet
                                        ? 'Ví chính (Đang tải...)'
                                        : 'Ví chính (Khả dụng: ${CurrencyFormatter.formatVND(s.walletBalance)})',
                                    valueColor: isInsufficientBalance
                                        ? AppColors.error
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 14),

                        Row(
                          children: [
                            Checkbox(
                              value: _saveBeneficiaryNotifier.value,
                              activeColor: tokens.buttonPrimaryBg,
                              checkColor: tokens.buttonPrimaryFg,
                              onChanged: (v) =>
                                  _saveBeneficiaryNotifier.value = v ?? true,
                            ),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _saveBeneficiaryNotifier.value =
                                    !_saveBeneficiaryNotifier.value,
                                child: Text(
                                  'Lưu vào danh bạ người thụ hưởng',
                                  style: AppTypography.bodySmall(
                                      color: AppColors.textSecondaryLight),
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 20),

                        SenPrimaryButton(
                          height: 50,
                          icon: isInsufficientBalance
                              ? CupertinoIcons.exclamationmark_triangle_fill
                              : CupertinoIcons.lock_fill,
                          label: isInsufficientBalance
                              ? 'Số dư không đủ để chuyển tiền'
                              : 'Xác nhận & Ký mã PIN',
                          backgroundColorOverride: isInsufficientBalance
                              ? AppColors.textSecondaryLight
                              : null,
                          isLoading: isSubmitting,
                          onPressed: isInsufficientBalance
                              ? () {
                                  HapticFeedback.vibrate();
                                  AppAlerts.showError(
                                    context,
                                    'Số dư ví không đủ để thực hiện giao dịch (${CurrencyFormatter.formatVND(s.walletBalance)} < ${CurrencyFormatter.formatVND(totalRequired)}). Vui lòng nạp thêm tiền.',
                                    title: 'Số dư không đủ',
                                    actionLabel: 'Nạp tiền',
                                    onAction: () => context.push('/deposit'),
                                  );
                                }
                              : (isSubmitting ? null : _openPinSheet),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: SenSecondaryButton(
                                height: 46,
                                icon: CupertinoIcons.pencil,
                                label: 'Sửa số tiền',
                                onPressed: isSubmitting
                                    ? null
                                    : () => safePopOrGo(
                                          context,
                                          fallback: '/transfer',
                                        ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: isSubmitting
                                    ? null
                                    : () => context.go('/transfer'),
                                icon: const Icon(
                                    CupertinoIcons.xmark_circle_fill,
                                    size: 16),
                                label: const FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text('Hủy giao dịch'),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.textSecondaryLight,
                                  side: const BorderSide(
                                      color: AppColors.borderSubtle),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14)),
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 12, horizontal: 8),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 20),
                routerHubCard,
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 5,
          child: Text(label,
              style: AppTypography.bodyMedium(
                  color: AppColors.textSecondaryLight)),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 6,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AppTypography.titleMedium(
                    color: valueColor ?? AppColors.textPrimaryLight)
                .copyWith(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}
