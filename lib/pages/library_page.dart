import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';

import '../models/models.dart';
import '../services/courses_api.dart';
import '../theme/app_theme.dart';
import '../theme/responsive.dart';
import '../widgets/app_button.dart';
import '../widgets/aurora_background.dart';
import '../widgets/avatar.dart';
import '../widgets/glass_card.dart';
import '../widgets/navbar.dart';
import '../widgets/skeleton.dart';
import '../widgets/spinner.dart';

/// My Library — premium redesign with progress rings.
/// All API calls and navigation preserved.
class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  List<Enrollment> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    try {
      final items = await EnrollmentsApi.library();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = responsivePadding(context);
    final hPad = pad.horizontal / 2;
    return AppScaffold(
      body: AuroraBackground(
        child: _loading
            ? const Center(child: Spinner(size: 32))
            : SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: kContentMaxWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Gradient header ─────────────────────────────
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                            gradient: kBrandGradient),
                        padding: EdgeInsets.fromLTRB(
                            hPad, 28, hPad, 28),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'My Library',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Continue where you left off.',
                              style: TextStyle(
                                  color: Colors.white70, fontSize: 14),
                            ),
                          ],
                        ),
                      ),

                      Padding(
                        padding: EdgeInsets.fromLTRB(
                            hPad, 20, hPad, 32),
                        child: _items.isEmpty
                            ? _EmptyLibrary()
                            : Column(
                                children: [
                                  for (int i = 0;
                                      i < _items.length;
                                      i++)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                          bottom: 14),
                                      child: _EnrollmentCard(
                                        enrollment: _items[i],
                                      )
                                          .animate(
                                            delay: Duration(
                                                milliseconds: 50 * i),
                                          )
                                          .fadeIn(duration: 400.ms)
                                          .slideY(
                                            begin: 0.1,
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
            ),
      ),
    );
  }
}

class _EmptyLibrary extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.ink100,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(Icons.menu_book_rounded,
                  size: 36, color: AppColors.ink300),
            ),
            const SizedBox(height: 16),
            const Text(
              'Your library is empty',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryNavy),
            ),
            const SizedBox(height: 6),
            const Text(
              'Enroll in a course to get started.',
              style: TextStyle(color: AppColors.ink500),
            ),
            const SizedBox(height: 20),
            AppButton(
              onPressed: () => context.go('/catalog'),
              child: const Text('Browse Catalog'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EnrollmentCard extends StatefulWidget {
  final Enrollment enrollment;
  const _EnrollmentCard({required this.enrollment});

  @override
  State<_EnrollmentCard> createState() => _EnrollmentCardState();
}

class _EnrollmentCardState extends State<_EnrollmentCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final e = widget.enrollment;
    final c = e.course;
    final progress = (e.progressPct.clamp(0, 100)) / 100.0;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // ── Expiry helpers (all computed, no hardcoding) ───────────────────────
    final isExpired   = e.isExpired;
    final needsRenew  = e.needsRenewal;
    final expiryLabel = e.expiryLabel;
    final isLifetime  = e.isLifetime;

    Color expiryColor;
    IconData expiryIcon;
    if (isExpired) {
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

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit:  (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: isExpired ? null : () => context.push('/courses/${c.id}'),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          transform: _hover && !isExpired
              ? Matrix4.translationValues(0, -3, 0)
              : Matrix4.identity(),
          child: GlassCard(
            padding: const EdgeInsets.all(16),
            radius: AppRadius.lg,
            boxShadow: _hover ? AppShadows.cardHover : AppShadows.card,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Expired banner ────────────────────────────────────────
                if (isExpired)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDC2626).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFDC2626).withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.lock_rounded, size: 14, color: Color(0xFFDC2626)),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Your access has expired. Renew to continue learning.',
                            style: TextStyle(fontSize: 12, color: Color(0xFFDC2626), fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),

                // ── Main card row ─────────────────────────────────────────
                Row(
                  children: [
                    // Progress ring + initial
                    SizedBox(
                      width: 64,
                      height: 64,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 64,
                            height: 64,
                            child: CircularProgressIndicator(
                              value: progress,
                              strokeWidth: 4,
                              backgroundColor: AppColors.line,
                              valueColor: AlwaysStoppedAnimation(
                                isExpired ? const Color(0xFFDC2626) : AppColors.primaryBlue,
                              ),
                            ),
                          ),
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              gradient: isExpired
                                  ? const LinearGradient(colors: [Color(0xFFEF4444), Color(0xFFDC2626)])
                                  : kBrandGradient,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: isExpired
                                ? const Icon(Icons.lock_rounded, color: Colors.white, size: 20)
                                : Text(
                                    c.title.isEmpty ? '?' : c.title[0].toUpperCase(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : AppColors.primaryNavy,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Avatar(
                                name: c.teacher?.name ?? 'Instructor',
                                avatarColor: c.teacher?.avatarColor,
                                size: 20,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  c.teacher?.name ?? 'Instructor',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.ink500,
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
                              value: progress,
                              minHeight: 5,
                              backgroundColor: AppColors.line,
                              valueColor: AlwaysStoppedAnimation(
                                isExpired ? const Color(0xFFDC2626) : AppColors.primaryBlue,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${e.progressPct.round()}% complete',
                            style: const TextStyle(fontSize: 11.5, color: AppColors.ink400),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (!isExpired && !needsRenew)
                      Icon(
                        Icons.arrow_forward_ios_rounded,
                        color: _hover ? AppColors.primaryBlue : AppColors.ink300,
                        size: 16,
                      ),
                  ],
                ),

                // ── Expiry badge + Renew button row ───────────────────────
                const SizedBox(height: 12),
                Row(
                  children: [
                    // Expiry status pill
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: expiryColor.withOpacity(0.10),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(expiryIcon, size: 12, color: expiryColor),
                          const SizedBox(width: 5),
                          Text(
                            expiryLabel,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: expiryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    // Renew button (shown when expired or ≤7 days left)
                    if ((isExpired || needsRenew) && c.renewalPolicy != RenewalPolicy.disabled)
                      GestureDetector(
                        onTap: () => context.push('/pay/${c.id}'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            gradient: isExpired
                                ? const LinearGradient(colors: [Color(0xFFEF4444), Color(0xFFDC2626)])
                                : kBrandGradient,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: (isExpired ? const Color(0xFFEF4444) : AppColors.primaryBlue).withOpacity(0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.refresh_rounded, size: 13, color: Colors.white),
                              const SizedBox(width: 5),
                              Text(
                                isExpired ? 'Renew Now' : 'Renew Soon',
                                style: const TextStyle(
                                  fontSize: 12,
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: const [
          Skeleton(width: 64, height: 64, radius: BorderRadius.all(Radius.circular(32))),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Skeleton(height: 16),
                SizedBox(height: 8),
                Skeleton(width: 120, height: 12),
                SizedBox(height: 10),
                Skeleton(height: 5),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
