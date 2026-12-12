import 'dart:convert';

import '../config/device_profile.dart';
import '../models/scene_button.dart';
import 'power/power_settings.dart';
import 'tuya/tuya_credentials.dart';
import 'tuya/tuya_region.dart';

/// All app settings in one object: Tuya account, power and the buttons.
class SettingsBackup {
  const SettingsBackup({required this.credentials, required this.buttons, this.power});

  static const appId = 'gundil-tap-to-run';
  static const format = 1;

  final TuyaCredentials credentials;
  final List<SceneButton> buttons;

  /// Power settings. Null in older backups: then import keeps the current ones.
  final PowerSettings? power;

  /// JSON text. Without [includeSecret], the Access Secret is left out.
  String encode({required bool includeSecret, String appVersion = ''}) {
    final c = credentials;
    return const JsonEncoder.withIndent('  ').convert({
      'app': appId,
      'format': format,
      'appVersion': appVersion,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'tuya': {
        'region': c.region.name,
        'accessId': c.accessId,
        if (includeSecret) 'accessSecret': c.accessSecret,
        'homeId': c.homeId,
      },
      'buttons': [for (final b in buttons) b.toJson()],
      if (power != null) 'power': power!.toJson(),
    });
  }

  /// Reads JSON text. Throws [FormatException] when the file is not a
  /// valid backup. A missing Access Secret keeps [currentSecret].
  static SettingsBackup decode(String text,
      {String currentSecret = '', DeviceType deviceType = DeviceType.universal}) {
    final Object? json;
    try {
      json = jsonDecode(text);
    } catch (_) {
      throw const FormatException('The file is not JSON.');
    }
    if (json is! Map || json['app'] != appId) {
      throw const FormatException('The file is not a Gundil Tap To Run backup.');
    }
    final f = json['format'];
    if (f is! int || f > format) {
      throw const FormatException('The backup is from a newer app version. Update the app first.');
    }
    final t = json['tuya'];
    final list = json['buttons'];
    // Older backups have 8 buttons. fill() adds the new ones.
    if (t is! Map || list is! List || list.isEmpty || list.length > kButtonCount) {
      throw const FormatException('The backup is damaged.');
    }
    try {
      return SettingsBackup(
        credentials: TuyaCredentials(
          region: TuyaRegion.byName(t['region'] as String?),
          accessId: (t['accessId'] as String?) ?? '',
          accessSecret: (t['accessSecret'] as String?) ?? currentSecret,
          homeId: (t['homeId'] as String?) ?? '',
        ),
        buttons: SceneButton.fill([
          for (final b in list) SceneButton.fromJson(Map<String, dynamic>.from(b as Map)),
        ]),
        power: PowerSettings.fromJson(json['power'], deviceType),
      );
    } catch (_) {
      throw const FormatException('The backup is damaged.');
    }
  }

  /// File name with today's date, e.g. gundil-taptorun-settings-20261212.json.
  static String fileName([DateTime? now]) {
    final d = now ?? DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return 'gundil-taptorun-settings-${d.year}${two(d.month)}${two(d.day)}.json';
  }
}
