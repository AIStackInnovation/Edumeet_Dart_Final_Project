import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/auth_provider.dart';
import '../services/courses_api.dart';
import '../theme/app_theme.dart';
import '../theme/motion.dart';
import '../theme/responsive.dart';
import '../widgets/app_button.dart';
import '../widgets/aurora_background.dart';
import '../widgets/badge.dart';
import '../widgets/glass_card.dart';
import '../widgets/hero_illustration.dart';
import '../widgets/navbar.dart';
import '../widgets/analytics_charts.dart';
import '../widgets/particle_background.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with SingleTickerProviderStateMixin {
  bool _loading = true;
  List<Enrollment> _enrollments = [];
  Lecture? _upcomingLive;
  Course? _upcomingLiveCourse;
  double _avgProgress = 0.0;
  late final AnimationController _ringCtrl;

  @override
  void initState() {
    super.initState();
    _ringCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _fetchDashboardData();
  }

  @override
  void dispose() {
    _ringCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchDashboardData() async {
    try {
      final enrollments = await EnrollmentsApi.library();
      if (!mounted) return;

      double totalProgress = 0;
      for (final e in enrollments) {
        totalProgress += e.progressPct;
      }
      final avg = enrollments.isEmpty ? 0.0 : totalProgress / enrollments.length;

      // Find the next scheduled or currently live interactive lecture
      Lecture? nextLive;
      Course? nextLiveCourse;
      final now = DateTime.now();

      for (final e in enrollments) {
        for (final l in e.course.lectures) {
          if (l.type == LectureType.live || l.type == LectureType.stream) {
            if (l.status == LectureStatus.live) {
              nextLive = l;
              nextLiveCourse = e.course;
              break;
            } else if (l.status == LectureStatus.scheduled &&
                l.scheduledAt != null &&
                l.scheduledAt!.isAfter(now)) {
              if (nextLive == null ||
                  nextLive.scheduledAt == null ||
                  l.scheduledAt!.isBefore(nextLive.scheduledAt!)) {
                nextLive = l;
                nextLiveCourse = e.course;
              }
            }
          }
        }
      }

      setState(() {
        _enrollments = enrollments;
        _avgProgress = avg;
        _upcomingLive = nextLive;
        _upcomingLiveCourse = nextLiveCourse;
        _loading = false;
      });

      _ringCtrl.forward(from: 0.0);
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pad = responsivePadding(context);

    if (user == null) {
      // Return a loader while auth resolves (it'll redirect if guest)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return AppScaffold(
      body: AuroraBackground(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: pad.horizontal / 2,
                      vertical: pad.vertical + 40,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: kContentMaxWidth),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // ── HERO SECTION ─────────────────────────────────
                            ResponsiveBuilder(
                              builder: (context, size, _) {
                                final isWide = size.index >= ScreenSize.desktop.index;
                                return Row(
                                  children: [
                                    Expanded(
                                      flex: 3,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const AppBadge(
                                            'Empowering Edu & Digital 🎓',
                                            tone: BadgeTone.info,
                                            icon: Icons.auto_awesome,
                                          ),
                                          const SizedBox(height: 16),
                                          // "Learn. Grow." in dark, "Achieve" in gradient
                                          RichText(
                                            text: TextSpan(
                                              style: TextStyle(
                                                fontSize: 42,
                                                fontWeight: FontWeight.w800,
                                                height: 1.15,
                                                color: isDark ? Colors.white : AppColors.primaryNavy,
                                              ),
                                              children: [
                                                const TextSpan(text: 'Learn. Grow.\n'),
                                                WidgetSpan(
                                                  child: ShaderMask(
                                                    shaderCallback: (bounds) => kBrandGradient.createShader(bounds),
                                                    child: const Text(
                                                      'Achieve',
                                                      style: TextStyle(
                                                        fontSize: 42,
                                                        fontWeight: FontWeight.w800,
                                                        color: Colors.white,
                                                        height: 1.15,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                TextSpan(
                                                  text: ' Together.',
                                                  style: TextStyle(
                                                    fontSize: 42,
                                                    fontWeight: FontWeight.w800,
                                                    color: isDark ? Colors.white : AppColors.primaryNavy,
                                                    height: 1.15,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          Text(
                                            'Join live interactive classes, explore\nand unlock your potential with\nexpert-led learning.',
                                            style: TextStyle(
                                              fontSize: 15,
                                              height: 1.6,
                                              color: isDark ? Colors.white70 : AppColors.ink700,
                                            ),
                                          ),
                                          const SizedBox(height: 24),
                                          Row(
                                            children: [
                                              AppButton(
                                                onPressed: () => context.go('/catalog'),
                                                variant: ButtonVariant.primary,
                                                child: const Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Text('Explore Courses'),
                                                    SizedBox(width: 6),
                                                    Icon(Icons.arrow_outward_rounded, size: 16),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              AppButton(
                                                onPressed: () {},
                                                variant: ButtonVariant.secondary,
                                                child: const Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Icon(Icons.play_circle_outline_rounded, size: 18),
                                                    SizedBox(width: 6),
                                                    Text('Watch Demo'),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (isWide) ...[
                                      const SizedBox(width: 48),
                                      const Expanded(
                                        flex: 2,
                                        child: HeroIllustration(),
                                      ),
                                    ],
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 48),

                            // ── STATISTICS ROW ───────────────────────────────
                            _buildStatsRow(isDark),
                            const SizedBox(height: 32),

                            // ── PROGRESS & UPCOMING LIVE ─────────────────────
                            ResponsiveBuilder(
                              builder: (context, size, _) {
                                final cols = size.index >= ScreenSize.desktop.index ? 2 : 1;
                                return GridView(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: cols,
                                    crossAxisSpacing: 24,
                                    mainAxisSpacing: 24,
                                    childAspectRatio: cols == 2 ? 1.75 : 1.35,
                                  ),
                                  children: [
                                    _buildProgressCard(isDark),
                                    _buildLiveClassCard(isDark),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 32),
                            const Text(
                              'Analytics & Insights',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 16),
                            ResponsiveBuilder(
                              builder: (context, size, _) {
                                final cols = size.index >= ScreenSize.desktop.index ? 2 : 1;
                                return GridView(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: cols,
                                    crossAxisSpacing: 24,
                                    mainAxisSpacing: 24,
                                    childAspectRatio: cols == 2 ? 1.9 : 1.35,
                                  ),
                                  children: [
                                    GlassCard(
                                      padding: const EdgeInsets.all(20),
                                      child: const StudyHoursBarChart(hours: [3.5, 4.2, 2.8, 5.0, 6.1, 1.5, 2.0]),
                                    ),
                                    GlassCard(
                                      padding: const EdgeInsets.all(20),
                                      child: const ProgressLineChart(dataPoints: [20, 35, 45, 60, 75, 90]),
                                    ),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 32),
                            const Text(
                              'Campus Notice Board',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 16),
                            GlassCard(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildNoticeItem(
                                    'Exam Schedule Published',
                                    'The final exam schedule for Term 1 has been uploaded. Check the portal calendar.',
                                    '2 hours ago',
                                    Icons.event_note_rounded,
                                    isDark,
                                  ),
                                  const Divider(height: 24),
                                  _buildNoticeItem(
                                    'Lab Submissions Due',
                                    'Chemistry lab workbook uploads must be completed on the assignment board by Friday.',
                                    '1 day ago',
                                    Icons.science_rounded,
                                    isDark,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 40),

                            // ── CONTINUE LEARNING ────────────────────────────
                            if (_enrollments.isNotEmpty) ...[
                              const Text(
                                'Continue Learning',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(height: 16),
                              ResponsiveBuilder(
                                builder: (context, size, _) {
                                  final cols = size.index >= ScreenSize.desktop.index
                                      ? 3
                                      : (size.index >= ScreenSize.tablet.index ? 2 : 1);
                                  return GridView.builder(
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: cols,
                                      crossAxisSpacing: 20,
                                      mainAxisSpacing: 20,
                                      childAspectRatio: 1.45,
                                    ),
                                    itemCount: _enrollments.take(3).length,
                                    itemBuilder: (context, index) {
                                      final e = _enrollments[index];
                                      return _buildEnrolledCourseCard(e, isDark);
                                    },
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
        ),
    );
  }

  Widget _buildStatsRow(bool isDark) {
    final stats = [
      (icon: Icons.people_rounded,     value: '50K+',  label: 'Students',        color: AppColors.primaryBlue),
      (icon: Icons.school_rounded,      value: '200+',  label: 'Expert Teachers', color: const Color(0xFFF59E0B)),
      (icon: Icons.library_books_rounded,value: '1K+',  label: 'Courses',         color: const Color(0xFF8B5CF6)),
      (icon: Icons.thumb_up_alt_rounded, value: '98%',  label: 'Satisfaction',    color: const Color(0xFF10B981)),
    ];

    return ResponsiveBuilder(
      builder: (context, size, _) {
        final isMobile = size == ScreenSize.mobile;
        
        if (isMobile) {
          // 2x2 Grid for Mobile to prevent overflow
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: _buildSingleStatCard(stats[0], isDark)),
                  const SizedBox(width: 10),
                  Expanded(child: _buildSingleStatCard(stats[1], isDark)),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _buildSingleStatCard(stats[2], isDark)),
                  const SizedBox(width: 10),
                  Expanded(child: _buildSingleStatCard(stats[3], isDark)),
                ],
              ),
            ],
          );
        }

        // Horizontal Row for Desktop/Tablet
        return Row(
          children: stats
              .map((s) => Expanded(child: _buildSingleStatCard(s, isDark)))
              .expand((w) => [w, const SizedBox(width: 12)])
              .toList()
            ..removeLast(),
        );
      },
    );
  }

  Widget _buildSingleStatCard(
      ({IconData icon, String value, String label, Color color}) s, bool isDark) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: s.color.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(s.icon, color: s.color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  s.value,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : AppColors.primaryNavy,
                  ),
                ),
                Text(
                  s.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: isDark ? Colors.white60 : AppColors.ink500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressCard(bool isDark) {
    return GlassCard(
      padding: const EdgeInsets.all(24),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const AppBadge('ACADEMIC STATUS', tone: BadgeTone.brand),
                const SizedBox(height: 12),
                Text(
                  'Your Progress',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : AppColors.primaryNavy,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Track your course completion rate and assignments. Keep up the high standard!',
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? Colors.white70 : AppColors.ink500,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 24),
          AnimatedBuilder(
            animation: _ringCtrl,
            builder: (context, _) {
              return SizedBox(
                width: 110,
                height: 110,
                child: CustomPaint(
                  painter: _ProgressRingPainter(
                    progress: _avgProgress / 100.0 * _ringCtrl.value,
                    isDark: isDark,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLiveClassCard(bool isDark) {
    final hasLive = _upcomingLive != null;

    return GlassCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              AppBadge(
                hasLive ? 'UPCOMING SESSION' : 'NO SESSIONS SCHEDULED',
                tone: hasLive ? BadgeTone.warning : BadgeTone.neutral,
              ),
              if (hasLive && _upcomingLive!.status == LectureStatus.live) ...[
                const SizedBox(width: 8),
                const Icon(
                  Icons.circle,
                  color: AppColors.red500,
                  size: 8,
                ).animate(onPlay: (c) => c.repeat())
                 .fadeIn(duration: const Duration(milliseconds: 500))
                 .fadeOut(duration: const Duration(milliseconds: 500)),
                const SizedBox(width: 4),
                const Text(
                  'LIVE NOW',
                  style: TextStyle(
                    color: AppColors.red500,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Text(
            hasLive ? _upcomingLive!.title : 'All Caught Up!',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : AppColors.primaryNavy,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            hasLive
                ? 'Course: ${_upcomingLiveCourse?.title ?? "General"}'
                : 'No upcoming interactive classrooms or live streams detected. Explore catalogs for new lectures.',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              color: isDark ? Colors.white70 : AppColors.ink500,
              height: 1.4,
            ),
          ),
          const Spacer(),
          if (hasLive)
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    onPressed: () {
                      if (_upcomingLive!.status == LectureStatus.live) {
                        context.go('/live/${_upcomingLive!.id}');
                      } else {
                        context.go('/catalog/${_upcomingLive!.courseId}');
                      }
                    },
                    variant: ButtonVariant.primary,
                    fullWidth: true,
                    child: Text(_upcomingLive!.status == LectureStatus.live ? 'Join Class' : 'View Details'),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    onPressed: () => context.go('/catalog'),
                    variant: ButtonVariant.secondary,
                    fullWidth: true,
                    child: const Text('Browse Catalog'),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildEnrolledCourseCard(Enrollment e, bool isDark) {
    return InkWell(
      onTap: () => context.go('/catalog/${e.courseId}'),
      borderRadius: BorderRadius.circular(16),
      child: GlassCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            // Dark gradient play container (mockup image 2 left part)
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF0F172A),
                    Color(0xFF1E293B),
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF6366F1).withOpacity(0.2),
                    blurRadius: 8,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: Center(
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [Color(0xFF0038FF), Color(0xFF8B5CF6)],
                    ),
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            // Right info & progress bar
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    e.course.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      color: isDark ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: e.progressPct / 100.0,
                      minHeight: 6,
                      backgroundColor: isDark ? Colors.white.withOpacity(0.08) : const Color(0xFFE2E8F0),
                      valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF0038FF)),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${e.course.category} • ${e.progressPct.toStringAsFixed(0)}% Done',
                    style: GoogleFonts.poppins(
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                      color: isDark ? const Color(0xFF64748B) : AppColors.ink500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoticeItem(String title, String desc, String time, IconData icon, bool isDark) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFF6366F1).withOpacity(0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: const Color(0xFF6366F1), size: 18),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 4),
              Text(
                desc,
                style: TextStyle(fontSize: 12.5, color: isDark ? Colors.white70 : AppColors.ink600),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          time,
          style: TextStyle(fontSize: 10.5, color: isDark ? Colors.white30 : AppColors.ink400),
        ),
      ],
    );
  }
}

class _ProgressRingPainter extends CustomPainter {
  final double progress;
  final bool isDark;

  _ProgressRingPainter({required this.progress, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 10.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    final bgPaint = Paint()
      ..color = isDark ? Colors.white.withValues(alpha: 0.08) : AppColors.ink100
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final activePaint = Paint()
      ..shader = kBrandGradient.createShader(Rect.fromCircle(center: center, radius: radius))
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawCircle(center, radius, bgPaint);

    final angle = 2 * math.pi * progress;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      angle,
      false,
      activePaint,
    );

    // Text in the center
    final textPainter = TextPainter(
      text: TextSpan(
        text: '${(progress * 100).toStringAsFixed(0)}%',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: isDark ? Colors.white : AppColors.primaryNavy,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      center - Offset(textPainter.width / 2, textPainter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant _ProgressRingPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.isDark != isDark;
}
