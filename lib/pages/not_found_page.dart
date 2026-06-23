import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/navbar.dart';

/// 404 — ported from pages/NotFoundPage.tsx.
class NotFoundPage extends StatelessWidget {
  const NotFoundPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ShaderMask(
              shaderCallback: (b) => kBrandGradient.createShader(b),
              child: const Text(
                '404',
                style: TextStyle(
                    fontSize: 96,
                    fontWeight: FontWeight.w900,
                    color: Colors.white),
              ),
            ),
            const SizedBox(height: 8),
            const Text("This page doesn't exist.",
                style: TextStyle(fontSize: 18, color: AppColors.ink600)),
            const SizedBox(height: 20),
            AppButton(
              icon: Icons.home_rounded,
              onPressed: () => context.go('/'),
              child: const Text('Back home'),
            ),
          ],
        ),
      ),
    );
  }
}
