import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';

import '../../config/device_profile.dart';
import 'power_platform.dart';
import 'power_settings.dart';

/// Screen and battery rules of the app:
/// - Keeps the screen on only when the setting and charging state allow it.
/// - Dims the screen after an idle time, while the screen is kept on.
/// - Battery saver: no screen-on without a charger, faster dimming,
///   no haptics or animations, no update check at start.
/// - In the background: releases screen-on and brightness, stops timers.
class PowerController extends ChangeNotifier with WidgetsBindingObserver {
  PowerController({required this.platform, required this.deviceType});

  final PowerPlatform platform;
  final DeviceType deviceType;

  /// Brightness while dimmed (0..1).
  static const dimBrightness = 0.05;

  /// Dim time in battery saver mode when "Dim" is off.
  static const saverDimSeconds = 60;

  PowerSettings _settings = PowerSettings.defaultsFor(DeviceType.universal);
  PowerState _state = const PowerState();
  bool _foreground = true;
  bool _dimmed = false;
  bool _started = false;
  Timer? _idle;
  StreamSubscription<PowerState>? _sub;

  PowerSettings get settings => _settings;
  PowerState get state => _state;
  bool get dimmed => _dimmed;

  /// True when the app saves battery now.
  bool get saving => switch (_settings.saver) {
        BatterySaver.on => true,
        BatterySaver.off => false,
        BatterySaver.auto => _state.systemSaver,
      };

  /// True when the app keeps the screen on now.
  bool get keepOn {
    if (!_foreground) return false;
    final wanted = switch (_settings.keepScreenOn) {
      KeepScreenOn.always => true,
      KeepScreenOn.charging => _state.charging,
      KeepScreenOn.never => false,
    };
    // Battery saver: never hold the screen on without a charger.
    return wanted && !(saving && !_state.charging);
  }

  /// Idle time before dimming, or 0 for no dimming.
  int get dimAfterSeconds {
    if (!keepOn) return 0;
    final d = _settings.dimAfterSeconds;
    if (!saving || _state.charging) return d;
    return d == 0 ? saverDimSeconds : min(d, saverDimSeconds);
  }

  Future<void> start() async {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _settings = await PowerSettings.load(deviceType);
    try {
      _state = await platform.state();
    } catch (_) {}
    _sub = platform.changes().listen((s) {
      _state = s;
      _apply();
    }, onError: (_) {});
    await _apply();
  }

  Future<void> update(PowerSettings s) async {
    _settings = s;
    await s.save();
    await _apply();
  }

  /// Call on each touch. Returns true when the touch only woke a dimmed screen.
  bool userActivity() {
    final wasDimmed = _dimmed;
    if (wasDimmed) {
      _dimmed = false;
      platform.setBrightness(null);
      notifyListeners();
    }
    _restartIdle();
    return wasDimmed;
  }

  Future<void> _apply() async {
    try {
      await platform.setKeepScreenOn(keepOn);
    } catch (_) {}
    if (_dimmed && dimAfterSeconds == 0) {
      _dimmed = false;
      try {
        await platform.setBrightness(null);
      } catch (_) {}
    }
    _restartIdle();
    notifyListeners();
  }

  void _restartIdle() {
    _idle?.cancel();
    final secs = dimAfterSeconds;
    if (secs == 0 || _dimmed) return;
    _idle = Timer(Duration(seconds: secs), () {
      _dimmed = true;
      platform.setBrightness(dimBrightness).catchError((_) {});
      notifyListeners();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final fg = state == AppLifecycleState.resumed;
    if (fg == _foreground) return;
    _foreground = fg;
    if (!fg) {
      _idle?.cancel();
      _dimmed = false;
      platform.setBrightness(null).catchError((_) {});
      _apply();
    } else {
      platform.state().then((st) {
        _state = st;
        _apply();
      }).catchError((_) {
        _apply();
      });
    }
  }

  @override
  void dispose() {
    _idle?.cancel();
    _sub?.cancel();
    if (_started) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
