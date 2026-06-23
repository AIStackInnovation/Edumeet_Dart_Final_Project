import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Shimmering placeholder — ported from components/ui/Skeleton.tsx.
class Skeleton extends StatefulWidget {
  final double? width;
  final double height;
  final BorderRadius? radius;
  const Skeleton({
    super.key,
    this.width,
    this.height = 16,
    this.radius,
  });

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: widget.radius ?? BorderRadius.circular(8),
            gradient: LinearGradient(
              begin: Alignment(-1 + 2 * _c.value, 0),
              end: Alignment(1 + 2 * _c.value, 0),
              colors: const [
                AppColors.ink100,
                AppColors.ink200,
                AppColors.ink100,
              ],
            ),
          ),
        );
      },
    );
  }
}
