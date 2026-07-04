import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';

import '../models/models.dart';
import '../services/courses_api.dart';
import '../theme/app_theme.dart';
import '../theme/motion.dart';
import '../theme/responsive.dart';
import '../widgets/app_input.dart';
import '../widgets/aurora_background.dart';
import '../widgets/course_card.dart';
import '../widgets/navbar.dart';
import '../widgets/particle_background.dart';
import '../widgets/skeleton.dart';

/// Course catalog — fully responsive grid (1/2/3/4 cols).
class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key});

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  List<Course> _courses = [];
  bool _loading = true;
  String _search = '';
  String _category = 'All';
  Timer? _debounce;
  List<String> _categories = ['All'];

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _fetch() async {
    setState(() => _loading = true);
    try {
      final courses =
          await CoursesApi.list(category: _category, search: _search);
      final cats = <String>{'All', ...courses.map((c) => c.category)}
          .where((c) => c.isNotEmpty)
          .toList();
      if (!mounted) return;
      setState(() {
        _courses = courses;
        if (cats.length > _categories.length) _categories = cats;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onSearch(String value) {
    _search = value;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _fetch);
  }

  @override
  Widget build(BuildContext context) {
    final pad = responsivePadding(context);
    final hPad = pad.horizontal / 2;

    return AppScaffold(
      body: AuroraBackground(
        child: ParticleBackground(
          child: ResponsiveBuilder(
        builder: (context, size, constraints) {
          final w = constraints.maxWidth;
          final cols = w < 600 ? 1 : (w < 900 ? 2 : (w < 1280 ? 3 : 4));

          return SingleChildScrollView(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: kContentMaxWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Gradient header ──────────────────────────────────
                    Container(
                      width: double.infinity,
                      decoration:
                          BoxDecoration(gradient: kBrandGradient),
                      padding: EdgeInsets.fromLTRB(
                          hPad, size == ScreenSize.mobile ? 24 : 32,
                          hPad, size == ScreenSize.mobile ? 20 : 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Explore Courses',
                            style: TextStyle(
                              fontSize:
                                  size == ScreenSize.mobile ? 24.0 : 30.0,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          )
                              .animate()
                              .fadeIn(duration: Motion.slow)
                              .slideY(begin: 0.2, end: 0, duration: Motion.slow, curve: Motion.standard),
                          const SizedBox(height: 5),
                          const Text(
                            'Find your next skill from expert-led courses.',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                            ),
                          ).animate(delay: Motion.stagger).fadeIn(duration: Motion.slow),
                          const SizedBox(height: 18),
                          AppInput(
                            hint: 'Search courses...',
                            prefix: const Icon(Icons.search,
                                color: AppColors.ink400, size: 20),
                            onChanged: _onSearch,
                          ).animate(delay: Motion.stagger * 2).fadeIn(duration: Motion.slow),
                        ],
                      ),
                    ),

                    // ── Category chips ───────────────────────────────────
                    Padding(
                      padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 6),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final cat in _categories)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: _CategoryChip(
                                  label: cat,
                                  selected: _category == cat,
                                  onTap: () {
                                    setState(() => _category = cat);
                                    _fetch();
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),

                    // ── Grid ─────────────────────────────────────────────
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                          hPad, 10, hPad, size == ScreenSize.mobile ? 24 : 40),
                      child: _loading
                          ? _SkeletonGrid(cols: cols)
                          : _courses.isEmpty
                              ? const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 72),
                                  child: Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.search_off_rounded,
                                            size: 48,
                                            color: AppColors.ink300),
                                        SizedBox(height: 12),
                                        Text(
                                          'No courses found.',
                                          style: TextStyle(
                                              color: AppColors.ink500,
                                              fontSize: 16),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : cols == 1
                                  ? ListView.separated(
                                      shrinkWrap: true,
                                      physics: const NeverScrollableScrollPhysics(),
                                      itemCount: _courses.length,
                                      separatorBuilder: (_, __) => const SizedBox(height: 18),
                                      itemBuilder: (ctx, i) => CourseCard(
                                        course: _courses[i],
                                        index: i,
                                        onTap: () async {
                                          await context.push('/courses/${_courses[i].id}');
                                          _fetch();
                                        },
                                      ),
                                    )
                                  : GridView.builder(
                                      shrinkWrap: true,
                                      physics: const NeverScrollableScrollPhysics(),
                                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: cols,
                                        mainAxisSpacing: 18,
                                        crossAxisSpacing: 18,
                                        childAspectRatio: cols == 2 ? 0.70 : 0.68,
                                      ),
                                      itemCount: _courses.length,
                                      itemBuilder: (ctx, i) => CourseCard(
                                        course: _courses[i],
                                        index: i,
                                        onTap: () async {
                                          await context.push('/courses/${_courses[i].id}');
                                          _fetch();
                                        },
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
    ),
    ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Category chip
// ─────────────────────────────────────────────────────────────────────────────

class _CategoryChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PressableScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: Motion.fast,
        curve: Motion.standard,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          gradient: selected ? kBrandGradient : null,
          color: selected ? null : (isDark ? AppColors.darkSurface : AppColors.surface),
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(
            color: selected ? Colors.transparent : (isDark ? AppColors.darkLine : AppColors.line),
          ),
          boxShadow: selected ? AppShadows.glow : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : (isDark ? Colors.white70 : AppColors.ink700),
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Skeleton grid
// ─────────────────────────────────────────────────────────────────────────────

class _SkeletonGrid extends StatelessWidget {
  final int cols;
  const _SkeletonGrid({required this.cols});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        mainAxisSpacing: 18,
        crossAxisSpacing: 18,
        childAspectRatio: 0.78,
      ),
      itemCount: 6,
      itemBuilder: (_, i) => Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
          boxShadow: AppShadows.card,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Skeleton(height: 140, radius: BorderRadius.zero),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Skeleton(width: 70, height: 13),
                  SizedBox(height: 8),
                  Skeleton(height: 15),
                  SizedBox(height: 5),
                  Skeleton(height: 13),
                  SizedBox(height: 10),
                  Skeleton(width: 100, height: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
