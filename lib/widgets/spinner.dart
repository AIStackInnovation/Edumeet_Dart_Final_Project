import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Spinning loader — ported from components/ui/Spinner.tsx.
class Spinner extends StatelessWidget {
  final double size;
  final Color? color;
  final double strokeWidth;
  const Spinner({super.key, this.size = 24, this.color, this.strokeWidth = 3});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CircularProgressIndicator(
        strokeWidth: strokeWidth,
        valueColor:
            AlwaysStoppedAnimation(color ?? AppColors.brand500),
      ),
    );
  }
}
