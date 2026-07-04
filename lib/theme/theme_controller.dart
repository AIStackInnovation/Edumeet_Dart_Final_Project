import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeController extends ChangeNotifier {
  static const String _key = 'theme_mode';
  ThemeMode _themeMode = ThemeMode.system;
  static bool isDarkGlobal = false;

  ThemeMode get themeMode => _themeMode;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    if (saved == 'light') {
      _themeMode = ThemeMode.light;
    } else if (saved == 'dark') {
      _themeMode = ThemeMode.dark;
    } else {
      _themeMode = ThemeMode.system;
    }
    _updateGlobal();
    notifyListeners();
  }

  void _updateGlobal() {
    if (_themeMode == ThemeMode.dark) {
      isDarkGlobal = true;
    } else if (_themeMode == ThemeMode.light) {
      isDarkGlobal = false;
    } else {
      // System mode: default to platform brightness if we have no context, otherwise update in build
      isDarkGlobal = false;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    _updateGlobal();
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    if (mode == ThemeMode.light) {
      await prefs.setString(_key, 'light');
    } else if (mode == ThemeMode.dark) {
      await prefs.setString(_key, 'dark');
    } else {
      await prefs.remove(_key);
    }
  }

  void toggleTheme(BuildContext context) {
    final currentIsDark = _themeMode == ThemeMode.dark ||
        (_themeMode == ThemeMode.system &&
            MediaQuery.platformBrightnessOf(context) == Brightness.dark);
    setThemeMode(currentIsDark ? ThemeMode.light : ThemeMode.dark);
  }

  void updateSystemBrightness(Brightness brightness) {
    if (_themeMode == ThemeMode.system) {
      final isDark = brightness == Brightness.dark;
      if (isDarkGlobal != isDark) {
        isDarkGlobal = isDark;
        // Schedule microtask to notify listeners safely if needed
      }
    }
  }
}
