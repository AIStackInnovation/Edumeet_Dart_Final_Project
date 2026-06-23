import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../services/courses_api.dart';
import '../services/socket_service.dart';
import '../theme/app_theme.dart';
import 'toast.dart';

const String kRemindersKey = 'edumeet_reminders';

/// Notification bell with live socket updates + scheduled reminders.
/// Ported from components/NotificationBell.tsx.
class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key});

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  List<AppNotification> _items = [];
  int _unread = 0;
  Timer? _reminderTimer;
  final _layerLink = LayerLink();
  OverlayEntry? _overlay;

  @override
  void initState() {
    super.initState();
    _load();
    _attachSocket();
    _reminderTimer =
        Timer.periodic(const Duration(seconds: 10), (_) => _checkReminders());
  }

  @override
  void dispose() {
    _reminderTimer?.cancel();
    _detachSocket();
    _overlay?.remove();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await NotificationsApi.list();
      if (!mounted) return;
      setState(() {
        _items = res.notifications;
        _unread = res.unread;
      });
    } catch (_) {}
  }

  void _attachSocket() {
    final s = getSocket();
    s.on('notification', _onNotification);
    s.on('notification-deleted', _onNotificationDeleted);
  }

  void _detachSocket() {
    final s = getSocket();
    s.off('notification', _onNotification);
    s.off('notification-deleted', _onNotificationDeleted);
  }

  void _onNotification(dynamic data) {
    if (data is! Map) return;
    final n = AppNotification.fromJson(data.cast<String, dynamic>());
    if (!mounted) return;
    setState(() {
      _items = [n, ..._items];
      _unread += 1;
    });
    toast.info(n.title);
  }

  void _onNotificationDeleted(dynamic data) {
    if (!mounted) return;
    final id = (data is Map ? data['id'] : data)?.toString();
    setState(() {
      _items = _items.where((e) => e.id != id).toList();
      _unread = _items.where((e) => !e.isRead).length;
    });
  }

  Future<void> _markAllRead() async {
    try {
      await NotificationsApi.markAllRead();
      if (!mounted) return;
      setState(() {
        _items = _items
            .map((e) => AppNotification(
                  id: e.id,
                  type: e.type,
                  title: e.title,
                  body: e.body,
                  lectureId: e.lectureId,
                  isRead: true,
                  createdAt: e.createdAt,
                ))
            .toList();
        _unread = 0;
      });
    } catch (_) {}
  }

  Future<void> _checkReminders() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(kRemindersKey);
    if (raw == null) return;
    List<dynamic> list;
    try {
      list = jsonDecode(raw) as List<dynamic>;
    } catch (_) {
      return;
    }
    final now = DateTime.now();
    final remaining = <dynamic>[];
    for (final item in list) {
      if (item is! Map) continue;
      final time = DateTime.tryParse(item['time']?.toString() ?? '');
      final offsetMin = (item['offset'] as num?)?.toInt() ?? 0;
      if (time == null) continue;
      final fireAt = time.subtract(Duration(minutes: offsetMin));
      if (now.isAfter(fireAt)) {
        toast.info('Reminder: ${item['title']} starts soon');
      } else {
        remaining.add(item);
      }
    }
    if (remaining.length != list.length) {
      await prefs.setString(kRemindersKey, jsonEncode(remaining));
    }
  }

  void _togglePanel() {
    if (_overlay != null) {
      _overlay!.remove();
      _overlay = null;
      return;
    }
    _overlay = _buildOverlay();
    Overlay.of(context).insert(_overlay!);
  }

  OverlayEntry _buildOverlay() {
    return OverlayEntry(
      builder: (context) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () {
                _overlay?.remove();
                _overlay = null;
              },
            ),
          ),
          CompositedTransformFollower(
            link: _layerLink,
            targetAnchor: Alignment.bottomRight,
            followerAnchor: Alignment.topRight,
            offset: const Offset(0, 8),
            child: Material(
              color: Colors.transparent,
              child: _NotificationPanel(
                items: _items,
                onMarkAll: _markAllRead,
                onSeeAll: () {
                  _overlay?.remove();
                  _overlay = null;
                  context.go('/notifications');
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      link: _layerLink,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          IconButton(
            onPressed: _togglePanel,
            icon: const Icon(Icons.notifications_none_rounded,
                color: AppColors.ink700),
          ),
          if (_unread > 0)
            Positioned(
              right: 6,
              top: 6,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.red500,
                  borderRadius: BorderRadius.circular(999),
                ),
                constraints:
                    const BoxConstraints(minWidth: 16, minHeight: 16),
                child: Text(
                  _unread > 9 ? '9+' : '$_unread',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NotificationPanel extends StatelessWidget {
  final List<AppNotification> items;
  final VoidCallback onMarkAll;
  final VoidCallback onSeeAll;
  const _NotificationPanel({
    required this.items,
    required this.onMarkAll,
    required this.onSeeAll,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 340,
      constraints: const BoxConstraints(maxHeight: 420),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.cardHover,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: [
                const Text('Notifications',
                    style: TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15)),
                const Spacer(),
                TextButton(
                  onPressed: onMarkAll,
                  child: const Text('Mark all read',
                      style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.line),
          Flexible(
            child: items.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('No notifications yet',
                        style: TextStyle(color: AppColors.ink500)),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: items.length > 6 ? 6 : items.length,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1, color: AppColors.line),
                    itemBuilder: (context, i) {
                      final n = items[i];
                      return Container(
                        color: n.isRead
                            ? null
                            : AppColors.brand50.withOpacity(0.6),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(n.title,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5)),
                            if (n.body != null && n.body!.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(n.body!.split('|').first.trim(),
                                  style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppColors.ink500)),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
          ),
          const Divider(height: 1, color: AppColors.line),
          InkWell(
            onTap: onSeeAll,
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text('See all',
                    style: TextStyle(
                        color: AppColors.brand600,
                        fontWeight: FontWeight.w600,
                        fontSize: 13)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
