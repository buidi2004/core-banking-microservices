import 'package:flutter/material.dart';

/// Làm mờ mềm mép dưới vùng cuộn (alpha mask) khi nằm phía trên cụm điều khiển
/// cố định (như bàn phím PIN), tránh đường cắt ngang cứng mà không cần chèn nền
/// trắng đục phía sau.
class ScrollEdgeFade extends StatelessWidget {
  const ScrollEdgeFade({
    super.key,
    required this.child,
    this.bottomFadeHeight = 20.0,
  });

  final Widget child;
  final double bottomFadeHeight;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (Rect bounds) {
        final height = bounds.height;
        if (height <= 0 || bottomFadeHeight <= 0) {
          return const LinearGradient(
            colors: [Colors.white, Colors.white],
          ).createShader(bounds);
        }
        final fadeStop = (1.0 - (bottomFadeHeight / height)).clamp(0.0, 1.0);
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [
            Colors.white,
            Colors.white,
            Colors.transparent,
          ],
          stops: [0.0, fadeStop, 1.0],
        ).createShader(bounds);
      },
      child: child,
    );
  }
}
