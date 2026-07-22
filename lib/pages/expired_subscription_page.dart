import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/models.dart';
import '../services/courses_api.dart';
import '../services/api.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/aurora_background.dart';
import '../widgets/badge.dart';
import '../widgets/glass_card.dart';
import '../widgets/navbar.dart';
import '../widgets/spinner.dart';
import '../widgets/toast.dart';

class ExpiredSubscriptionPage extends StatefulWidget {
  final String courseId;
  const ExpiredSubscriptionPage({super.key, required this.courseId});

  @override
  State<ExpiredSubscriptionPage> createState() => _ExpiredSubscriptionPageState();
}

class _ExpiredSubscriptionPageState extends State<ExpiredSubscriptionPage> {
  bool _loading = true;
  Course? _course;
  Enrollment? _enrollment;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    try {
      final detail = await CoursesApi.get(widget.courseId);
      // Fetch the library enrollments to find our enrollment
      final enrollmentsData = await CoursesApi.mineStudents();
      Enrollment? foundEnroll;
      
      // Let's call GET /api/enrollments/library
      final libRes = await Api.get('/enrollments/library');
      final enrollList = asList(asMap(libRes)['enrollments']).map(Enrollment.fromJson).toList();
      for (final e in enrollList) {
        if (e.courseId == widget.courseId) {
          foundEnroll = e;
          break;
        }
      }

      setState(() {
        _course = detail.course;
        _enrollment = foundEnroll;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      toast.error('Failed to load course details: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = MediaQuery.sizeOf(context).width < 600;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.surface,
        foregroundColor: isDark ? Colors.white : AppColors.textPrimary,
        elevation: 0.5,
        leading: const BackButton(),
        title: Text(
          'Subscription Expired',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
      ),
      body: AuroraBackground(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 550),
                child: GlassCard(
                  padding: EdgeInsets.all(isMobile ? 20 : 32),
                  child: _loading
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(40),
                            child: Spinner(size: 40),
                          ),
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Lock Icon Container
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: Colors.redAccent.withOpacity(0.15),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.lock_outline_rounded,
                                color: Colors.redAccent,
                                size: 64,
                              ),
                            ),
                            const SizedBox(height: 24),

                            // Title
                            Text(
                              'Subscription Expired',
                              style: GoogleFonts.poppins(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: isDark ? Colors.white : AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),

                            // Subtitle with date
                            Text(
                              _enrollment?.expiresAt != null
                                  ? 'Your access to ${_course?.title ?? 'this course'} ended on ${_enrollment!.expiresAt!.toLocal().day}/${_enrollment!.expiresAt!.toLocal().month}/${_enrollment!.expiresAt!.toLocal().year}'
                                  : 'Your access to this course has ended.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontSize: 13.5,
                                color: isDark ? Colors.white70 : AppColors.ink500,
                              ),
                            ),
                            const SizedBox(height: 28),

                            // Divider
                            Divider(color: isDark ? Colors.white10 : Colors.black12),
                            const SizedBox(height: 20),

                            // What they lose heading
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'WHAT YOU LOSE ACCESS TO:',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.redAccent,
                                  letterSpacing: 1.1,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),

                            // List of lost features
                            _buildLostFeatureRow(Icons.video_library_rounded, 'Recorded Video Lectures & Notes', isDark),
                            _buildLostFeatureRow(Icons.forum_rounded, 'Q&A Discussions & Doubts Threads', isDark),
                            _buildLostFeatureRow(Icons.assignment_rounded, 'Class Assignments & Grading Tracker', isDark),
                            _buildLostFeatureRow(Icons.live_tv_rounded, 'Interactive Live WebRTC Sessions', isDark),
                            _buildLostFeatureRow(Icons.co_present_rounded, 'Autopilot Session Attendance logs', isDark),

                            const SizedBox(height: 32),

                            // Renew Button with Discount badge if any
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                 AppButton(
                                  icon: Icons.refresh_rounded,
                                  onPressed: () {
                                    context.push('/pay/${widget.courseId}');
                                  },
                                  child: const Text('Renew Subscription'),
                                ),
                                if (_course?.renewalDiscountPercent != null && _course!.renewalDiscountPercent! > 0)
                                  Positioned(
                                    top: -12,
                                    right: -8,
                                    child: AppBadge(
                                      '${_course!.renewalDiscountPercent}% OFF',
                                      tone: BadgeTone.success,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),

                            // Explore Other Courses Button
                            TextButton(
                              onPressed: () => context.go('/catalog'),
                              child: Text(
                                'Explore Other Courses',
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF6366F1),
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
    );
  }

  Widget _buildLostFeatureRow(IconData icon, String text, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Icon(
            icon,
            size: 18,
            color: isDark ? Colors.white30 : Colors.black38,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: isDark ? Colors.white54 : Colors.black54,
                decoration: TextDecoration.lineThrough,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
