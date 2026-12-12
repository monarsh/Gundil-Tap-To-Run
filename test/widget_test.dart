import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gundil_tap_to_run/config/device_profile.dart';
import 'package:gundil_tap_to_run/data/button_store.dart';
import 'package:gundil_tap_to_run/data/scene_cache.dart';
import 'package:gundil_tap_to_run/main.dart';
import 'package:gundil_tap_to_run/models/scene_button.dart';
import 'package:gundil_tap_to_run/models/tuya_scene.dart';
import 'package:gundil_tap_to_run/services/power/power_controller.dart';
import 'package:gundil_tap_to_run/services/power/power_platform.dart';
import 'package:gundil_tap_to_run/services/scene_runner.dart';

import 'power_controller_test.dart' show FakePower;
import 'package:gundil_tap_to_run/services/tuya/tuya_credentials.dart';
import 'package:gundil_tap_to_run/services/tuya/tuya_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Runner that needs a linked scene, like the real Tuya runner.
class LinkedFakeRunner implements SceneRunner {
  final ran = <String>[];

  @override
  bool get requiresLink => true;

  @override
  Future<void> run(SceneButton button) async => ran.add(button.sceneId);
}

/// The main scroll list of the settings screen.
final settingsList =
    find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;

Future<void> pumpApp(WidgetTester tester, DeviceType type, Size size,
    {SceneRunner? runner, CredentialStore? creds, PowerController? power}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(GundilApp(
    profile: DeviceProfile.of(type),
    store: ButtonStore(),
    service: TuyaService(creds ?? MemoryCredentialStore()),
    power: power ?? PowerController(platform: const NoopPowerPlatform(), deviceType: type),
    runner: runner ?? const FakeSceneRunner(delay: Duration(milliseconds: 100)),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('grid shape per device', () {
    expect(DeviceProfile.of(DeviceType.phone).gridFor(1000, 500), (2, 5));
    expect(DeviceProfile.of(DeviceType.car).gridFor(500, 1000), (5, 2));
    expect(DeviceProfile.of(DeviceType.universal).gridFor(1000, 500), (5, 2));
    expect(DeviceProfile.of(DeviceType.universal).gridFor(500, 1000), (2, 5));
  });

  for (final (type, size) in [
    (DeviceType.phone, const Size(412, 915)),
    (DeviceType.tablet, const Size(1280, 800)),
    (DeviceType.car, const Size(1024, 600)),
    (DeviceType.universal, const Size(800, 1280)),
  ]) {
    testWidgets('10 buttons render without overflow on ${type.name}', (tester) async {
      await pumpApp(tester, type, size);
      for (var i = 1; i <= 10; i++) {
        expect(find.text('Scene $i'), findsOneWidget);
      }
    });
  }

  testWidgets('cancel in confirmation does not run the scene', (tester) async {
    await pumpApp(tester, DeviceType.phone, const Size(412, 915));
    await tester.tap(find.text('Scene 1'));
    await tester.pumpAndSettle();
    expect(find.text('Run "Scene 1"?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('confirm_cancel')));
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byIcon(Icons.check_circle), findsNothing);
  });

  testWidgets('confirm then running then done', (tester) async {
    await pumpApp(tester, DeviceType.phone, const Size(412, 915));
    await tester.tap(find.text('Scene 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm_run')));
    await tester.pump();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 2));
  });

  testWidgets('label edit is saved', (tester) async {
    await pumpApp(tester, DeviceType.tablet, const Size(1280, 800));
    await tester.longPress(find.byKey(const ValueKey('settings')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const ValueKey('edit_0')), 300,
        scrollable: settingsList);
    await tester.ensureVisible(find.byKey(const ValueKey('edit_0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('edit_0')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('label')), 'Garage');
    await tester.tap(find.byKey(const ValueKey('ok')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save')));
    await tester.pumpAndSettle();
    expect(find.text('Garage'), findsOneWidget);
    final saved = await ButtonStore().load();
    expect(saved.first.label, 'Garage');
  });

  testWidgets('unlinked button shows hint and no confirmation', (tester) async {
    final runner = LinkedFakeRunner();
    await pumpApp(tester, DeviceType.car, const Size(1024, 600), runner: runner);
    expect(find.byIcon(Icons.link_off), findsNWidgets(10));
    await tester.tap(find.text('Scene 1'));
    await tester.pumpAndSettle();
    expect(find.text('Run "Scene 1"?'), findsNothing);
    expect(find.textContaining('No scene linked'), findsOneWidget);
    expect(runner.ran, isEmpty);
  });

  testWidgets('linked button runs its scene after confirmation', (tester) async {
    final linked = SceneButton.defaults();
    linked[0] = linked[0].withScene(
        const TuyaScene(id: 'r1', name: 'Gate', homeId: 'h1', api: SceneApi.v2));
    await ButtonStore().save(linked);
    final runner = LinkedFakeRunner();
    await pumpApp(tester, DeviceType.car, const Size(1024, 600), runner: runner);
    await tester.tap(find.text('Scene 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm_run')));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(runner.ran, ['r1']);
  });

  testWidgets('Tuya credentials are saved from settings', (tester) async {
    final store = MemoryCredentialStore();
    await pumpApp(tester, DeviceType.tablet, const Size(1280, 800), creds: store);
    await tester.longPress(find.byKey(const ValueKey('settings')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('access_id')), 'myid');
    await tester.enterText(find.byKey(const ValueKey('access_secret')), 'mysecret');
    await tester.tap(find.byKey(const ValueKey('save')));
    await tester.pumpAndSettle();
    final saved = await store.load();
    expect(saved.accessId, 'myid');
    expect(saved.accessSecret, 'mysecret');
  });

  testWidgets('settings show export and import', (tester) async {
    await pumpApp(tester, DeviceType.tablet, const Size(1280, 800));
    await tester.longPress(find.byKey(const ValueKey('settings')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const ValueKey('import')), 300,
        scrollable: settingsList);
    expect(find.byKey(const ValueKey('export')), findsOneWidget);
    expect(find.byKey(const ValueKey('import')), findsOneWidget);
  });

  testWidgets('scene picker shows cached scenes without Load scenes', (tester) async {
    await SceneCache().save(const [
      TuyaScene(id: 'r1', name: 'Open gate', homeId: 'h1', api: SceneApi.v2),
      TuyaScene(id: 'r2', name: 'Lights off', homeId: 'h1', api: SceneApi.v2),
    ]);
    await pumpApp(tester, DeviceType.tablet, const Size(1280, 800));
    await tester.longPress(find.byKey(const ValueKey('settings')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const ValueKey('edit_0')), 300,
        scrollable: settingsList);
    await tester.ensureVisible(find.byKey(const ValueKey('edit_0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('edit_0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('scene')));
    await tester.pumpAndSettle();
    expect(find.text('Open gate'), findsWidgets);
    await tester.tap(find.text('Lights off').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ok')));
    await tester.pumpAndSettle();
    expect(find.text('Scene: Lights off'), findsOneWidget);
  });

  testWidgets('battery saver icon, and dimmed screen wakes on first touch', (tester) async {
    final fake = FakePower(const PowerState(charging: true, systemSaver: true));
    final power = PowerController(platform: fake, deviceType: DeviceType.tablet);
    addTearDown(power.dispose);
    await power.start();
    await pumpApp(tester, DeviceType.tablet, const Size(1280, 800), power: power);
    expect(find.byKey(const ValueKey('saver_icon')), findsOneWidget);

    await tester.pump(const Duration(seconds: 61));
    expect(power.dimmed, isTrue);
    expect(find.byKey(const ValueKey('dim_overlay')), findsOneWidget);

    // First touch only wakes the screen. No confirmation dialog.
    await tester.tap(find.text('Scene 1'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(power.dimmed, isFalse);
    expect(find.text('Run "Scene 1"?'), findsNothing);

    await tester.tap(find.text('Scene 1'));
    await tester.pumpAndSettle();
    expect(find.text('Run "Scene 1"?'), findsOneWidget);
  });

  testWidgets('8 saved buttons from an older version become 10', (tester) async {
    final old = SceneButton.defaults().take(8).toList();
    old[7] = old[7].copyWith(label: 'Old eight');
    await ButtonStore().save(old);
    await pumpApp(tester, DeviceType.car, const Size(1024, 600));
    expect(find.text('Old eight'), findsOneWidget);
    expect(find.text('Scene 9'), findsOneWidget);
    expect(find.text('Scene 10'), findsOneWidget);
  });
}
