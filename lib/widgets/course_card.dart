import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/courses_api.dart';
import '../services/auth_provider.dart';
import '../theme/app_theme.dart';
import '../theme/edu_icons.dart';
import 'avatar.dart';
import 'badge.dart';
import 'glass_card.dart';
import 'shared_widgets.dart' hide AppBadge;

/// Premium animated course card with glassmorphism + hover 3D tilt.
class CourseCard extends StatefulWidget {
  final Course course;
  final VoidCallback onTap;
  final int index;
  final Enrollment? enrollment;

  const CourseCard({
    super.key,
    required this.course,
    required this.onTap,
    this.index = 0,
    this.enrollment,
  });

  @override
  State<CourseCard> createState() => _CourseCardState();
}

class _CourseCardState extends State<CourseCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.course;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disableAnimations = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    Widget cardContent = RepaintBoundary(
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: 200.ms,
            curve: Curves.easeInOut,
            transform: _hover
                ? (Matrix4.identity()..translate(0.0, -4.0)..scale(1.01))
                : Matrix4.identity(),
            transformAlignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              boxShadow: _hover ? AppShadows.cardHover : AppShadows.card,
            ),
            child: GlassCard(
              padding: EdgeInsets.zero,
              radius: AppRadius.lg,
              boxShadow: const [], // controlled by outer container shadow
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Hero(
                    tag: 'course_thumb_${c.id}',
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
                      child: AspectRatio(
                        aspectRatio: 16 / 10,
                        child: _Thumbnail(course: c),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            AppBadge(
                              c.category,
                              tone: BadgeTone.brand,
                              icon: eduIconForCategory(c.category),
                            ),
                            if (c.level.isNotEmpty)
                              AppBadge(
                                c.level,
                                tone: c.level.toLowerCase().contains('begin')
                                    ? BadgeTone.success
                                    : (c.level.toLowerCase().contains('inter')
                                        ? BadgeTone.warning
                                        : BadgeTone.danger),
                                icon: EduIcons.star,
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          c.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white : AppColors.textPrimary,
                            height: 1.3,
                          ),
                        ),
                        if (c.subtitle != null && c.subtitle!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            c.subtitle!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Avatar(
                              name: c.teacher?.name ?? 'Instructor',
                              avatarColor: c.teacher?.avatarColor,
                              size: 26,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                c.teacher?.name ?? 'Instructor',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: isDark ? Colors.white70 : AppColors.textSecondary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Divider(height: 1, color: Theme.of(context).dividerColor),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            GradientText(
                              formatPrice(c.priceCents),
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Row(
                              children: [
                                if (!Provider.of<AuthProvider>(context, listen: false).isAuthenticated) ...[
                                  const Icon(
                                    Icons.lock_outline_rounded,
                                    size: 16,
                                    color: Colors.grey,
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                const Icon(
                                  Icons.play_circle_outline,
                                  size: 16,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${c.count?.lectures ?? c.lectures.length} lessons',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (widget.enrollment != null) ...[
                          const SizedBox(height: 10),
                          _ExpiryBadge(enrollment: widget.enrollment!),
                        ],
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

    if (disableAnimations) {
      return cardContent;
    }
    return cardContent
        .animate()
        .fadeIn(duration: 400.ms, delay: (80 * widget.index).ms)
        .slideY(begin: 0.15, end: 0, duration: 400.ms, curve: Curves.easeOutCubic);
  }
}

class _Thumbnail extends StatelessWidget {
  final Course course;
  const _Thumbnail({required this.course});

  @override
  Widget build(BuildContext context) {
    final url = course.thumbnailUrl;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (url != null && url.isNotEmpty) {
      return Stack(
        fit: StackFit.expand,
        children: [
          CachedNetworkImage(
            imageUrl: url,
            fit: BoxFit.cover,
            placeholder: (_, __) => Container(color: isDark ? AppColors.darkSurface : AppColors.border),
            errorWidget: (_, __, ___) => const CourseThumbPlaceholder(),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: 40,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.35),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }
    return const CourseThumbPlaceholder();
  }
}

class _ExpiryBadge extends StatelessWidget {
  final Enrollment enrollment;
  const _ExpiryBadge({required this.enrollment});

  @override
  Widget build(BuildContext context) {
    final label = enrollment.expiryLabel;
    final days = enrollment.daysRemaining;
    final isLifetime = enrollment.isLifetime;
    final isExpired = enrollment.isExpired;

    Color bg;
    Color fg;
    IconData icon;

    if (isLifetime) {
      bg = const Color(0xFF10B981).withOpacity(0.12);
      fg = const Color(0xFF059669);
      icon = Icons.all_inclusive_rounded;
    } else if (isExpired) {
      bg = const Color(0xFFEF4444).withOpacity(0.12);
      fg = const Color(0xFFDC2626);
      icon = Icons.lock_rounded;
    } else if (days != null && days <= 3) {
      bg = const Color(0xFFF97316).withOpacity(0.12);
      fg = const Color(0xFFEA580C);
      icon = Icons.warning_amber_rounded;
    } else if (days != null && days <= 7) {
      bg = const Color(0xFFF59E0B).withOpacity(0.12);
      fg = const Color(0xFFD97706);
      icon = Icons.hourglass_bottom_rounded;
    } else {
      bg = AppColors.primary.withOpacity(0.1);
      fg = AppColors.primary;
      icon = Icons.schedule_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
