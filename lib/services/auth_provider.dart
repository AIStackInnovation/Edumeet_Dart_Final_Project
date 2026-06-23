import 'package:flutter/foundation.dart';

import '../models/models.dart';
import 'api.dart';
import 'socket_service.dart';

/// Auth state — ported from apps/web/src/components/AuthContext.tsx.
class AuthProvider extends ChangeNotifier {
  User? _user;
  bool _loading = true;

  User? get user => _user;
  bool get loading => _loading;
  bool get isAuthenticated => _user != null;

  /// Restore session on startup (GET /auth/me when a token exists).
  Future<void> bootstrap() async {
    if (Api.token == null || Api.token!.isEmpty) {
      _loading = false;
      notifyListeners();
      return;
    }
    try {
      final res = asMap(await Api.get('/auth/me'));
      _user = User.fromJson(asMap(res['user']));
      getSocket();
      refreshSocketAuth();
    } catch (_) {
      await Api.setToken(null);
      _user = null;
    }
    _loading = false;
    notifyListeners();
  }

  Future<User> login(String email, String password) async {
    final res = asMap(
        await Api.post('/auth/login', {'email': email, 'password': password}));
    await Api.setToken(res['token']?.toString());
    _user = User.fromJson(asMap(res['user']));
    getSocket();
    refreshSocketAuth();
    notifyListeners();
    return _user!;
  }

  Future<User> signup(
      String name, String email, String password, Role role) async {
    final res = asMap(await Api.post('/auth/signup', {
      'name': name,
      'email': email,
      'password': password,
      'role': roleToString(role),
    }));
    await Api.setToken(res['token']?.toString());
    _user = User.fromJson(asMap(res['user']));
    getSocket();
    refreshSocketAuth();
    notifyListeners();
    return _user!;
  }

  Future<void> logout() async {
    await Api.setToken(null);
    disconnectSocket();
    _user = null;
    notifyListeners();
  }
}
