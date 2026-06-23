import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../services/auth_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/aurora_background.dart';
import '../widgets/navbar.dart';

/// Marketing landing page — ported from pages/LandingPage.tsx.
class LandingPage extends StatelessWidget {
  const LandingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final loggedIn = context.watch<AuthProvider>().isAuthenticated;
    return AppScaffold(
      body: AuroraBackground(
        child: SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 24, vertical: 56),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.brand50,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AppColors.brand100),
                      ),
                      child: const Text(
                        '\u2728  Learn live. Learn together.',
                        style: TextStyle(
                            color: AppColors.brand700,
                            fontWeight: FontWeight.w600),
                      ),
                    ).animate().fadeIn().slideY(begin: 0.3, end: 0),
                    const SizedBox(height: 24),
                    ShaderMask(
                      shaderCallback: (b) => kBrandGradient.createShader(b),
                      child: const Text(
                        'Master new skills with\nlive interactive classes',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 44,
                          height: 1.1,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ).animate(delay: 100.ms).fadeIn().slideY(begin: 0.3, end: 0),
                    const SizedBox(height: 18),
                    const SizedBox(
                      width: 620,
                      child: Text(
                        'EduMeet brings teachers and students together with live video classrooms, recorded lessons, and a beautiful course catalog \u2014 all in one place.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 17,
                            color: AppColors.ink600,
                            height: 1.5),
                      ),
                    ).animate(delay: 200.ms).fadeIn(),
                    const SizedBox(height: 30),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      alignment: WrapAlignment.center,
                      children: [
                        AppButton(
                          size: ButtonSize.lg,
                          icon: Icons.explore_rounded,
                          onPressed: () => context.go('/catalog'),
                          child: const Text('Browse Catalog'),
                        ),
                        if (!loggedIn)
                          AppButton(
                            size: ButtonSize.lg,
                            variant: ButtonVariant.secondary,
                            onPressed: () => context.go('/signup'),
                            child: const Text('Get Started Free'),
                          ),
                      ],
                    ).animate(delay: 300.ms).fadeIn(),
                    const SizedBox(height: 64),
                    Wrap(
                      spacing: 20,
                      runSpacing: 20,
                      alignment: WrapAlignment.center,
                      children: const [
                        _Feature(
                          icon: Icons.videocam_rounded,
                          title: 'Live Classrooms',
                          body:
                              'Join real-time video classes with screen sharing, chat, and hand raising.',
                        ),
                        _Feature(
                          icon: Icons.play_circle_fill_rounded,
                          title: 'Recorded Lessons',
                          body:
                              'Watch on your own schedule with high-quality recorded video lectures.',
                        ),
                        _Feature(
                          icon: Icons.workspace_premium_rounded,
                          title: 'Expert Teachers',
                          body:
                              'Learn from instructors who craft rich, structured courses.',
                        ),
                      ],
                    ).animate(delay: 400.ms).fadeIn(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Feature extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  const _Feature(
      {required this.icon, required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 300,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: kBrandGradient,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: Colors.white),
          ),
          const SizedBox(height: 14),
          Text(title,
              style: const TextStyle(
                  fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(body,
              style: const TextStyle(
                  fontSize: 14, color: AppColors.ink500, height: 1.5)),
        ],
      ),
    );
  }
}
