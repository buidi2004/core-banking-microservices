import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_typography.dart';
import 'package:sen_hong_bank/core/theme/apple_hig_tokens.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';

class CustomPinNumpad extends StatelessWidget {
  final String pin;
  final int maxDigits;
  final ValueChanged<String> onPinChanged;
  final VoidCallback? onBiometricPressed;
  final bool showBiometric;

  const CustomPinNumpad({
    super.key,
    required this.pin,
    this.maxDigits = 6,
    required this.onPinChanged,
    this.onBiometricPressed,
    this.showBiometric = false,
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
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // PIN dots indicator
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(maxDigits, (index) {
            final isFilled = index < pin.length;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              margin: const EdgeInsets.symmetric(horizontal: 8),
              width: isFilled ? 18 : 14,
              height: isFilled ? 18 : 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isFilled ? tokens.brandPrimaryDark : Colors.transparent,
                border: Border.all(
                  color: isFilled
                      ? tokens.brandPrimaryDark
                      : AppColors.borderSubtle,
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
        ),
        const SizedBox(height: 36),

        // Numpad Grid
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              _buildRow(['1', '2', '3'], tokens),
              const SizedBox(height: 16),
              _buildRow(['4', '5', '6'], tokens),
              const SizedBox(height: 16),
              _buildRow(['7', '8', '9'], tokens),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  showBiometric
                      ? _buildSpecialButton(
                          icon: CupertinoIcons.viewfinder_circle_fill,
                          onPressed: onBiometricPressed,
                          tokens: tokens,
                        )
                      : const SizedBox(width: 72, height: 72),
                  _buildNumberButton('0', tokens),
                  _buildSpecialButton(
                    icon: CupertinoIcons.delete_left_fill,
                    onPressed: _onBackspace,
                    tokens: tokens,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRow(List<String> numbers, SenThemeTokens tokens) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: numbers.map((n) => _buildNumberButton(n, tokens)).toList(),
    );
  }

  Widget _buildNumberButton(String number, SenThemeTokens tokens) {
    return SizedBox(
      width: 72,
      height: 72,
      child: Material(
        color: AppColors.cardDark,
        shape: const CircleBorder(
          side: BorderSide(color: AppColors.cardBorderDark, width: 1),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => _onKeyPress(number),
          splashColor: tokens.brandPrimary.withValues(alpha: 0.3),
          child: Center(
            child: Text(
              number,
              style: AppTypography.displaySmall(color: AppColors.textPrimaryDark),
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
  }) {
    return SizedBox(
      width: 72,
      height: 72,
      child: Material(
        // Nền đậm đồng bộ với phím số + icon sáng: trước đây nền trong suốt +
        // icon trắng khiến nút FaceID / Xóa bị "phản quan" (invisible) trên nền sáng.
        color: AppColors.cardDark,
        shape: const CircleBorder(
          side: BorderSide(color: AppColors.cardBorderDark, width: 1),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          splashColor: tokens.brandPrimary.withValues(alpha: 0.3),
          child: Center(
            child: Icon(icon, color: AppColors.textPrimaryDark, size: 28),
          ),
        ),
      ),
    );
  }
}
