import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';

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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final courses = await CoursesApi.mineTeaching();
      if (!mounted) return;
      setState(() {
        _courses = courses;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  int get _totalStudents => _courses.fold<int>(
      0, (sum, c) => sum + (c.count?.enrollments ?? c.students.length));
  int get _totalLectures => _courses.fold<int>(
      0, (sum, c) => sum + (c.count?.lectures ?? c.lectures.length));

  List<Lecture> get _allLectures {
    final list = <Lecture>[];
    for (final c in _courses) {
      list.addAll(c.lectures);
    }
    return list;
  }

  Future<void> _createCourse() async {
    final isMobile = MediaQuery.sizeOf(context).width < 600;
    final result = isMobile
        ? await showModalBottomSheet<Map<String, dynamic>>(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => const _CreateCourseDialog(),
          )
        : await showDialog<Map<String, dynamic>>(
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
    return AppScaffold(
      body: AuroraBackground(
        child: _loading
            ? const Center(child: Spinner(size: 32))
            : SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1040),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Gradient header ─────────────────────────────
                      LayoutBuilder(builder: (ctx, bc) {
                        final pad = responsivePadding(context);
                        final hPad = pad.horizontal / 2;
                        return Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                              gradient: kBrandGradient),
                          padding: EdgeInsets.fromLTRB(
                              hPad, 24, hPad, 24),
                          child: Row(
                            children: [
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Teacher Dashboard',
                                      style: TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                    SizedBox(height: 4),
                                    Text(
                                      'Manage your courses and students.',
                                      style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              AppButton(
                                icon: Icons.add,
                                variant: ButtonVariant.secondary,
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
                            // ── Stat cards row ──────────────────────
                            ResponsiveBuilder(
                              builder: (ctx, size, bc) {
                                final cards = [
                                  _StatCard(
                                    label: 'Courses',
                                    value: '${_courses.length}',
                                    icon: Icons.menu_book_rounded,
                                    color: AppColors.primaryNavy,
                                    index: 0,
                                  ),
                                  _StatCard(
                                    label: 'Students',
                                    value: '$_totalStudents',
                                    icon: Icons.groups_rounded,
                                    color: AppColors.primaryBlue,
                                    index: 1,
                                  ),
                                  _StatCard(
                                    label: 'Lectures',
                                    value: '$_totalLectures',
                                    icon: Icons.play_lesson_rounded,
                                    color: AppColors.green500,
                                    index: 2,
                                  ),
                                ];
                                if (size == ScreenSize.mobile) {
                                  return Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      cards[0],
                                      const SizedBox(height: 10),
                                      cards[1],
                                      const SizedBox(height: 10),
                                      cards[2],
                                    ],
                                  );
                                }
                                return Row(
                                  children: [
                                    Expanded(child: cards[0]),
                                    const SizedBox(width: 10),
                                    Expanded(child: cards[1]),
                                    const SizedBox(width: 10),
                                    Expanded(child: cards[2]),
                                  ],
                                );
                              },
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
                                      'Your Courses',
                                      style: TextStyle(
                                        fontSize: 18,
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

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.index,
  });

  @override
  Widget build(BuildContext context) {
    final numValue = int.tryParse(value) ?? 0;
    return ResponsiveBuilder(
      builder: (context, size, _) {
        final isMobile = size == ScreenSize.mobile;
        final paddingVal = isMobile ? 14.0 : 18.0;
        final iconBoxSize = isMobile ? 38.0 : 40.0;
        final iconSizeVal = isMobile ? 20.0 : 22.0;
        final valueFontSize = isMobile ? 20.0 : 26.0;
        final labelFontSize = isMobile ? 12.0 : 13.0;
        final spacingVal = isMobile ? 8.0 : 14.0;

        return GlassCard(
          padding: EdgeInsets.all(paddingVal),
          radius: AppRadius.lg,
          child: isMobile
              ? Row(
                  children: [
                    Container(
                      width: iconBoxSize,
                      height: iconBoxSize,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(icon, color: color, size: iconSizeVal),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CountUpText(
                            value: numValue,
                            style: TextStyle(
                              fontSize: valueFontSize,
                              fontWeight: FontWeight.w800,
                              color: color,
                            ),
                          ),
                          Text(
                            label,
                            style: TextStyle(
                              color: AppColors.ink500,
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
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, color: color, size: iconSizeVal),
                    ),
                    SizedBox(height: spacingVal),
                    // Count-up animation using CountUpText from motion.dart
                    CountUpText(
                      value: numValue,
                      style: TextStyle(
                        fontSize: valueFontSize,
                        fontWeight: FontWeight.w800,
                        color: color,
                      ),
                    ),
                    Text(
                      label,
                      style: TextStyle(
                        color: AppColors.ink500,
                        fontSize: labelFontSize,
                      ),
                    ),
                  ],
                ),
        );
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
            padding: const EdgeInsets.all(16),
            radius: AppRadius.lg,
            boxShadow: _hover ? AppShadows.cardHover : AppShadows.card,
            child: Row(
              children: [
                SizedBox(
                  width: 52,
                  height: 52,
                  child: const CourseThumbPlaceholder(
                    height: 52,
                    width: 52,
                    icon: Icons.school_rounded,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Builder(
                              builder: (context) {
                                final isDark = Theme.of(context).brightness == Brightness.dark;
                                return Text(
                                  c.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: isDark ? Colors.white : AppColors.primaryNavy,
                                  ),
                                );
                              }
                            ),
                          ),
                          const SizedBox(width: 8),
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
                        '${c.count?.lectures ?? c.lectures.length} lectures · ${c.count?.enrollments ?? c.students.length} students',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.ink500,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.edit_outlined,
                  color: _hover ? AppColors.primaryBlue : AppColors.ink400,
                  size: 20,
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

    if (isMobile) {
      return Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl2)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkBorder : AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              'Create a course',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : AppColors.primaryNavy,
              ),
            ),
            const SizedBox(height: 16),
            Flexible(
              child: SingleChildScrollView(
                child: dialogBody,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: actionsList,
            ),
          ],
        ),
      );
    }

    return AlertDialog(
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl)),
      backgroundColor: isDark ? const Color(0xFF1E243A) : AppColors.surface,
      title: Text(
        'Create a course',
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: isDark ? Colors.white : AppColors.primaryNavy,
        ),
      ),
      content: SizedBox(
        width: 380,
        child: dialogBody,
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
