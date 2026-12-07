import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_typography.dart';
import 'package:sen_hong_bank/core/theme/apple_hig_tokens.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';

/// Hàng chấm hiển thị số ký tự PIN/OTP đã nhập.
/// Có thể đặt ở vùng mắt phía trên trong khi [CustomPinNumpad] neo ở đáy màn hình.
class PinDotsIndicator extends StatelessWidget {
  const PinDotsIndicator({
    super.key,
    required this.length,
    this.maxDigits = 6,
  });

  final int length;
  final int maxDigits;

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(maxDigits, (index) {
        final isFilled = index < length;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: const EdgeInsets.symmetric(horizontal: 8),
          width: isFilled ? 18 : 14,
          height: isFilled ? 18 : 14,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isFilled ? tokens.brandPrimaryDark : Colors.transparent,
            border: Border.all(
              color:
                  isFilled ? tokens.brandPrimaryDark : AppColors.borderSubtle,
              width: 2,
            ),
            boxShadow: isFilled
                ? [
                    BoxShadow(
                      color: tokens.brandPrimaryDark.withOpacity(0.5),
                      blurRadius: 8,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
        );
      }),
    );
  }
}

class CustomPinNumpad extends StatelessWidget {
  final String pin;
  final int maxDigits;
  final ValueChanged<String> onPinChanged;
  final VoidCallback? onBiometricPressed;
  final bool showBiometric;
  final bool showDots;
  final double? keySize;

  const CustomPinNumpad({
    super.key,
    required this.pin,
    this.maxDigits = 6,
    required this.onPinChanged,
    this.onBiometricPressed,
    this.showBiometric = false,
    this.showDots = true,
    this.keySize,
  });

  void _onKeyPress(String val) {
    if (pin.length < maxDigits) {
      AppHaptics.light();
      onPinChanged(pin + val);
    }
  }

  void _onBackspace() {
    if (pin.isNotEmpty) {
      AppHaptics.selection();
      onPinChanged(pin.substring(0, pin.length - 1));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final screenHeight = MediaQuery.sizeOf(context).height;
    final isCompact = screenHeight < 740;
    final resolvedKeySize = keySize ?? (isCompact ? 60.0 : 66.0);
    final rowGap = isCompact ? 10.0 : 12.0;
    final dotsGap = isCompact ? 16.0 : 22.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showDots) ...[
          PinDotsIndicator(length: pin.length, maxDigits: maxDigits),
          SizedBox(height: dotsGap),
        ],

        // Numpad Grid (bọc RepaintBoundary tách vùng repaint ripple từng phím)
        RepaintBoundary(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildRow(['1', '2', '3'], tokens, resolvedKeySize),
                SizedBox(height: rowGap),
                _buildRow(['4', '5', '6'], tokens, resolvedKeySize),
                SizedBox(height: rowGap),
                _buildRow(['7', '8', '9'], tokens, resolvedKeySize),
                SizedBox(height: rowGap),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    showBiometric
                        ? _buildSpecialButton(
                            icon: CupertinoIcons.viewfinder_circle_fill,
                            onPressed: onBiometricPressed,
                            tokens: tokens,
                            buttonSize: resolvedKeySize,
                            isBiometric: true,
                          )
                        : SizedBox(
                            width: resolvedKeySize,
                            height: resolvedKeySize,
                          ),
                    _buildNumberButton('0', tokens, resolvedKeySize),
                    _buildSpecialButton(
                      icon: CupertinoIcons.delete_left_fill,
                      onPressed: _onBackspace,
                      tokens: tokens,
                      buttonSize: resolvedKeySize,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRow(
    List<String> numbers,
    SenThemeTokens tokens,
    double buttonSize,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: numbers
          .map((n) => _buildNumberButton(n, tokens, buttonSize))
          .toList(),
    );
  }

  Widget _buildNumberButton(
    String number,
    SenThemeTokens tokens,
    double buttonSize,
  ) {
    final keyBg = Color.lerp(
      const Color(0xFFF6EFE6),
      tokens.buttonSecondaryBg,
      0.28,
    )!;
    final keyBorder = tokens.brandPrimary.withValues(alpha: 0.28);

    return SizedBox(
      width: buttonSize,
      height: buttonSize,
      child: Material(
        color: keyBg,
        shape: CircleBorder(
          side: BorderSide(color: keyBorder, width: 1.1),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => _onKeyPress(number),
          splashColor: tokens.brandPrimary.withValues(alpha: 0.18),
          highlightColor: tokens.brandPrimary.withValues(alpha: 0.08),
          child: Center(
            child: Text(
              number,
              style: AppTypography.displaySmall(color: tokens.brandPrimaryText)
                  .copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSpecialButton({
    required IconData icon,
    VoidCallback? onPressed,
    required SenThemeTokens tokens,
    required double buttonSize,
    bool isBiometric = false,
  }) {
    final bgColor = isBiometric
        ? const Color(0xFFE6F7F1)
        : Color.lerp(
            const Color(0xFFFBF1EC),
            tokens.buttonSecondaryBg,
            0.22,
          )!;
    final borderColor = isBiometric
        ? const Color(0xFF14B885).withValues(alpha: 0.45)
        : tokens.brandPrimary.withValues(alpha: 0.28);
    final iconColor =
        isBiometric ? const Color(0xFF0F766E) : tokens.brandPrimaryText;

    return SizedBox(
      width: buttonSize,
      height: buttonSize,
      child: Material(
        color: bgColor,
        shape: CircleBorder(
          side: BorderSide(color: borderColor, width: 1.1),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          splashColor: iconColor.withValues(alpha: 0.18),
          highlightColor: iconColor.withValues(alpha: 0.08),
          child: Center(
            child: Icon(icon, color: iconColor, size: 25),
          ),
        ),
      ),
    );
  }
}
