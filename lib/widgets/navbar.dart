import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/auth_provider.dart';
import '../theme/app_theme.dart';
import 'avatar.dart';
import 'notification_bell.dart';

/// Top navigation bar — ported from components/Navbar.tsx.
class Navbar extends StatelessWidget implements PreferredSizeWidget {
  const Navbar({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final isTeacher =
        user != null && (user.role == Role.teacher || user.role == Role.admin);
    String location = '/';
    try {
      location = GoRouterState.of(context).uri.path;
    } catch (_) {}

    return Material(
      color: AppColors.surface,
      elevation: 0,
      child: Container(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.line)),
        ),
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
            InkWell(
              onTap: () => context.go('/'),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      gradient: kBrandGradient,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(Icons.school_rounded,
                        color: Colors.white, size: 18),
                  ),
                  const SizedBox(width: 8),
                  ShaderMask(
                    shaderCallback: (b) => kBrandGradient.createShader(b),
                    child: const Text(
                      'EduMeet',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 32),
            _NavLink(
              label: 'Catalog',
              active: location.startsWith('/catalog'),
              onTap: () => context.go('/catalog'),
            ),
            if (user != null)
              _NavLink(
                label: 'Library',
                active: location.startsWith('/library'),
                onTap: () => context.go('/library'),
              ),
            if (isTeacher)
              _NavLink(
                label: 'Teach',
                active: location.startsWith('/teach'),
                onTap: () => context.go('/teach'),
              ),
            const SizedBox(width: 8),
            if (user != null) ...[
              const NotificationBell(),
              const SizedBox(width: 8),
              _AvatarMenu(user: user),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () async {
                  await context.read<AuthProvider>().logout();
                  if (context.mounted) context.go('/');
                },
                child: const Text('Log out', style: TextStyle(color: AppColors.ink500)),
              ),
            ] else ...[
              TextButton(
                onPressed: () => context.go('/login'),
                child: const Text('Log in'),
              ),
              const SizedBox(width: 4),
              FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: AppColors.brand600),
                onPressed: () => context.go('/signup'),
                child: const Text('Sign up'),
              ),
            ],
          ],
        ),
      ),
    ),
  );
  }
}

class _NavLink extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _NavLink(
      {required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: active ? AppColors.brand600 : AppColors.ink600,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
    );
  }
}

class _AvatarMenu extends StatelessWidget {
  final User user;
  const _AvatarMenu({required this.user});

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      offset: const Offset(0, 48),
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onSelected: (value) async {
        if (value == 'library') context.go('/library');
        if (value == 'notifications') context.go('/notifications');
        if (value == 'logout') {
          await context.read<AuthProvider>().logout();
          if (context.mounted) context.go('/');
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(user.name,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, color: AppColors.ink900)),
              Text(user.email,
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.ink500)),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'library', child: Text('My Library')),
        const PopupMenuItem(
            value: 'notifications', child: Text('Notifications')),
        const PopupMenuItem(value: 'logout', child: Text('Log out')),
      ],
      child: Avatar(name: user.name, avatarColor: user.avatarColor, size: 36),
    );
  }
}

/// Standard page shell: Navbar + body. Mirrors the React layout where the
/// Navbar is rendered on every route except `/live/*`.
class AppScaffold extends StatelessWidget {
  final Widget body;
  final Color? background;
  const AppScaffold({super.key, required this.body, this.background});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background ?? AppColors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            const Navbar(),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}
