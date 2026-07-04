import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;

/// App-wide configuration.
///
/// Override at build/run time with:
///   flutter run --dart-define=API_BASE_URL=https://your-server.example.com
///
/// IMPORTANT: Update [_ngrokUrl] every time you restart ngrok.
class AppConfig {
  /// ── Update this whenever ngrok gives you a new URL ──────────────────────
  static const String _ngrokUrl =
      'https://crusher-stingily-unpeeled.ngrok-free.dev';

  static String get _defaultBaseUrl {
    if (kIsWeb) return 'http://localhost:5000';
    // Physical Android/iOS devices cannot reach 10.0.2.2 (emulator-only).
    // Use the ngrok tunnel so the app works on real phones without ADB reverse.
    return _ngrokUrl;
  }

  /// Origin of the Node/Express + Socket.IO backend (no trailing slash).
  static final String baseUrl = const bool.hasEnvironment('API_BASE_URL')
      ? const String.fromEnvironment('API_BASE_URL')
      : _defaultBaseUrl;

  /// REST base. The backend mounts all routes under `/api`.
  static String get apiBase => '$baseUrl/api';

  /// Socket.IO connects to the origin (the server attaches io to the root).
  static String get socketUrl => baseUrl;
}
