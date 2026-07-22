import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/courses_api.dart';
import '../services/auth_provider.dart';
import '../theme/app_theme.dart';
import '../theme/responsive.dart';
import '../widgets/app_input.dart';
import '../widgets/aurora_background.dart';
import '../widgets/course_card.dart';
import '../widgets/navbar.dart';
import '../widgets/skeleton.dart';
import '../services/socket_service.dart';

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
    _listenSocket();
  }

  void _listenSocket() {
    try {
      getSocket().on('course:created', (_) {
        if (mounted) _fetch();
      });
      getSocket().on('course:updated', (_) {
        if (mounted) _fetch();
      });
      getSocket().on('course:deleted', (_) {
        if (mounted) _fetch();
      });
      getSocket().on('enrollment:changed', (_) {
        if (mounted) _fetch();
      });
    } catch (e) {
      debugPrint('[Socket] CatalogPage error: $e');
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    try {
      getSocket().off('course:created');
      getSocket().off('course:updated');
      getSocket().off('course:deleted');
      getSocket().off('enrollment:changed');
    } catch (_) {}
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
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      body: SafeArea(
        child: ResponsiveBuilder(
          builder: (context, size, constraints) {
            final w = constraints.maxWidth;
            final cols = w < 600 ? 1 : (w < 900 ? 2 : (w < 1280 ? 3 : 4));
            const hPad = 16.0;

            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    // ── Compact gradient header (72px) ────────────────────
                    Container(
                      width: double.infinity,
                      height: 72,
                      decoration: BoxDecoration(gradient: kBrandGradient),
                      padding: EdgeInsets.symmetric(horizontal: hPad),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Icon(Icons.explore_rounded,
                              color: Colors.white70, size: 20),
                          const SizedBox(width: 10),
                          const Text(
                            'Explore Courses',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: AppInput(
                              hint: 'Search courses...',
                              prefix: const Icon(Icons.search,
                                  color: AppColors.ink400, size: 18),
                              onChanged: _onSearch,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // ── Category chips ────────────────────────────────────
                    Padding(
                      padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 4),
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
                          hPad, 10, hPad, size == ScreenSize.mobile ? 20 : 32),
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
                                          final loggedIn = Provider.of<AuthProvider>(context, listen: false).isAuthenticated;
                                          if (!loggedIn) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(
                                                content: Text('Please log in to view this course'),
                                                duration: Duration(seconds: 2),
                                              ),
                                            );
                                            context.push('/login?redirect=${Uri.encodeComponent('/courses/${_courses[i].id}')}');
                                            return;
                                          }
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
                                          final loggedIn = Provider.of<AuthProvider>(context, listen: false).isAuthenticated;
                                          if (!loggedIn) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(
                                                content: Text('Please log in to view this course'),
                                                duration: Duration(seconds: 2),
                                              ),
                                            );
                                            context.push('/login?redirect=${Uri.encodeComponent('/courses/${_courses[i].id}')}');
                                            return;
                                          }
                                          await context.push('/courses/${_courses[i].id}');
                                          _fetch();
                                        },
                                      ),
                                    ),
                    ),
                ],
              ),
            );
          },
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
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          gradient: selected ? kBrandGradient : null,
          color: selected ? null : AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(
            color: selected ? Colors.transparent : AppColors.borderOf(context),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppColors.primaryTextOf(context),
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
