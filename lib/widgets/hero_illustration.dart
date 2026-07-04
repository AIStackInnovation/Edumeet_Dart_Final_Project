import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../theme/app_theme.dart';
import '../theme/motion.dart';

/// A premium, custom-engineered 3D-style graduation cap composition.
/// Sits in the hero section of the home dashboard and marketing pages.
/// Uses layered Stack transforms, morphing glows, and floating orbiting chips.
class HeroIllustration extends StatelessWidget {
  const HeroIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Center(
      child: SizedBox(
        width: 320,
        height: 320,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            // ── Background Radial Glow ──────────────────────────────────────
            Positioned(
              width: 240,
              height: 240,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: isDark
                        ? [
                            const Color(0x668B5CF6), // Indigo
                            const Color(0x1F2E9AD3), // Cyan
                            Colors.transparent,
                          ]
                        : [
                            AppColors.brand100.withValues(alpha: 0.5),
                            AppColors.brand50.withValues(alpha: 0.2),
                            Colors.transparent,
                          ],
                  ),
                ),
              ).animate(onPlay: (c) => c.repeat(reverse: true))
                  .scale(
                    begin: const Offset(0.85, 0.85),
                    end: const Offset(1.15, 1.15),
                    duration: 4.seconds,
                    curve: Curves.easeInOut,
                  ),
            ),

            // ── Floating 3D Stack Composition ──────────────────────────────
            Positioned(
              top: 40,
              child: SizedBox(
                width: 200,
                height: 200,
                child: Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    // Book/Plate 1 (Base)
                    Positioned(
                      bottom: 20,
                      child: Transform(
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.002)
                          ..rotateX(1.0)
                          ..rotateZ(-0.4),
                        alignment: Alignment.center,
                        child: Container(
                          width: 140,
                          height: 140,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            gradient: const LinearGradient(
                              colors: [Color(0xFF273553), Color(0xFF1E294B)],
                            ),
                            border: Border.all(
                                color: Colors.white.withValues(alpha: 0.12),
                                width: 1.5),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.4),
                                blurRadius: 16,
                                offset: const Offset(0, 12),
                              )
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Book/Plate 2 (Middle)
                    Positioned(
                      bottom: 35,
                      child: Transform(
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.002)
                          ..rotateX(1.0)
                          ..rotateZ(-0.3),
                        alignment: Alignment.center,
                        child: Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            gradient: const LinearGradient(
                              colors: [AppColors.primaryBlue, Color(0xFF1D4ED8)],
                            ),
                            border: Border.all(
                                color: Colors.white.withValues(alpha: 0.25),
                                width: 1.2),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.3),
                                blurRadius: 10,
                                offset: const Offset(0, 8),
                              )
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Cap skull connector
                    Positioned(
                      bottom: 60,
                      child: Container(
                        width: 70,
                        height: 35,
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF0F172A) : AppColors.primaryNavy,
                          borderRadius: const BorderRadius.vertical(
                            bottom: Radius.elliptical(35, 18),
                          ),
                        ),
                      ),
                    ),

                    // Cap diamond board (Top)
                    Positioned(
                      top: 40,
                      child: Transform(
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.0025)
                          ..rotateX(1.1)
                          ..rotateZ(0.785), // ~45 deg to look like a diamond
                        alignment: Alignment.center,
                        child: Container(
                          width: 130,
                          height: 130,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: isDark
                                  ? [const Color(0xFF1E294B), const Color(0xFF0F172A)]
                                  : [AppColors.primaryNavy, const Color(0xFF1E294B)],
                            ),
                            border: Border.all(
                                color: Colors.white.withValues(alpha: 0.20),
                                width: 1.5),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.5),
                                blurRadius: 12,
                                offset: const Offset(0, 6),
                              )
                            ],
                          ),
                          child: Center(
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppColors.primaryBlue,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Cap Tassel
                    Positioned(
                      top: 75,
                      left: 30,
                      child: Transform.rotate(
                        angle: -0.3,
                        child: Container(
                          width: 45,
                          height: 3,
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Colors.white30, AppColors.primaryBlue],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 85,
                      left: 20,
                      child: Container(
                        width: 10,
                        height: 18,
                        decoration: BoxDecoration(
                          gradient: kBrandGradient,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ],
                ),
              ).animate(onPlay: (c) => c.repeat(reverse: true))
                  .moveY(begin: 0, end: -12, duration: 2500.ms, curve: Curves.easeInOut),
            ),

            // ── Orbiting Floating Icon Chips ────────────────────────────────
            _FloatingChip(
              icon: Icons.play_arrow_rounded,
              color: AppColors.primaryBlue,
              offsetX: -110,
              offsetY: -40,
              delayMs: 0,
            ),
            _FloatingChip(
              icon: Icons.bar_chart_rounded,
              color: AppColors.green500,
              offsetX: 110,
              offsetY: -30,
              delayMs: 400,
            ),
            _FloatingChip(
              icon: Icons.book_rounded,
              color: const Color(0xFFF59E0B),
              offsetX: -90,
              offsetY: 70,
              delayMs: 800,
            ),
            _FloatingChip(
              icon: Icons.school_rounded,
              color: const Color(0xFF8B5CF6),
              offsetX: 95,
              offsetY: 60,
              delayMs: 1200,
            ),
          ],
        ),
      ),
    );
  }
}

class _FloatingChip extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double offsetX;
  final double offsetY;
  final int delayMs;

  const _FloatingChip({
    required this.icon,
    required this.color,
    required this.offsetX,
    required this.offsetY,
    required this.delayMs,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Positioned(
      left: 160 + offsetX - 20,
      top: 160 + offsetY - 20,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xEA141B33) : Colors.white,
          shape: BoxShape.circle,
          border: Border.all(
            color: isDark ? const Color(0xFF1E294B) : AppColors.line,
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.22),
              blurRadius: 8,
              offset: const Offset(0, 4),
            )
          ],
        ),
        alignment: Alignment.center,
        child: Icon(icon, color: color, size: 20),
      ).animate(onPlay: (c) => c.repeat(reverse: true))
          .then(delay: delayMs.ms)
          .moveY(begin: 0, end: -10, duration: 1800.ms, curve: Curves.easeInOut),
    );
  }
}
