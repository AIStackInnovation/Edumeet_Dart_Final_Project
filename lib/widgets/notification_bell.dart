import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../services/courses_api.dart';
import '../services/socket_service.dart';
import '../theme/app_theme.dart';
import '../theme/motion.dart';
import 'toast.dart';

const String kRemindersKey = 'edumeet_reminders';

/// Notification bell with live socket updates + scheduled reminders.
/// Ported from components/NotificationBell.tsx.
/// Upgraded: glass panel, gradient badge, bell bounce on new notification.
class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key});

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell>
    with SingleTickerProviderStateMixin {
  List<AppNotification> _items = [];
  int _unread = 0;
  Timer? _reminderTimer;
  final _layerLink = LayerLink();
  OverlayEntry? _overlay;

  // Bell bounce controller — uses Motion.slow for a natural ring feel
  late final AnimationController _bellCtrl = AnimationController(
    vsync: this,
    duration: Motion.slow,
  );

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
    _bellCtrl.dispose();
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
    // Bell bounce animation
    _bellCtrl.forward(from: 0);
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
      final offsetMin = int.tryParse(item['offset']?.toString() ?? '') ?? 0;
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
                onTapItem: (n) {
                  _overlay?.remove();
                  _overlay = null;
                  NotificationsApi.markRead(n.id);
                  if (n.lectureId != null) {
                    final router = GoRouter.of(context);
                    LecturesApi.access(n.lectureId!).then((accessRes) {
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
                        GoRouter.of(context).go(path);
                      }
                    }
                  }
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
    return Semantics(
      label: 'Notifications${_unread > 0 ? ", $_unread unread" : ""}',
      button: true,
      child: CompositedTransformTarget(
        link: _layerLink,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Bell icon with bounce animation on new notification
            AnimatedBuilder(
              animation: _bellCtrl,
              builder: (_, child) {
                final rot = _bellCtrl.isAnimating
                    ? 0.15 * (1 - _bellCtrl.value) *
                        ((_bellCtrl.value * 8).toInt().isEven ? 1 : -1)
                    : 0.0;
                return Transform.rotate(angle: rot, child: child);
              },
              child: IconButton(
                onPressed: _togglePanel,
                icon: Icon(
                  Icons.notifications_none_rounded,
                  color: Theme.of(context).brightness == Brightness.dark ? Colors.white : AppColors.textPrimary,
                ),
                tooltip: 'Notifications',
              ),
            ),

            // Unread badge — navy/blue gradient pill with pop entrance
            if (_unread > 0)
              Positioned(
                right: 6,
                top: 6,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    gradient: kBrandGradient,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: AppShadows.glow,
                  ),
                  constraints:
                      const BoxConstraints(minWidth: 16, minHeight: 16),
                  child: Text(
                    _unread > 9 ? '9+' : '$_unread',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ).animate(key: ValueKey(_unread)).scale(
                      begin: const Offset(0.0, 0.0),
                      end: const Offset(1.0, 1.0),
                      duration: 400.ms,
                      curve: Curves.elasticOut,
                    ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NotificationPanel extends StatelessWidget {
  final List<AppNotification> items;
  final VoidCallback onMarkAll;
  final VoidCallback onSeeAll;
  final Function(AppNotification) onTapItem;

  const _NotificationPanel({
    required this.items,
    required this.onMarkAll,
    required this.onSeeAll,
    required this.onTapItem,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final panelBg = isDark ? const Color(0xEA141B33) : Colors.white.withValues(alpha: 0.92);
    final borderColor = isDark ? AppColors.darkLine : AppColors.line;
    final textColor = isDark ? Colors.white : AppColors.primaryNavy;
    final unreadColor = isDark ? const Color(0x2B2E9AD3) : AppColors.brand50.withValues(alpha: 0.6);

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          width: math.min(360.0, MediaQuery.sizeOf(context).width - 24),
          constraints: const BoxConstraints(maxHeight: 440),
          decoration: BoxDecoration(
            color: panelBg,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: borderColor),
            boxShadow: AppShadows.cardHover,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── Header ────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                child: Row(
                  children: [
                    Text(
                      'Notifications',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: textColor,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: onMarkAll,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.primaryBlue,
                        textStyle: const TextStyle(fontSize: 12),
                      ),
                      child: const Text('Mark all read'),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: borderColor),

              // ── List ──────────────────────────────────────────────────
              Flexible(
                child: items.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No notifications yet',
                          style: TextStyle(color: AppColors.ink500),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: items.length > 6 ? 6 : items.length,
                        separatorBuilder: (_, __) =>
                            Divider(height: 1, color: borderColor),
                        itemBuilder: (context, i) {
                          final n = items[i];
                          return InkWell(
                            onTap: () => onTapItem(n),
                            child: Container(
                              color: n.isRead ? null : unreadColor,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    n.title,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5,
                                      color: textColor,
                                    ),
                                  ),
                                  if (n.body != null &&
                                      n.body!.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      n.body!.split('|').first.trim(),
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: isDark ? const Color(0xFF94A3B8) : AppColors.ink500,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),

              // ── Footer ────────────────────────────────────────────────
              Divider(height: 1, color: borderColor),
              InkWell(
                onTap: onSeeAll,
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: Text(
                      'See all',
                      style: TextStyle(
                        color: AppColors.primaryBlue,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    )
        .animate()
        .scale(
          begin: const Offset(0.95, 0.95),
          end: const Offset(1.0, 1.0),
          duration: Motion.base,
          curve: Motion.standard,
        )
        .fadeIn(duration: const Duration(milliseconds: 150));
  }
}
