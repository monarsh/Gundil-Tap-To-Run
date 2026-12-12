import 'package:flutter_test/flutter_test.dart';
import 'package:gundil_tap_to_run/models/scene_button.dart';
import 'package:gundil_tap_to_run/models/tuya_scene.dart';
import 'package:gundil_tap_to_run/services/power/power_settings.dart';
import 'package:gundil_tap_to_run/services/settings_backup.dart';
import 'package:gundil_tap_to_run/services/tuya/tuya_credentials.dart';
import 'package:gundil_tap_to_run/services/tuya/tuya_region.dart';

void main() {
  final buttons = SceneButton.defaults();
  buttons[2] = buttons[2]
      .copyWith(label: 'Gate')
      .withScene(const TuyaScene(id: 'r1', name: 'Open gate', homeId: 'h1', api: SceneApi.legacy));
  final backup = SettingsBackup(
    credentials: const TuyaCredentials(
      region: TuyaRegion.singapore,
      accessId: 'id1',
      accessSecret: 'sec1',
      homeId: 'h1',
    ),
    buttons: buttons,
    power: const PowerSettings(
        keepScreenOn: KeepScreenOn.charging, dimAfterSeconds: 120, saver: BatterySaver.on, screenOffAfterSeconds: 300),
  );

  test('round trip with secret', () {
    final back = SettingsBackup.decode(backup.encode(includeSecret: true));
    expect(back.credentials, backup.credentials);
    expect(back.buttons[2].label, 'Gate');
    expect(back.buttons[2].sceneId, 'r1');
    expect(back.buttons[2].sceneName, 'Open gate');
    expect(back.buttons[2].sceneApi, SceneApi.legacy);
    expect(back.buttons[0].color, buttons[0].color);
    expect(back.power!.keepScreenOn, KeepScreenOn.charging);
    expect(back.power!.dimAfterSeconds, 120);
    expect(back.power!.saver, BatterySaver.on);
    expect(back.power!.screenOffAfterSeconds, 300);
  });

  test('without secret keeps the current secret', () {
    final text = backup.encode(includeSecret: false);
    expect(text.contains('sec1'), isFalse);
    final back = SettingsBackup.decode(text, currentSecret: 'old');
    expect(back.credentials.accessSecret, 'old');
    expect(back.credentials.accessId, 'id1');
  });

  test('bad files are refused', () {
    expect(() => SettingsBackup.decode('not json'), throwsFormatException);
    expect(() => SettingsBackup.decode('{"app":"other"}'), throwsFormatException);
    expect(
      () => SettingsBackup.decode('{"app":"gundil-tap-to-run","format":99,"tuya":{},"buttons":[]}'),
      throwsFormatException,
    );
    expect(
      () => SettingsBackup.decode('{"app":"gundil-tap-to-run","format":1,"tuya":{},"buttons":[]}'),
      throwsFormatException,
    );
  });

  test('old backup with 8 buttons gets 10', () {
    final old = SettingsBackup(credentials: backup.credentials, buttons: buttons.take(8).toList());
    final back = SettingsBackup.decode(old.encode(includeSecret: true));
    expect(back.buttons.length, 10);
    expect(back.buttons[2].label, 'Gate');
    expect(back.buttons[9].label, 'Scene 10');
    expect(back.buttons[9].id, 9);
  });

  test('file name has the date', () {
    expect(SettingsBackup.fileName(DateTime(2026, 12, 8)), 'gundil-taptorun-settings-20261208.json');
    expect(SettingsBackup.fileName(DateTime(2027, 1, 31)), 'gundil-taptorun-settings-20270131.json');
  });
}
