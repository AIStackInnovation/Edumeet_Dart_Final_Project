import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../services/auth_provider.dart';
import '../theme/app_theme.dart';
import '../theme/edu_icons.dart';
import '../theme/motion.dart';
import '../theme/responsive.dart';
import '../widgets/app_button.dart';
import '../widgets/aurora_background.dart';
import 'package:google_fonts/google_fonts.dart';
import '../widgets/glass_card.dart';
import '../widgets/hero_illustration.dart';
import '../widgets/navbar.dart';
import '../widgets/particle_background.dart';
import '../widgets/toast.dart';
import '../widgets/shared_widgets.dart';

/// Marketing landing page — fully responsive.
class LandingPage extends StatelessWidget {
  const LandingPage({super.key});

  Widget _floatingGlyph(IconData icon, double top, double left, int ms) => Positioned(
        top: top,
        left: left,
        child: IgnorePointer(
          child: Icon(icon, size: 64, color: const Color(0xFF6366F1).withOpacity(0.10))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: -12, end: 12, duration: ms.ms, curve: Curves.easeInOut)
              .rotate(begin: -0.02, end: 0.02, duration: (ms + 400).ms),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final loggedIn = context.watch<AuthProvider>().isAuthenticated;
    final pad = responsivePadding(context);
    final headFz = headingFontSize(context);
    final subFz = subheadingFontSize(context);
    final isMobile = sizeOf(context) == ScreenSize.mobile;

    return AppScaffold(
      body: AuroraBackground(
        child: Stack(
          children: [
            _floatingGlyph(EduIcons.functions, 80, 40, 2600),
            _floatingGlyph(EduIcons.science, 200, 300, 3000),
            _floatingGlyph(EduIcons.code, 120, 600, 2800),
            _floatingGlyph(EduIcons.certificate, 320, 120, 3200),
            SingleChildScrollView(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: kContentMaxWidth),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: pad.horizontal / 2,
                    vertical: isMobile ? 36 : 56,
                  ),
                  child: Column(
                    children: [
                      // ── Pill badge ──────────────────────────────────────
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: Theme.of(context).brightness == Brightness.dark ? const Color(0x332E9AD3) : AppColors.brand50,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: Theme.of(context).brightness == Brightness.dark ? const Color(0x1F2E9AD3) : AppColors.brand100),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.auto_awesome_rounded,
                                size: 13, color: AppColors.primaryBlue),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Learn live. Learn together.',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Theme.of(context).brightness == Brightness.dark ? Colors.white : AppColors.primaryNavy,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                          .animate()
                          .fadeIn(duration: Motion.slow)
                          .slideY(begin: 0.3, end: 0, duration: Motion.slow, curve: Motion.standard),

                      SizedBox(height: isMobile ? 20 : 28),

                      GradientText(
                        'Learn. Grow.\nAchieve Together.',
                        style: TextStyle(
                          fontSize: headFz,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                        ),
                      )
                          .animate(delay: Motion.stagger * 2)
                          .fadeIn(duration: Motion.slow)
                          .slideY(
                              begin: 0.25, end: 0, duration: Motion.slow, curve: Motion.standard),

                      SizedBox(height: isMobile ? 14 : 20),

                      // ── Sub-headline ────────────────────────────────────
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 600),
                        child: Text(
                          'Join live interactive classes, explore and unlock your potential with expert-led learning.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: subFz,
                            color: Theme.of(context).brightness == Brightness.dark ? Colors.white70 : AppColors.ink500,
                            height: 1.65,
                          ),
                        ),
                      )
                          .animate(delay: Motion.stagger * 4)
                          .fadeIn(duration: Motion.slow),

                      const SizedBox(height: 24),

                      // ── Floating 3D Graduation Cap Centerpiece ───────────
                      const HeroIllustration(),

                      const SizedBox(height: 24),

                      // ── CTA buttons ─────────────────────────────────────
                      Wrap(
                        spacing: 16,
                        runSpacing: 12,
                        alignment: WrapAlignment.center,
                        children: [
                          AppButton(
                            size: isMobile ? ButtonSize.md : ButtonSize.lg,
                            icon: Icons.arrow_outward_rounded,
                            onPressed: () => context.go('/catalog'),
                            child: const Text('Explore Courses'),
                          ),
                          AppButton(
                            size: isMobile ? ButtonSize.md : ButtonSize.lg,
                            variant: ButtonVariant.secondary,
                            icon: Icons.play_circle_outline_rounded,
                            onPressed: () => toast.info('Opening course demo player...'),
                            child: const Text('Watch Demo'),
                          ),
                        ],
                      ).animate(delay: Motion.stagger * 6).fadeIn(duration: Motion.slow),

                      SizedBox(height: isMobile ? 48 : 64),

                      // ── Stat strip ──────────────────────────────────────
                      _StatStrip()
                          .animate(delay: Motion.stagger * 8)
                          .fadeIn(duration: Motion.slow)
                          .slideY(
                              begin: 0.2, end: 0, duration: Motion.slow, curve: Motion.standard),

                      SizedBox(height: isMobile ? 40 : 60),

                      // ── Feature cards ───────────────────────────────────
                      _FeatureGrid(isMobile: isMobile)
                          .animate(delay: Motion.stagger * 10)
                          .fadeIn(duration: Motion.slow),

                      SizedBox(height: isMobile ? 48 : 80),
                    ],
                  ),
                ),
              ),
            ),
          ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Feature grid — responsive columns via ResponsiveBuilder
// ─────────────────────────────────────────────────────────────────────────────

class _FeatureGrid extends StatelessWidget {
  final bool isMobile;
  const _FeatureGrid({required this.isMobile});

  @override
  Widget build(BuildContext context) {
    const features = [
      (
        icon: Icons.videocam_rounded,
        title: 'Live Classrooms',
        body:
            'Join real-time video classes with screen sharing, chat, and hand raising.',
      ),
      (
        icon: Icons.play_circle_fill_rounded,
        title: 'Recorded Lessons',
        body:
            'Watch on your own schedule with high-quality recorded video lectures.',
      ),
      (
        icon: Icons.workspace_premium_rounded,
        title: 'Expert Teachers',
        body:
            'Learn from instructors who craft rich, structured courses.',
      ),
    ];

    return ResponsiveBuilder(
      builder: (ctx, size, constraints) {
        final cols = switch (size) {
          ScreenSize.mobile => 1,
          ScreenSize.tablet => 2,
          _ => 3,
        };
        if (cols == 1) {
          return Column(
            children: [
              for (int i = 0; i < features.length; i++) ...[
                _FeatureCard(
                  icon: features[i].icon,
                  title: features[i].title,
                  body: features[i].body,
                  delay: 80 * i,
                  fullWidth: true,
                ),
                if (i < features.length - 1) const SizedBox(height: 16),
              ],
            ],
          );
        }
        // Multi-column: wrap
        final cardW = (constraints.maxWidth - (cols - 1) * 20) / cols;
        return Wrap(
          spacing: 20,
          runSpacing: 20,
          alignment: WrapAlignment.center,
          children: [
            for (int i = 0; i < features.length; i++)
              _FeatureCard(
                icon: features[i].icon,
                title: features[i].title,
                body: features[i].body,
                delay: 80 * i,
                fixedWidth: cardW.clamp(240, 360),
              ),
          ],
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Stat strip
// ─────────────────────────────────────────────────────────────────────────────

class _StatStrip extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Wrap(
        spacing: 24,
        runSpacing: 16,
        alignment: WrapAlignment.spaceEvenly,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _statItem(Icons.people_alt_rounded, const Color(0xFF0038FF), '50K+', 'Students', isDark),
          _statDivider(isDark),
          _statItem(Icons.workspace_premium_rounded, const Color(0xFF8B5CF6), '200+', 'Expert Teachers', isDark),
          _statDivider(isDark),
          _statItem(Icons.menu_book_rounded, const Color(0xFFEC4899), '1K+', 'Courses', isDark),
          _statDivider(isDark),
          _statItem(Icons.trending_up_rounded, const Color(0xFF22C55E), '98%', 'Satisfaction', isDark),
        ],
      ),
    );
  }

  Widget _statItem(IconData icon, Color color, String value, String label, bool isDark) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w800,
                fontSize: 16.5,
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
            ),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white30 : AppColors.ink500,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _statDivider(bool isDark) {
    return Container(
      width: 1,
      height: 36,
      color: isDark ? const Color(0xFF2A2F45) : const Color(0xFFE2E8F0),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Glass feature card
// ─────────────────────────────────────────────────────────────────────────────

class _FeatureCard extends StatefulWidget {
  final IconData icon;
  final String title;
  final String body;
  final int delay;
  final bool fullWidth;
  final double? fixedWidth;

  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.delay,
    this.fullWidth = false,
    this.fixedWidth,
  });

  @override
  State<_FeatureCard> createState() => _FeatureCardState();
}

class _FeatureCardState extends State<_FeatureCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: Motion.base,
        curve: Motion.standard,
        transform: _hover
            ? (Matrix4.translationValues(0, -4, 0))
            : Matrix4.identity(),
        child: GlassCard(
          padding: const EdgeInsets.all(22),
          child: SizedBox(
            width: widget.fullWidth
                ? double.infinity
                : widget.fixedWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: kBrandGradient,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(widget.icon, color: Colors.white, size: 20),
                ),
                const SizedBox(height: 14),
                Text(
                  widget.title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).brightness == Brightness.dark ? Colors.white : AppColors.primaryNavy,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.body,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: Theme.of(context).brightness == Brightness.dark ? Colors.white70 : AppColors.ink500,
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    )
        .animate(delay: Duration(milliseconds: widget.delay))
        .fadeIn(duration: Motion.slow)
        .slideY(
            begin: 0.15,
            end: 0,
            duration: Motion.slow,
            curve: Motion.standard);
  }
}
