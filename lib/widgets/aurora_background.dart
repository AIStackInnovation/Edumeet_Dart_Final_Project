import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../theme/app_theme.dart';
import 'particle_background.dart';

/// Morphing mesh-gradient blobs — g1/g2/g3 gradients, slow drift.
/// Layer order: Canvas -> Mesh Blobs -> ParticleBackground -> Child.
class AuroraBackground extends StatelessWidget {
  final Widget child;
  const AuroraBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.of(context).disableAnimations;

    return Stack(
      children: [
        // ── 1. Canvas scaffold color ──────────────────────────────────────────
        Positioned.fill(
          child: Container(
            color: Theme.of(context).scaffoldBackgroundColor,
          ),
        ),

        // ── 2. Mesh Blobs (g1, g2, g3 radial gradient feel) ───────────────────
        IgnorePointer(
          child: RepaintBoundary(
            child: Stack(
              children: [
                // Blob 1 (g1 feel: Primary/Secondary)
                Positioned(
                  top: -150,
                  left: -100,
                  child: Container(
                    width: 500,
                    height: 500,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [Color(0x2B6366F1), Colors.transparent],
                      ),
                    ),
                  ).animate(onPlay: (c) => reducedMotion ? null : c.repeat(reverse: true))
                   .moveX(begin: 0, end: 50, duration: 10.seconds, curve: Curves.easeInOut)
                   .moveY(begin: 0, end: 30, duration: 12.seconds, curve: Curves.easeInOut),
                ),

                // Blob 2 (g2 feel: Secondary/Accent)
                Positioned(
                  top: 100,
                  right: -150,
                  child: Container(
                    width: 600,
                    height: 600,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [Color(0x22EC4899), Colors.transparent],
                      ),
                    ),
                  ).animate(onPlay: (c) => reducedMotion ? null : c.repeat(reverse: true))
                   .moveX(begin: 0, end: -60, duration: 11.seconds, curve: Curves.easeInOut)
                   .moveY(begin: 0, end: -40, duration: 13.seconds, curve: Curves.easeInOut),
                ),

                // Blob 3 (g3 feel: Cyan/Indigo)
                Positioned(
                  bottom: -200,
                  left: 50,
                  child: Container(
                    width: 550,
                    height: 550,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [Color(0x2B00D4FF), Colors.transparent],
                      ),
                    ),
                  ).animate(onPlay: (c) => reducedMotion ? null : c.repeat(reverse: true))
                   .scale(begin: const Offset(0.85, 0.85), end: const Offset(1.15, 1.15), duration: 15.seconds, curve: Curves.easeInOut),
                ),
              ],
            ),
          ),
        ),

        // ── 3. Particle layer + Child Content ───────────────────────────────
        Positioned.fill(
          child: ParticleBackground(
            child: child,
          ),
        ),
      ],
    );
  }
}
