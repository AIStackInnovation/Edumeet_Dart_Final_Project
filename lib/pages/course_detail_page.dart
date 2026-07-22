import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/auth_provider.dart';
import '../services/courses_api.dart';
import '../services/payments_api.dart';
import '../theme/app_theme.dart';
import '../theme/responsive.dart';
import '../widgets/app_button.dart';
import '../widgets/aurora_background.dart';
import '../widgets/avatar.dart';
import '../widgets/badge.dart';
import '../widgets/shared_widgets.dart' hide AppBadge, BadgeTone;
import '../widgets/navbar.dart';
import '../widgets/spinner.dart';
import '../widgets/toast.dart';
import '../services/socket_service.dart';

/// Course detail + enrollment + curriculum.
class CourseDetailPage extends StatefulWidget {
  final String courseId;
  const CourseDetailPage({super.key, required this.courseId});

  @override
  State<CourseDetailPage> createState() => _CourseDetailPageState();
}

class _CourseDetailPageState extends State<CourseDetailPage> {
  bool _loading = true;
  bool _enrolled = false;
  bool _enrolling = false;
  Course? _course;
  /// Synthetic enrollment built from CourseDetail to compute expiry.
  Enrollment? _enrollment;

  @override
  void initState() {
    super.initState();
    _load();
    _listenSocket();
  }

  void _listenSocket() {
    try {
      getSocket().on('enrollment:changed', (_) {
        if (mounted) _load();
      });
    } catch (e) {
      debugPrint('[Socket] CourseDetailPage error: $e');
    }
  }

  @override
  void dispose() {
    try {
      getSocket().off('enrollment:changed');
    } catch (_) {}
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final detail = await CoursesApi.get(widget.courseId);
      if (!mounted) return;
      // Build a synthetic Enrollment for expiry computation.
      Enrollment? enrollment;
      if (detail.isEnrolled) {
        enrollment = Enrollment(
          id: '',
          courseId: detail.course.id,
          progressPct: 0,
          purchasedAt: detail.purchasedAt,
          course: detail.course,
          expiresAt: detail.expiresAt,
          status: detail.enrollmentStatus ?? 'active',
        );
      }
      setState(() {
        _course = detail.course;
        _enrolled = detail.isEnrolled;
        _enrollment = enrollment;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _enroll() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isAuthenticated) {
      context.go('/login?from=${Uri.encodeComponent('/courses/${widget.courseId}')}');
      return;
    }
    if (_course == null) return;

    if (_course!.priceCents > 0) {
      context.push('/pay/${widget.courseId}');
      return;
    }

    setState(() => _enrolling = true);
    try {
      await PaymentsApi.createOrder(widget.courseId, 'purchase');
      if (!mounted) return;
      toast.success('You are enrolled!');
      setState(() => _enrolled = true);
      await _load();
    } on Object catch (e) {
      toast.error(e.toString());
    } finally {
      if (mounted) setState(() => _enrolling = false);
    }
  }

  void _openLecture(Lecture l) {
    // Always allow free-preview lectures.
    if (l.isFreePreview) {
      if (l.type == LectureType.live || l.type == LectureType.stream) {
        context.push('/live/${l.id}');
      } else {
        context.push('/lectures/${l.id}');
      }
      return;
    }
    // Not enrolled?
    if (!_enrolled) {
      toast.info('Enroll to unlock this lecture');
      return;
    }
    // Enrolled but subscription expired?
    if (_enrollment != null && _enrollment!.isExpired) {
      toast.info('Your subscription has expired. Please renew to access this lecture.');
      context.push('/pay/${_course!.id}');
      return;
    }
    if (l.type == LectureType.live || l.type == LectureType.stream) {
      context.push('/live/${l.id}');
    } else {
      context.push('/lectures/${l.id}');
    }
  }

  void _openCategory({
    required String title,
    required IconData icon,
    required Color iconBg,
    required List<Lecture> list,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _LectureListPage(
          title: title,
          icon: icon,
          iconBg: iconBg,
          lectures: list,
          enrolled: _enrolled,
          onOpen: _openLecture,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_loading) {
      return const Scaffold(body: Center(child: Spinner(size: 32)));
    }
    if (_course == null) {
      return const Scaffold(
        body: Center(child: Text('Course not found.')),
      );
    }
    final c = _course!;

    // Group lectures by type
    final interactive = c.lectures.where((l) => l.type == LectureType.live).toList();
    final streams = c.lectures.where((l) => l.type == LectureType.stream).toList();
    final recorded = c.lectures.where((l) => l.type == LectureType.recorded).toList();
    final documents = c.lectures.where((l) => l.type == LectureType.document).toList();

    // Sort: live first, then newest first
    int sortNewestFirst(Lecture a, Lecture b) {
      final aLive = a.status == LectureStatus.live;
      final bLive = b.status == LectureStatus.live;
      if (aLive && !bLive) return -1;
      if (!aLive && bLive) return 1;
      final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bTime.compareTo(aTime);
    }

    interactive.sort(sortNewestFirst);
    streams.sort(sortNewestFirst);
    recorded.sort(sortNewestFirst);
    documents.sort(sortNewestFirst);

    Widget buildNavCard({
      required String title,
      required IconData icon,
      required Color iconBg,
      required List<Lecture> list,
    }) {
      if (list.isEmpty) return const SizedBox.shrink();
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _openCategory(
            title: title,
            icon: icon,
            iconBg: iconBg,
            list: list,
          ),
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.surfaceOf(context),
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.borderOf(context)),
              boxShadow: AppShadows.card,
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: Colors.white, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${list.length}',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryTextOf(context),
                          height: 1.1,
                        ),
                      ),
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.secondaryTextOf(context),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: AppColors.secondaryTextOf(context),
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final allCards = <Widget>[
      if (interactive.isNotEmpty)
        buildNavCard(
          title: 'Interactive Sessions',
          icon: Icons.sensors_rounded,
          iconBg: const Color(0xFF6366F1),
          list: interactive,
        ),
      if (streams.isNotEmpty)
        buildNavCard(
          title: 'Live Streams',
          icon: Icons.podcasts_rounded,
          iconBg: const Color(0xFFEC4899),
          list: streams,
        ),
      if (recorded.isNotEmpty)
        buildNavCard(
          title: 'Recorded Videos',
          icon: Icons.play_circle_fill_rounded,
          iconBg: const Color(0xFF7C3AED),
          list: recorded,
        ),
      if (documents.isNotEmpty)
        buildNavCard(
          title: 'Documents / Notes',
          icon: Icons.description_rounded,
          iconBg: const Color(0xFF0891B2),
          list: documents,
        ),
    ];

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      appBar: AppBar(
        backgroundColor: const Color(0xFF6366F1), // matching brand gradient start color
        foregroundColor: Colors.white,
        elevation: 0,
        leading: const BackButton(),
        title: Text(
          c.title,
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
      ),
      body: AuroraBackground(
        child: SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Hero(
                  course: c,
                  enrolled: _enrolled,
                  enrolling: _enrolling,
                  onEnroll: _enroll,
                  enrollment: _enrollment,
                ),
                Padding(
                  padding: responsivePadding(context),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Expiry banner (enrolled + expired or about to expire) ──
                      if (_enrollment != null && _enrollment!.needsRenewal) ...[
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 20),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          decoration: BoxDecoration(
                            color: _enrollment!.isExpired
                                ? const Color(0xFFDC2626).withOpacity(0.10)
                                : const Color(0xFFD97706).withOpacity(0.10),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _enrollment!.isExpired
                                  ? const Color(0xFFDC2626).withOpacity(0.4)
                                  : const Color(0xFFD97706).withOpacity(0.4),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _enrollment!.isExpired
                                    ? Icons.lock_rounded
                                    : Icons.hourglass_bottom_rounded,
                                color: _enrollment!.isExpired
                                    ? const Color(0xFFDC2626)
                                    : const Color(0xFFD97706),
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _enrollment!.isExpired
                                      ? 'Your access has expired. Renew your subscription to continue learning.'
                                      : '${_enrollment!.expiryLabel} — Renew soon to avoid losing access.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: _enrollment!.isExpired
                                        ? const Color(0xFFDC2626)
                                        : const Color(0xFFD97706),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              GestureDetector(
                                onTap: () => context.push('/pay/${c.id}'),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    gradient: _enrollment!.isExpired
                                        ? const LinearGradient(colors: [Color(0xFFEF4444), Color(0xFFDC2626)])
                                        : kBrandGradient,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    _enrollment!.isExpired ? 'Renew Now' : 'Renew',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      if (c.description != null && c.description!.isNotEmpty) ...[
                        const Text('About this course',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        Text(c.description!,
                            style: const TextStyle(color: AppColors.ink600, height: 1.6)),
                        const SizedBox(height: 24),
                      ],
                      const Text('Curriculum',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text('${c.lectures.length} lectures total',
                          style: const TextStyle(color: AppColors.ink400)),
                      const SizedBox(height: 16),
                      LayoutBuilder(builder: (ctx, bc) {
                        final wide = bc.maxWidth > 500;
                        if (wide && allCards.length >= 2) {
                          // 2-column grid
                          return Column(
                            children: [
                              for (var i = 0; i < allCards.length; i += 2) ...[
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: allCards[i]),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: i + 1 < allCards.length
                                          ? allCards[i + 1]
                                          : const SizedBox.shrink(),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                              ],
                            ],
                          );
                        }
                        // Single column
                        return Column(
                          children: [
                            for (final card in allCards) ...[
                              card,
                              const SizedBox(height: 12),
                            ],
                          ],
                        );
                      }),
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
// Full-page list for a specific lecture category
// ─────────────────────────────────────────────────────────────────────────────

class _LectureListPage extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color iconBg;
  final List<Lecture> lectures;
  final bool enrolled;
  final void Function(Lecture) onOpen;

  const _LectureListPage({
    required this.title,
    required this.icon,
    required this.iconBg,
    required this.lectures,
    required this.enrolled,
    required this.onOpen,
  });

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '${local.day}/${local.month} at $h:$m';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceOf(context),
        foregroundColor: AppColors.primaryTextOf(context),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            Text(title,
                style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink700)),
          ],
        ),
      ),
      body: SafeArea(
        child: lectures.isEmpty
            ? const Center(
                child: Text('No items in this section.',
                    style: TextStyle(color: AppColors.ink400)))
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: lectures.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final l = lectures[i];
                  final locked = !(enrolled || l.isFreePreview);
                  return Material(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    child: InkWell(
                      onTap: () {
                        if (locked) {
                          toast.info('Enroll to unlock this lecture');
                          return;
                        }
                        onOpen(l);
                      },
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                          border: Border.all(color: AppColors.line),
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: iconBg.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(icon, color: iconBg, size: 22),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14.5,
                                      color: locked
                                          ? AppColors.ink300
                                          : AppColors.ink700,
                                    ),
                                  ),
                                  if (l.createdAt != null) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      _formatDate(l.createdAt!),
                                      style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.ink400),
                                    ),
                                  ],
                                  if ((l.type == LectureType.live ||
                                          l.type == LectureType.stream) &&
                                      l.scheduledAt != null) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      l.status == LectureStatus.ended
                                          ? 'Ended'
                                          : 'Scheduled: ${_formatDate(l.scheduledAt!)}',
                                      style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.ink400),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            if (l.status == LectureStatus.live)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.red,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: const Text('LIVE',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.5)),
                              )
                            else if (l.status == LectureStatus.ended &&
                                (l.type == LectureType.live ||
                                    l.type == LectureType.stream))
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.ink200,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: const Text('ENDED',
                                    style: TextStyle(
                                        color: AppColors.ink500,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.5)),
                              )
                            else if (l.completed)
                              const Icon(
                                Icons.check_circle_rounded,
                                color: Colors.green,
                                size: 20,
                              )
                            else
                              Icon(
                                locked
                                    ? Icons.lock_outline_rounded
                                    : Icons.chevron_right_rounded,
                                color: locked
                                    ? AppColors.ink300
                                    : AppColors.ink400,
                                size: 22,
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Hero banner at the top of the course detail page
// ─────────────────────────────────────────────────────────────────────────────

class _Hero extends StatelessWidget {
  final Course course;
  final bool enrolled;
  final bool enrolling;
  final VoidCallback onEnroll;
  final Enrollment? enrollment;
  const _Hero({
    required this.course,
    required this.enrolled,
    required this.enrolling,
    required this.onEnroll,
    this.enrollment,
  });

  @override
  Widget build(BuildContext context) {
    final c = course;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(gradient: kBrandGradient),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: LayoutBuilder(builder: (context, constraints) {
            final wide = constraints.maxWidth > 760;
            final info = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    AppBadge(c.category, tone: BadgeTone.neutral),
                    if (c.level.isNotEmpty)
                      AppBadge(c.level, tone: BadgeTone.neutral),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                    c.title,
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: responsive(context,
                            mobile: 22.0, tablet: 26.0, desktop: 30.0),
                        fontWeight: FontWeight.w900,
                        height: 1.15)),
                if (c.subtitle != null && c.subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(c.subtitle!,
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 16)),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Avatar(
                        name: c.teacher?.name ?? 'Instructor',
                        avatarColor: c.teacher?.avatarColor,
                        size: 32),
                    const SizedBox(width: 8),
                    Text(c.teacher?.name ?? 'Instructor',
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formatPrice(c.priceCents),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w800),
                        ),
                        if (!enrolled) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Validity: ${c.validityLabel}',
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                          if (c.renewalPrice != null && c.renewalPrice! > 0) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Renewal Price: ${formatPrice(c.renewalPrice!)}',
                              style: const TextStyle(color: Colors.white70, fontSize: 12),
                            ),
                          ],
                        ] else ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Text(
                                enrollment?.expiresAt != null
                                    ? 'Access active till ${enrollment!.expiresAt!.toLocal().day}/${enrollment!.expiresAt!.toLocal().month}/${enrollment!.expiresAt!.toLocal().year}'
                                    : 'Lifetime access',
                                style: const TextStyle(color: Colors.white70, fontSize: 12),
                              ),
                              if (enrollment?.expiresAt != null) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: enrollment!.isExpired
                                        ? Colors.redAccent
                                        : const Color(0xFF6366F1),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    enrollment!.isExpired ? 'Expired' : '${enrollment!.daysRemaining}d left',
                                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ]
                      ],
                    ),
                    const SizedBox(width: 16),
                    if (enrolled)
                      AppButton(
                        variant: ButtonVariant.secondary,
                        icon: Icons.play_arrow_rounded,
                        onPressed: () {
                          final first = ([...c.lectures]
                                ..sort((a, b) =>
                                    a.orderIndex.compareTo(b.orderIndex)))
                              .cast<Lecture?>()
                              .firstWhere((_) => true, orElse: () => null);
                          if (first != null) {
                            context.push('/lectures/${first.id}');
                          }
                        },
                        child: const Text('Continue learning'),
                      )
                    else
                      AppButton(
                        loading: enrolling,
                        onPressed: onEnroll,
                        child: Text(c.priceCents == 0
                            ? 'Enroll for free'
                            : 'Enroll now'),
                      ),
                  ],
                ),
              ],
            );
            final thumb = Hero(
              tag: 'course_thumb_${c.id}',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: c.thumbnailUrl != null && c.thumbnailUrl!.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: c.thumbnailUrl!, fit: BoxFit.cover)
                      : const CourseThumbPlaceholder(),
                ),
              ),
            );
            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: info),
                  const SizedBox(width: 24),
                  Expanded(flex: 2, child: thumb),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [thumb, const SizedBox(height: 20), info],
            );
          }),
        ),
      ),
    );
  }
}
