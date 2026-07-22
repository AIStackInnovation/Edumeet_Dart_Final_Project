import 'package:flutter/foundation.dart';

import '../models/models.dart';
import 'courses_api.dart';
import 'socket_service.dart';
import '../widgets/toast.dart';

import 'auth_provider.dart';
import 'sound_service.dart';

class NotificationsProvider extends ChangeNotifier {
  List<AppNotification> _items = [];
  int _unreadCount = 0;
  bool _isLoading = false;
  AuthProvider? _authProvider;

  List<AppNotification> get items => _items;
  int get unreadCount => _unreadCount;
  bool get isLoading => _isLoading;

  NotificationsProvider() {
    _attachSocket();
  }

  void updateAuth(AuthProvider authProvider) {
    final wasAuthenticated = _authProvider?.isAuthenticated ?? false;
    _authProvider = authProvider;

    if (authProvider.isAuthenticated && !wasAuthenticated) {
      fetch();
    } else if (!authProvider.isAuthenticated && wasAuthenticated) {
      _items = [];
      _unreadCount = 0;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _detachSocket();
    super.dispose();
  }

  Future<void> fetch() async {
    if (_authProvider == null || !_authProvider!.isAuthenticated) return;
    _isLoading = true;
    notifyListeners();
    try {
      final res = await NotificationsApi.list();
      _items = res.notifications;
      _unreadCount = res.unread;
    } catch (_) {
      // Keep existing items on failure
    } finally {
      _isLoading = false;
      notifyListeners();
    }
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
    try {
      final n = AppNotification.fromJson(data.cast<String, dynamic>());
      _items = [n, ..._items];
      _unreadCount += 1;
      notifyListeners();
      SoundService.playNotification();
      toast.info(n.title);
    } catch (_) {}
  }

  void _onNotificationDeleted(dynamic data) {
    final id = (data is Map ? data['id'] : data)?.toString();
    if (id == null) return;
    final wasUnread = _items.any((e) => e.id == id && !e.isRead);
    _items = _items.where((e) => e.id != id).toList();
    if (wasUnread) {
      _unreadCount = (_unreadCount - 1).clamp(0, 9999);
    }
    notifyListeners();
  }

  Future<void> markRead(String id) async {
    // Optimistic UI update
    final index = _items.indexWhere((e) => e.id == id);
    if (index == -1) return;
    final oldNotification = _items[index];
    if (oldNotification.isRead) return;

    _items[index] = AppNotification(
      id: oldNotification.id,
      type: oldNotification.type,
      title: oldNotification.title,
      body: oldNotification.body,
      lectureId: oldNotification.lectureId,
      isRead: true,
      createdAt: oldNotification.createdAt,
    );
    _unreadCount = (_unreadCount - 1).clamp(0, 9999);
    notifyListeners();

    try {
      await NotificationsApi.markRead(id);
    } catch (_) {
      // Revert optimistic update on failure
      _items[index] = oldNotification;
      _unreadCount += 1;
      notifyListeners();
    }
  }

  Future<void> markAllRead() async {
    // Optimistic UI update
    final oldItems = List<AppNotification>.from(_items);
    final oldUnread = _unreadCount;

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
    _unreadCount = 0;
    notifyListeners();

    try {
      await NotificationsApi.markAllRead();
    } catch (_) {
      // Revert on failure
      _items = oldItems;
      _unreadCount = oldUnread;
      notifyListeners();
    }
  }

  Future<void> clear() async {
    final oldItems = List<AppNotification>.from(_items);
    final oldUnread = _unreadCount;

    _items = [];
    _unreadCount = 0;
    notifyListeners();

    try {
      await NotificationsApi.clear();
      toast.success('Notifications cleared');
    } catch (_) {
      _items = oldItems;
      _unreadCount = oldUnread;
      notifyListeners();
    }
  }
}
