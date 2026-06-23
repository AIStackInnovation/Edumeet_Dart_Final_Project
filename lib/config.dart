import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;

/// App-wide configuration.
///
/// The original React app used relative URLs (`/api`, `io('/')`) that were
/// proxied by Vite during development. A mobile/desktop Flutter app has no such
/// proxy, so the backend origin must be configured explicitly.
///
/// Override at build/run time with:
///   flutter run --dart-define=API_BASE_URL=https://your-server.example.com
class AppConfig {
  /// Origin of the Node/Express + Socket.IO backend (no trailing slash).
  static String get _defaultBaseUrl {
    if (kIsWeb) {
      return 'http://localhost:5000';
    }
    if (Platform.isAndroid) {
      return 'http://10.0.2.2:5000';
    }
    return 'http://localhost:5000';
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
