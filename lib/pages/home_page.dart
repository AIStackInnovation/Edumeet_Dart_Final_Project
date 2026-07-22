import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

import '../models/models.dart';
import '../services/auth_provider.dart';
import '../services/courses_api.dart';
import '../services/socket_service.dart';
import '../services/student_progress_provider.dart';
import '../services/dashboard_api.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/aurora_background.dart';
import '../widgets/glass_card.dart';
import '../widgets/spinner.dart';
import '../widgets/toast.dart';
import '../widgets/analytics_charts.dart';
import '../services/sound_service.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool _loading = true;

  // Student specific data
  List<double> _weeklyHours = [];
  String? _lastWatchedCourseId;
  Lecture? _studentUpcomingLive;
  Course? _studentUpcomingLiveCourse;

  // Teacher specific data
  Map<String, dynamic> _teacherStats = {};
  List<dynamic> _teacherTodayClasses = [];
  List<dynamic> _teacherPendingSubmissions = [];
  List<dynamic> _teacherUnansweredDoubts = [];
  List<dynamic> _teacherCourses = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
    _setupSocketListeners();
  }

  @override
  void dispose() {
    _cleanupSocketListeners();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() => _loading = true);

    final auth = context.read<AuthProvider>();
    final user = auth.user;
    if (user == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    try {
      if (user.role == Role.teacher || user.role == Role.admin) {
        // Teacher Loading
        final data = await DashboardApi.getTeacherDashboard();
        if (mounted) {
          setState(() {
            _teacherStats = Map<String, dynamic>.from(data['stats'] ?? {});
            _teacherTodayClasses = List<dynamic>.from(data['todayClasses'] ?? []);
            _teacherPendingSubmissions = List<dynamic>.from(data['pendingSubmissions'] ?? []);
            _teacherUnansweredDoubts = List<dynamic>.from(data['unansweredDoubts'] ?? []);
            _teacherCourses = List<dynamic>.from(data['courses'] ?? []);
            _loading = false;
          });
        }
        _joinTeacherRooms();
      } else {
        // Student Loading
        final progressProvider = context.read<StudentProgressProvider>();
        await progressProvider.fetchProgress();

        // Fetch student weekly progress
        final progressData = await DashboardApi.getStudentWeeklyProgress();
        final weeklyHoursList = progressData['weeklyHours'] as List<dynamic>?;
        final lastWatched = progressData['lastWatchedCourseId']?.toString();

        // Fetch upcoming live lectures
        final enrolls = progressProvider.enrollments;
        Lecture? nextLive;
        Course? nextLiveCourse;

        for (final e in enrolls) {
          final detail = await CoursesApi.get(e.courseId);
          final liveLectures = detail.course.lectures
              .where((l) => l.status == LectureStatus.live)
              .toList();
          if (liveLectures.isNotEmpty) {
            liveLectures.sort((a, b) {
              final aTime = a.scheduledAt;
              final bTime = b.scheduledAt;
              if (aTime == null && bTime == null) return 0;
              if (aTime == null) return 1;
              if (bTime == null) return -1;
              return aTime.compareTo(bTime);
            });
            nextLive = liveLectures.first;
            nextLiveCourse = detail.course;
            break;
          }
        }

        if (mounted) {
          setState(() {
            _weeklyHours = (weeklyHoursList ?? []).map((e) => double.tryParse(e.toString()) ?? 0.0).toList();
            _lastWatchedCourseId = lastWatched;
            _studentUpcomingLive = nextLive;
            _studentUpcomingLiveCourse = nextLiveCourse;
            _loading = false;
          });
        }
      }
    } catch (e) {
      debugPrint('[HomePage] Load Error: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  void _joinTeacherRooms() {
    try {
      final s = getSocket();
      for (final c in _teacherCourses) {
        final courseId = c['id']?.toString();
        if (courseId != null) {
          s.emit('room:join', 'course:$courseId:teacher');
        }
      }
    } catch (_) {}
  }

  void _setupSocketListeners() {
    try {
      final s = getSocket();
      
      // Connection events
      s.on('connect', (_) => _loadData());
      s.on('reconnect', (_) => _loadData());

      // Teacher Socket Events
      s.on('submission:created', (data) {
        if (!mounted) return;
        setState(() {
          final count = _teacherStats['pendingReviews'] ?? 0;
          _teacherStats['pendingReviews'] = count + 1;
          if (data != null) {
            _teacherPendingSubmissions.insert(0, data);
            if (_teacherPendingSubmissions.length > 3) {
              _teacherPendingSubmissions.removeLast();
            }
          }
        });
      });

      s.on('submission:replaced', (data) {
        if (!mounted || data == null) return;
        setState(() {
          final index = _teacherPendingSubmissions.indexWhere((sub) => sub['id'] == data['id']);
          if (index != -1) {
            _teacherPendingSubmissions[index] = data;
          }
        });
      });

      s.on('submission:graded', (data) {
        if (!mounted || data == null) return;
        setState(() {
          final count = _teacherStats['pendingReviews'] ?? 0;
          if (count > 0) {
            _teacherStats['pendingReviews'] = count - 1;
          }
          _teacherPendingSubmissions.removeWhere((sub) => 
            sub['assignmentId'] == data['assignmentId'] && sub['studentId'] == data['studentId']);
        });
      });

      s.on('chat:new-message', (data) {
        if (!mounted || data == null) return;
        final auth = context.read<AuthProvider>();
        final teacherId = auth.user?.id;
        final senderId = data['senderId']?.toString();
        if (senderId == teacherId) return;

        setState(() {
          final convId = data['conversationId']?.toString();
          final index = _teacherUnansweredDoubts.indexWhere((d) => d['id'] == convId);

          final studentName = data['sender']?['name'] ?? 'Student';
          final studentAvatar = data['sender']?['avatarColor'] ?? '#6366f1';
          final courseTitle = data['conversation']?['course']?['title'] ?? 'Course';
          final text = data['text']?.toString() ?? (data['attachmentName']?.toString() ?? 'File attachment');

          final newDoubt = {
            'id': convId,
            'student': {
              'name': studentName,
              'avatarColor': studentAvatar,
            },
            'course': {
              'title': courseTitle,
            },
            'messages': [
              {
                'text': text,
                'createdAt': data['createdAt'] ?? DateTime.now().toIso8601String(),
              }
            ],
            'lastMessageAt': data['createdAt'] ?? DateTime.now().toIso8601String(),
          };

          if (index != -1) {
            _teacherUnansweredDoubts.removeAt(index);
          }
          _teacherUnansweredDoubts.insert(0, newDoubt);
          if (_teacherUnansweredDoubts.length > 3) {
            _teacherUnansweredDoubts.removeLast();
          }
        });
        // Play notification sound for incoming messages from others (foreground)
        SoundService.playNotification();
      });

      // Payment verified event
      s.on('subscription:changed', (data) {
        if (!mounted || data == null) return;
        final enrollment = data['enrollment'];
        if (enrollment != null) {
          final lastPay = int.tryParse(enrollment['lastPaymentAmount']?.toString() ?? '0') ?? 0;
          setState(() {
            final currentRevenue = _teacherStats['revenueThisMonth'] ?? 0;
            _teacherStats['revenueThisMonth'] = currentRevenue + lastPay;
          });
        }
      });

      // Lecture status socket event
      s.on('lecture:status:changed', (data) {
        if (!mounted || data == null) return;
        final lectureId = data['lectureId']?.toString();
        final status = data['status']?.toString();
        final courseId = data['courseId']?.toString();

        setState(() {
          // Update Today's Classes list
          for (var c in _teacherTodayClasses) {
            if (c['id'] == lectureId) {
              c['status'] = status;
            }
          }
          // Update course list's isLive flag
          for (var c in _teacherCourses) {
            if (c['id'] == courseId) {
              c['isLive'] = (status == 'LIVE');
            }
          }
          // For students, update upcoming lecture status
          if (_studentUpcomingLive?.id == lectureId) {
            _studentUpcomingLive = Lecture(
              id: _studentUpcomingLive!.id,
              courseId: _studentUpcomingLive!.courseId,
              title: _studentUpcomingLive!.title,
              description: _studentUpcomingLive!.description,
              type: _studentUpcomingLive!.type,
              videoUrl: _studentUpcomingLive!.videoUrl,
              documentUrl: _studentUpcomingLive!.documentUrl,
              durationSec: _studentUpcomingLive!.durationSec,
              roomName: _studentUpcomingLive!.roomName,
              scheduledAt: _studentUpcomingLive!.scheduledAt,
              status: status == 'LIVE' ? LectureStatus.live : (status == 'ENDED' ? LectureStatus.ended : LectureStatus.scheduled),
              orderIndex: _studentUpcomingLive!.orderIndex,
              isFreePreview: _studentUpcomingLive!.isFreePreview,
              createdAt: _studentUpcomingLive!.createdAt,
              hasAttendance: _studentUpcomingLive!.hasAttendance,
            );
          }
        });
      });

    } catch (_) {}
  }

  void _cleanupSocketListeners() {
    try {
      final s = getSocket();
      s.off('connect');
      s.off('reconnect');
      s.off('submission:created');
      s.off('submission:replaced');
      s.off('submission:graded');
      s.off('chat:new-message');
      s.off('subscription:changed');
      s.off('lecture:status:changed');
    } catch (_) {}
  }

  String _getTimeBasedGreeting(String name) {
    final hour = DateTime.now().hour;
    if (hour < 12) {
      return 'Good morning, $name 👋';
    } else if (hour < 17) {
      return 'Good afternoon, $name 👋';
    } else {
      return 'Good evening, $name 👋';
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (user == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final isTeacher = user.role == Role.teacher || user.role == Role.admin;

    return Scaffold(
      body: AuroraBackground(
        child: _loading
            ? const Center(child: Spinner(size: 32))
            : RefreshIndicator(
                onRefresh: _loadData,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                  child: isTeacher
                      ? _buildTeacherDashboard(user, isDark)
                      : _buildStudentDashboard(user, isDark),
                ),
              ),
        ),
    );
  }

  // ── TEACHER DASHBOARD ──────────────────────────────────────────────
  Widget _buildTeacherDashboard(User user, bool isDark) {
    final totalStudents = _teacherStats['totalStudents'] ?? 0;
    final liveToday = _teacherStats['liveToday'] ?? 0;
    final pendingReviews = _teacherStats['pendingReviews'] ?? 0;
    final revenueCents = _teacherStats['revenueThisMonth'] ?? 0;
    final revenueRupees = revenueCents / 100.0;

    final fmt = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    );
    final revenueStr = fmt.format(revenueRupees);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Greeting
        Text(
          _getTimeBasedGreeting(user.name),
          style: GoogleFonts.inter(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          "Here's what's happening today",
          style: GoogleFonts.inter(
            fontSize: 12.5,
            color: AppColors.secondaryTextOf(context),
          ),
        ),
        const SizedBox(height: 16),

        // 2x2 Stats Grid
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.6,
          children: [
            _buildStatCard(
              label: 'Total Students',
              value: '$totalStudents',
              icon: Icons.groups_rounded,
              color: Colors.blueAccent,
            ),
            _buildStatCard(
              label: 'Live Today',
              value: '$liveToday',
              icon: Icons.sensors_rounded,
              color: Colors.redAccent,
            ),
            _buildStatCard(
              label: 'Pending Reviews',
              value: '$pendingReviews',
              icon: Icons.pending_actions_rounded,
              color: Colors.amber,
            ),
            _buildStatCard(
              label: 'Revenue (Month)',
              value: revenueStr,
              icon: Icons.monetization_on_rounded,
              color: Colors.indigoAccent,
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Quick Actions Row
        Text(
          'Quick Actions',
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _buildQuickActionButton(
                label: 'New Lecture',
                icon: Icons.add_to_photos_rounded,
                color: Colors.blue,
                onTap: () {
                  if (_teacherCourses.isNotEmpty) {
                    context.push('/teach/courses/${_teacherCourses.first['id']}');
                  } else {
                    toast.info('Create a course first');
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildQuickActionButton(
                label: 'Assignment',
                icon: Icons.add_task_rounded,
                color: Colors.green,
                onTap: () => context.push('/assignments'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildQuickActionButton(
                label: 'Go Live',
                icon: Icons.sensors_rounded,
                color: Colors.red,
                onTap: () {
                  if (_teacherCourses.isNotEmpty) {
                    context.push('/teach/courses/${_teacherCourses.first['id']}');
                  } else {
                    toast.info('Create a course first');
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildQuickActionButton(
                label: 'Plans',
                icon: Icons.card_membership_rounded,
                color: Colors.amber,
                onTap: () => context.push('/subscriptions'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Today's Classes Section
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              "Today's Classes",
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
            ),
            if (_teacherTodayClasses.isEmpty && _teacherCourses.isNotEmpty)
              GestureDetector(
                onTap: () => context.push('/teach/courses/${_teacherCourses.first['id']}'),
                child: Text(
                  'Schedule one',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        _buildTodayClassesList(isDark),
        const SizedBox(height: 20),

        // Needs your attention
        Text(
          'Needs your attention',
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        _buildNeedsAttentionList(isDark),
        const SizedBox(height: 20),

        // My Courses horizontal list
        Text(
          'My Courses',
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        _buildCoursesHorizontalList(isDark),
      ],
    );
  }

  Widget _buildStatCard({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: color.withAlpha(24),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 16),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.secondaryTextOf(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: GlassCard(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 6),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTodayClassesList(bool isDark) {
    if (_teacherTodayClasses.isEmpty) {
      return GlassCard(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        child: Row(
          children: [
            const Icon(Icons.calendar_today_rounded, size: 16, color: Colors.grey),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'No classes today.',
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  color: AppColors.secondaryTextOf(context),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: _teacherTodayClasses.map((item) {
        final status = item['status']?.toString();
        final isNow = status == 'LIVE';
        final schedAtStr = item['scheduledAt']?.toString();
        final scheduledAt = schedAtStr != null ? DateTime.tryParse(schedAtStr) : null;
        final timeStr = scheduledAt != null
            ? '${scheduledAt.toLocal().hour.toString().padLeft(2, '0')}:${scheduledAt.toLocal().minute.toString().padLeft(2, '0')}'
            : '—';

        return Padding(
          padding: const EdgeInsets.only(bottom: 8.0),
          child: GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isNow ? Colors.redAccent.withAlpha(24) : AppColors.primary.withAlpha(20),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    isNow ? 'LIVE' : timeStr,
                    style: GoogleFonts.inter(
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                      color: isNow ? Colors.redAccent : AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['title']?.toString() ?? 'Classroom',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item['course']?['title']?.toString() ?? 'Course Details',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: AppColors.secondaryTextOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AppButton(
                  size: ButtonSize.sm,
                  variant: isNow ? ButtonVariant.primary : ButtonVariant.secondary,
                  onPressed: () {
                    if (isNow) {
                      context.go('/live/${item['id']}');
                    } else {
                      context.push('/teach/courses/${item['courseId']}');
                    }
                  },
                  child: Text(isNow ? 'Join' : 'Start'),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildNeedsAttentionList(bool isDark) {
    final list = <Widget>[];

    // 1. Pending Submissions (Ungraded)
    for (final item in _teacherPendingSubmissions) {
      final name = item['student']?['name']?.toString() ?? 'Student';
      final asmTitle = item['assignment']?['title']?.toString() ?? 'Assignment';
      final subAtStr = item['submittedAt']?.toString();
      final subAt = subAtStr != null ? DateTime.tryParse(subAtStr) : null;
      final timeAgo = subAt != null
          ? DateFormat('d MMM, h:mm a').format(subAt.toLocal())
          : 'Just now';

      list.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8.0),
          child: GlassCard(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.amber.withAlpha(24),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.assignment_turned_in_rounded, color: Colors.amber, size: 16),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$name submitted answer',
                        style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$asmTitle • $timeAgo',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: AppColors.secondaryTextOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AppButton(
                  size: ButtonSize.sm,
                  variant: ButtonVariant.secondary,
                  onPressed: () => context.push('/assignments?courseId=${item['assignment']?['courseId'] ?? ''}'),
                  child: const Text('Review'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // 2. Unanswered Doubts (Chats)
    for (final item in _teacherUnansweredDoubts) {
      final name = item['student']?['name']?.toString() ?? 'Student';
      final courseTitle = item['course']?['title']?.toString() ?? 'Course';
      final msgs = item['messages'] as List<dynamic>?;
      final text = msgs != null && msgs.isNotEmpty ? msgs.first['text']?.toString() ?? 'Message' : 'New doubt';
      final lastAtStr = item['lastMessageAt']?.toString();
      final lastAt = lastAtStr != null ? DateTime.tryParse(lastAtStr) : null;
      final timeAgo = lastAt != null
          ? DateFormat('d MMM, h:mm a').format(lastAt.toLocal())
          : 'Just now';

      list.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8.0),
          child: GlassCard(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.blue.withAlpha(24),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.question_answer_rounded, color: Colors.blue, size: 16),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Doubt from $name',
                        style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '"$text" • $courseTitle • $timeAgo',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          color: AppColors.secondaryTextOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AppButton(
                  size: ButtonSize.sm,
                  variant: ButtonVariant.secondary,
                  onPressed: () => context.push('/workspace?courseId=${item['courseId'] ?? item['course']?['id'] ?? ''}&conversationId=${item['id']}'),
                  child: const Text('Reply'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (list.isEmpty) {
      return GlassCard(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        child: Row(
          children: [
            const Icon(Icons.check_circle_outline_rounded, size: 16, color: Colors.green),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                "You're all caught up! Nothing needs attention.",
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  color: AppColors.secondaryTextOf(context),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(children: list);
  }

  Widget _buildCoursesHorizontalList(bool isDark) {
    if (_teacherCourses.isEmpty) {
      return const GlassCard(
        padding: EdgeInsets.symmetric(vertical: 36),
        child: Center(
          child: Text('No courses created yet.'),
        ),
      );
    }

    return SizedBox(
      height: 124,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _teacherCourses.length,
        itemBuilder: (ctx, index) {
          final c = _teacherCourses[index];
          final isLive = c['isLive'] == true;

          return Container(
            width: 240,
            margin: const EdgeInsets.only(right: 12),
            child: GestureDetector(
              onTap: () => context.push('/teach/courses/${c['id']}'),
              child: GlassCard(
                padding: const EdgeInsets.all(10),
                child: Stack(
                  children: [
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: c['thumbnailUrl'] != null
                              ? Image.network(
                                  c['thumbnailUrl']!,
                                  width: 64,
                                  height: 64,
                                  fit: BoxFit.cover,
                                )
                              : Container(
                                  color: AppColors.primary.withAlpha(20),
                                  width: 64,
                                  height: 64,
                                  child: const Icon(Icons.school_rounded, color: AppColors.primary, size: 24),
                                ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                c['title']?.toString() ?? '',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12.5,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${c['studentsCount']} enrolled',
                                style: GoogleFonts.inter(
                                  fontSize: 10.5,
                                  color: AppColors.secondaryTextOf(context),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (isLive)
                      Positioned(
                        top: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.redAccent,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'LIVE',
                            style: GoogleFonts.inter(
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ── STUDENT DASHBOARD ──────────────────────────────────────────────
  Widget _buildStudentDashboard(User user, bool isDark) {
    final progressProvider = context.watch<StudentProgressProvider>();
    final enrollments = progressProvider.enrollments;
    final avgProgress = progressProvider.averageProgress;

    // Find Continue Learning course
    Enrollment? resumeEnroll;
    final nonCompleted = enrollments.where((e) => !e.completed).toList();
    if (_lastWatchedCourseId != null) {
      try {
        resumeEnroll = nonCompleted.firstWhere((e) => e.courseId == _lastWatchedCourseId);
      } catch (_) {}
    }
    if (resumeEnroll == null && nonCompleted.isNotEmpty) {
      resumeEnroll = nonCompleted.first;
    }

    final hasFocusData = _weeklyHours.isNotEmpty && _weeklyHours.any((h) => h > 0.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Greeting
        Text(
          'Hi ${user.name} 👋',
          style: GoogleFonts.inter(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Ready for your learning journey today?',
          style: GoogleFonts.inter(
            fontSize: 12.5,
            color: AppColors.secondaryTextOf(context),
          ),
        ),
        const SizedBox(height: 16),

        // Compact stat chips
        Row(
          children: [
            Expanded(
              child: _FlatCard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withAlpha(20),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.school_rounded, color: AppColors.primary, size: 16),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${enrollments.length}',
                          style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Enrolled Courses',
                          style: GoogleFonts.inter(fontSize: 10, color: AppColors.secondaryTextOf(context)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _FlatCard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withAlpha(20),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.trending_up_rounded, color: Color(0xFF10B981), size: 16),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0, end: avgProgress),
                          duration: const Duration(milliseconds: 500),
                          builder: (context, val, _) => Text(
                            '${val.toStringAsFixed(0)}%',
                            style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold),
                          ),
                        ),
                        Text(
                          'Avg Progress',
                          style: GoogleFonts.inter(fontSize: 10, color: AppColors.secondaryTextOf(context)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        if (enrollments.isEmpty) ...[
          _buildEmptyEnrolledState(isDark),
          const SizedBox(height: 16),
        ] else ...[
          // Continue Learning Section
          if (resumeEnroll != null) ...[
            Text(
              'Continue Learning',
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            _buildContinueLearningCard(resumeEnroll, isDark),
            const SizedBox(height: 16),
          ] else ...[
            _buildAllCompletedCard(isDark),
            const SizedBox(height: 16),
          ],

          // My Courses Section
          Text(
            'My Courses',
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          ...enrollments.map((e) => Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: _buildFlatCourseCard(e, isDark),
              )),
          const SizedBox(height: 16),
        ],

        // Today
        Text(
          'Today',
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        _buildStudentTodayClassRow(isDark),
        const SizedBox(height: 16),

        // Weekly Study Focus (show only if hasData)
        if (hasFocusData) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surfaceOf(context),
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.borderOf(context)),
            ),
            child: StudyHoursBarChart(hours: _weeklyHours),
          ),
        ],
      ],
    );
  }

  Widget _buildEmptyEnrolledState(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(20),
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Column(
        children: [
          const Icon(Icons.school_outlined, size: 48, color: AppColors.primary),
          const SizedBox(height: 12),
          Text(
            'Start learning today',
            style: GoogleFonts.inter(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: isDark ? Colors.white : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'You are not enrolled in any courses yet.',
            style: GoogleFonts.inter(
              fontSize: 12.5,
              color: AppColors.secondaryTextOf(context),
            ),
          ),
          const SizedBox(height: 16),
          AppButton(
            onPressed: () => context.go('/catalog'),
            child: const Text('Explore Courses'),
          ),
        ],
      ),
    );
  }

  Widget _buildAllCompletedCard(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF1E3A8A), const Color(0xFF0F172A)]
              : [const Color(0xFFDBEAFE), const Color(0xFFEFF6FF)],
        ),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: isDark ? const Color(0xFF3B82F6).withAlpha(40) : const Color(0xFFBFDBFE),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'You finished all your courses 🎉',
            style: GoogleFonts.inter(
              fontWeight: FontWeight.bold,
              fontSize: 15,
              color: isDark ? Colors.white : const Color(0xFF1E3A8A),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Explore more topics in our catalog.',
            style: GoogleFonts.inter(
              fontSize: 12,
              color: isDark ? Colors.white70 : const Color(0xFF2563EB),
            ),
          ),
          const SizedBox(height: 12),
          AppButton(
            size: ButtonSize.sm,
            onPressed: () => context.go('/catalog'),
            child: const Text('Explore Catalog'),
          ),
        ],
      ),
    );
  }

  Widget _buildFlatCourseCard(Enrollment e, bool isDark) {
    final c = e.course;
    final isCompleted = e.completed;
    final isExpired = e.isExpired && !isCompleted;
    final needsRenew = e.needsRenewal && !isCompleted;

    // Status chip styling
    Color chipBgColor;
    Color chipTextColor;
    String chipText;

    if (isCompleted) {
      chipBgColor = const Color(0xFF10B981).withAlpha(30);
      chipTextColor = const Color(0xFF10B981);
      chipText = 'Completed ✓';
    } else if (isExpired) {
      chipBgColor = const Color(0xFFEF4444).withAlpha(30);
      chipTextColor = const Color(0xFFEF4444);
      chipText = 'Expired';
    } else if (needsRenew) {
      chipBgColor = const Color(0xFFF59E0B).withAlpha(30);
      chipTextColor = const Color(0xFFF59E0B);
      chipText = '${e.daysRemaining} Days Left';
    } else if (e.isLifetime) {
      chipBgColor = const Color(0xFF6366F1).withAlpha(30);
      chipTextColor = const Color(0xFF6366F1);
      chipText = 'Lifetime';
    } else {
      chipBgColor = AppColors.primary.withAlpha(20);
      chipTextColor = AppColors.primary;
      chipText = e.daysRemaining != null ? '${e.daysRemaining} Days Left' : 'Active';
    }

    final progressPct = isCompleted ? 100.0 : e.progressPct;

    return InkWell(
      onTap: () => context.push('/courses/${c.id}'),
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.borderOf(context)),
          boxShadow: AppShadows.card,
        ),
        child: Row(
          children: [
            // Thumbnail / Gradient Initial
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: c.thumbnailUrl != null && c.thumbnailUrl!.isNotEmpty
                  ? Image.network(
                      c.thumbnailUrl!,
                      width: 52,
                      height: 52,
                      fit: BoxFit.cover,
                    )
                  : Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        gradient: kBrandGradient,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        c.title.isEmpty ? '?' : c.title[0].toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
            ),
            const SizedBox(width: 12),
            // Middle Content: Title, Teacher, Progress Bar
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: isDark ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Teacher: ${c.teacher?.name ?? "Teacher"}',
                    style: GoogleFonts.inter(
                      fontSize: 10.5,
                      color: AppColors.secondaryTextOf(context),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: progressPct / 100.0,
                            minHeight: 4,
                            backgroundColor: isDark
                                ? Colors.white.withAlpha(20)
                                : const Color(0xFFE2E8F0),
                            color: isCompleted ? const Color(0xFF10B981) : AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${progressPct.toStringAsFixed(0)}%',
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: isCompleted
                              ? const Color(0xFF10B981)
                              : AppColors.secondaryTextOf(context),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            // Right Content: Status Chip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: chipBgColor,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                chipText,
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: chipTextColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContinueLearningCard(Enrollment e, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.borderOf(context)),
        boxShadow: AppShadows.card,
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: e.course.thumbnailUrl != null
                ? Image.network(
                    e.course.thumbnailUrl!,
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                  )
                : Container(
                    color: AppColors.primary.withAlpha(20),
                    width: 64,
                    height: 64,
                    child: const Icon(Icons.school_rounded, color: AppColors.primary, size: 24),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.course.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                    color: isDark ? Colors.white : AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: e.progressPct / 100.0,
                    minHeight: 4,
                    backgroundColor: isDark ? Colors.white.withAlpha(20) : const Color(0xFFE2E8F0),
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Progress: ${e.progressPct.toStringAsFixed(0)}%',
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.secondaryTextOf(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          AppButton(
            size: ButtonSize.sm,
            onPressed: () {
              final lastId = e.lastWatchedLectureId;
              if (lastId != null && lastId.isNotEmpty) {
                context.push('/lectures/$lastId');
              } else {
                context.push('/courses/${e.courseId}');
              }
            },
            child: const Text('Resume'),
          ),
        ],
      ),
    );
  }

  Widget _buildStudentTodayClassRow(bool isDark) {
    final hasLive = _studentUpcomingLive != null;

    if (hasLive) {
      final isNow = _studentUpcomingLive!.status == LectureStatus.live;
      final scheduledAt = _studentUpcomingLive!.scheduledAt;
      final startTimeStr = scheduledAt != null
          ? '${scheduledAt.toLocal().hour.toString().padLeft(2, '0')}:${scheduledAt.toLocal().minute.toString().padLeft(2, '0')}'
          : '—';

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.borderOf(context)),
          boxShadow: AppShadows.card,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: isNow ? Colors.redAccent.withAlpha(24) : AppColors.primary.withAlpha(20),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                isNow ? 'LIVE' : startTimeStr,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: isNow ? Colors.redAccent : AppColors.primary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _studentUpcomingLive!.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _studentUpcomingLiveCourse?.title ?? 'Classroom',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(fontSize: 11, color: AppColors.secondaryTextOf(context)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            AppButton(
              size: ButtonSize.sm,
              variant: isNow ? ButtonVariant.primary : ButtonVariant.secondary,
              onPressed: () {
                if (isNow) {
                  context.go('/live/${_studentUpcomingLive!.id}');
                } else {
                  context.push('/catalog/${_studentUpcomingLive!.courseId}');
                }
              },
              child: Text(isNow ? 'Join' : 'View'),
            ),
          ],
        ),
      );
    } else {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.borderOf(context)),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today_rounded, size: 16, color: Colors.grey),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'No upcoming live classes today.',
                style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.secondaryTextOf(context)),
              ),
            ),
          ],
        ),
      );
    }
  }
}

class _FlatCard extends StatelessWidget {
  final EdgeInsetsGeometry? padding;
  final Widget child;
  const _FlatCard({this.padding, required this.child});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.borderOf(context)),
        boxShadow: AppShadows.card,
      ),
      child: child,
    );
  }
}
