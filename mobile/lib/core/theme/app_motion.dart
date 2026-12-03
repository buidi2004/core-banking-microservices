import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Hệ thống Motion Tokens & Accessibility tập trung cho Sen Hồng Bank,
/// chuẩn hóa theo Material 3 (`Durations` / `Easing`) và vật lý Spring iOS.
abstract final class AppMotion {
  // Material 3 Motion Durations
  static const Duration fastDuration = Durations.short2; // 100ms
  static const Duration fadeDuration = Durations.short3; // 150ms
  static const Duration standardDuration = Durations.medium2; // 300ms
  static const Duration emphasizedDuration = Durations.medium4; // 400ms
  static const Duration longDuration = Durations.long2; // 500ms
  static const Duration extraLongDuration = Durations.extralong2; // 800ms
  static const Duration ambientDuration = Duration(milliseconds: 1750);

  // Material 3 Easing Curves & Đường cong Lụa Mềm Mại (Silk Flow)
  static const Curve standardCurve = Easing.standard;
  static const Curve silkCurve = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Curve enterCurve = silkCurve;
  static const Curve exitCurve = Curves.easeInCubic;
  static const Curve springExitCurve = Easing.standardAccelerate;

  // Physics Spring Presets (dùng với SpringSimulation)
  static const SpringDescription silkSpring = SpringDescription(
    mass: 1.0,
    stiffness: 210.0,
    damping: 21.0,
  );

  static const SpringDescription snappySpring = SpringDescription(
    mass: 1.0,
    stiffness: 290.0,
    damping: 25.0,
  );

  static const SpringDescription gentleSpring = SpringDescription(
    mass: 1.0,
    stiffness: 185.0,
    damping: 18.0,
  );

  static const SpringDescription bouncySpring = SpringDescription(
    mass: 0.9,
    stiffness: 230.0,
    damping: 16.0,
  );

  /// Kiểm tra người dùng có bật tắt toàn bộ animation ở mức hệ thống (Android/Test).
  static bool isDisableAnimations(BuildContext context) {
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  /// Kiểm tra chế độ Reduce Motion (iOS / Platform Accessibility + disableAnimations).
  static bool isReduceMotion(BuildContext context) {
    if (isDisableAnimations(context)) return true;
    final fromMedia = MediaQuery.maybeReduceMotionOf(context);
    if (fromMedia != null && fromMedia) return true;
    return ui.PlatformDispatcher.instance.accessibilityFeatures.reduceMotion;
  }

  /// Kiểm tra tương phản cao để hạ tầng kính mờ về bề mặt đục an toàn.
  static bool isHighContrast(BuildContext context) {
    return MediaQuery.maybeHighContrastOf(context) ?? false;
  }

  /// Kiểm tra widget có được phép chạy vòng lặp chuyển động nền (ticker + accessibility).
  static bool shouldAnimateAmbient(BuildContext context) {
    return !isReduceMotion(context) && TickerMode.of(context);
  }

  /// Trả về Duration phù hợp theo trạng thái Reduce Motion / Disable Animations.
  static Duration durationFor(
    BuildContext context,
    Duration normal, {
    Duration? reduced,
  }) {
    if (isDisableAnimations(context)) return Duration.zero;
    if (isReduceMotion(context)) return reduced ?? fadeDuration;
    return normal;
  }
}
