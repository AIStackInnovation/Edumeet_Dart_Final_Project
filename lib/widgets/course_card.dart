import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/courses_api.dart';
import '../theme/app_theme.dart';
import 'avatar.dart';
import 'badge.dart';

/// Course card — ported from components/CourseCard.tsx.
class CourseCard extends StatefulWidget {
  final Course course;
  final VoidCallback onTap;
  const CourseCard({super.key, required this.course, required this.onTap});

  @override
  State<CourseCard> createState() => _CourseCardState();
}

class _CourseCardState extends State<CourseCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.course;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          transform: _hover
              ? (Matrix4.identity()..translate(0.0, -4.0))
              : Matrix4.identity(),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.xl2),
            border: Border.all(color: AppColors.line),
            boxShadow: _hover ? AppShadows.cardHover : AppShadows.card,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: _Thumbnail(course: c),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        AppBadge(c.category, tone: BadgeTone.brand),
                        const SizedBox(width: 8),
                        if (c.level.isNotEmpty)
                          AppBadge(c.level, tone: BadgeTone.neutral),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      c.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink900,
                        height: 1.25,
                      ),
                    ),
                    if (c.subtitle != null && c.subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        c.subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13, color: AppColors.ink500),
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
                            style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.ink600,
                                fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Divider(height: 1, color: AppColors.line),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        ShaderMask(
                          shaderCallback: (b) => kBrandGradient.createShader(b),
                          child: Text(
                            formatPrice(c.priceCents),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            const Icon(Icons.play_circle_outline,
                                size: 16, color: AppColors.ink400),
                            const SizedBox(width: 4),
                            Text(
                              '${c.count?.lectures ?? c.lectures.length} lessons',
                              style: const TextStyle(
                                  fontSize: 12.5, color: AppColors.ink500),
                            ),
                          ],
                        ),
                      ],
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

class _Thumbnail extends StatelessWidget {
  final Course course;
  const _Thumbnail({required this.course});

  @override
  Widget build(BuildContext context) {
    final url = course.thumbnailUrl;
    if (url != null && url.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.cover,
        placeholder: (_, __) => Container(color: AppColors.ink100),
        errorWidget: (_, __, ___) => _GradientPlaceholder(course: course),
      );
    }
    return _GradientPlaceholder(course: course);
  }
}

class _GradientPlaceholder extends StatelessWidget {
  final Course course;
  const _GradientPlaceholder({required this.course});

  @override
  Widget build(BuildContext context) {
    final initial =
        course.title.trim().isEmpty ? '?' : course.title.trim()[0].toUpperCase();
    return Container(
      decoration: const BoxDecoration(gradient: kBrandGradient),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 48,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
