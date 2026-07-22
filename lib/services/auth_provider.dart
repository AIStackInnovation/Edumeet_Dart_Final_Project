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
    } on ApiError catch (e) {
      // Only clear the saved token when the server explicitly rejects it
      // (401 Unauthorized / 403 Forbidden). Network errors (e.g. no internet,
      // ngrok tunnel down) must NOT log the user out — they can retry later.
      if (e.status == 401 || e.status == 403) {
        await Api.setToken(null);
        _user = null;
      }
      // On any other error (network, 5xx, etc.) keep the token and stay logged
      // in so the user isn't forced to re-enter credentials every app restart.
    } catch (_) {
      // Non-ApiError (e.g. SocketException / FormatException) — keep token.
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

  void setUser(User u) {
    _user = u;
    notifyListeners();
  }

  void clearUser() {
    _user = null;
    notifyListeners();
  }

  void updateAvatar(String url) {
    if (_user != null) {
      _user = User(
        id: _user!.id,
        name: _user!.name,
        email: _user!.email,
        role: _user!.role,
        avatarColor: _user!.avatarColor,
        avatarUrl: url,
        about: _user!.about,
        phone: _user!.phone,
        dateOfBirth: _user!.dateOfBirth,
        qualification: _user!.qualification,
        institution: _user!.institution,
      );
      notifyListeners();
    }
  }

  void updateUserName(String name) {
    if (_user != null) {
      _user = User(
        id: _user!.id,
        name: name,
        email: _user!.email,
        role: _user!.role,
        avatarColor: _user!.avatarColor,
        avatarUrl: _user!.avatarUrl,
        about: _user!.about,
        phone: _user!.phone,
        dateOfBirth: _user!.dateOfBirth,
        qualification: _user!.qualification,
        institution: _user!.institution,
      );
      notifyListeners();
    }
  }
}
