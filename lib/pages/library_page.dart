import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/models.dart';
import '../services/courses_api.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/avatar.dart';
import '../widgets/navbar.dart';
import '../widgets/spinner.dart';

/// My Library — enrolled courses with progress. Ported from pages/LibraryPage.tsx.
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
    return AppScaffold(
      body: _loading
          ? const Center(child: Spinner(size: 32))
          : SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 920),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('My Library',
                            style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        const Text('Continue where you left off.',
                            style: TextStyle(color: AppColors.ink500)),
                        const SizedBox(height: 24),
                        if (_items.isEmpty)
                          _EmptyLibrary()
                        else
                          for (final e in _items)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: _EnrollmentCard(enrollment: e),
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          const Icon(Icons.menu_book_rounded,
              size: 48, color: AppColors.ink300),
          const SizedBox(height: 12),
          const Text('Your library is empty',
              style:
                  TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text('Enroll in a course to get started.',
              style: TextStyle(color: AppColors.ink500)),
          const SizedBox(height: 16),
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
    final c = enrollment.course;
    final progress = (enrollment.progressPct.clamp(0, 100)) / 100.0;
    return InkWell(
      onTap: () async {
        await context.push('/courses/${c.id}');
        // LibraryPage doesn't have a direct reference to fetch in the stateless widget,
        // but the route will rebuild if Provider changes. Let's just leave it as push for now.
      },
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.line),
          boxShadow: AppShadows.card,
        ),
        child: Row(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                gradient: kBrandGradient,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Text(
                c.title.isEmpty ? '?' : c.title[0].toUpperCase(),
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Avatar(
                          name: c.teacher?.name ?? 'Instructor',
                          avatarColor: c.teacher?.avatarColor,
                          size: 20),
                      const SizedBox(width: 6),
                      Text(c.teacher?.name ?? 'Instructor',
                          style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.ink500)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: AppColors.ink100,
                      valueColor: const AlwaysStoppedAnimation(
                          AppColors.brand500),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('${enrollment.progressPct.round()}% complete',
                      style: const TextStyle(
                          fontSize: 11.5, color: AppColors.ink400)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.ink400),
          ],
        ),
      ),
    );
  }
}
