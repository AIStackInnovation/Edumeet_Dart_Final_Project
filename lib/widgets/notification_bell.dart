import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/courses_api.dart';
import '../services/notifications_provider.dart';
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
  Timer? _reminderTimer;
  final _layerLink = LayerLink();
  OverlayEntry? _overlay;
  int _lastUnreadCount = 0;
  NotificationsProvider? _notificationsProvider;

  // Bell bounce controller — uses Motion.slow for a natural ring feel
  late final AnimationController _bellCtrl = AnimationController(
    vsync: this,
    duration: Motion.slow,
  );

  @override
  void initState() {
    super.initState();
    _reminderTimer =
        Timer.periodic(const Duration(seconds: 10), (_) => _checkReminders());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final provider = Provider.of<NotificationsProvider>(context);
    if (_notificationsProvider != provider) {
      _notificationsProvider?.removeListener(_onProviderUpdate);
      _notificationsProvider = provider;
      _notificationsProvider?.addListener(_onProviderUpdate);
      _lastUnreadCount = provider.unreadCount;
    }
  }

  void _onProviderUpdate() {
    final newCount = _notificationsProvider?.unreadCount ?? 0;
    if (newCount > _lastUnreadCount) {
      _bellCtrl.forward(from: 0);
    }
    _lastUnreadCount = newCount;
  }

  @override
  void dispose() {
    _reminderTimer?.cancel();
    _notificationsProvider?.removeListener(_onProviderUpdate);
    _overlay?.remove();
    _bellCtrl.dispose();
    super.dispose();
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
    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;
    final topPadding = mediaQuery.padding.top;
    final isMobile = screenWidth < 600;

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
          if (isMobile)
            Positioned(
              top: topPadding + kToolbarHeight + 8,
              left: 12,
              right: 12,
              child: Material(
                color: Colors.transparent,
                child: Consumer<NotificationsProvider>(
                  builder: (context, provider, _) {
                    final unreadItems = provider.items.where((e) => !e.isRead).toList();
                    return _NotificationPanel(
                      items: unreadItems,
                      onMarkAll: provider.markAllRead,
                      onSeeAll: () {
                        _overlay?.remove();
                        _overlay = null;
                        context.push('/notifications');
                      },
                      onTapItem: (n) {
                        _overlay?.remove();
                        _overlay = null;
                        provider.markRead(n.id);
                        _handleNavigation(n);
                      },
                    );
                  },
                ),
              ),
            )
          else
            CompositedTransformFollower(
              link: _layerLink,
              targetAnchor: Alignment.bottomRight,
              followerAnchor: Alignment.topRight,
              offset: const Offset(0, 8),
              child: Material(
                color: Colors.transparent,
                child: Consumer<NotificationsProvider>(
                  builder: (context, provider, _) {
                    final unreadItems = provider.items.where((e) => !e.isRead).toList();
                    return _NotificationPanel(
                      items: unreadItems,
                      onMarkAll: provider.markAllRead,
                      onSeeAll: () {
                        _overlay?.remove();
                        _overlay = null;
                        context.push('/notifications');
                      },
                      onTapItem: (n) {
                        _overlay?.remove();
                        _overlay = null;
                        provider.markRead(n.id);
                        _handleNavigation(n);
                      },
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _handleNavigation(AppNotification n) {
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
    final unread = context.watch<NotificationsProvider>().unreadCount;
    return Semantics(
      label: 'Notifications${unread > 0 ? ", $unread unread" : ""}',
      button: true,
      child: CompositedTransformTarget(
        link: _layerLink,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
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
            if (unread > 0)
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
                    unread > 9 ? '9+' : '$unread',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ).animate(key: ValueKey(unread)).scale(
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
