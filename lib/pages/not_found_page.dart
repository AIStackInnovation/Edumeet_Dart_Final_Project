import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_theme.dart';
import '../theme/motion.dart';
import '../widgets/app_button.dart';
import '../widgets/aurora_background.dart';
import '../widgets/navbar.dart';
import '../widgets/shared_widgets.dart';

/// 404 — floating blobs + particles, animated 404 text.
class NotFoundPage extends StatelessWidget {
  const NotFoundPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AppScaffold(
      body: AuroraBackground(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GradientText(
                '404',
                style: const TextStyle(
                  fontSize: 100,
                  fontWeight: FontWeight.w800,
                  height: 1.0,
                ),
              )
                  .animate()
                  .scale(
                    begin: const Offset(0.8, 0.8),
                    end: const Offset(1.0, 1.0),
                    duration: 600.ms,
                    curve: Curves.easeOutBack,
                  )
                  .fadeIn(duration: 400.ms),
              const SizedBox(height: 12),
              Text(
                "This page doesn't exist.",
                style: TextStyle(
                  fontSize: 18,
                  color: isDark ? Colors.white70 : AppColors.textSecondary,
                ),
              )
                  .animate(delay: 200.ms)
                  .fadeIn(duration: 400.ms)
                  .slideY(begin: 0.2, end: 0, duration: 400.ms),
              const SizedBox(height: 8),
              Text(
                'The page you\'re looking for has moved or never existed.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                ),
              )
                  .animate(delay: 300.ms)
                  .fadeIn(duration: 400.ms),
              const SizedBox(height: 28),
              AppButton(
                icon: Icons.home_rounded,
                size: ButtonSize.lg,
                onPressed: () => context.go('/'),
                child: const Text('Back home'),
              )
                  .animate(delay: 400.ms)
                  .fadeIn(duration: 400.ms)
                  .slideY(begin: 0.2, end: 0, duration: 400.ms),
            ],
          ),
        ),
      ),
    );
  }
}
