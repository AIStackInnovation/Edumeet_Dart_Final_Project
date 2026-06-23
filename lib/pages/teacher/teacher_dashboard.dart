import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../services/courses_api.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_input.dart';
import '../../widgets/badge.dart';
import '../../widgets/navbar.dart';
import '../../widgets/spinner.dart';
import '../../widgets/toast.dart';

/// Teacher dashboard — ported from pages/teacher/TeacherDashboard.tsx.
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
    return AppScaffold(
      body: _loading
          ? const Center(child: Spinner(size: 32))
          : SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text('Teacher Dashboard',
                                      style: TextStyle(
                                          fontSize: 28,
                                          fontWeight: FontWeight.w800)),
                                  Text('Manage your courses and students.',
                                      style: TextStyle(
                                          color: AppColors.ink500)),
                                ],
                              ),
                            ),
                            AppButton(
                              icon: Icons.add,
                              loading: _creating,
                              onPressed: _createCourse,
                              child: const Text('New course'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            _StatCard(
                                label: 'Courses',
                                value: '${_courses.length}',
                                icon: Icons.menu_book_rounded),
                            const SizedBox(width: 12),
                            _StatCard(
                                label: 'Students',
                                value: '$_totalStudents',
                                icon: Icons.groups_rounded),
                            const SizedBox(width: 12),
                            _StatCard(
                                label: 'Lectures',
                                value: '$_totalLectures',
                                icon: Icons.play_lesson_rounded),
                          ],
                        ),
                        const SizedBox(height: 28),
                        const Text('Your courses',
                            style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700)),
                        const SizedBox(height: 12),
                        if (_courses.isEmpty)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                                vertical: 48),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.lg),
                              border:
                                  Border.all(color: AppColors.line),
                            ),
                            child: const Center(
                              child: Text(
                                  'No courses yet. Create your first one!',
                                  style: TextStyle(
                                      color: AppColors.ink500)),
                            ),
                          )
                        else
                          for (final c in _courses)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _TeacherCourseRow(
                                course: c,
                                onEdit: () async {
                                  await context.push('/teach/courses/${c.id}');
                                  _load();
                                },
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

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  const _StatCard(
      {required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.line),
          boxShadow: AppShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                gradient: kBrandGradient,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: Colors.white, size: 20),
            ),
            const SizedBox(height: 12),
            Text(value,
                style: const TextStyle(
                    fontSize: 24, fontWeight: FontWeight.w800)),
            Text(label,
                style: const TextStyle(color: AppColors.ink500)),
          ],
        ),
      ),
    );
  }
}

class _TeacherCourseRow extends StatelessWidget {
  final Course course;
  final VoidCallback onEdit;
  const _TeacherCourseRow({required this.course, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final c = course;
    return InkWell(
      onTap: onEdit,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.line),
          boxShadow: AppShadows.card,
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                gradient: kBrandGradient,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Text(
                c.title.isEmpty ? '?' : c.title[0].toUpperCase(),
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800),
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
                        child: Text(c.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700)),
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
                    '${c.count?.lectures ?? c.lectures.length} lectures \u00b7 ${c.count?.enrollments ?? c.students.length} students',
                    style: const TextStyle(
                        fontSize: 13, color: AppColors.ink500),
                  ),
                ],
              ),
            ),
            const Icon(Icons.edit_outlined, color: AppColors.ink400),
          ],
        ),
      ),
    );
  }
}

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
    return AlertDialog(
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Create a course'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppInput(label: 'Title', controller: _title),
            const SizedBox(height: 12),
            AppInput(
                label: 'Category',
                controller: _category,
                hint: 'e.g. Programming'),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: DropdownButton<String>(
                value: _level,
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
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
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
      ],
    );
  }
}
