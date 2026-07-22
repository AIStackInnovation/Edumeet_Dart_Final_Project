import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/models.dart';
import '../../services/courses_api.dart';
import '../../theme/app_theme.dart';
import '../../widgets/aurora_background.dart';
import '../../widgets/toast.dart';

/// Attendance logs dashboard — full-page, rootNavigatorKey.
/// Uses a proper Scaffold+AppBar (no shell, no bottom nav, no EduMeet header).
class AttendanceLogsPage extends StatefulWidget {
  const AttendanceLogsPage({super.key});

  @override
  State<AttendanceLogsPage> createState() => _AttendanceLogsPageState();
}

class _AttendanceLogsPageState extends State<AttendanceLogsPage> {
  bool _loadingCourses = true;
  bool _loadingSessions = false;

  List<Course> _courses = [];
  Course? _selectedCourse;
  List<Lecture> _sessions = [];

  @override
  void initState() {
    super.initState();
    _fetchCourses();
  }

  Future<void> _fetchCourses() async {
    try {
      setState(() => _loadingCourses = true);
      final list = await CoursesApi.mineTeaching();
      setState(() {
        _courses = list;
        _loadingCourses = false;
        if (_courses.isNotEmpty) {
          _onCourseSelected(_courses.first);
        }
      });
    } catch (e) {
      setState(() => _loadingCourses = false);
      toast.error('Failed to load courses: $e');
    }
  }

  Future<void> _onCourseSelected(Course course) async {
    setState(() {
      _selectedCourse = course;
      _sessions = [];
      _loadingSessions = true;
    });

    try {
      final detail = await CoursesApi.get(course.id);
      final liveLectures = detail.course.lectures
          .where((l) => l.type == LectureType.live)
          .toList();
      setState(() {
        _sessions = liveLectures;
        _loadingSessions = false;
      });
    } catch (e) {
      setState(() => _loadingSessions = false);
      toast.error('Failed to load interactive sessions: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final filteredSessions = _sessions.where((s) {
      if (s.hasAttendance) return true;
      if (s.scheduledAt == null) return true;
      final cutoff = DateTime.now().subtract(const Duration(hours: 3));
      return s.scheduledAt!.isAfter(cutoff);
    }).toList();

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.darkBackground : AppColors.background,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
        foregroundColor: isDark ? Colors.white : AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 1,
        leading: BackButton(
          onPressed: () => context.pop(),
        ),
        title: _loadingCourses
            ? Text(
                'Attendance',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Attendance',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                  if (_courses.isNotEmpty && _selectedCourse != null) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: _CourseChip(
                        courses: _courses,
                        selected: _selectedCourse!,
                        isDark: isDark,
                        onChanged: _onCourseSelected,
                      ),
                    ),
                  ],
                ],
              ),
        titleSpacing: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: AppColors.borderOf(context),
          ),
        ),
      ),
      body: AuroraBackground(
        child: SafeArea(
          child: _loadingCourses
              ? const Center(child: CircularProgressIndicator())
              : _courses.isEmpty
                  ? _EmptyState(
                      icon: Icons.school_rounded,
                      message: 'You have no teaching courses.',
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // ── Section header ─────────────────────────
                          _SectionLabel(label: 'INTERACTIVE SESSIONS'),
                          const SizedBox(height: 12),

                          if (_loadingSessions)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 40),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          else if (filteredSessions.isEmpty)
                            _EmptyState(
                              icon: Icons.event_busy_rounded,
                              message: 'No interactive sessions for this course yet.',
                            )
                          else
                            ...filteredSessions.map((s) {
                              final dateText = s.scheduledAt != null
                                  ? '${s.scheduledAt!.day}/${s.scheduledAt!.month}/${s.scheduledAt!.year}'
                                  : 'Live class';
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _SessionCard(
                                  lecture: s,
                                  dateText: dateText,
                                  isDark: isDark,
                                  onTap: () => context.push(
                                    '/teach/attendance/detail/${s.id}',
                                    extra: {
                                      'title': s.title,
                                      'date': dateText,
                                    },
                                  ),
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Course selector chip rendered inside the AppBar title row
// ─────────────────────────────────────────────────────────────────────────────
class _CourseChip extends StatelessWidget {
  final List<Course> courses;
  final Course selected;
  final bool isDark;
  final ValueChanged<Course> onChanged;

  const _CourseChip({
    required this.courses,
    required this.selected,
    required this.isDark,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.primary.withAlpha(20),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primary.withAlpha(50)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<Course>(
          value: selected,
          isDense: true,
          icon: const Icon(Icons.keyboard_arrow_down_rounded,
              size: 14, color: AppColors.primary),
          dropdownColor: isDark ? AppColors.darkSurface : Colors.white,
          style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: AppColors.primary),
          selectedItemBuilder: (context) {
            return courses.map((c) {
              return Container(
                constraints: const BoxConstraints(maxWidth: 110),
                child: Text(
                  c.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary),
                ),
              );
            }).toList();
          },
          items: courses.map((c) {
            return DropdownMenuItem<Course>(
              value: c,
              child: Text(c.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(fontSize: 13)),
            );
          }).toList(),
          onChanged: (c) {
            if (c != null) onChanged(c);
          },
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Widgets
// ─────────────────────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w700,
        color: AppColors.primary,
        letterSpacing: 1.2,
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  const _EmptyState({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 36, color: AppColors.secondaryTextOf(context)),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 13, color: AppColors.secondaryTextOf(context)),
          ),
        ],
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  final Lecture lecture;
  final String dateText;
  final bool isDark;
  final VoidCallback onTap;

  const _SessionCard({
    required this.lecture,
    required this.dateText,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isLive = lecture.status == LectureStatus.live;
    final hasAttendance = lecture.hasAttendance;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.borderOf(context)),
          boxShadow: AppShadows.card,
        ),
        child: Row(
          children: [
            // Icon
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.primary.withAlpha(20),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.sensors_rounded,
                  color: AppColors.primary, size: 20),
            ),
            const SizedBox(width: 12),

            // Title + date
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lecture.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                      color: AppColors.primaryTextOf(context),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    dateText,
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: AppColors.secondaryTextOf(context),
                    ),
                  ),
                ],
              ),
            ),

            // Badges
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isLive)
                  _Badge(label: 'LIVE', color: Colors.red),
                if (!isLive && hasAttendance)
                  _Badge(label: 'LOGGED', color: const Color(0xFF10B981)),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded,
                    color: AppColors.secondaryTextOf(context), size: 18),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;
  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 9,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
