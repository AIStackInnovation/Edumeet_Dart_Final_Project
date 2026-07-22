import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/auth_provider.dart';
import '../services/courses_api.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../theme/edu_icons.dart';
import '../theme/motion.dart';
import '../theme/responsive.dart';
import '../widgets/app_button.dart';
import '../widgets/aurora_background.dart';
import '../widgets/glass_card.dart';
import '../widgets/hero_illustration.dart';
import '../widgets/navbar.dart';
import '../widgets/toast.dart';

/// Marketing landing page — fully responsive.
class LandingPage extends StatelessWidget {
  const LandingPage({super.key});

  Widget _floatingGlyph(IconData icon, double top, double left, int ms) => Positioned(
        top: top,
        left: left,
        child: IgnorePointer(
          child: Icon(icon, size: 64, color: const Color(0xFF6366F1).withAlpha(25))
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
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AppScaffold(
      body: AuroraBackground(
        child: Stack(
          children: [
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
                      vertical: isMobile ? 24 : 40,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // ── Pill badge ──────────────────────────────────────
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0x332E9AD3) : AppColors.brand50,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: isDark ? const Color(0x1F2E9AD3) : AppColors.brand100),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.auto_awesome_rounded,
                                    size: 13, color: AppColors.primaryBlue),
                                const SizedBox(width: 6),
                                Text(
                                  'Learn live. Learn together.',
                                  style: TextStyle(
                                    color: isDark ? Colors.white : AppColors.primaryNavy,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                            .animate()
                            .fadeIn(duration: Motion.slow)
                            .slideY(begin: 0.3, end: 0, duration: Motion.slow, curve: Motion.standard),

                        const SizedBox(height: 16),

                        // ── Headline with gradient "Achieve" ──────────────────
                        Center(
                          child: RichText(
                            textAlign: TextAlign.center,
                            text: TextSpan(
                              style: GoogleFonts.inter(
                                fontSize: headFz * 0.95,
                                height: 1.15,
                                fontWeight: FontWeight.w900,
                                color: isDark ? Colors.white : AppColors.textPrimary,
                              ),
                              children: [
                                const TextSpan(text: 'Learn. Grow.\n'),
                                WidgetSpan(
                                  child: ShaderMask(
                                    shaderCallback: (bounds) => kBrandGradient.createShader(bounds),
                                    child: Text(
                                      'Achieve',
                                      style: GoogleFonts.inter(
                                        fontSize: headFz * 0.95,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                                const TextSpan(text: ' Together.'),
                              ],
                            ),
                          ),
                        )
                            .animate(delay: Motion.stagger * 2)
                            .fadeIn(duration: Motion.slow)
                            .slideY(begin: 0.25, end: 0, duration: Motion.slow, curve: Motion.standard),

                        const SizedBox(height: 12),

                        // ── Sub-headline (One subtitle line) ─────────────────
                        Center(
                          child: Text(
                            'Explore and unlock your potential with expert-led live classes.',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              fontSize: subFz * 0.9,
                              color: isDark ? Colors.white70 : AppColors.textSecondary,
                            ),
                          ),
                        )
                            .animate(delay: Motion.stagger * 4)
                            .fadeIn(duration: Motion.slow),

                        const SizedBox(height: 16),

                        // ── Explore Courses + Watch Demo in a row ────────────
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AppButton(
                              size: ButtonSize.md,
                              onPressed: () => context.go('/catalog'),
                              child: const Text('Explore Courses'),
                            ),
                            const SizedBox(width: 12),
                            AppButton(
                              size: ButtonSize.md,
                              variant: ButtonVariant.secondary,
                              onPressed: () => toast.info('Opening course demo...'),
                              child: const Text('Watch Demo'),
                            ),
                          ],
                        ).animate(delay: Motion.stagger * 6).fadeIn(duration: Motion.slow),

                        const SizedBox(height: 24),

                        // ── 2x2 Stat Grid ───────────────────────────────────
                        _StatGrid()
                            .animate(delay: Motion.stagger * 8)
                            .fadeIn(duration: Motion.slow),

                        const SizedBox(height: 24),

                        // ── Popular Courses Horizontal Row ──────────────────
                        _HorizontalCoursesRow()
                            .animate(delay: Motion.stagger * 10)
                            .fadeIn(duration: Motion.slow),

                        const SizedBox(height: 24),

                        // ── Feature Grid ────────────────────────────────────
                        _FeatureGrid(isMobile: isMobile)
                            .animate(delay: Motion.stagger * 12)
                            .fadeIn(duration: Motion.slow),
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

class _StatGrid extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 2.3,
      children: [
        _statItem(Icons.people_alt_rounded, const Color(0xFF0038FF), '50K+', 'Students', isDark),
        _statItem(Icons.workspace_premium_rounded, const Color(0xFF8B5CF6), '200+', 'Teachers', isDark),
        _statItem(Icons.menu_book_rounded, const Color(0xFFEC4899), '1K+', 'Courses', isDark),
        _statItem(Icons.trending_up_rounded, const Color(0xFF22C55E), '98%', 'Satisfaction', isDark),
      ],
    );
  }

  Widget _statItem(IconData icon, Color color, String value, String label, bool isDark) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withAlpha(25),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value,
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                      color: isDark ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                ),
                Text(
                  label,
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    color: isDark ? Colors.white54 : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HorizontalCoursesRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return FutureBuilder<List<Course>>(
      future: CoursesApi.list(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox();
        final courses = snapshot.data!;
        if (courses.isEmpty) return const SizedBox();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Popular Courses',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 160,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: courses.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (ctx, i) {
                  final c = courses[i];
                  return GestureDetector(
                    onTap: () => context.go('/catalog?search=${Uri.encodeComponent(c.title)}'),
                    child: Container(
                      width: 200,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.surfaceOf(context) : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.borderOf(context)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: c.thumbnailUrl != null
                                ? Image.network(
                                    c.thumbnailUrl!,
                                    height: 80,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                  )
                                : Container(
                                    color: AppColors.primary.withAlpha(20),
                                    height: 80,
                                    width: double.infinity,
                                    child: const Icon(Icons.school_rounded, color: AppColors.primary),
                                  ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            c.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'By ${c.teacher?.name ?? 'Teacher'}',
                            style: GoogleFonts.inter(color: Colors.grey, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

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
