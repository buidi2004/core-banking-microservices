import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sen_hong_bank/core/constants/backend_capabilities.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/core/utils/currency_formatter.dart';
import 'package:sen_hong_bank/core/utils/navigation_utils.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/data/datasources/remote/loan_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/widgets/feature_unavailable.dart';
import '../../widgets/glass_back_button.dart';

class LoanScheduleScreen extends StatefulWidget {
  final Map<String, dynamic>? loanData;

  const LoanScheduleScreen({super.key, this.loanData});

  @override
  State<LoanScheduleScreen> createState() => _LoanScheduleScreenState();
}

class _LoanScheduleScreenState extends State<LoanScheduleScreen> {
  bool _autoDebit = true;
  bool _isPaying = false;
  bool _isLoading = false;
  String? _effectiveLoanId;

  String _contractNumber = 'HDTD-2026-88391';
  String _productName = 'Vay Tiêu Dùng Nhanh SenBank';
  String _contractStatus = 'DISBURSED';
  double _totalLoan = 15000000;
  double _remainingPrincipal = 10000000;
  double _totalInterest = 630000;
  int _totalTerms = 6;
  double _interestRatePerMonth = 1.2; // 1.2%/thang
  int _cicGroup = 1;
  String _cicGroupName = 'Nhóm 1 - Nợ đủ tiêu chuẩn';
  bool _usingBackendLoan = false;

  // 6 ky tra no theo du no giam dan
  List<Map<String, dynamic>> _schedule = [
    {
      'term': 1,
      'dueDate': '15/08/2026',
      'principal': 2500000.0,
      'interest': 180000.0,
      'total': 2680000.0,
      'remaining': 12500000.0,
      'status': 'PAID', // PAID, DUE, UPCOMING
      'paidDate': '14/08/2026',
    },
    {
      'term': 2,
      'dueDate': '15/09/2026',
      'principal': 2500000.0,
      'interest': 150000.0,
      'total': 2650000.0,
      'remaining': 10000000.0,
      'status': 'PAID',
      'paidDate': '15/09/2026',
    },
    {
      'term': 3,
      'dueDate': '15/10/2026',
      'principal': 2500000.0,
      'interest': 120000.0,
      'total': 2620000.0,
      'remaining': 7500000.0,
      'status': 'DUE',
      'paidDate': null,
    },
    {
      'term': 4,
      'dueDate': '15/11/2026',
      'principal': 2500000.0,
      'interest': 90000.0,
      'total': 2590000.0,
      'remaining': 5000000.0,
      'status': 'UPCOMING',
      'paidDate': null,
    },
    {
      'term': 5,
      'dueDate': '15/12/2026',
      'principal': 2500000.0,
      'interest': 60000.0,
      'total': 2560000.0,
      'remaining': 2500000.0,
      'status': 'UPCOMING',
      'paidDate': null,
    },
    {
      'term': 6,
      'dueDate': '15/01/2027',
      'principal': 2500000.0,
      'interest': 30000.0,
      'total': 2530000.0,
      'remaining': 0.0,
      'status': 'UPCOMING',
      'paidDate': null,
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadSchedule();
  }

  void _applyLoanSummary(Map<String, dynamic> loan) {
    _usingBackendLoan = true;
    if (loan['contractNumber'] != null) {
      _contractNumber = loan['contractNumber'].toString();
    }
    if (loan['productName'] != null && loan['productName'].toString().isNotEmpty) {
      _productName = loan['productName'].toString();
    } else if (loan['productType'] != null) {
      _productName = loan['productType'] == 'VAY_TIEU_DUNG_NHANH'
          ? 'Vay Tiêu Dùng Sen Hồng'
          : 'Vay Thấu Chi Tiêu Dùng';
    }
    if (loan['status'] != null) {
      _contractStatus = loan['status'].toString().toUpperCase();
    }
    final principal = (loan['principalAmount'] as num?)?.toDouble();
    if (principal != null && principal > 0) {
      _totalLoan = principal;
    }
    final remaining = (loan['remainingPrincipal'] as num?)?.toDouble();
    if (remaining != null) {
      _remainingPrincipal = remaining;
    } else if (_contractStatus == 'PENDING_APPROVAL') {
      _remainingPrincipal = _totalLoan;
    }
    final totalInt = (loan['totalInterest'] as num?)?.toDouble();
    if (totalInt != null) {
      _totalInterest = totalInt;
    }
    final terms = (loan['termMonths'] as num?)?.toInt();
    if (terms != null && terms > 0) {
      _totalTerms = terms;
    }
    final annualRate = (loan['annualInterestRate'] as num?)?.toDouble();
    if (annualRate != null && annualRate > 0) {
      _interestRatePerMonth = double.parse((annualRate / 12).toStringAsFixed(2));
    }
    final cic = (loan['cicGroup'] as num?)?.toInt();
    if (cic != null) {
      _cicGroup = cic;
    }
    if (loan['cicGroupName'] != null) {
      _cicGroupName = loan['cicGroupName'].toString();
    }
  }

  Map<String, dynamic>? get _nextDueTerm {
    for (final item in _schedule) {
      if (item['status'] == 'DUE') return item;
    }
    for (final item in _schedule) {
      if (item['status'] != 'PAID') return item;
    }
    return null;
  }

  Future<void> _loadSchedule() async {
    setState(() => _isLoading = true);
    try {
      Map<String, dynamic>? activeLoan = widget.loanData;
      if (activeLoan != null) {
        _applyLoanSummary(activeLoan);
      }
      String? loanId = activeLoan?['id']?.toString() ??
          activeLoan?['loanId']?.toString();
      if (loanId == null || loanId.isEmpty) {
        final loans = await LoanRemoteDataSource().getUserLoans();
        if (loans.isNotEmpty) {
          final active = loans.firstWhere(
            (l) =>
                l['status'] == 'DISBURSED' ||
                l['status'] == 'ACTIVE' ||
                l['status'] == 'PENDING_APPROVAL',
            orElse: () => loans.first,
          );
          loanId = active['id']?.toString() ?? active['loanId']?.toString();
          _applyLoanSummary(active);
        }
      }

      if (loanId != null && loanId.isNotEmpty) {
        _effectiveLoanId = loanId;
        final res = await LoanRemoteDataSource().getLoanSchedule(loanId);
        if (mounted) {
          setState(() {
            _usingBackendLoan = true;
            if (res['contractNumber'] != null) {
              _contractNumber = res['contractNumber'].toString();
            }
            if (res['principalAmount'] != null) {
              _totalLoan = (res['principalAmount'] as num).toDouble();
            }
            if (res['termMonths'] != null) {
              _totalTerms = (res['termMonths'] as num).toInt();
            }
            final rawItems = res['schedule'] as List?;
            if (rawItems != null) {
              _schedule = rawItems.map((item) {
                final m = Map<String, dynamic>.from(item as Map);
                return {
                  'term': (m['termNumber'] ?? m['term'] as num?)?.toInt() ?? 1,
                  'dueDate': m['dueDate']?.toString() ?? '',
                  'principal': (m['principalAmount'] ?? m['principal'] as num?)
                          ?.toDouble() ??
                      0.0,
                  'interest': (m['interestAmount'] ?? m['interest'] as num?)
                          ?.toDouble() ??
                      0.0,
                  'total':
                      (m['totalAmount'] ?? m['total'] as num?)?.toDouble() ??
                          0.0,
                  'remaining': (m['remainingBalance'] ?? m['remaining'] as num?)
                          ?.toDouble() ??
                      0.0,
                  'status': m['status']?.toString() ?? 'UPCOMING',
                  'paidDate': m['paidDate']?.toString(),
                };
              }).toList();
            }
            _isLoading = false;
          });
          return;
        }
      }
    } catch (_) {
      // Keep existing default preview schedule on error or offline
    }
    if (mounted) setState(() => _isLoading = false);
  }

  void _payCurrentTerm() {
    HapticFeedback.heavyImpact();
    final tokens = SenThemeTokens.of(context);
    final darkSurface = _darkSurface(tokens);
    final darkAccent = _darkAccent(tokens);
    final dueTerm = _nextDueTerm;
    if (dueTerm == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _contractStatus == 'PENDING_APPROVAL'
                ? 'Hợp đồng đang chờ giải ngân nên chưa có kỳ hạn thanh toán.'
                : 'Không còn kỳ hạn nào cần thanh toán.',
          ),
          backgroundColor: tokens.brandPrimaryDark,
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: darkSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Row(
          children: [
            Icon(CupertinoIcons.creditcard_fill, color: darkAccent, size: 24),
            const SizedBox(width: 10),
            Text(
              'Thanh toán Kỳ ${dueTerm['term']}',
              style: const TextStyle(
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
              'Xác nhận trích tiền từ Ví SenBank để thanh toán kỳ hạn ngày ${dueTerm['dueDate']}.',
              style: const TextStyle(
                  color: Colors.white70, fontSize: 13, height: 1.3),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Gốc kỳ này:',
                          style:
                              TextStyle(color: Colors.white60, fontSize: 13)),
                      Text(
                          CurrencyFormatter.formatVND(
                              (dueTerm['principal'] as num?)?.toDouble() ?? 0.0),
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Lãi kỳ này:',
                          style:
                              TextStyle(color: Colors.white60, fontSize: 13)),
                      Text(
                          CurrencyFormatter.formatVND(
                              (dueTerm['interest'] as num?)?.toDouble() ?? 0.0),
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600)),
                    ],
                  ),
                  const Divider(color: Colors.white12, height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Tổng thanh toán:',
                          style: TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.bold,
                              fontSize: 14)),
                      Text(
                        CurrencyFormatter.formatVND(
                            (dueTerm['total'] as num?)?.toDouble() ?? 0.0),
                        style: TextStyle(
                            color: darkAccent,
                            fontWeight: FontWeight.w800,
                            fontSize: 16),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child:
                const Text('Để sau', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: tokens.resolvedElevatedBg,
              foregroundColor: tokens.resolvedElevatedFg,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              if (!BackendCapabilities.loans) {
                await showFeatureUnavailable(
                  context,
                  feature: 'Thanh toán kỳ vay',
                  reason: 'Hệ thống thanh toán khoản vay đang bảo trì.',
                );
                return;
              }
              setState(() => _isPaying = true);
              try {
                final loanId = _effectiveLoanId ??
                    widget.loanData?['id']?.toString() ??
                    widget.loanData?['loanId']?.toString();
                final termNum = (dueTerm['term'] as num?)?.toInt() ?? 1;
                final payAmount = (dueTerm['total'] as num?)?.toDouble();
                if (loanId != null && loanId.isNotEmpty) {
                  await LoanRemoteDataSource().repayTerm(
                    loanId,
                    termNumber: termNum,
                    amount: payAmount,
                  );
                  await _loadSchedule();
                } else {
                  setState(() {
                    dueTerm['status'] = 'PAID';
                    dueTerm['paidDate'] = 'Hôm nay';
                    if (_schedule.length > 3) {
                      _schedule[3]['status'] = 'DUE';
                    }
                  });
                }
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Row(
                      children: [
                        const Icon(CupertinoIcons.checkmark_seal_fill,
                            color: AppColors.emeraldGreen, size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Thanh toán Kỳ ${dueTerm['term']} thành công! Tiền đã được trích từ ví.',
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                    backgroundColor: tokens.brandPrimaryDark,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(extractErrorMessage(e)),
                    backgroundColor: AppColors.error,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              } finally {
                if (mounted) setState(() => _isPaying = false);
              }
            },
            child: const Text('Xác nhận thanh toán',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showSettleEarlyDialog() {
    HapticFeedback.heavyImpact();
    final tokens = SenThemeTokens.of(context);
    final darkSurface = _darkSurface(tokens);
    final darkAccent = _darkAccent(tokens);
    double unpaidPrincipal = _schedule
        .where((item) => item['status'] != 'PAID')
        .fold(
            0.0,
            (sum, item) =>
                sum + ((item['principal'] as num?)?.toDouble() ?? 0.0));
    if (unpaidPrincipal <= 0) unpaidPrincipal = _totalLoan;
    final double earlyFee = unpaidPrincipal * 0.01;
    final double totalSettlement = unpaidPrincipal + earlyFee;

    bool isSettling = false;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: darkSurface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: Row(
            children: [
              Icon(CupertinoIcons.checkmark_seal_fill,
                  color: darkAccent, size: 24),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Tất Toán Trước Hạn',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Tất toán toàn bộ hợp đồng tín dụng và chấm dứt nghĩa vụ nợ. Phí tất toán 1% được áp dụng theo quy định của Ngân hàng Nhà nước.',
                style: TextStyle(
                    color: Colors.white70, fontSize: 12.5, height: 1.35),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(14),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.08)),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Dư nợ gốc còn lại:',
                            style:
                                TextStyle(color: Colors.white60, fontSize: 13)),
                        Text(CurrencyFormatter.formatVND(unpaidPrincipal),
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Phí phạt trước hạn (1%):',
                            style:
                                TextStyle(color: Colors.white60, fontSize: 13)),
                        Text(CurrencyFormatter.formatVND(earlyFee),
                            style: const TextStyle(
                                color: AppColors.warning,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                    const Divider(color: Colors.white12, height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Tổng thanh toán:',
                            style: TextStyle(
                                color: Colors.white70,
                                fontWeight: FontWeight.bold,
                                fontSize: 14)),
                        Text(
                          CurrencyFormatter.formatVND(totalSettlement),
                          style: TextStyle(
                              color: darkAccent,
                              fontWeight: FontWeight.w800,
                              fontSize: 16),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: isSettling ? null : () => Navigator.pop(ctx),
              child:
                  const Text('Để sau', style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: tokens.resolvedElevatedBg,
                foregroundColor: tokens.resolvedElevatedFg,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: isSettling
                  ? null
                  : () async {
                      final messenger = ScaffoldMessenger.of(context);
                      setDialogState(() => isSettling = true);
                      try {
                        final loanId = _effectiveLoanId ??
                            widget.loanData?['id']?.toString() ??
                            widget.loanData?['loanId']?.toString();
                        if (loanId != null && loanId.isNotEmpty) {
                          await LoanRemoteDataSource().settleLoanEarly(loanId);
                        }
                        if (mounted) {
                          setState(() {
                            _contractStatus = 'SETTLED';
                            _remainingPrincipal = 0;
                            for (var term in _schedule) {
                              term['status'] = 'PAID';
                              term['paidDate'] = 'Hôm nay';
                            }
                          });
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                        HapticFeedback.heavyImpact();
                        if (messenger.mounted) {
                          messenger.showSnackBar(
                            SnackBar(
                              content: const Row(
                                children: [
                                  Icon(CupertinoIcons.checkmark_seal_fill,
                                      color: AppColors.emeraldGreen, size: 22),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Tất toán khoản vay thành công! Bạn đã hoàn thành toàn bộ nghĩa vụ hợp đồng.',
                                      style: TextStyle(color: Colors.white),
                                    ),
                                  ),
                                ],
                              ),
                              backgroundColor: tokens.brandPrimaryDark,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() => isSettling = false);
                        }
                        if (!messenger.mounted) return;
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(extractErrorMessage(e)),
                            backgroundColor: AppColors.error,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    },
              child: isSettling
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          color: tokens.resolvedElevatedFg, strokeWidth: 2),
                    )
                  : const Text('Xác nhận Tất Toán',
                      style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void _exportSchedulePdf() {
    HapticFeedback.lightImpact();
    final tokens = SenThemeTokens.of(context);
    final darkAccent = _darkAccent(tokens);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(CupertinoIcons.arrow_down_doc_fill,
                color: darkAccent, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Đang tải file Lịch trả nợ & Bảng khấu hao $_contractNumber (PDF)...',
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

  Color _darkCanvas(SenThemeTokens tokens) =>
      Color.lerp(tokens.brandPrimaryDark, const Color(0xFF07090F), 0.72)!;

  Color _darkSurface(SenThemeTokens tokens) =>
      Color.lerp(tokens.brandPrimaryDark, const Color(0xFF0D111A), 0.58)!;

  Color _darkHighlight(SenThemeTokens tokens) =>
      Color.lerp(tokens.brandPrimary, const Color(0xFF111827), 0.55)!;

  Color _darkAccent(SenThemeTokens tokens) =>
      Color.lerp(tokens.accentGlow, Colors.white, 0.28)!;

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final darkAccent = _darkAccent(tokens);
    return Scaffold(
      backgroundColor: _darkCanvas(tokens),
      body: Stack(
        children: [
          // Ambient backgrounds
          Positioned(
            top: -100,
            right: -60,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    tokens.brandPrimary.withValues(alpha: 0.26),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 120,
            left: -80,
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
                if (_isLoading)
                  LinearProgressIndicator(
                    minHeight: 2,
                    color: darkAccent,
                    backgroundColor: Colors.transparent,
                  ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _loadSchedule,
                    color: darkAccent,
                    child: ListView(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 12),
                      children: [
                        _buildOverviewCard(tokens),
                        const SizedBox(height: 20),
                        _buildBreakdownRatioCard(tokens),
                        const SizedBox(height: 22),
                        _buildSectionHeader(
                            'BẢNG KHẤU HAO TỪNG KỲ (DƯ NỢ GIẢM DẦN)', tokens),
                        const SizedBox(height: 12),
                        _buildScheduleList(tokens),
                        const SizedBox(height: 20),
                        _buildAutoDebitToggle(tokens),
                        const SizedBox(height: 20),
                        _buildPrepaymentTermsCard(tokens),
                        const SizedBox(height: 28),
                        _buildBottomActions(tokens),
                        SizedBox(
                          height: 40 + MediaQuery.paddingOf(context).bottom,
                        ),
                      ],
                    ),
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
              safePopOrGo(context, fallback: '/bills/quick-loan');
            },
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Lịch trả nợ & Khấu hao',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 19,
                  ),
                ),
                Text(
                  _contractNumber,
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
            onTap: _exportSchedulePdf,
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
              ),
              child: const Icon(
                CupertinoIcons.arrow_down_doc,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewCard(SenThemeTokens tokens) {
    final darkAccent = _darkAccent(tokens);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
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
          color: darkAccent.withValues(alpha: 0.35),
        ),
        boxShadow: [
          BoxShadow(
            color: darkAccent.withValues(alpha: 0.12),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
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
                        CupertinoIcons.lock_circle_fill,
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
                            _productName,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            'CIC nhóm $_cicGroup ($_cicGroupName)',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.emeraldGreen,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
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
                  color: AppColors.emeraldGreen.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: AppColors.emeraldGreen.withValues(alpha: 0.5)),
                ),
                child: Text(
                  _contractStatus == 'PENDING_APPROVAL'
                      ? 'CHỜ DUYỆT'
                      : (_contractStatus == 'SETTLED' ? 'ĐÃ TẤT TOÁN' : 'ĐANG VAY'),
                  style: const TextStyle(
                      color: AppColors.emeraldGreen,
                      fontSize: 11,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Text('Dư nợ gốc còn lại',
              style: TextStyle(color: Colors.white60, fontSize: 12)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  CurrencyFormatter.formatVND(_remainingPrincipal)
                      .replaceAll(' đ', ''),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 32,
                    letterSpacing: -0.5,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'VND',
                  style: TextStyle(
                      color: darkAccent,
                      fontWeight: FontWeight.w700,
                      fontSize: 16),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: _buildMiniStat(
                      'Gốc ban đầu', CurrencyFormatter.formatVND(_totalLoan)),
                ),
                Container(height: 24, width: 1, color: Colors.white12),
                Expanded(
                  child: _buildMiniStat('Kỳ hạn', '$_totalTerms tháng'),
                ),
                Container(height: 24, width: 1, color: Colors.white12),
                Expanded(
                  child: _buildMiniStat(
                      'Lãi suất', '$_interestRatePerMonth%/tháng'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniStat(String label, String val) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(label,
            style: const TextStyle(color: Colors.white54, fontSize: 11),
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
        const SizedBox(height: 2),
        Text(val,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
      ],
    );
  }

  Widget _buildBreakdownRatioCard(SenThemeTokens tokens) {
    final darkAccent = _darkAccent(tokens);
    final paidCount =
        _schedule.where((item) => item['status'] == 'PAID').length;
    final totalTermsSafe = _totalTerms > 0 ? _totalTerms : 1;
    final pct = ((paidCount / totalTermsSafe) * 100).clamp(0, 100).toStringAsFixed(1);
    final totalPrincipalAll = _schedule.isNotEmpty
        ? _schedule.fold<double>(
            0.0, (s, item) => s + ((item['principal'] as num?)?.toDouble() ?? 0.0))
        : _totalLoan;
    final totalInterestAll = _schedule.isNotEmpty
        ? _schedule.fold<double>(
            0.0, (s, item) => s + ((item['interest'] as num?)?.toDouble() ?? 0.0))
        : _totalInterest;
    final sumAll = totalPrincipalAll + totalInterestAll;
    final principalFlex = sumAll > 0 ? ((totalPrincipalAll / sumAll) * 100).round().clamp(1, 99) : 88;
    final interestFlex = 100 - principalFlex;

    return GlassCard(
      quality: GlassQuality.standard,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Cơ cấu khoản vay toàn kỳ',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 14),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Đã trả: $paidCount / $totalTermsSafe kỳ ($pct%)',
                    style: TextStyle(
                        color: darkAccent,
                        fontSize: 12,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Row(
                children: [
                  Expanded(
                    flex: principalFlex,
                    child: Container(
                      height: 10,
                      color: tokens.brandPrimary,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    flex: interestFlex,
                    child: Container(
                      height: 10,
                      color: darkAccent,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              runSpacing: 6,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                            color: tokens.brandPrimary,
                            shape: BoxShape.circle)),
                    const SizedBox(width: 6),
                    Text(
                      'Tổng gốc: ${CurrencyFormatter.formatVND(totalPrincipalAll)}',
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                            color: darkAccent, shape: BoxShape.circle)),
                    const SizedBox(width: 6),
                    Text(
                      'Tổng lãi: ${CurrencyFormatter.formatVND(totalInterestAll)}',
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, SenThemeTokens tokens) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: TextStyle(
          color: _darkAccent(tokens),
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildScheduleList(SenThemeTokens tokens) {
    if (_schedule.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: _darkSurface(tokens).withValues(alpha: 0.78),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Text(
          _usingBackendLoan && _contractStatus == 'PENDING_APPROVAL'
              ? 'Hồ sơ vay đang chờ cán bộ phê duyệt và giải ngân. Lịch trả nợ từng kỳ sẽ hiển thị ngay sau khi giải ngân thành công.'
              : 'Chưa có lịch trả nợ cho hợp đồng này.',
          style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
        ),
      );
    }
    return Column(
      children: _schedule.map((item) => _buildScheduleItem(item, tokens)).toList(),
    );
  }

  Widget _buildScheduleItem(Map<String, dynamic> item, SenThemeTokens tokens) {
    final darkAccent = _darkAccent(tokens);
    final term = (item['term'] as num?)?.toInt() ?? 1;
    final dueDate = item['dueDate']?.toString() ?? '';
    final principal = (item['principal'] as num?)?.toDouble() ?? 0.0;
    final interest = (item['interest'] as num?)?.toDouble() ?? 0.0;
    final total = (item['total'] as num?)?.toDouble() ?? 0.0;
    final remaining = (item['remaining'] as num?)?.toDouble() ?? 0.0;
    final status = item['status']?.toString() ?? 'UPCOMING';

    Color badgeBg;
    Color badgeText;
    String badgeLabel;
    IconData badgeIcon;

    if (status == 'PAID') {
      badgeBg = AppColors.emeraldGreen.withValues(alpha: 0.18);
      badgeText = AppColors.emeraldGreen;
      badgeLabel = 'ĐÃ TRẢ';
      badgeIcon = CupertinoIcons.checkmark_alt_circle_fill;
    } else if (status == 'DUE') {
      badgeBg = darkAccent.withValues(alpha: 0.22);
      badgeText = darkAccent;
      badgeLabel = 'ĐẾN HẠN';
      badgeIcon = CupertinoIcons.clock_fill;
    } else {
      badgeBg = Colors.white.withValues(alpha: 0.08);
      badgeText = Colors.white60;
      badgeLabel = 'CHƯA ĐẾN';
      badgeIcon = CupertinoIcons.circle;
    }

    final isDue = status == 'DUE';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDue
            ? _darkHighlight(tokens)
            : _darkSurface(tokens).withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDue
              ? darkAccent.withValues(alpha: 0.6)
              : Colors.white.withValues(alpha: 0.08),
          width: isDue ? 1.5 : 1,
        ),
      ),
      padding: const EdgeInsets.all(16),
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
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: isDue
                            ? tokens.resolvedElevatedBg
                            : Colors.white.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          '$term',
                          style: TextStyle(
                            color: isDue
                                ? tokens.resolvedElevatedFg
                                : Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Kỳ hạn ngày $dueDate',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14),
                          ),
                          Text(
                            'Dư nợ sau kỳ: ${CurrencyFormatter.formatVND(remaining)}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white54, fontSize: 11),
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
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(badgeIcon, color: badgeText, size: 14),
                    const SizedBox(width: 4),
                    Text(
                      badgeLabel,
                      style: TextStyle(
                          color: badgeText,
                          fontSize: 12,
                          fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(10),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Gốc: ${CurrencyFormatter.formatVND(principal)}',
                    style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        fontFeatures: [FontFeature.tabularFigures()]),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '+ Lãi: ${CurrencyFormatter.formatVND(interest)}',
                    style: TextStyle(
                        color: darkAccent,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()]),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '= ${CurrencyFormatter.formatVND(total)}',
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        fontFeatures: [FontFeature.tabularFigures()]),
                  ),
                ],
              ),
            ),
          ),
          if (isDue) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 42,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: tokens.resolvedElevatedBg,
                  foregroundColor: tokens.resolvedElevatedFg,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _isPaying ? null : _payCurrentTerm,
                child: _isPaying
                    ? CupertinoActivityIndicator(
                        color: tokens.resolvedElevatedFg)
                    : const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(CupertinoIcons.creditcard, size: 18),
                            SizedBox(width: 8),
                            Text('Thanh toán kỳ này ngay',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAutoDebitToggle(SenThemeTokens tokens) {
    final darkAccent = _darkAccent(tokens);
    return GlassCard(
      quality: GlassQuality.standard,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: darkAccent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(CupertinoIcons.arrow_2_squarepath,
                  color: darkAccent, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Trích nợ tự động (Auto-Debit)',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 14),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Tự động trừ ví vào ngày đến hạn để duy trì điểm CIC tốt',
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.6),
                        fontSize: 12),
                  ),
                ],
              ),
            ),
            CupertinoSwitch(
              value: _autoDebit,
              activeTrackColor: tokens.brandPrimary,
              onChanged: (val) {
                setState(() => _autoDebit = val);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPrepaymentTermsCard(SenThemeTokens tokens) {
    final darkAccent = _darkAccent(tokens);
    final bool canSettle =
        _contractStatus == 'DISBURSED' || _contractStatus == 'ACTIVE';
    final bool allPaid = _schedule.isNotEmpty &&
        _schedule.every((item) => item['status'] == 'PAID');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: darkAccent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: darkAccent.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(CupertinoIcons.info_circle_fill,
                  color: darkAccent, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  allPaid
                      ? 'Khoản vay đã được tất toán toàn bộ. Bạn không còn nghĩa vụ nợ nào cho hợp đồng này.'
                      : 'Chính sách trả nợ trước hạn: Phí phạt 1% theo quy định NHNN. Tiền lãi chỉ tính trên số ngày thực tế sử dụng vốn đến thời điểm tất toán.',
                  style: const TextStyle(
                      color: Colors.white70, fontSize: 12, height: 1.35),
                ),
              ),
            ],
          ),
          if (!allPaid && canSettle && _schedule.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 38,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: darkAccent,
                  side: BorderSide(color: darkAccent, width: 1.2),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: _showSettleEarlyDialog,
                icon:
                    const Icon(CupertinoIcons.checkmark_seal_fill, size: 16),
                label: const Text(
                  'Tất toán toàn bộ khoản vay trước hạn',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBottomActions(SenThemeTokens tokens) {
    final dueTerm = _nextDueTerm;
    if (dueTerm == null) {
      return const SizedBox.shrink();
    }
    final termNum = (dueTerm['term'] as num?)?.toInt() ?? 1;
    final total = (dueTerm['total'] as num?)?.toDouble() ?? 0.0;
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: tokens.resolvedElevatedBg,
          foregroundColor: tokens.resolvedElevatedFg,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        onPressed: _isPaying ? null : _payCurrentTerm,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(CupertinoIcons.money_dollar_circle_fill, size: 20),
              const SizedBox(width: 8),
              Text(
                'Thanh toán Kỳ $termNum (${CurrencyFormatter.formatVND(total)})',
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
