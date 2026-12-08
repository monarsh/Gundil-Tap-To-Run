import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gundil_tap_to_run/config/device_profile.dart';
import 'package:gundil_tap_to_run/data/button_store.dart';
import 'package:gundil_tap_to_run/main.dart';
import 'package:gundil_tap_to_run/services/scene_runner.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> pumpApp(WidgetTester tester, DeviceType type, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(GundilApp(
    profile: DeviceProfile.of(type),
    store: ButtonStore(),
    runner: const FakeSceneRunner(delay: Duration(milliseconds: 100)),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('grid shape per device', () {
    expect(DeviceProfile.of(DeviceType.phone).gridFor(1000, 500), (2, 4));
    expect(DeviceProfile.of(DeviceType.car).gridFor(500, 1000), (4, 2));
    expect(DeviceProfile.of(DeviceType.universal).gridFor(1000, 500), (4, 2));
    expect(DeviceProfile.of(DeviceType.universal).gridFor(500, 1000), (2, 4));
  });

  for (final (type, size) in [
    (DeviceType.phone, const Size(412, 915)),
    (DeviceType.tablet, const Size(1280, 800)),
    (DeviceType.car, const Size(1024, 600)),
    (DeviceType.universal, const Size(800, 1280)),
  ]) {
    testWidgets('8 buttons render without overflow on ${type.name}', (tester) async {
      await pumpApp(tester, type, size);
      for (var i = 1; i <= 8; i++) {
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
}
