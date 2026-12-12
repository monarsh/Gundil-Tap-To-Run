import 'package:flutter/services.dart';

/// Charging and system battery saver state.
class PowerState {
  const PowerState({this.charging = false, this.systemSaver = false});

  final bool charging;
  final bool systemSaver;

  factory PowerState.fromMap(Object? m) {
    final map = (m as Map?) ?? const {};
    return PowerState(
      charging: map['charging'] == true,
      systemSaver: map['powerSave'] == true,
    );
  }
}

/// Device power functions. Android uses the "gundil/power" channel
/// in MainActivity.kt.
abstract class PowerPlatform {
  Future<PowerState> state();
  Stream<PowerState> changes();

  /// 0..1 sets the app screen brightness. Null gives control back to the system.
  Future<void> setBrightness(double? value);
  Future<void> setKeepScreenOn(bool on);
}

class AndroidPowerPlatform implements PowerPlatform {
  static const _methods = MethodChannel('gundil/power');
  static const _events = EventChannel('gundil/power/events');

  @override
  Future<PowerState> state() async =>
      PowerState.fromMap(await _methods.invokeMethod<Object?>('getState'));

  @override
  Stream<PowerState> changes() => _events.receiveBroadcastStream().map(PowerState.fromMap);

  @override
  Future<void> setBrightness(double? value) =>
      _methods.invokeMethod<void>('setBrightness', {'value': value ?? -1.0});

  @override
  Future<void> setKeepScreenOn(bool on) =>
      _methods.invokeMethod<void>('setKeepScreenOn', {'on': on});
}

/// Does nothing. For the web preview and tests.
class NoopPowerPlatform implements PowerPlatform {
  const NoopPowerPlatform();

  @override
  Future<PowerState> state() async => const PowerState();

  @override
  Stream<PowerState> changes() => const Stream.empty();

  @override
  Future<void> setBrightness(double? value) async {}

  @override
  Future<void> setKeepScreenOn(bool on) async {}
}
