import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/auth_provider.dart';
import '../services/courses_api.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/avatar.dart';
import '../widgets/badge.dart';
import '../widgets/navbar.dart';
import '../widgets/spinner.dart';
import '../widgets/toast.dart';

/// Course detail + enrollment + curriculum. Ported from pages/CourseDetailPage.tsx.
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final detail = await CoursesApi.get(widget.courseId);
      if (!mounted) return;
      setState(() {
        _course = detail.course;
        _enrolled = detail.isEnrolled;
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
    setState(() => _enrolling = true);
    try {
      final checkout = await EnrollmentsApi.checkout(widget.courseId);
      final paymentId = checkout['paymentId']?.toString();
      if (paymentId != null && paymentId.isNotEmpty) {
        await EnrollmentsApi.confirm(paymentId);
      }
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
    final canOpen = _enrolled || l.isFreePreview;
    if (!canOpen) {
      toast.info('Enroll to unlock this lecture');
      return;
    }
    if (l.type == LectureType.live) {
      context.push('/live/${l.id}');
    } else {
      context.push('/lectures/${l.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const AppScaffold(body: Center(child: Spinner(size: 32)));
    }
    if (_course == null) {
      return const AppScaffold(
        body: Center(child: Text('Course not found.')),
      );
    }
    final c = _course!;
    final lectures = [...c.lectures]
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));

    return AppScaffold(
      body: SingleChildScrollView(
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
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (c.description != null &&
                          c.description!.isNotEmpty) ...[
                        const Text('About this course',
                            style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        Text(c.description!,
                            style: const TextStyle(
                                color: AppColors.ink600, height: 1.6)),
                        const SizedBox(height: 24),
                      ],
                      Row(
                        children: [
                          const Text('Curriculum',
                              style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(width: 8),
                          Text('${lectures.length} lectures',
                              style: const TextStyle(
                                  color: AppColors.ink400)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius:
                              BorderRadius.circular(AppRadius.lg),
                          border: Border.all(color: AppColors.line),
                        ),
                        child: Column(
                          children: [
                            for (var i = 0; i < lectures.length; i++) ...[
                              if (i > 0)
                                const Divider(
                                    height: 1, color: AppColors.line),
                              _LectureRow(
                                index: i + 1,
                                lecture: lectures[i],
                                locked: !(_enrolled ||
                                    lectures[i].isFreePreview),
                                onTap: () => _openLecture(lectures[i]),
                              ),
                            ],
                          ],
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
    );
  }
}

class _Hero extends StatelessWidget {
  final Course course;
  final bool enrolled;
  final bool enrolling;
  final VoidCallback onEnroll;
  const _Hero({
    required this.course,
    required this.enrolled,
    required this.enrolling,
    required this.onEnroll,
  });

  @override
  Widget build(BuildContext context) {
    final c = course;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(gradient: kBrandGradient),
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
                Text(c.title,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        height: 1.15)),
                if (c.subtitle != null && c.subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(c.subtitle!,
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 16)),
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
                            color: Colors.white,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Text(
                      formatPrice(c.priceCents),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w800),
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
            final thumb = ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: c.thumbnailUrl != null && c.thumbnailUrl!.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: c.thumbnailUrl!, fit: BoxFit.cover)
                    : Container(color: Colors.white24),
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

class _LectureRow extends StatelessWidget {
  final int index;
  final Lecture lecture;
  final bool locked;
  final VoidCallback onTap;
  const _LectureRow({
    required this.index,
    required this.lecture,
    required this.locked,
    required this.onTap,
  });

  String _durationLabel() {
    final s = lecture.durationSec;
    if (s == null || s == 0) return '';
    final m = (s / 60).floor();
    final sec = s % 60;
    return '$m:${sec.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    IconData typeIcon;
    switch (lecture.type) {
      case LectureType.document:
        typeIcon = Icons.description_outlined;
        break;
      case LectureType.live:
        typeIcon = Icons.sensors_rounded;
        break;
      default:
        typeIcon = Icons.play_circle_outline;
    }
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Text('$index',
                style: const TextStyle(
                    color: AppColors.ink400,
                    fontWeight: FontWeight.w600)),
            const SizedBox(width: 14),
            Icon(typeIcon, size: 18, color: AppColors.ink500),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(lecture.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 14.5)),
                  if (_durationLabel().isNotEmpty)
                    Text(_durationLabel(),
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.ink400)),
                ],
              ),
            ),
            if (lecture.isFreePreview)
              const Padding(
                padding: EdgeInsets.only(right: 8),
                child: AppBadge('Preview', tone: BadgeTone.success),
              ),
            Icon(locked ? Icons.lock_outline : Icons.chevron_right,
                size: 18,
                color: locked ? AppColors.ink300 : AppColors.ink400),
          ],
        ),
      ),
    );
  }
}
