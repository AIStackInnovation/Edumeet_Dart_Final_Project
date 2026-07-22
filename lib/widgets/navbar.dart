import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'app_logo.dart';
import '../services/sound_service.dart';

import '../models/models.dart';
import '../services/auth_provider.dart';
import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';
import '../theme/responsive.dart';
import '../theme/theme_controller.dart';
import 'avatar.dart';
import 'notification_bell.dart';
import 'app_button.dart';
import 'toast.dart';

// ─────────────────────────────────────────────────────────────────────────────
// AppScaffold — THE responsive layout shell
// ─────────────────────────────────────────────────────────────────────────────

class AppScaffold extends StatefulWidget {
  final Widget body;
  final Color? background;
  final StatefulNavigationShell? navigationShell;

  const AppScaffold({
    super.key,
    required this.body,
    this.background,
    this.navigationShell,
  });

  @override
  State<AppScaffold> createState() => _AppScaffoldState();
}

class _AppScaffoldState extends State<AppScaffold> {
  DateTime? _lastBackTime;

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

    final isMobile = Responsive.isMobile(context);
    final isTablet = Responsive.isTablet(context);

    Widget mainScaffold;
    if (isMobile) {
      mainScaffold = _MobileLayout(
        body: widget.body,
        background: widget.background,
        user: user,
        isTeacher: isTeacher,
        location: location,
        navigationShell: widget.navigationShell,
      );
    } else if (isTablet) {
      mainScaffold = _TabletLayout(
        body: widget.body,
        background: widget.background,
        user: user,
        isTeacher: isTeacher,
        location: location,
        navigationShell: widget.navigationShell,
      );
    } else {
      mainScaffold = _DesktopLayout(
        body: widget.body,
        background: widget.background,
        user: user,
        isTeacher: isTeacher,
        location: location,
        navigationShell: widget.navigationShell,
      );
    }

    if (widget.navigationShell != null) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop) return;
          final currentIndex = widget.navigationShell!.currentIndex;
          if (currentIndex != 0) {
            widget.navigationShell!.goBranch(0);
          } else {
            final now = DateTime.now();
            if (_lastBackTime == null || now.difference(_lastBackTime!) > const Duration(seconds: 2)) {
              _lastBackTime = now;
              toast.info('Press back again to exit');
            } else {
              await SystemNavigator.pop();
            }
          }
        },
        child: mainScaffold,
      );
    }

    return mainScaffold;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Mobile layout: AppBar + BottomNavigationBar + Drawer
// ─────────────────────────────────────────────────────────────────────────────

class _MobileLayout extends StatelessWidget {
  final Widget body;
  final Color? background;
  final User? user;
  final bool isTeacher;
  final String location;
  final StatefulNavigationShell? navigationShell;

  const _MobileLayout({
    required this.body,
    required this.background,
    required this.user,
    required this.isTeacher,
    required this.location,
    this.navigationShell,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background ?? AppColors.background,
      appBar: _MobileAppBar(user: user, isMobile: true),
      drawer: _AppDrawer(user: user, isTeacher: isTeacher, location: location, navigationShell: navigationShell),
      body: body,
      bottomNavigationBar: _MobileBottomNav(
        user: user,
        isTeacher: isTeacher,
        location: location,
        navigationShell: navigationShell,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Tablet layout: Top Navbar + Drawer/Sidebar
// ─────────────────────────────────────────────────────────────────────────────

class _TabletLayout extends StatelessWidget {
  final Widget body;
  final Color? background;
  final User? user;
  final bool isTeacher;
  final String location;
  final StatefulNavigationShell? navigationShell;

  const _TabletLayout({
    required this.body,
    required this.background,
    required this.user,
    required this.isTeacher,
    required this.location,
    this.navigationShell,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background ?? AppColors.background,
      appBar: _MobileAppBar(user: user, isMobile: false),
      drawer: _AppDrawer(user: user, isTeacher: isTeacher, location: location, navigationShell: navigationShell),
      body: Row(
        children: [
          Expanded(child: body),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Desktop layout: fixed left sidebar + slim top bar
// ─────────────────────────────────────────────────────────────────────────────

class _DesktopLayout extends StatelessWidget {
  final Widget body;
  final Color? background;
  final User? user;
  final bool isTeacher;
  final String location;
  final StatefulNavigationShell? navigationShell;

  const _DesktopLayout({
    required this.body,
    required this.background,
    required this.user,
    required this.isTeacher,
    required this.location,
    this.navigationShell,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background ?? AppColors.background,
      body: Row(
        children: [
          _DesktopSidebar(
            user: user,
            isTeacher: isTeacher,
            location: location,
            navigationShell: navigationShell,
          ),
          Expanded(
            child: Column(
              children: [
                const Navbar(),
                Expanded(child: body),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Responsive App Drawer for Mobile / Tablet
// ─────────────────────────────────────────────────────────────────────────────

class _AppDrawer extends StatelessWidget {
  final User? user;
  final bool isTeacher;
  final String location;
  final StatefulNavigationShell? navigationShell;

  const _AppDrawer({
    required this.user,
    required this.isTeacher,
    required this.location,
    this.navigationShell,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Drawer(
      backgroundColor: isDark ? AppColors.darkSurface : AppColors.surface,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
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
                    child: const Icon(Icons.school_rounded, color: Colors.white, size: 16),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'EduMeet',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  _SidebarItem(
                    icon: Icons.explore_rounded,
                    label: 'Catalog',
                    active: navigationShell != null ? navigationShell!.currentIndex == 1 : location.startsWith('/catalog'),
                    onTap: () {
                      Navigator.pop(context);
                      if (navigationShell != null) {
                        navigationShell!.goBranch(1);
                      } else {
                        context.go('/catalog');
                      }
                    },
                  ),
                  if (user != null && !isTeacher)
                    _SidebarItem(
                      icon: Icons.library_books_rounded,
                      label: 'Library',
                      active: navigationShell != null ? navigationShell!.currentIndex == 2 : location.startsWith('/library'),
                      onTap: () {
                        Navigator.pop(context);
                        if (navigationShell != null) {
                          navigationShell!.goBranch(2);
                        } else {
                          context.go('/library');
                        }
                      },
                    ),
                  if (isTeacher)
                    _SidebarItem(
                      icon: Icons.dashboard_rounded,
                      label: 'Dashboard',
                      active: navigationShell != null ? navigationShell!.currentIndex == 3 : location.startsWith('/teach'),
                      onTap: () {
                        Navigator.pop(context);
                        if (navigationShell != null) {
                          navigationShell!.goBranch(3);
                        } else {
                          context.go('/teach');
                        }
                      },
                    ),
                  if (user != null) ...[
                    _SidebarItem(
                      icon: Icons.notifications_none_rounded,
                      label: 'Notifications',
                      active: navigationShell != null ? navigationShell!.currentIndex == 4 : location.startsWith('/notifications'),
                      onTap: () {
                        Navigator.pop(context);
                        if (navigationShell != null) {
                          navigationShell!.goBranch(4);
                        } else {
                          context.go('/notifications');
                        }
                      },
                    ),
                    _SidebarItem(
                      icon: Icons.assignment_rounded,
                      label: 'Assignments',
                      active: location.startsWith('/assignments'),
                      onTap: () {
                        Navigator.pop(context);
                        context.push('/assignments');
                      },
                    ),
                    _SidebarItem(
                      icon: Icons.subscriptions_rounded,
                      label: 'Subscriptions',
                      active: location.startsWith('/subscriptions'),
                      onTap: () {
                        Navigator.pop(context);
                        context.push('/subscriptions');
                      },
                    ),
                    _SidebarItem(
                      icon: Icons.forum_rounded,
                      label: 'Q&A Discussions',
                      active: location.startsWith('/workspace'),
                      onTap: () {
                        Navigator.pop(context);
                        context.push('/workspace');
                      },
                    ),
                    _SidebarItem(
                      icon: Icons.person_outline_rounded,
                      label: 'My Profile',
                      active: location.startsWith('/profile'),
                      onTap: () {
                        Navigator.pop(context);
                        context.push('/profile');
                      },
                    ),
                    if (isTeacher)
                      _SidebarItem(
                        icon: Icons.co_present_rounded,
                        label: 'Attendance Logs',
                        active: location.startsWith('/teach/attendance'),
                        onTap: () {
                          Navigator.pop(context);
                          context.push('/teach/attendance');
                        },
                      ),
                  ],
                ],
              ),
            ),
            if (user != null) ...[
              const Divider(),
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    Avatar(
                      name: user!.name,
                      avatarColor: user!.avatarColor,
                      avatarUrl: user!.avatarUrl,
                      size: 36,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user!.name,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            user!.role.name.toUpperCase(),
                            style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.logout_rounded, color: AppColors.error),
                      onPressed: () async {
                        final confirm = await _showLogoutConfirmationDialog(context);
                        if (confirm) {
                          if (context.mounted) {
                            Navigator.pop(context);
                            await context.read<AuthProvider>().logout();
                            if (context.mounted) context.go('/');
                          }
                        }
                      },
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Desktop sidebar
// ─────────────────────────────────────────────────────────────────────────────

class _DesktopSidebar extends StatelessWidget {
  final User? user;
  final bool isTeacher;
  final String location;
  final StatefulNavigationShell? navigationShell;

  const _DesktopSidebar({
    required this.user,
    required this.isTeacher,
    required this.location,
    this.navigationShell,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: kSidebarWidth,
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.surface,
        border: Border(
          right: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.border,
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: InkWell(
                onTap: () {
                  if (navigationShell != null) {
                    navigationShell!.goBranch(0);
                  } else {
                    context.go('/home');
                  }
                },
                borderRadius: BorderRadius.circular(8),
                child: Row(
                  children: [
                    const AppLogo(size: 32),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Edu',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: isDark ? const Color(0xFFE5E9F2) : const Color(0xFF0F172A),
                              fontFamily: GoogleFonts.inter().fontFamily,
                            ),
                          ),
                          ShaderMask(
                            shaderCallback: (bounds) => kBrandGradient.createShader(bounds),
                            child: Text(
                              'Meet',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                fontFamily: GoogleFonts.inter().fontFamily,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  _SidebarItem(
                    icon: Icons.explore_rounded,
                    label: 'Catalog',
                    active: navigationShell != null ? navigationShell!.currentIndex == 1 : location.startsWith('/catalog'),
                    onTap: () {
                      if (navigationShell != null) {
                        navigationShell!.goBranch(1);
                      } else {
                        context.go('/catalog');
                      }
                    },
                  ),
                  if (user != null && !isTeacher)
                    _SidebarItem(
                      icon: Icons.library_books_rounded,
                      label: 'Library',
                      active: navigationShell != null ? navigationShell!.currentIndex == 2 : location.startsWith('/library'),
                      onTap: () {
                        if (navigationShell != null) {
                          navigationShell!.goBranch(2);
                        } else {
                          context.go('/library');
                        }
                      },
                    ),
                  if (isTeacher)
                    _SidebarItem(
                      icon: Icons.dashboard_rounded,
                      label: 'Dashboard',
                      active: navigationShell != null ? navigationShell!.currentIndex == 3 : location.startsWith('/teach'),
                      onTap: () {
                        if (navigationShell != null) {
                          navigationShell!.goBranch(3);
                        } else {
                          context.go('/teach');
                        }
                      },
                    ),
                  if (user != null) ...[
                    _SidebarItem(
                      icon: Icons.notifications_none_rounded,
                      label: 'Notifications',
                      active: navigationShell != null ? navigationShell!.currentIndex == 4 : location.startsWith('/notifications'),
                      onTap: () {
                        if (navigationShell != null) {
                          navigationShell!.goBranch(4);
                        } else {
                          context.go('/notifications');
                        }
                      },
                    ),
                    _SidebarItem(
                      icon: Icons.assignment_rounded,
                      label: 'Assignments',
                      active: location.startsWith('/assignments'),
                      onTap: () => context.push('/assignments'),
                    ),
                    _SidebarItem(
                      icon: Icons.subscriptions_rounded,
                      label: 'Subscriptions',
                      active: location.startsWith('/subscriptions'),
                      onTap: () => context.push('/subscriptions'),
                    ),
                    _SidebarItem(
                      icon: Icons.forum_rounded,
                      label: 'Q&A Discussions',
                      active: location.startsWith('/workspace'),
                      onTap: () => context.push('/workspace'),
                    ),
                    _SidebarItem(
                      icon: Icons.person_outline_rounded,
                      label: 'My Profile',
                      active: location.startsWith('/profile'),
                      onTap: () => context.push('/profile'),
                    ),
                    if (isTeacher)
                      _SidebarItem(
                        icon: Icons.co_present_rounded,
                        label: 'Attendance Logs',
                        active: location.startsWith('/teach/attendance'),
                        onTap: () => context.push('/teach/attendance'),
                      ),
                  ],
                ],
              ),
            ),
            if (user != null) ...[
              const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => context.push('/profile'),
                        borderRadius: BorderRadius.circular(8),
                        child: Row(
                          children: [
                            Avatar(
                              name: user!.name,
                              avatarColor: user!.avatarColor,
                              avatarUrl: user!.avatarUrl,
                              size: 32,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user!.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                                  Text(
                                    user!.role.name.toUpperCase(),
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () async {
                        final confirm = await _showLogoutConfirmationDialog(context);
                        if (confirm) {
                          if (context.mounted) {
                            await context.read<AuthProvider>().logout();
                            if (context.mounted) context.go('/');
                          }
                        }
                      },
                      icon: Icon(
                        Icons.logout_rounded,
                        color: AppColors.textSecondary,
                        size: 16,
                      ),
                      tooltip: 'Log out',
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: InkWell(
        onTap: () {
          onTap();
        },
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: active
                ? AppColors.primary.withOpacity(0.08)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: active ? AppColors.primary : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                    color: active ? AppColors.primary : (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Top Navbar for Desktop
// ─────────────────────────────────────────────────────────────────────────────

class Navbar extends StatelessWidget implements PreferredSizeWidget {
  const Navbar({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Material(
      color: isDark ? AppColors.darkSurface : AppColors.surface,
      elevation: 0,
      child: Container(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.border)),
        ),
        height: 60,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(
          children: [
            const Spacer(),
            const ThemeToggle(),
            const SizedBox(width: 12),
            if (user != null) ...[
              const NotificationBell(),
              const SizedBox(width: 12),
              _AvatarMenu(user: user, showLibrary: user.role == Role.student),
            ] else ...[
              TextButton(
                onPressed: () => context.go('/login'),
                child: const Text('Log in'),
              ),
              const SizedBox(width: 12),
              AppButton(
                size: ButtonSize.sm,
                onPressed: () => context.go('/signup'),
                child: const Text('Sign up'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Mobile / Tablet AppBar with Drawer Hamburger
// ─────────────────────────────────────────────────────────────────────────────

class _MobileAppBar extends StatelessWidget implements PreferredSizeWidget {
  final User? user;
  final bool isMobile;

  const _MobileAppBar({this.user, required this.isMobile});

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final showText = user != null ? screenWidth > 340 : screenWidth > 430;

    return AppBar(
      backgroundColor: isDark ? AppColors.darkSurface : AppColors.surface,
      elevation: 0,
      centerTitle: false,
      titleSpacing: 8,
      leading: IconButton(
        icon: const Icon(Icons.menu_rounded),
        onPressed: () {
          Scaffold.of(context).openDrawer();
        },
      ),
      title: InkWell(
        onTap: () => context.go('/'),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(size: 32),
            if (showText) ...[
              const SizedBox(width: 8),
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Edu',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: isDark ? const Color(0xFFE5E9F2) : const Color(0xFF0F172A),
                        fontFamily: GoogleFonts.inter().fontFamily,
                      ),
                    ),
                    ShaderMask(
                      shaderCallback: (bounds) => kBrandGradient.createShader(bounds),
                      child: Text(
                        'Meet',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          fontFamily: GoogleFonts.inter().fontFamily,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        const ThemeToggle(),
        const SizedBox(width: 8),
        if (user != null) ...[
          const NotificationBell(),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: _AvatarMenu(user: user!, showLibrary: user!.role == Role.student),
          ),
        ] else ...[
          TextButton(
            onPressed: () => context.go('/login'),
            child: const Text('Log in', style: TextStyle(fontSize: 13)),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: AppButton(
              size: ButtonSize.sm,
              onPressed: () => context.go('/signup'),
              child: const Text('Sign up'),
            ),
          ),
        ],
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Mobile Bottom Navigation Bar
// ─────────────────────────────────────────────────────────────────────────────

class _MobileBottomNav extends StatelessWidget {
  final User? user;
  final bool isTeacher;
  final String location;
  final StatefulNavigationShell? navigationShell;

  const _MobileBottomNav({
    required this.user,
    required this.isTeacher,
    required this.location,
    this.navigationShell,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final items = <_BottomNavItem>[
      _BottomNavItem(
        icon: Icons.home_rounded,
        label: 'Home',
        active: navigationShell != null ? navigationShell!.currentIndex == 0 : (location == '/' || location == '/home'),
        onTap: () {
          if (navigationShell != null) {
            navigationShell!.goBranch(0);
          } else {
            context.go('/home');
          }
        },
      ),
      _BottomNavItem(
        icon: Icons.explore_rounded,
        label: 'Catalog',
        active: navigationShell != null ? navigationShell!.currentIndex == 1 : location.startsWith('/catalog'),
        onTap: () {
          if (navigationShell != null) {
            navigationShell!.goBranch(1);
          } else {
            context.go('/catalog');
          }
        },
      ),
      if (user != null && !isTeacher)
        _BottomNavItem(
          icon: Icons.library_books_rounded,
          label: 'Library',
          active: navigationShell != null ? navigationShell!.currentIndex == 2 : location.startsWith('/library'),
          onTap: () {
            if (navigationShell != null) {
              navigationShell!.goBranch(2);
            } else {
              context.go('/library');
            }
          },
        ),
      if (isTeacher)
        _BottomNavItem(
          icon: Icons.dashboard_rounded,
          label: 'Teach',
          active: navigationShell != null ? navigationShell!.currentIndex == 3 : location.startsWith('/teach'),
          onTap: () {
            if (navigationShell != null) {
              navigationShell!.goBranch(3);
            } else {
              context.go('/teach');
            }
          },
        ),
      if (user != null)
        _BottomNavItem(
          icon: Icons.notifications_none_rounded,
          label: 'Alerts',
          active: navigationShell != null ? navigationShell!.currentIndex == 4 : location.startsWith('/notifications'),
          onTap: () {
            if (navigationShell != null) {
              navigationShell!.goBranch(4);
            } else {
              context.go('/notifications');
            }
          },
        ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.surface,
        border: Border(top: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: items.map((item) => _BottomNavTile(item: item)).toList(),
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _BottomNavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });
}

class _BottomNavTile extends StatelessWidget {
  final _BottomNavItem item;

  const _BottomNavTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final activeColor = AppColors.primary;
    final inactiveColor = AppColors.textSecondary;

    return Semantics(
      label: item.label,
      button: true,
      child: GestureDetector(
        onTap: () {
          SoundService.playClick();
          item.onTap();
        },
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                item.icon,
                size: 22,
                color: item.active ? activeColor : inactiveColor,
              ),
              const SizedBox(height: 4),
              Text(
                item.label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: item.active ? FontWeight.w600 : FontWeight.w500,
                  color: item.active ? activeColor : inactiveColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Avatar popup menu
// ─────────────────────────────────────────────────────────────────────────────

class _AvatarMenu extends StatelessWidget {
  final User user;
  final bool showLibrary;

  const _AvatarMenu({required this.user, required this.showLibrary});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return PopupMenuButton<String>(
      offset: const Offset(0, 44),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      color: isDark ? AppColors.darkSurface : AppColors.surface,
      elevation: 8,
      onSelected: (value) async {
        if (value == 'profile') context.push('/profile');
        if (value == 'library') context.go('/library');
        if (value == 'notifications') context.push('/notifications');
        if (value == 'logout') {
          final confirm = await _showLogoutConfirmationDialog(context);
          if (confirm) {
            if (context.mounted) {
              await context.read<AuthProvider>().logout();
              if (context.mounted) context.go('/');
            }
          }
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                user.email,
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'profile', child: Row(
          children: [
            Icon(Icons.person_outline_rounded, size: 18),
            SizedBox(width: 10),
            Text('My Profile'),
          ],
        )),
        if (showLibrary)
          const PopupMenuItem(value: 'library', child: Text('My Library')),
        const PopupMenuItem(value: 'notifications', child: Text('Notifications')),
        PopupMenuItem(
          value: 'logout',
          child: Text(
            'Log out',
            style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w600),
          ),
        ),
      ],
      child: Avatar(
        name: user.name,
        avatarColor: user.avatarColor,
        avatarUrl: user.avatarUrl,
        size: 34,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Theme Toggle Button
// ─────────────────────────────────────────────────────────────────────────────

class ThemeToggle extends StatelessWidget {
  const ThemeToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final themeCtrl = context.watch<ThemeController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: () => themeCtrl.toggleTheme(context),
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: Icon(
            isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            key: ValueKey(isDark),
            color: isDark ? const Color(0xFFFBBF24) : AppColors.textSecondary,
            size: 20,
          ),
        ),
      ),
    );
  }
}

Future<bool> _showLogoutConfirmationDialog(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return await showDialog<bool>(
    context: context,
    builder: (BuildContext context) {
      return AlertDialog(
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        title: Text(
          'Log Out',
          style: TextStyle(
            color: isDark ? Colors.white : AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Are you sure you want to log out?',
          style: TextStyle(
            color: isDark ? Colors.white70 : AppColors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'No',
              style: TextStyle(
                color: isDark ? Colors.white60 : AppColors.textSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(
              'Yes',
              style: TextStyle(
                color: AppColors.error,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      );
    },
  ) ?? false;
}
