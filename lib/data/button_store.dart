import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/scene_button.dart';

/// Saves and loads the buttons on the device.
class ButtonStore {
  static const _key = 'scene_buttons_v1';

  Future<List<SceneButton>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return SceneButton.defaults();
    try {
      final list = (jsonDecode(raw) as List)
          .map((e) => SceneButton.fromJson(e as Map<String, dynamic>))
          .toList();
      // Older versions saved 8 buttons. fill() adds the new ones.
      return list.isEmpty ? SceneButton.defaults() : SceneButton.fill(list);
    } catch (_) {
      return SceneButton.defaults();
    }
  }

  Future<void> save(List<SceneButton> buttons) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(buttons.map((b) => b.toJson()).toList()));
  }
}
