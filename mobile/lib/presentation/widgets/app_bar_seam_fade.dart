import 'package:flutter/material.dart';

/// Keeps transparent app bars free of visible horizontal seam lines across
/// all screens while preserving the widget hook in existing layouts/tests.
class AppBarSeamFade extends StatelessWidget {
  const AppBarSeamFade({super.key});

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(child: SizedBox.shrink());
  }
}
