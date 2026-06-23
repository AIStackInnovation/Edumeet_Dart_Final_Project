import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../theme/app_theme.dart';

/// Decorative aurora blobs used behind the landing & auth screens
/// (the `.gradient-bg` / floating blob effect from styles.css).
class AuroraBackground extends StatelessWidget {
  final Widget child;
  const AuroraBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(child: Container(color: AppColors.canvas)),
        Positioned(
          top: -80,
          left: -60,
          child: _Blob(color: AppColors.brand400.withOpacity(0.35), size: 280)
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: 0, end: 30, duration: 4.seconds),
        ),
        Positioned(
          top: 120,
          right: -70,
          child: _Blob(color: AppColors.purple500.withOpacity(0.28), size: 320)
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: 0, end: -36, duration: 5.seconds),
        ),
        Positioned(
          bottom: -90,
          left: 40,
          child: _Blob(color: AppColors.violet500.withOpacity(0.25), size: 300)
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: 0, end: 24, duration: 6.seconds),
        ),
        Positioned.fill(child: child),
      ],
    );
  }
}

class _Blob extends StatelessWidget {
  final Color color;
  final double size;
  const _Blob({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withOpacity(0)]),
      ),
    );
  }
}
