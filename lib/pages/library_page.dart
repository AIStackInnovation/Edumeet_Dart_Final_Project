import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/courses_api.dart';
import '../services/socket_service.dart';
import '../services/student_progress_provider.dart';
import '../theme/app_theme.dart';
import '../theme/responsive.dart';
import '../widgets/app_button.dart';
import '../widgets/aurora_background.dart';
import '../widgets/avatar.dart';
import '../widgets/skeleton.dart';
import '../widgets/spinner.dart';

/// My Library — flat card redesign with progress bars.
/// All API calls and navigation preserved.
class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<StudentProgressProvider>().fetchProgress();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProgressProvider>();
    final items = provider.enrollments;
    final loading = provider.loading;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      body: SafeArea(
        child: loading && items.isEmpty
            ? const Center(child: Spinner(size: 32))
            : SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Compact gradient header ───────────────────────
                    Container(
                      width: double.infinity,
                      height: 72,
                      decoration: BoxDecoration(gradient: kBrandGradient),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Icon(Icons.menu_book_rounded,
                              color: Colors.white70, size: 20),
                          const SizedBox(width: 10),
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: const [
                              Text(
                                'My Library',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                'Continue where you left off',
                                style: TextStyle(
                                    color: Colors.white70, fontSize: 12),
                              ),
                            ],
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                                color: Colors.white.withAlpha(30),
                                borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${items.length} course${items.length == 1 ? '' : 's'}',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // ── Content ─────────────────────────────────────
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                      child: items.isEmpty
                          ? _EmptyLibrary()
                          : Column(
                              children: [
                                for (int i = 0;
                                    i < items.length;
                                    i++)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                        bottom: 12),
                                    child: _EnrollmentCard(
                                      enrollment: items[i],
                                    )
                                        .animate(
                                          delay: Duration(
                                              milliseconds: 50 * i),
                                        )
                                        .fadeIn(duration: 400.ms)
                                        .slideY(
                                          begin: 0.08,
                                          end: 0,
                                          duration: 400.ms,
                                          curve: Curves.easeOutCubic,
                                        ),
                                  ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _EmptyLibrary extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.borderOf(context),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(Icons.menu_book_rounded,
                size: 32, color: AppColors.secondaryTextOf(context)),
          ),
          const SizedBox(height: 16),
          Text(
            'Your library is empty',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryTextOf(context)),
          ),
          const SizedBox(height: 6),
          Text(
            'Enroll in a course to get started.',
            style: TextStyle(color: AppColors.secondaryTextOf(context), fontSize: 13),
          ),
          const SizedBox(height: 20),
          AppButton(
            onPressed: () => context.go('/catalog'),
            child: const Text('Browse Catalog'),
          ),
        ],
      ),
    );
  }
}

class _EnrollmentCard extends StatelessWidget {
  final Enrollment enrollment;
  const _EnrollmentCard({required this.enrollment});

  @override
  Widget build(BuildContext context) {
    final e = enrollment;
    final c = e.course;
    final progress = (e.progressPct.clamp(0, 100)) / 100.0;

    // ── Expiry helpers ────────────────────────────────────────────────
    final isCompleted = e.completed;
    final isExpired   = e.isExpired && !isCompleted;
    final needsRenew  = e.needsRenewal && !isCompleted;
    final expiryLabel = e.expiryLabel;
    final isLifetime  = e.isLifetime;

    Color expiryColor;
    IconData expiryIcon;
    String displayExpiryLabel = expiryLabel;
    if (isCompleted) {
      expiryColor = const Color(0xFF10B981);
      expiryIcon  = Icons.check_circle_rounded;
      displayExpiryLabel = 'Completed ✓';
    } else if (isExpired) {
      expiryColor = const Color(0xFFDC2626);
      expiryIcon  = Icons.lock_rounded;
    } else if (needsRenew) {
      expiryColor = const Color(0xFFD97706);
      expiryIcon  = Icons.hourglass_bottom_rounded;
    } else if (isLifetime) {
      expiryColor = const Color(0xFF059669);
      expiryIcon  = Icons.all_inclusive_rounded;
    } else {
      expiryColor = AppColors.primaryBlue;
      expiryIcon  = Icons.schedule_rounded;
    }

    return GestureDetector(
      onTap: isExpired ? null : () => context.push('/courses/${c.id}'),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.borderOf(context)),
          boxShadow: AppShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Expired banner ───────────────────────────────────────
            if (isExpired)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFDC2626).withAlpha(20),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: const Color(0xFFDC2626).withAlpha(60)),
                ),
                child: Row(
                  children: const [
                    Icon(Icons.lock_rounded, size: 13, color: Color(0xFFDC2626)),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Access expired — Renew to continue learning.',
                        style: TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFFDC2626),
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),

            // ── Main content row ─────────────────────────────────────
            Row(
              children: [
                // Avatar / initial
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: isExpired
                        ? const LinearGradient(
                            colors: [Color(0xFFEF4444), Color(0xFFDC2626)])
                        : kBrandGradient,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: isExpired
                      ? const Icon(Icons.lock_rounded,
                          color: Colors.white, size: 18)
                      : Text(
                          c.title.isEmpty
                              ? '?'
                              : c.title[0].toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryTextOf(context),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Avatar(
                            name: c.teacher?.name ?? 'Instructor',
                            avatarColor: c.teacher?.avatarColor,
                            size: 16,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              c.teacher?.name ?? 'Instructor',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.secondaryTextOf(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Progress bar
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: isCompleted ? 1.0 : progress,
                          minHeight: 5,
                          backgroundColor: AppColors.borderOf(context),
                          valueColor: AlwaysStoppedAnimation(
                            isCompleted
                                ? const Color(0xFF10B981)
                                : (isExpired
                                    ? const Color(0xFFDC2626)
                                    : AppColors.primaryBlue),
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        isCompleted ? 'Completed ✓' : '${e.progressPct.round()}% complete',
                        style: TextStyle(
                            fontSize: 11,
                            color: isCompleted ? const Color(0xFF10B981) : AppColors.secondaryTextOf(context)),
                      ),
                    ],
                  ),
                ),
                if (!isExpired && !needsRenew)
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: AppColors.secondaryTextOf(context),
                    size: 14,
                  ),
              ],
            ),

            // ── Expiry pill + Renew button row ───────────────────────
            const SizedBox(height: 10),
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: expiryColor.withAlpha(25),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        expiryIcon,
                        size: 11,
                        color: expiryColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        displayExpiryLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: expiryColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                if ((isExpired || needsRenew) &&
                    c.renewalPolicy != RenewalPolicy.disabled)
                  GestureDetector(
                    onTap: () => context.push('/pay/${c.id}'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        gradient: isExpired
                            ? const LinearGradient(
                                colors: [Color(0xFFEF4444), Color(0xFFDC2626)])
                            : kBrandGradient,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.refresh_rounded,
                              size: 12, color: Colors.white),
                          const SizedBox(width: 4),
                          Text(
                            isExpired ? 'Renew Now' : 'Renew Soon',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Skeleton placeholder for library cards while loading.
class LibrarySkeleton extends StatelessWidget {
  const LibrarySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Row(
        children: const [
          Skeleton(
              width: 48,
              height: 48,
              radius: BorderRadius.all(Radius.circular(24))),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Skeleton(height: 14),
                SizedBox(height: 6),
                Skeleton(width: 100, height: 11),
                SizedBox(height: 8),
                Skeleton(height: 5),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
