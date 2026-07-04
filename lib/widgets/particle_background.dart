import 'dart:math';
import 'package:flutter/material.dart';
import 'dart:ui';

/// Premium glowing, floating, and blurred education background.
/// Replaces the old random 3D spheres with a stunning floating 3D education cap/books stack
/// having a pulsing glow effect, ambient bounce motion, and blur for high readability.
class ParticleBackground extends StatefulWidget {
  final Widget child;
  const ParticleBackground({super.key, required this.child});

  @override
  State<ParticleBackground> createState() => _ParticleBackgroundState();
}

class _ParticleBackgroundState extends State<ParticleBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _floatController;
  late final Animation<double> _yOffset;
  late final Animation<double> _glowPulse;

  @override
  void initState() {
    super.initState();
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..repeat(reverse: true);

    // Smooth bounce offset
    _yOffset = Tween<double>(begin: -15, end: 15).animate(
      CurvedAnimation(parent: _floatController, curve: Curves.easeInOutSine),
    );

    // Pulsing glow size
    _glowPulse = Tween<double>(begin: 40.0, end: 75.0).animate(
      CurvedAnimation(parent: _floatController, curve: Curves.easeInOutSine),
    );
  }

  @override
  void dispose() {
    _floatController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Stack(
      children: [
        // ── Base Canvas Gradient ─────────────────────────────────────────────
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                radius: 1.5,
                colors: isDark
                    ? const [Color(0xFF101426), Color(0xFF070A14)]
                    : const [Color(0xFFF1F5F9), Color(0xFFF8FAFF)],
              ),
            ),
          ),
        ),

        // ── Floating, Glowing, Blurred Graduation Cap/Books BG ────────────────
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _floatController,
              builder: (context, child) {
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    // Glow effect behind the image
                    Transform.translate(
                      offset: Offset(0, _yOffset.value),
                      child: Container(
                        width: 320,
                        height: 320,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: isDark
                                  ? const Color(0xFF8B5CF6).withOpacity(0.18)
                                  : const Color(0xFF6366F1).withOpacity(0.12),
                              blurRadius: _glowPulse.value,
                              spreadRadius: _glowPulse.value * 0.3,
                            ),
                          ],
                        ),
                      ),
                    ),

                    // The floating background illustration (only this is blurred)
                    Transform.translate(
                      offset: Offset(0, _yOffset.value),
                      child: Opacity(
                        opacity: isDark ? 0.35 : 0.65,
                        child: ImageFiltered(
                          imageFilter: ImageFilter.blur(sigmaX: 4.5, sigmaY: 4.5),
                          child: Image.network(
                            'bg_edu.png',
                            width: 380,
                            height: 380,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) =>
                                const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ),

                  ],
                );
              },
            ),
          ),
        ),

        // ── Main Page Content ────────────────────────────────────────────────
        Positioned.fill(
          child: widget.child,
        ),
      ],
    );
  }
}
