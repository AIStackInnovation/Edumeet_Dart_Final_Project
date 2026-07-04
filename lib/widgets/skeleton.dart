import 'package:flutter/material.dart';

import '../theme/motion.dart';

/// Shimmering skeleton placeholder with theme-aware shimmer sweep.
/// Same public API as original Skeleton.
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
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9);
    final highlightColor = isDark ? const Color(0xFF2A374E) : const Color(0xFFE6ECF3);
    final secondColor = isDark ? const Color(0xFF243044) : const Color(0xFFEEF3F8);

    final baseDecoration = BoxDecoration(
      borderRadius: widget.radius ?? BorderRadius.circular(8),
      color: baseColor,
    );

    // When user prefers reduced motion, show a static placeholder.
    if (Motion.reduceMotion(context)) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: baseDecoration,
      );
    }
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        // Shimmer sweep: light passes left → right
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: widget.radius ?? BorderRadius.circular(8),
            gradient: LinearGradient(
              begin: Alignment(-1.5 + 3 * _ctrl.value, 0),
              end: Alignment(0.5 + 3 * _ctrl.value, 0),
              colors: [
                baseColor,
                highlightColor,
                secondColor,
                highlightColor,
                baseColor,
              ],
              stops: const [0.0, 0.3, 0.5, 0.7, 1.0],
            ),
          ),
        );
      },
    );
  }
}
