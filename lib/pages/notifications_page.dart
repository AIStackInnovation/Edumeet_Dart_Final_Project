import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';

import '../models/models.dart';
import '../services/courses_api.dart';
import '../theme/app_theme.dart';
import '../theme/responsive.dart';
import '../widgets/aurora_background.dart';
import '../widgets/glass_card.dart';
import '../widgets/navbar.dart';
import '../widgets/spinner.dart';
import '../widgets/toast.dart';

/// Full notifications list — ListView body directly, overflow-safe.
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  List<AppNotification> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    try {
      final res = await NotificationsApi.list();
      if (!mounted) return;
      setState(() {
        _items = res.notifications;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markRead(AppNotification n) async {
    if (n.isRead) return;
    try {
      await NotificationsApi.markRead(n.id);
      await _fetch();
    } catch (_) {}
  }

  Future<void> _markAll() async {
    try {
      await NotificationsApi.markAllRead();
      await _fetch();
    } catch (_) {}
  }

  Future<void> _clear() async {
    try {
      await NotificationsApi.clear();
      if (!mounted) return;
      setState(() => _items = []);
      toast.success('Notifications cleared');
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final pad = responsivePadding(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AppScaffold(
      body: AuroraBackground(
        child: _loading
            ? const Center(child: Spinner(size: 32))
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 800),
                  child: ListView.builder(
                    padding: pad,
                    itemCount: _items.isEmpty ? 2 : _items.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 16.0),
                          child: Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Notifications',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: _markAll,
                                child: const Text('Mark read', style: TextStyle(fontSize: 12)),
                              ),
                              const SizedBox(width: 8),
                              TextButton(
                                onPressed: _clear,
                                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                                child: const Text('Clear all', style: TextStyle(fontSize: 12)),
                              ),
                            ],
                          ),
                        );
                      }

                      if (_items.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 64),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.notifications_off_outlined,
                                  size: 48,
                                  color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'No notifications yet',
                                  style: TextStyle(fontSize: 16),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      final n = _items[index - 1];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _NotificationTile(
                          notification: n,
                          onTap: () {
                            _markRead(n);
                            if (n.lectureId != null) {
                              final router = GoRouter.of(context);
                              LecturesApi.access(n.lectureId!)
                                  .then((accessRes) {
                                final l = accessRes.lecture;
                                if (l.type == LectureType.live ||
                                    l.type == LectureType.stream) {
                                  router.go('/live/${l.id}');
                                } else {
                                  router.go('/lectures/${l.id}');
                                }
                              }).catchError((_) {
                                router.go('/lectures/${n.lectureId}');
                              });
                            } else {
                              final parts = (n.body ?? '').split('|');
                              if (parts.length > 1) {
                                final path = parts[1].trim();
                                if (path.startsWith('/')) {
                                  context.go(path);
                                }
                              }
                            }
                          },
                        )
                            .animate(delay: Duration(milliseconds: 30 * (index - 1)))
                            .fadeIn(duration: 350.ms)
                            .slideY(begin: 0.08, end: 0, curve: Curves.easeOutCubic),
                      );
                    },
                  ),
                ),
              ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final AppNotification notification;
  final VoidCallback onTap;

  const _NotificationTile({required this.notification, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final parts = (n.body ?? '').split('|');
    final body = parts.first.trim();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Semantics(
      label: n.title,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: n.isRead
                ? (isDark ? AppColors.darkSurface : AppColors.surface)
                : (isDark ? AppColors.darkSurface.withOpacity(0.8) : AppColors.brand50.withOpacity(0.6)),
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: n.isRead
                  ? (isDark ? AppColors.darkBorder : AppColors.border)
                  : AppColors.primary.withOpacity(0.3),
            ),
            boxShadow: AppShadows.card,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: n.isRead ? null : kBrandGradient,
                  color: n.isRead ? (isDark ? AppColors.darkBorder : const Color(0xFFF1F5F9)) : null,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.notifications_rounded,
                  color: n.isRead
                      ? (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary)
                      : Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      n.title,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: n.isRead
                            ? (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary)
                            : AppColors.primary,
                      ),
                    ),
                    if (body.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        body,
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (!n.isRead)
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
