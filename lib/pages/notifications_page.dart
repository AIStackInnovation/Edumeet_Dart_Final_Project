import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/models.dart';
import '../services/courses_api.dart';
import '../theme/app_theme.dart';
import '../widgets/navbar.dart';
import '../widgets/spinner.dart';
import '../widgets/toast.dart';

/// Full notifications list — ported from pages/NotificationsPage.tsx.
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
    return AppScaffold(
      body: _loading
          ? const Center(child: Spinner(size: 32))
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20, vertical: 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text('Notifications',
                              style: TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800)),
                          const Spacer(),
                          TextButton(
                              onPressed: _markAll,
                              child: const Text('Mark all read')),
                          TextButton(
                            onPressed: _clear,
                            child: const Text('Clear all',
                                style:
                                    TextStyle(color: AppColors.red500)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: _items.isEmpty
                            ? const Center(
                                child: Text('No notifications yet',
                                    style: TextStyle(
                                        color: AppColors.ink500)),
                              )
                            : ListView.separated(
                                itemCount: _items.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, i) {
                                  final n = _items[i];
                                  return _NotificationTile(
                                    notification: n,
                                    onTap: () {
                                      _markRead(n);
                                      if (n.lectureId != null) {
                                        context.go(
                                            '/lectures/${n.lectureId}');
                                      }
                                    },
                                  );
                                },
                              ),
                      ),
                    ],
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
  const _NotificationTile(
      {required this.notification, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final parts = (n.body ?? '').split('|');
    final body = parts.first.trim();
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: n.isRead
              ? AppColors.surface
              : AppColors.brand50.withOpacity(0.7),
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
              color: n.isRead ? AppColors.line : AppColors.brand100),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.brand50,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.notifications_rounded,
                  color: AppColors.brand600, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(n.title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5)),
                  if (body.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(body,
                        style: const TextStyle(
                            fontSize: 13, color: AppColors.ink500)),
                  ],
                ],
              ),
            ),
            if (!n.isRead)
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                    color: AppColors.brand500, shape: BoxShape.circle),
              ),
          ],
        ),
      ),
    );
  }
}
