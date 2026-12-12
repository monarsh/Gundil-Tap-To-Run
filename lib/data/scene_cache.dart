import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/tuya_scene.dart';

/// Keeps the last loaded scene list on the device, so the scene picker
/// has scenes without a new "Load scenes".
class SceneCache {
  static const _key = 'tuya_scenes_v1';
  static const _kSavedAt = 'tuya_scenes_v1_saved_ms';

  /// Settings refresh the list in the background only when it is older than this.
  static const maxAge = Duration(minutes: 15);

  /// True when the saved list is missing or older than [maxAge].
  Future<bool> isStale({DateTime? now}) async {
    final ms = (await SharedPreferences.getInstance()).getInt(_kSavedAt);
    if (ms == null) return true;
    final age = (now ?? DateTime.now()).difference(DateTime.fromMillisecondsSinceEpoch(ms));
    return age.isNegative || age >= maxAge;
  }

  Future<List<TuyaScene>> load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (raw == null) return const [];
    try {
      return [
        for (final e in jsonDecode(raw) as List) TuyaScene.fromJson(Map<String, dynamic>.from(e as Map)),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> save(List<TuyaScene> scenes) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode([for (final s in scenes) s.toJson()]));
    await prefs.setInt(_kSavedAt, DateTime.now().millisecondsSinceEpoch);
  }
}
