import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../services/courses_api.dart';
import '../../theme/app_theme.dart';
import '../../widgets/aurora_background.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/navbar.dart';
import '../../widgets/particle_background.dart';
import '../../widgets/toast.dart';

/// Segregated attendance session logger dashboard for Teachers.
/// Lists interactive session chips that push to a detailed attendance overview page.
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
      setState(() {
        _loadingCourses = true;
      });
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
      // Filter interactive lectures (LIVE)
      final liveLectures = detail.course.lectures.where((l) => l.type == LectureType.live).toList();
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
    final isMobile = MediaQuery.sizeOf(context).width < 900;

    // Filter sessions to hide old/legacy ones without attendance data (except upcoming/ongoing)
    final filteredSessions = _sessions.where((s) {
      if (s.hasAttendance) return true;
      if (s.scheduledAt == null) return true; // Ad-hoc / live ongoing
      final cutoff = DateTime.now().subtract(const Duration(hours: 3));
      return s.scheduledAt!.isAfter(cutoff); // Scheduled within the last 3 hours or in the future
    }).toList();

    return AppScaffold(
      body: AuroraBackground(
        child: ParticleBackground(
          child: Align(
            alignment: Alignment.topCenter,
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 12 : 24,
                vertical: isMobile ? 16 : 24,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: GlassCard(
                  padding: EdgeInsets.all(isMobile ? 16 : 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header Row
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF6366F1).withOpacity(0.15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.co_present_rounded, color: Color(0xFF6366F1)),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Attendance Autopilot Logs',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 18,
                                    color: isDark ? Colors.white : AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  'Select an interactive session below to view attendance worksheets.',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    color: isDark ? const Color(0xFF94A3B8) : AppColors.ink500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Dropdown: Select Course
                      Text(
                        'COURSE WORKSPACE',
                        style: GoogleFonts.poppins(
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF6366F1),
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (_loadingCourses)
                        const LinearProgressIndicator()
                      else if (_courses.isEmpty)
                        Text(
                          'You have no teaching courses.',
                          style: GoogleFonts.poppins(fontSize: 13, color: isDark ? Colors.white60 : AppColors.ink500),
                        )
                      else
                        DropdownButtonHideUnderline(
                          child: DropdownButton<Course>(
                            value: _selectedCourse,
                            isExpanded: true,
                            icon: const Icon(Icons.keyboard_arrow_down_rounded),
                            dropdownColor: isDark ? const Color(0xFF161B2E) : Colors.white,
                            items: _courses.map((Course c) {
                              return DropdownMenuItem<Course>(
                                value: c,
                                child: Text(
                                  c.title,
                                  style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              );
                            }).toList(),
                            onChanged: (newValue) {
                              if (newValue != null) {
                                _onCourseSelected(newValue);
                              }
                            },
                          ),
                        ),
                      const SizedBox(height: 20),
                      const Divider(),
                      const SizedBox(height: 14),

                      // List of Interactive Sessions
                      Text(
                        'INTERACTIVE SESSIONS',
                        style: GoogleFonts.poppins(
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF6366F1),
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_loadingSessions)
                        const Center(child: CircularProgressIndicator())
                      else if (filteredSessions.isEmpty)
                        Text(
                          'No interactive sessions yet for this course.',
                          style: GoogleFonts.poppins(fontSize: 13, color: isDark ? Colors.white60 : AppColors.ink500),
                        )
                      else
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: filteredSessions.map((s) {
                            final dateText = s.scheduledAt != null
                                ? '${s.scheduledAt!.day}/${s.scheduledAt!.month}/${s.scheduledAt!.year}'
                                : 'Live class';

                            return ChoiceChip(
                              label: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.title,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12.5,
                                      color: isDark ? Colors.white70 : Colors.black87,
                                    ),
                                  ),
                                  Text(
                                    dateText,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: isDark ? Colors.white30 : Colors.black54,
                                    ),
                                  ),
                                ],
                              ),
                              selected: false,
                              backgroundColor: isDark ? const Color(0xFF1E243A) : const Color(0xFFF1F5F9),
                              onSelected: (val) {
                                if (val) {
                                  context.push(
                                    '/teach/attendance/detail/${s.id}',
                                    extra: {
                                      'title': s.title,
                                      'date': dateText,
                                    },
                                  );
                                }
                              },
                            );
                          }).toList(),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
