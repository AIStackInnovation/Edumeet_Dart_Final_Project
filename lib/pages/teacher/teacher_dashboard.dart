import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/models.dart';
import '../../services/courses_api.dart';
import '../../theme/app_theme.dart';
import '../../theme/motion.dart';
import '../../theme/responsive.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_input.dart';
import '../../widgets/aurora_background.dart';
import '../../widgets/badge.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/navbar.dart';
import '../../services/socket_service.dart';

import '../../widgets/spinner.dart';
import '../../widgets/toast.dart';
import '../../widgets/shared_widgets.dart' hide AppBadge, BadgeTone;

/// Teacher dashboard — premium analytics UI. All logic/API preserved.
class TeacherDashboard extends StatefulWidget {
  const TeacherDashboard({super.key});

  @override
  State<TeacherDashboard> createState() => _TeacherDashboardState();
}

class _TeacherDashboardState extends State<TeacherDashboard> {
  List<Course> _courses = [];
  bool _loading = true;
  bool _creating = false;

  int _totalStudents = 0;
  int _liveToday = 0;
  int _pendingReviews = 0;
  double _revenue = 0.0;
  List<dynamic> _studentsList = [];
  final Map<String, double> _courseRevenue = {};

  @override
  void initState() {
    super.initState();
    _load();
    _listenSocket();
  }

  void _listenSocket() {
    try {
      final s = getSocket();
      s.on('connect', (_) {
        if (mounted) _load();
      });
      s.on('reconnect', (_) {
        if (mounted) _load();
      });
      s.on('course:created', (_) {
        if (mounted) _load();
      });
      s.on('course:updated', (_) {
        if (mounted) _load();
      });
      s.on('course:deleted', (_) {
        if (mounted) _load();
      });
      s.on('submission:created', (_) {
        setState(() {
          _pendingReviews += 1;
        });
      });
      s.on('submission:replaced', (_) {
        // replaced/resubmitted does not affect pending count
      });
      s.on('submission:graded', (_) {
        setState(() {
          if (_pendingReviews > 0) _pendingReviews -= 1;
        });
      });
      s.on('lecture:status:changed', (data) {
        if (data is Map) {
          final courseId = data['courseId']?.toString();
          if (_courses.any((c) => c.id == courseId)) {
            final status = data['status']?.toString();
            if (status == 'LIVE') {
              setState(() {
                _liveToday += 1;
              });
            } else if (status == 'ENDED') {
              setState(() {
                if (_liveToday > 0) _liveToday -= 1;
              });
            }
          }
        }
      });
    } catch (e) {
      debugPrint('[Socket] TeacherDashboard error: $e');
    }
  }

  void _subscribeToCourseSubscriptions() {
    try {
      final s = getSocket();
      for (final c in _courses) {
        s.off('subscription:changed:${c.id}');
        s.on('subscription:changed:${c.id}', _onSubscriptionChanged);
      }
    } catch (e) {
      debugPrint('[Socket] Subscriptions subscribe error: $e');
    }
  }

  void _onSubscriptionChanged(dynamic data) {
    if (!mounted) return;
    if (data is Map) {
      final courseId = data['courseId']?.toString();
      final stats = data['stats'] as Map?;
      final rosterDelta = data['rosterDelta'] as Map?;

      if (stats != null) {
        final newRevThisMonth = (double.tryParse(stats['revenueThisMonth']?.toString() ?? '') ?? 0.0) / 100.0;
        _courseRevenue[courseId ?? ''] = newRevThisMonth;
        
        setState(() {
          _revenue = _courseRevenue.values.fold<double>(0.0, (sum, val) => sum + val);
        });
      }

      if (rosterDelta != null) {
        final type = rosterDelta['type']?.toString();
        final subMap = rosterDelta['subscriber'] as Map?;
        if (subMap != null) {
          final sId = subMap['studentId']?.toString();
          
          setState(() {
            final index = _studentsList.indexWhere((s) => s['userId'] == sId);
            
            if (type == 'added') {
              if (index == -1) {
                _studentsList.add({
                  'userId': sId,
                  'name': subMap['student']?['name'] ?? '',
                  'avatarUrl': subMap['student']?['avatarUrl'] ?? subMap['student']?['avatarColor'],
                  'avatarColor': subMap['student']?['avatarColor'],
                  'courses': [
                    {
                      'courseId': courseId,
                      'title': _courses.firstWhere((c) => c.id == courseId, orElse: () => Course(id: '', teacherId: '', title: '', category: '', level: '', priceCents: 0, isPublished: false)).title,
                      'status': subMap['status'],
                      'expiresAt': subMap['expiresAt']
                    }
                  ]
                });
                _totalStudents += 1;
              } else {
                final coursesList = List<dynamic>.from(_studentsList[index]['courses'] ?? []);
                if (!coursesList.any((c) => c['courseId'] == courseId)) {
                  coursesList.add({
                    'courseId': courseId,
                    'title': _courses.firstWhere((c) => c.id == courseId, orElse: () => Course(id: '', teacherId: '', title: '', category: '', level: '', priceCents: 0, isPublished: false)).title,
                    'status': subMap['status'],
                    'expiresAt': subMap['expiresAt']
                  });
                  _studentsList[index]['courses'] = coursesList;
                }
              }
            } else if (type == 'updated') {
              if (index != -1) {
                final coursesList = List<Map<String, dynamic>>.from(
                  (_studentsList[index]['courses'] as List?)?.map((x) => Map<String, dynamic>.from(x)) ?? []
                );
                final cIdx = coursesList.indexWhere((c) => c['courseId'] == courseId);
                if (cIdx != -1) {
                  coursesList[cIdx]['status'] = subMap['status'];
                  coursesList[cIdx]['expiresAt'] = subMap['expiresAt'];
                } else {
                  coursesList.add({
                    'courseId': courseId,
                    'title': _courses.firstWhere((c) => c.id == courseId, orElse: () => Course(id: '', teacherId: '', title: '', category: '', level: '', priceCents: 0, isPublished: false)).title,
                    'status': subMap['status'],
                    'expiresAt': subMap['expiresAt']
                  });
                }
                _studentsList[index]['courses'] = coursesList;
              }
            } else if (type == 'removed') {
              if (index != -1) {
                final coursesList = List<dynamic>.from(_studentsList[index]['courses'] ?? []);
                coursesList.removeWhere((c) => c['courseId'] == courseId);
                if (coursesList.isEmpty) {
                  _studentsList.removeAt(index);
                  if (_totalStudents > 0) _totalStudents -= 1;
                } else {
                  _studentsList[index]['courses'] = coursesList;
                }
              }
            }
          });
        }
      }
    }
  }

  @override
  void dispose() {
    try {
      final s = getSocket();
      s.off('connect');
      s.off('reconnect');
      s.off('course:created');
      s.off('course:updated');
      s.off('course:deleted');
      s.off('submission:created');
      s.off('submission:replaced');
      s.off('submission:graded');
      s.off('lecture:status:changed');
      for (final c in _courses) {
        s.off('subscription:changed:${c.id}');
      }
    } catch (_) {}
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final courses = await CoursesApi.mineTeaching();
      final overview = await CoursesApi.getTeacherOverview();
      final students = await CoursesApi.getTeacherStudents();
      
      if (!mounted) return;

      _courseRevenue.clear();
      for (final c in courses) {
        _courseRevenue[c.id] = (c.revenueThisMonth ?? 0.0) / 100.0;
      }

      setState(() {
        _courses = courses;
        _totalStudents = int.tryParse(overview['totalStudents']?.toString() ?? '') ?? 0;
        _liveToday = int.tryParse(overview['liveToday']?.toString() ?? '') ?? 0;
        _pendingReviews = int.tryParse(overview['pendingReviews']?.toString() ?? '') ?? 0;
        _revenue = (double.tryParse(overview['revenue']?.toString() ?? '') ?? 0.0) / 100.0;
        _studentsList = students;
        _loading = false;
      });
      _subscribeToCourseSubscriptions();
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showStudentsSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _StudentsBottomSheet(
          initialStudents: _studentsList,
          courses: _courses,
        );
      },
    );
  }

  Future<void> _createCourse() async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const _CreateCourseDialog(),
    );
    if (result == null) return;
    setState(() => _creating = true);
    try {
      final course = await CoursesApi.create(result);
      if (!mounted) return;
      toast.success('Course created');
      await context.push('/teach/courses/${course.id}');
      _load();
    } on Object catch (e) {
      toast.error(e.toString());
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AuroraBackground(
      child: _loading
          ? const Center(child: Spinner(size: 32))
          : SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1040),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Compact Header ─────────────────────────────
                      LayoutBuilder(builder: (ctx, bc) {
                        final pad = responsivePadding(context);
                        final hPad = pad.horizontal / 2;
                        final todayStr = DateFormat('EEEE, MMMM d').format(DateTime.now());
                        return Container(
                          width: double.infinity,
                          height: 72,
                          decoration: BoxDecoration(gradient: kBrandGradient),
                          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 12),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Text(
                                    'Teacher Overview',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                  Text(
                                    todayStr,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                              AppButton(
                                icon: Icons.add,
                                variant: ButtonVariant.secondary,
                                size: ButtonSize.sm,
                                loading: _creating,
                                onPressed: _createCourse,
                                child: const Text('New course'),
                              ),
                            ],
                          ),
                        );
                      }),

                      Padding(
                        padding: responsivePadding(context),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // ── Stat cards block ──────────────────────
                            ResponsiveBuilder(
                              builder: (ctx, size, bc) {
                                final cards = [
                                  _StatCard(
                                    label: 'Total Students',
                                    value: '$_totalStudents',
                                    icon: Icons.groups_rounded,
                                    color: AppColors.primaryNavy,
                                    index: 0,
                                    onTap: _showStudentsSheet,
                                  ),
                                  _StatCard(
                                    label: 'Live Today',
                                    value: '$_liveToday',
                                    icon: Icons.sensors_rounded,
                                    color: AppColors.successOf(context),
                                    index: 1,
                                  ),
                                  _StatCard(
                                    label: 'Pending Reviews',
                                    value: '$_pendingReviews',
                                    icon: Icons.pending_actions_rounded,
                                    color: AppColors.warningOf(context),
                                    index: 2,
                                  ),
                                  _StatCard(
                                    label: 'Revenue',
                                    value: '${_revenue.toInt()}',
                                    isCurrency: true,
                                    icon: Icons.payments_rounded,
                                    color: AppColors.primaryBlue,
                                    index: 3,
                                  ),
                                ];
                                if (size == ScreenSize.mobile) {
                                  return GridView.count(
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    crossAxisCount: 2,
                                    crossAxisSpacing: 10,
                                    mainAxisSpacing: 10,
                                    childAspectRatio: 2.1,
                                    children: cards,
                                  );
                                }
                                return Row(
                                  children: [
                                    Expanded(child: cards[0]),
                                    const SizedBox(width: 10),
                                    Expanded(child: cards[1]),
                                    const SizedBox(width: 10),
                                    Expanded(child: cards[2]),
                                    const SizedBox(width: 10),
                                    Expanded(child: cards[3]),
                                  ],
                                );
                              },
                            ),

                            const SizedBox(height: 24),

                            // ── Quick Actions Row ──────────────────────
                            Text(
                              'Quick Actions',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: isDark ? Colors.white : AppColors.primaryNavy,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: _QuickActionButton(
                                    label: 'New Lecture',
                                    icon: Icons.add_to_photos_rounded,
                                    color: const Color(0xFF6366F1),
                                    onTap: () {
                                      if (_courses.isNotEmpty) {
                                        context.push('/teach/courses/${_courses.first.id}');
                                      } else {
                                        toast.info('Create a course first');
                                      }
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _QuickActionButton(
                                    label: 'Assignment',
                                    icon: Icons.add_task_rounded,
                                    color: const Color(0xFF10B981),
                                    onTap: () {
                                      context.push('/assignments');
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _QuickActionButton(
                                    label: 'Go Live',
                                    icon: Icons.sensors_rounded,
                                    color: const Color(0xFFEF4444),
                                    onTap: () {
                                      if (_courses.isNotEmpty) {
                                        context.push('/teach/courses/${_courses.first.id}');
                                      } else {
                                        toast.info('Create a course first');
                                      }
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _QuickActionButton(
                                    label: 'Plans',
                                    icon: Icons.card_membership_rounded,
                                    color: const Color(0xFFF59E0B),
                                    onTap: () {
                                      context.push('/subscriptions');
                                    },
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 28),

                            // ── Course list ─────────────────────────
                            Builder(
                              builder: (context) {
                                final isDark = Theme.of(context).brightness == Brightness.dark;
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'My Courses',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: isDark ? Colors.white : AppColors.primaryNavy,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    if (_courses.isEmpty)
                                      GlassCard(
                                        padding: const EdgeInsets.symmetric(vertical: 48),
                                        child: const Center(
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.add_circle_outline,
                                                  size: 40,
                                                  color: AppColors.ink300),
                                              SizedBox(height: 12),
                                              Text(
                                                'No courses yet.',
                                                style: TextStyle(
                                                  fontSize: 16,
                                                  color: AppColors.ink500,
                                                ),
                                              ),
                                              Text(
                                                'Create your first one!',
                                                style: TextStyle(
                                                  color: AppColors.ink400,
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      )
                                    else
                                      for (int i = 0; i < _courses.length; i++)
                                        Padding(
                                          padding: const EdgeInsets.only(bottom: 12),
                                          child: _TeacherCourseRow(
                                            course: _courses[i],
                                            onEdit: () async {
                                              await context.push('/teach/courses/${_courses[i].id}');
                                              _load();
                                            },
                                          )
                                              .animate(delay: Motion.stagger * i)
                                              .fadeIn(duration: Motion.base)
                                              .slideY(
                                                begin: 0.08,
                                                end: 0,
                                                duration: Motion.base,
                                                curve: Motion.standard,
                                              ),
                                        ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Stat card
// ─────────────────────────────────────────────────────────────────────────────

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final int index;
  final bool isCurrency;
  final VoidCallback? onTap;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.index,
    this.isCurrency = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final numValue = int.tryParse(value) ?? 0;
    return ResponsiveBuilder(
      builder: (context, size, _) {
        final isMobile = size == ScreenSize.mobile;
        final paddingVal = isMobile ? 8.0 : 18.0;
        final iconBoxSize = isMobile ? 30.0 : 40.0;
        final iconSizeVal = isMobile ? 16.0 : 22.0;
        final valueFontSize = isMobile ? 16.0 : 26.0;
        final labelFontSize = isMobile ? 11.0 : 13.0;
        final spacingVal = isMobile ? 6.0 : 14.0;

        Widget countText = isCurrency
            ? Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '₹',
                    style: TextStyle(
                      fontSize: valueFontSize * 0.8,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                  CountUpText(
                    value: numValue,
                    style: TextStyle(
                      fontSize: valueFontSize,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                    formatter: (val) {
                      final formatter = NumberFormat.currency(
                        locale: 'en_IN',
                        symbol: '',
                        decimalDigits: 0,
                      );
                      return formatter.format(val).trim();
                    },
                  ),
                ],
              )
            : CountUpText(
                value: numValue,
                style: TextStyle(
                  fontSize: valueFontSize,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              );

        Widget cardContent = GlassCard(
          padding: EdgeInsets.all(paddingVal),
          radius: AppRadius.md,
          child: isMobile
              ? Row(
                  children: [
                    Container(
                      width: iconBoxSize,
                      height: iconBoxSize,
                      decoration: BoxDecoration(
                        color: color.withAlpha(30),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(icon, color: color, size: iconSizeVal),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          countText,
                          Text(
                            label,
                            style: TextStyle(
                              color: AppColors.secondaryTextOf(context),
                              fontSize: labelFontSize,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: iconBoxSize,
                      height: iconBoxSize,
                      decoration: BoxDecoration(
                        color: color.withAlpha(30),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, color: color, size: iconSizeVal),
                    ),
                    SizedBox(height: spacingVal),
                    countText,
                    Text(
                      label,
                      style: TextStyle(
                        color: AppColors.secondaryTextOf(context),
                        fontSize: labelFontSize,
                      ),
                    ),
                  ],
                ),
        );

        if (onTap != null) {
          cardContent = GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: cardContent,
          );
        }

        return cardContent;
      },
    )
    .animate(delay: Motion.stagger * index)
    .fadeIn(duration: Motion.slow)
    .slideY(
      begin: 0.15,
      end: 0,
      duration: Motion.slow,
      curve: Motion.standard,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Quick Action Button
// ─────────────────────────────────────────────────────────────────────────────

class _QuickActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        decoration: BoxDecoration(
          color: color.withAlpha(24),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: color.withAlpha(48)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white70 : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Teacher course row
// ─────────────────────────────────────────────────────────────────────────────

class _TeacherCourseRow extends StatefulWidget {
  final Course course;
  final VoidCallback onEdit;

  const _TeacherCourseRow({required this.course, required this.onEdit});

  @override
  State<_TeacherCourseRow> createState() => _TeacherCourseRowState();
}

class _TeacherCourseRowState extends State<_TeacherCourseRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.course;
    final isLive = c.lectures.any((l) => l.status == LectureStatus.live);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: PressableScale(
        onTap: widget.onEdit,
        child: AnimatedContainer(
          duration: Motion.base,
          curve: Motion.standard,
          transform: _hover
              ? Matrix4.translationValues(0, -2, 0)
              : Matrix4.identity(),
          child: GlassCard(
            padding: const EdgeInsets.all(12),
            radius: AppRadius.lg,
            boxShadow: _hover ? AppShadows.cardHover : AppShadows.card,
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: const CourseThumbPlaceholder(
                    height: 56,
                    width: 56,
                    icon: Icons.school_rounded,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              c.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: isDark ? Colors.white : AppColors.primaryNavy,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (isLive)
                            const AppBadge(
                              'LIVE',
                              tone: BadgeTone.danger,
                            )
                          else
                            AppBadge(
                              c.isPublished ? 'Published' : 'Draft',
                              tone: c.isPublished
                                  ? BadgeTone.success
                                  : BadgeTone.neutral,
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${c.count?.enrollments ?? c.students.length} students · ${c.count?.lectures ?? c.lectures.length} lectures',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.secondaryTextOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right_rounded,
                  color: isDark ? Colors.white54 : AppColors.ink400,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Create course dialog
// ─────────────────────────────────────────────────────────────────────────────

class _CreateCourseDialog extends StatefulWidget {
  const _CreateCourseDialog();

  @override
  State<_CreateCourseDialog> createState() => _CreateCourseDialogState();
}

class _CreateCourseDialogState extends State<_CreateCourseDialog> {
  final _title = TextEditingController();
  final _category = TextEditingController();
  String _level = 'Beginner';

  @override
  void dispose() {
    _title.dispose();
    _category.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = MediaQuery.sizeOf(context).width < 600;

    final dialogBody = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppInput(
          label: 'Title',
          controller: _title,
          hint: 'e.g. Flutter Masterclass',
        ),
        const SizedBox(height: 14),
        AppInput(
          label: 'Category',
          controller: _category,
          hint: 'e.g. Programming',
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: DropdownButton<String>(
            value: _level,
            underline: const SizedBox(),
            style: TextStyle(
              color: isDark ? Colors.white : AppColors.primaryNavy,
              fontSize: 14,
            ),
            items: const [
              DropdownMenuItem(
                  value: 'Beginner', child: Text('Beginner')),
              DropdownMenuItem(
                  value: 'Intermediate',
                  child: Text('Intermediate')),
              DropdownMenuItem(
                  value: 'Advanced', child: Text('Advanced')),
            ],
            onChanged: (v) =>
                setState(() => _level = v ?? 'Beginner'),
          ),
        ),
      ],
    );

    final actionsList = [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      AppButton(
        size: ButtonSize.sm,
        onPressed: () {
          if (_title.text.trim().isEmpty) {
            toast.error('Enter a title');
            return;
          }
          Navigator.pop(context, {
            'title': _title.text.trim(),
            'category': _category.text.trim().isEmpty
                ? 'General'
                : _category.text.trim(),
            'level': _level,
          });
        },
        child: const Text('Create'),
      ),
    ];

    return AlertDialog(
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl)),
      backgroundColor: AppColors.surfaceOf(context),
      title: Text(
        'Create a course',
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: isDark ? Colors.white : AppColors.primaryNavy,
        ),
      ),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: dialogBody,
        ),
      ),
      actions: actionsList,
    ).animate().scale(
          begin: const Offset(0.9, 0.9),
          end: const Offset(1.0, 1.0),
          duration: Motion.base,
          curve: Motion.emphasized,
        );
  }
}

class _StudentsBottomSheet extends StatefulWidget {
  final List<dynamic> initialStudents;
  final List<Course> courses;

  const _StudentsBottomSheet({
    required this.initialStudents,
    required this.courses,
  });

  @override
  State<_StudentsBottomSheet> createState() => _StudentsBottomSheetState();
}

class _StudentsBottomSheetState extends State<_StudentsBottomSheet> {
  final _searchController = TextEditingController();
  String _query = '';
  final Set<String> _expandedStudents = {};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    final filteredStudents = widget.initialStudents.where((s) {
      final name = (s['name'] ?? '').toString().toLowerCase();
      return name.contains(_query.toLowerCase());
    }).toList();

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF111827) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 8),
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.white24 : Colors.black12,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Students (${filteredStudents.length})',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: isDark ? Colors.white : AppColors.textPrimary,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: TextField(
              controller: _searchController,
              onChanged: (val) {
                setState(() {
                  _query = val;
                });
              },
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Search by student name...',
                prefixIcon: const Icon(Icons.search_rounded, size: 18),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ),
          
          Expanded(
            child: filteredStudents.isEmpty
                ? Center(
                    child: Text(
                      'No students yet',
                      style: GoogleFonts.inter(
                        color: AppColors.secondaryTextOf(context),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: filteredStudents.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final s = filteredStudents[index];
                      final sId = s['userId']?.toString() ?? '';
                      final isExpanded = _expandedStudents.contains(sId);
                      final avatarCol = Color(int.parse(s['avatarColor']?.toString().replaceFirst('#', '0xFF') ?? '0xFF6366F1'));
                      final coursesList = s['courses'] as List? ?? [];

                      return Card(
                        margin: EdgeInsets.zero,
                        color: isDark ? const Color(0xFF1F2937) : const Color(0xFFF9FAFB),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: InkWell(
                          onTap: () {
                            setState(() {
                              if (isExpanded) {
                                _expandedStudents.remove(sId);
                              } else {
                                _expandedStudents.add(sId);
                              }
                            });
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 20,
                                      backgroundColor: avatarCol.withAlpha(30),
                                      child: Text(
                                        (s['name'] ?? '?')[0].toString().toUpperCase(),
                                        style: TextStyle(color: avatarCol, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            s['name'] ?? '',
                                            style: GoogleFonts.inter(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14,
                                              color: isDark ? Colors.white : AppColors.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 4,
                                            children: coursesList.map((c) {
                                              final title = c['title']?.toString() ?? '';
                                              final status = c['status']?.toString() ?? 'active';
                                              final expiresAt = c['expiresAt'] != null ? DateTime.tryParse(c['expiresAt'].toString()) : null;
                                              
                                              Color chipColor = Colors.green;
                                              if (status == 'expired') {
                                                chipColor = Colors.redAccent;
                                              } else if (expiresAt != null) {
                                                final days = expiresAt.difference(DateTime.now()).inDays;
                                                if (days <= 7) {
                                                  chipColor = Colors.orangeAccent;
                                                }
                                              }
                                              
                                              return Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: chipColor.withAlpha(24),
                                                  borderRadius: BorderRadius.circular(4),
                                                  border: Border.all(color: chipColor.withAlpha(60)),
                                                ),
                                                child: Text(
                                                  title,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: GoogleFonts.inter(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w600,
                                                    color: chipColor,
                                                  ),
                                                ),
                                              );
                                            }).toList(),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      isExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                                      color: AppColors.secondaryTextOf(context),
                                    ),
                                  ],
                                ),
                                if (isExpanded) ...[
                                  const Divider(height: 16),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: coursesList.map((c) {
                                      final title = c['title']?.toString() ?? '';
                                      final expiresAt = c['expiresAt'] != null ? DateTime.tryParse(c['expiresAt'].toString())?.toLocal() : null;
                                      final expStr = expiresAt != null
                                          ? '${expiresAt.day}/${expiresAt.month}/${expiresAt.year}'
                                          : 'Lifetime';
                                      
                                      return Padding(
                                        padding: const EdgeInsets.only(bottom: 6),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                title,
                                                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500),
                                              ),
                                            ),
                                            Text(
                                              'Expiry: $expStr',
                                              style: GoogleFonts.inter(
                                                fontSize: 11,
                                                color: AppColors.secondaryTextOf(context),
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
