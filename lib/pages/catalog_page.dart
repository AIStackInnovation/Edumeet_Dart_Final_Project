import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/models.dart';
import '../services/courses_api.dart';
import '../theme/app_theme.dart';
import '../widgets/app_input.dart';
import '../widgets/course_card.dart';
import '../widgets/navbar.dart';
import '../widgets/skeleton.dart';

/// Course catalog with search + category filter — ported from pages/CatalogPage.tsx.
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
        // Only widen the category list (don't shrink while filtering).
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
    return AppScaffold(
      body: LayoutBuilder(builder: (context, constraints) {
        final width = constraints.maxWidth;
        final cols = width > 1100
            ? 3
            : width > 720
                ? 2
                : 1;
        return SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 20, vertical: 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Explore courses',
                        style: TextStyle(
                            fontSize: 28, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    const Text('Find your next skill from expert-led courses.',
                        style: TextStyle(color: AppColors.ink500)),
                    const SizedBox(height: 20),
                    AppInput(
                      hint: 'Search courses...',
                      prefix: const Icon(Icons.search,
                          color: AppColors.ink400),
                      onChanged: _onSearch,
                    ),
                    const SizedBox(height: 14),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final cat in _categories)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(cat),
                                selected: _category == cat,
                                onSelected: (_) {
                                  setState(() => _category = cat);
                                  _fetch();
                                },
                                selectedColor: AppColors.brand500,
                                labelStyle: TextStyle(
                                  color: _category == cat
                                      ? Colors.white
                                      : AppColors.ink700,
                                  fontWeight: FontWeight.w600,
                                ),
                                backgroundColor: AppColors.surface,
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(999),
                                  side: const BorderSide(
                                      color: AppColors.line),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (_loading)
                      GridView.count(
                        crossAxisCount: cols,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 18,
                        crossAxisSpacing: 18,
                        childAspectRatio: 0.78,
                        children: List.generate(
                          6,
                          (_) => Container(
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.xl2),
                              border:
                                  Border.all(color: AppColors.line),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                const Skeleton(
                                    height: 150,
                                    radius: BorderRadius.zero),
                                Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: const [
                                      Skeleton(width: 80, height: 14),
                                      SizedBox(height: 10),
                                      Skeleton(height: 16),
                                      SizedBox(height: 8),
                                      Skeleton(width: 120, height: 14),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    else if (_courses.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 60),
                        child: Center(
                          child: Text('No courses found.',
                              style:
                                  TextStyle(color: AppColors.ink500)),
                        ),
                      )
                    else
                      GridView.count(
                        crossAxisCount: cols,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 18,
                        crossAxisSpacing: 18,
                        childAspectRatio: 0.78,
                        children: [
                          for (final c in _courses)
                            CourseCard(
                              course: c,
                              onTap: () async {
                                await context.push('/courses/${c.id}');
                                _fetch();
                              },
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
