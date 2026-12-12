import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gundil_tap_to_run/config/device_profile.dart';
import 'package:gundil_tap_to_run/services/power/power_controller.dart';
import 'package:gundil_tap_to_run/services/power/power_platform.dart';
import 'package:gundil_tap_to_run/services/power/power_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakePower implements PowerPlatform {
  FakePower([this.current = const PowerState()]);

  PowerState current;
  late final _changes = StreamController<PowerState>.broadcast(
    onListen: () => listening = true,
    onCancel: () => listening = false,
  );
  bool listening = false;
  bool keepOn = false;
  double? brightness;

  void emit(PowerState s) {
    current = s;
    _changes.add(s);
  }

  @override
  Future<PowerState> state() async => current;

  @override
  Stream<PowerState> changes() => _changes.stream;

  @override
  Future<void> setBrightness(double? value) async => brightness = value;

  @override
  Future<void> setKeepScreenOn(bool on) async => keepOn = on;
}

Future<(PowerController, FakePower)> make(WidgetTester tester, DeviceType type,
    {PowerState state = const PowerState()}) async {
  final fake = FakePower(state);
  final c = PowerController(platform: fake, deviceType: type);
  addTearDown(c.dispose);
  await c.start();
  await tester.pump();
  return (c, fake);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('car default: screen always on', (tester) async {
    final (c, fake) = await make(tester, DeviceType.car);
    expect(c.settings.keepScreenOn, KeepScreenOn.always);
    expect(fake.keepOn, isTrue);
  });

  testWidgets('tablet default: screen on only while charging', (tester) async {
    final (c, fake) = await make(tester, DeviceType.tablet);
    expect(fake.keepOn, isFalse);
    fake.emit(const PowerState(charging: true));
    await tester.pump();
    expect(fake.keepOn, isTrue);
    fake.emit(const PowerState(charging: false));
    await tester.pump();
    expect(fake.keepOn, isFalse);
    expect(c.keepOn, isFalse);
  });

  testWidgets('dims after idle time, first touch wakes', (tester) async {
    final (c, fake) = await make(tester, DeviceType.tablet, state: const PowerState(charging: true));
    expect(c.dimAfterSeconds, 60);
    await tester.pump(const Duration(seconds: 59));
    expect(c.dimmed, isFalse);
    await tester.pump(const Duration(seconds: 2));
    expect(c.dimmed, isTrue);
    expect(fake.brightness, PowerController.dimBrightness);
    expect(c.userActivity(), isTrue);
    expect(c.dimmed, isFalse);
    expect(fake.brightness, isNull);
    expect(c.userActivity(), isFalse);
  });

  testWidgets('touch restarts the idle timer', (tester) async {
    final (c, _) = await make(tester, DeviceType.tablet, state: const PowerState(charging: true));
    await tester.pump(const Duration(seconds: 50));
    c.userActivity();
    await tester.pump(const Duration(seconds: 50));
    expect(c.dimmed, isFalse);
    await tester.pump(const Duration(seconds: 11));
    expect(c.dimmed, isTrue);
  });

  testWidgets('auto battery saver follows Android saver', (tester) async {
    final (c, fake) = await make(tester, DeviceType.car);
    expect(c.saving, isFalse);
    fake.emit(const PowerState(systemSaver: true));
    await tester.pump();
    expect(c.saving, isTrue);
    // Saver without charger: no screen-on, even with "Always".
    expect(fake.keepOn, isFalse);
    fake.emit(const PowerState(systemSaver: true, charging: true));
    await tester.pump();
    expect(fake.keepOn, isTrue);
  });

  testWidgets('saver on: dims faster on battery', (tester) async {
    final (c, _) = await make(tester, DeviceType.car);
    await c.update(c.settings.copyWith(saver: BatterySaver.off, dimAfterSeconds: 300));
    expect(c.dimAfterSeconds, 300);
    await c.update(c.settings.copyWith(saver: BatterySaver.on, keepScreenOn: KeepScreenOn.always));
    // On battery with saver: no screen-on, so no dim timer.
    expect(c.keepOn, isFalse);
    expect(c.dimAfterSeconds, 0);
  });

  testWidgets('background releases screen-on and brightness', (tester) async {
    final (c, fake) = await make(tester, DeviceType.car);
    expect(fake.keepOn, isTrue);
    c.didChangeAppLifecycleState(AppLifecycleState.paused);
    await tester.pump();
    expect(fake.keepOn, isFalse);
    expect(fake.brightness, isNull);
    c.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await tester.pump();
    expect(fake.keepOn, isTrue);
  });

  testWidgets('settings are saved', (tester) async {
    final (c, _) = await make(tester, DeviceType.phone);
    await c.update(c.settings.copyWith(keepScreenOn: KeepScreenOn.charging, dimAfterSeconds: 120));
    final loaded = await PowerSettings.load(DeviceType.phone);
    expect(loaded.keepScreenOn, KeepScreenOn.charging);
    expect(loaded.dimAfterSeconds, 120);
  });

  testWidgets('on battery: releases screen after idle, touch holds it again', (tester) async {
    final (c, fake) = await make(tester, DeviceType.tablet);
    await c.update(c.settings.copyWith(keepScreenOn: KeepScreenOn.always, dimAfterSeconds: 60));
    expect(c.settings.screenOffAfterSeconds, 600);
    expect(fake.keepOn, isTrue);
    await tester.pump(const Duration(seconds: 61));
    expect(c.dimmed, isTrue);
    await tester.pump(const Duration(seconds: 540));
    expect(c.released, isTrue);
    expect(fake.keepOn, isFalse);
    expect(c.dimmed, isFalse);
    expect(fake.brightness, isNull);
    c.userActivity();
    await tester.pump();
    expect(c.released, isFalse);
    expect(fake.keepOn, isTrue);
  });

  testWidgets('charging: no release after idle', (tester) async {
    final (c, fake) = await make(tester, DeviceType.tablet, state: const PowerState(charging: true));
    await tester.pump(const Duration(seconds: 3600));
    expect(c.released, isFalse);
    expect(fake.keepOn, isTrue);
  });

  testWidgets('car default: never releases the screen', (tester) async {
    final (c, fake) = await make(tester, DeviceType.car);
    expect(c.settings.screenOffAfterSeconds, 0);
    await tester.pump(const Duration(seconds: 3600));
    expect(fake.keepOn, isTrue);
  });

  testWidgets('background stops charger events, resume starts them', (tester) async {
    final (c, fake) = await make(tester, DeviceType.tablet);
    expect(fake.listening, isTrue);
    c.didChangeAppLifecycleState(AppLifecycleState.paused);
    await tester.pump();
    expect(fake.listening, isFalse);
    c.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await tester.pump();
    expect(fake.listening, isTrue);
  });
}
