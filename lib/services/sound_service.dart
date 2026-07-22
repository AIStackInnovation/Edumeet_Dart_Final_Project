import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SoundService {
  static const String _prefKey = 'soundEnabled';
  static bool soundEnabled = true;

  static Future<void> loadPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      soundEnabled = prefs.getBool(_prefKey) ?? true;
      if (kDebugMode) {
        debugPrint('[SOUND] Loaded soundEnabled = $soundEnabled');
      }
    } catch (e) {
      debugPrint('[SOUND] Error loading sound prefs: $e');
    }
  }

  static Future<void> setEnabled(bool v) async {
    soundEnabled = v;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, v);
      if (kDebugMode) {
        debugPrint('[SOUND] Saved soundEnabled = $soundEnabled');
      }
    } catch (e) {
      debugPrint('[SOUND] Error saving sound prefs: $e');
    }
  }

  static void playClick() => _play('sounds/click_002.ogg', 0.5);
  static void playNotification() => _play('sounds/pluck_001.ogg', 0.7);

  static void _play(String asset, double vol) {
    if (!soundEnabled) return;
    final p = AudioPlayer();
    p.onPlayerComplete.first.then((_) => p.dispose());
    Future.delayed(const Duration(seconds: 5), () => p.dispose().catchError((_) {}));
    p.setVolume(vol)
        .then((_) => p.play(AssetSource(asset)))
        .then((_) => debugPrint('[SOUND] played $asset'))
        .catchError((e) => debugPrint('[SOUND] FAILED $asset: $e'));
  }
}
