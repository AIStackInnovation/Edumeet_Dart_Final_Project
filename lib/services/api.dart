import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';

/// Mirrors the ApiError thrown by apps/web/src/services/api.ts
class ApiError implements Exception {
  final String message;
  final int status;
  ApiError(this.message, this.status);
  @override
  String toString() => message;
}

/// Thin HTTP client that mirrors apps/web/src/services/api.ts:
/// - Persists the JWT under `edumeet_token`.
/// - Sends `Authorization: Bearer <token>`.
/// - Treats 204 / empty bodies as `null`.
class Api {
  static const String tokenKey = 'edumeet_token';
  static String? _token;
  static void Function(String courseId)? onSubscriptionExpired;
  static void Function()? onUnauthenticated;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString(tokenKey);
  }

  static String? get token => _token;

  static Future<void> setToken(String? value) async {
    _token = value;
    final prefs = await SharedPreferences.getInstance();
    if (value == null) {
      await prefs.remove(tokenKey);
    } else {
      await prefs.setString(tokenKey, value);
    }
  }

  static Map<String, String> _headers() {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      // Required for ngrok tunnels — skips the browser warning interstitial page
      'ngrok-skip-browser-warning': 'true',
    };
    if (_token != null && _token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_token';
    }
    return headers;
  }

  static Future<dynamic> request(
    String path, {
    String method = 'GET',
    Object? body,
  }) async {
    final uri = Uri.parse('${AppConfig.apiBase}$path');
    final headers = _headers();
    final encoded = body == null ? null : jsonEncode(body);

    http.Response res;
    switch (method) {
      case 'POST':
        res = await http.post(uri, headers: headers, body: encoded);
        break;
      case 'PATCH':
        res = await http.patch(uri, headers: headers, body: encoded);
        break;
      case 'PUT':
        res = await http.put(uri, headers: headers, body: encoded);
        break;
      case 'DELETE':
        res = await http.delete(uri, headers: headers, body: encoded);
        break;
      default:
        res = await http.get(uri, headers: headers);
    }

    final status = res.statusCode;
    if (status == 401) {
      await setToken(null);
      onUnauthenticated?.call();
    }
    if (status == 204 || res.body.isEmpty) {
      if (status >= 400) throw ApiError('Request failed', status);
      return null;
    }

    dynamic data;
    try {
      data = jsonDecode(res.body);
    } catch (_) {
      data = null;
    }

    if (status >= 400) {
      String message = 'Request failed ($status)';
      String? code;
      String? courseId;
      if (data is Map) {
        message = (data['error'] ?? data['message'] ?? message).toString();
        code = data['code']?.toString();
        courseId = data['courseId']?.toString();
      }
      if (code == 'SUBSCRIPTION_EXPIRED' && courseId != null) {
        onSubscriptionExpired?.call(courseId);
      }
      throw ApiError(message, status);
    }
    return data;
  }

  static Future<dynamic> get(String path) => request(path);
  static Future<dynamic> post(String path, [Object? body]) =>
      request(path, method: 'POST', body: body);
  static Future<dynamic> patch(String path, [Object? body]) =>
      request(path, method: 'PATCH', body: body);
  static Future<dynamic> delete(String path, [Object? body]) =>
      request(path, method: 'DELETE', body: body);
}

Map<String, dynamic> asMap(dynamic v) =>
    (v as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{};

List<Map<String, dynamic>> asList(dynamic v) =>
    (v as List?)?.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList() ??
    <Map<String, dynamic>>[];
