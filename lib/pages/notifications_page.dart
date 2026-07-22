import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/models.dart';
import '../services/courses_api.dart';
import '../theme/app_theme.dart';
import '../theme/responsive.dart';
import '../widgets/aurora_background.dart';
import '../widgets/navbar.dart';
import '../widgets/spinner.dart';
import '../widgets/toast.dart';

import 'package:provider/provider.dart';
import '../services/notifications_provider.dart';

/// Full notifications list — ListView body directly, overflow-safe.
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<NotificationsProvider>().fetch();
    });
  }

  void _handleNavigation(BuildContext context, AppNotification n) {
    if (n.lectureId != null) {
      final router = GoRouter.of(context);
      LecturesApi.access(n.lectureId!).then((accessRes) {
        final l = accessRes.lecture;
        if (l.type == LectureType.live ||
            l.type == LectureType.stream) {
          router.push('/live/${l.id}');
        } else {
          router.push('/lectures/${l.id}');
        }
      }).catchError((_) {
        router.push('/lectures/${n.lectureId}');
      });
    } else {
      final parts = (n.body ?? '').split('|');
      if (parts.length > 1) {
        final path = parts[1].trim();
        if (path.startsWith('/')) {
          GoRouter.of(context).push(path);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = responsivePadding(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final provider = context.watch<NotificationsProvider>();
    final newItems = provider.items.where((e) => !e.isRead).toList();
    final earlierItems = provider.items.where((e) => e.isRead).toList();

    final listWidgets = <Widget>[];

    // Compact 72px header
    listWidgets.add(
      Container(
        height: 72,
        decoration: BoxDecoration(gradient: kBrandGradient),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(Icons.notifications_rounded,
                color: Colors.white70, size: 20),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Notifications',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            TextButton(
              onPressed: provider.markAllRead,
              style: TextButton.styleFrom(foregroundColor: Colors.white70),
              child: const Text('Mark all read', style: TextStyle(fontSize: 12)),
            ),
            TextButton(
              onPressed: provider.clear,
              style: TextButton.styleFrom(foregroundColor: Colors.white38),
              child: const Text('Clear all', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ),
    );
    listWidgets.add(const SizedBox(height: 16));

    if (provider.isLoading && provider.items.isEmpty) {
      listWidgets.add(
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 64),
          child: Center(child: Spinner(size: 32)),
        ),
      );
    } else if (provider.items.isEmpty) {
      listWidgets.add(
        Padding(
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
        ),
      );
    } else {
      if (newItems.isNotEmpty) {
        listWidgets.add(
          const Padding(
            padding: EdgeInsets.only(bottom: 10, top: 6),
            child: Text(
              'New',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.primary),
            ),
          ),
        );
        for (var i = 0; i < newItems.length; i++) {
          final n = newItems[i];
          listWidgets.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _NotificationTile(
                notification: n,
                onTap: () {
                  provider.markRead(n.id);
                  _handleNavigation(context, n);
                },
              ),
            ),
          );
        }
      }

      if (earlierItems.isNotEmpty) {
        listWidgets.add(
          const Padding(
            padding: EdgeInsets.only(bottom: 10, top: 14),
            child: Text(
              'Earlier',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
            ),
          ),
        );
        for (var i = 0; i < earlierItems.length; i++) {
          final n = earlierItems[i];
          listWidgets.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _NotificationTile(
                notification: n,
                onTap: () {
                  _handleNavigation(context, n);
                },
              ),
            ),
          );
        }
      }
    }

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: provider.fetch,
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          itemCount: listWidgets.length,
          itemBuilder: (context, index) {
            return listWidgets[index];
          },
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
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10), // Compact padding
          decoration: BoxDecoration(
            color: n.isRead
                ? AppColors.surfaceOf(context)
                : (isDark ? AppColors.darkSurface.withAlpha(200) : AppColors.brand50.withAlpha(150)),
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: n.isRead
                  ? AppColors.borderOf(context)
                  : AppColors.primary.withAlpha(80),
            ),
            boxShadow: AppShadows.card,
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  gradient: n.isRead ? null : kBrandGradient,
                  color: n.isRead ? AppColors.borderOf(context) : null,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.notifications_rounded,
                  color: n.isRead
                      ? AppColors.secondaryTextOf(context)
                      : Colors.white,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      n.title,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: n.isRead
                            ? AppColors.primaryTextOf(context)
                            : AppColors.primary,
                      ),
                    ),
                    if (body.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        body,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.secondaryTextOf(context),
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
