import 'package:shared_preferences/shared_preferences.dart';

import '../../config/device_profile.dart';

/// When the app keeps the screen on.
enum KeepScreenOn {
  never('Never'),
  charging('While charging'),
  always('Always');

  const KeepScreenOn(this.label);
  final String label;
}

/// App battery saver mode.
enum BatterySaver {
  auto('Auto (follow Android)'),
  on('On'),
  off('Off');

  const BatterySaver(this.label);
  final String label;
}

/// Choices for "Dim screen when idle", in seconds. 0 = off.
const kDimChoices = [0, 30, 60, 120, 300];

/// Choices for "Screen off on battery after", in seconds. 0 = off.
const kScreenOffChoices = [0, 120, 300, 600, 1800];

String dimLabel(int seconds) => switch (seconds) {
      0 => 'Off',
      < 60 => '$seconds s',
      _ => '${seconds ~/ 60} min',
    };

class PowerSettings {
  const PowerSettings({
    required this.keepScreenOn,
    required this.dimAfterSeconds,
    required this.saver,
    this.screenOffAfterSeconds = 0,
  });

  final KeepScreenOn keepScreenOn;
  final int dimAfterSeconds;
  final BatterySaver saver;

  /// On battery, idle time before the app stops holding the screen on.
  /// Android then turns the screen off with its own timeout. 0 = never.
  final int screenOffAfterSeconds;

  PowerSettings copyWith(
          {KeepScreenOn? keepScreenOn, int? dimAfterSeconds, BatterySaver? saver, int? screenOffAfterSeconds}) =>
      PowerSettings(
        keepScreenOn: keepScreenOn ?? this.keepScreenOn,
        dimAfterSeconds: dimAfterSeconds ?? this.dimAfterSeconds,
        saver: saver ?? this.saver,
        screenOffAfterSeconds: screenOffAfterSeconds ?? this.screenOffAfterSeconds,
      );

  /// Defaults per device. A car head unit has car power, so the screen stays on.
  /// A tablet or universal device is often a wall panel on a charger.
  /// Phone, tablet and universal: on battery, the screen can turn off after 10 min idle.
  static PowerSettings defaultsFor(DeviceType type) => switch (type) {
        DeviceType.car => const PowerSettings(
            keepScreenOn: KeepScreenOn.always, dimAfterSeconds: 0, saver: BatterySaver.auto),
        DeviceType.phone => const PowerSettings(
            keepScreenOn: KeepScreenOn.never, dimAfterSeconds: 0, saver: BatterySaver.auto, screenOffAfterSeconds: 600),
        DeviceType.tablet || DeviceType.universal => const PowerSettings(
            keepScreenOn: KeepScreenOn.charging, dimAfterSeconds: 60, saver: BatterySaver.auto, screenOffAfterSeconds: 600),
      };

  static const _kKeep = 'power_keep_screen_on';
  static const _kDim = 'power_dim_after';
  static const _kSaver = 'power_battery_saver';
  static const _kScreenOff = 'power_screen_off_after';

  static Future<PowerSettings> load(DeviceType type) async {
    final p = await SharedPreferences.getInstance();
    final d = defaultsFor(type);
    return PowerSettings(
      keepScreenOn: KeepScreenOn.values
          .firstWhere((v) => v.name == p.getString(_kKeep), orElse: () => d.keepScreenOn),
      dimAfterSeconds: p.getInt(_kDim) ?? d.dimAfterSeconds,
      saver: BatterySaver.values.firstWhere((v) => v.name == p.getString(_kSaver), orElse: () => d.saver),
      screenOffAfterSeconds: p.getInt(_kScreenOff) ?? d.screenOffAfterSeconds,
    );
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kKeep, keepScreenOn.name);
    await p.setInt(_kDim, dimAfterSeconds);
    await p.setString(_kSaver, saver.name);
    await p.setInt(_kScreenOff, screenOffAfterSeconds);
  }

  Map<String, Object> toJson() => {
        'keepScreenOn': keepScreenOn.name,
        'dimAfterSeconds': dimAfterSeconds,
        'saver': saver.name,
        'screenOffAfterSeconds': screenOffAfterSeconds,
      };

  static PowerSettings? fromJson(Object? j, DeviceType type) {
    if (j is! Map) return null;
    final d = defaultsFor(type);
    return PowerSettings(
      keepScreenOn:
          KeepScreenOn.values.firstWhere((v) => v.name == j['keepScreenOn'], orElse: () => d.keepScreenOn),
      dimAfterSeconds: (j['dimAfterSeconds'] as int?) ?? d.dimAfterSeconds,
      saver: BatterySaver.values.firstWhere((v) => v.name == j['saver'], orElse: () => d.saver),
      screenOffAfterSeconds: (j['screenOffAfterSeconds'] as int?) ?? d.screenOffAfterSeconds,
    );
  }
}
