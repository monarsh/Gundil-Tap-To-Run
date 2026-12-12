import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'config/device_profile.dart';
import 'data/button_store.dart';
import 'services/power/power_controller.dart';
import 'services/power/power_platform.dart';
import 'services/scene_runner.dart';
import 'services/tuya/tuya_credentials.dart';
import 'services/tuya/tuya_service.dart';
import 'services/update_service.dart';
import 'ui/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final profile = DeviceProfile.current();

  if (!kIsWeb) {
    await SystemChrome.setPreferredOrientations(profile.orientations);
    // Normal mode: Android status bar and navigation bar stay visible.
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.black,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Colors.black,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );
  }

  final power = PowerController(
    platform: kIsWeb ? const NoopPowerPlatform() : AndroidPowerPlatform(),
    deviceType: profile.type,
  );
  await power.start();

  final service = TuyaService(SecureCredentialStore());
  runApp(
    GundilApp(
      profile: profile,
      store: ButtonStore(),
      service: service,
      power: power,
      // Tuya blocks calls from a browser (CORS). The web preview uses a demo runner.
      runner: kIsWeb ? const FakeSceneRunner() : TuyaSceneRunner(service),
      // Self-update works on Android only.
      updater: kIsWeb ? null : UpdateService(flavor: profile.type.name),
    ),
  );
}

class GundilApp extends StatelessWidget {
  const GundilApp({
    super.key,
    required this.profile,
    required this.store,
    required this.runner,
    required this.service,
    required this.power,
    this.updater,
  });

  final DeviceProfile profile;
  final ButtonStore store;
  final SceneRunner runner;
  final TuyaService service;
  final PowerController power;
  final UpdateService? updater;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(listenable: power, builder: (context, _) => _app());
  }

  Widget _app() {
    // Pure black saves power on OLED screens.
    final bg = profile.highContrast || power.saving ? Colors.black : const Color(0xFF101418);
    return MaterialApp(
      title: 'Gundil Tap To Run',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: const Color(0xFF1E88E5),
        scaffoldBackgroundColor: bg,
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(profile.textScale),
          // Battery saver: no animations.
          disableAnimations: power.saving || MediaQuery.of(context).disableAnimations,
        ),
        child: _PowerOverlay(power: power, child: child!),
      ),
      home: HomeScreen(
        profile: profile,
        store: store,
        runner: runner,
        service: service,
        power: power,
        updater: updater,
      ),
    );
  }
}

/// Sees every touch for the idle timer. While the screen is dimmed, a dark
/// layer covers the app, and the first touch only wakes the screen.
class _PowerOverlay extends StatelessWidget {
  const _PowerOverlay({required this.power, required this.child});

  final PowerController power;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => power.userActivity(),
      child: Stack(
        children: [
          child,
          if (power.dimmed)
            Positioned.fill(
              child: GestureDetector(
                key: const ValueKey('dim_overlay'),
                behavior: HitTestBehavior.opaque,
                onTap: () {},
                child: const ColoredBox(color: Color(0xB3000000)),
              ),
            ),
        ],
      ),
    );
  }
}
