import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:sen_hong_bank/presentation/widgets/app_morph_icon.dart';
import 'package:morphnext/morphnext.dart';
import '../../core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';

/// Thẻ tài khoản ngân hàng chuẩn quốc tế (SenBank Premier Card)
/// Thiết kế chuẩn Digital Banking: Chi tiết tài khoản, số dư định dạng tài chính,
/// chip kim loại EMV, sóng NFC, logo hoa sen chìm và 4 nút thao tác nhanh hiện đại.
class BalanceCard extends StatelessWidget {
  final double balance;
  final bool isHidden;
  final VoidCallback onToggleVisibility;
  final VoidCallback onDeposit;
  final VoidCallback onWithdraw;
  final VoidCallback onTransfer;
  final VoidCallback onQr;

  final String? accountNumber;

  const BalanceCard({
    super.key,
    required this.balance,
    required this.isHidden,
    required this.onToggleVisibility,
    required this.onDeposit,
    required this.onWithdraw,
    required this.onTransfer,
    required this.onQr,
    this.accountNumber,
  });

  // Cache formatter — tạo một lần, dùng lại mọi lần build
  static final _currencyFormatter = NumberFormat('#,###', 'vi_VN');

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final cardAccentHighlight =
        Color.lerp(Colors.white, tokens.accentGlow, 0.55)!;
    final displayAmount =
        isHidden ? '••••••••' : _currencyFormatter.format(balance);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: tokens.balanceCardGradient,
        boxShadow: [
          BoxShadow(
            color: tokens.brandPrimary.withOpacity(0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: tokens.accentGlow.withOpacity(0.18),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(
          color: Colors.white.withOpacity(0.20),
          width: 1.0,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            // 2. VỆT SÁNG NGHỆ THUẬT GÓC TRÊN TRÁI
            Positioned(
              left: -40,
              top: -40,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Colors.white.withOpacity(0.15),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),

            // 3. NỘI DUNG CHÍNH CỦA THẺ
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // HÀNG 1: THÔNG TIN TÀI KHOẢN & HUY HIỆU SENBANK PREMIER
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Chip chip EMV + Sóng NFC + Loại tài khoản
                      Flexible(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              CupertinoIcons.creditcard_fill,
                              size: 20,
                              color: cardAccentHighlight,
                            ),
                            const SizedBox(width: 8),
                            const Icon(
                              CupertinoIcons.radiowaves_right,
                              size: 16,
                              color: Colors.white54,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'TK THANH TOÁN',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.font(
                                  color: Colors.white70,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Huy hiệu SenBank Premier
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.25),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: cardAccentHighlight.withOpacity(0.4),
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Image.asset(
                                'assets/icons/senbank_lotus_isolated.png',
                                width: 14,
                                height: 14,
                                cacheWidth: 48,
                                cacheHeight: 48,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  'SenBank Premier',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.font(
                                    color: cardAccentHighlight,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // HÀNG 2: SỐ TÀI KHOẢN VỚI NÚT SAO CHÉP NHANH
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'STK:',
                                  style: AppTheme.font(
                                    color: Colors.white54,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                InkWell(
                                  onTap: () {
                                    final numToCopy = (accountNumber != null &&
                                            accountNumber!.isNotEmpty)
                                        ? accountNumber!
                                        : '';
                                    if (numToCopy.isEmpty) return;
                                    Clipboard.setData(
                                        ClipboardData(text: numToCopy));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Row(
                                          children: [
                                            const Icon(
                                                CupertinoIcons
                                                    .checkmark_alt_circle_fill,
                                                color: Colors.white,
                                                size: 18),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                'Đã sao chép số tài khoản: $numToCopy',
                                                style: AppTheme.font(
                                                    fontWeight: FontWeight.w600),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                        backgroundColor:
                                            tokens.brandPrimaryDark,
                                        duration: const Duration(seconds: 2),
                                        behavior: SnackBarBehavior.floating,
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12)),
                                      ),
                                    );
                                  },
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: Colors.white.withOpacity(0.15),
                                        width: 0.5,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          (accountNumber != null &&
                                                  accountNumber!.isNotEmpty)
                                              ? accountNumber!
                                              : 'Ví Sen Hồng',
                                          style: AppTheme.font(
                                            color: Colors.white,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 1.0,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures()
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        const Icon(
                                          CupertinoIcons.doc_on_doc_fill,
                                          color: Colors.white70,
                                          size: 13,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Nhãn số dư khả dụng + Mắt ẩn hiện
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Khả dụng',
                            style: AppTheme.font(
                              color: Colors.white60,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              onToggleVisibility();
                            },
                            child: AppMorphIcon(
                              icon: isHidden
                                  ? CupertinoIcons.eye_slash_fill
                                  : CupertinoIcons.eye_fill,
                              size: 16,
                              color: Colors.white70,
                              spring: MorphSprings.snappy,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // HÀNG 3: SỐ TIỀN HIỂN THỊ CHUẨN TYPOGRAPHY TÀI CHÍNH
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            displayAmount,
                            maxLines: 1,
                            style: AppTheme.font(
                              fontSize: 27,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: 0.6,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'VND',
                            style: AppTheme.font(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: cardAccentHighlight,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 18),

                  // ĐƯỜNG PHÂN TÁCH MỜ
                  Container(
                    height: 1,
                    color: Colors.white.withOpacity(0.12),
                  ),

                  const SizedBox(height: 14),

                  // HÀNG 4: 4 NÚT THAO TÁC NHANH CHUẨN NGÂN HÀNG SỐ
                  Row(
                    children: [
                      Expanded(
                        child: _buildBankingActionButton(
                          icon: CupertinoIcons.paperplane_fill,
                          label: 'Chuyển tiền',
                          onTap: onTransfer,
                        ),
                      ),
                      Expanded(
                        child: _buildBankingActionButton(
                          icon: CupertinoIcons.arrow_down_circle_fill,
                          label: 'Nạp tiền',
                          onTap: onDeposit,
                        ),
                      ),
                      Expanded(
                        child: _buildBankingActionButton(
                          icon: CupertinoIcons.arrow_up_circle_fill,
                          label: 'Rút tiền',
                          onTap: onWithdraw,
                        ),
                      ),
                      Expanded(
                        child: _buildBankingActionButton(
                          icon: CupertinoIcons.qrcode_viewfinder,
                          label: 'Mã QR',
                          onTap: onQr,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBankingActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.16),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withOpacity(0.32),
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.12),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Icon(
                icon,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(height: 7),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: AppTheme.font(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
