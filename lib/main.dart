import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'config/device_profile.dart';
import 'data/button_store.dart';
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
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    if (profile.keepScreenOn) await WakelockPlus.enable();
  }

  final service = TuyaService(SecureCredentialStore());
  runApp(GundilApp(
    profile: profile,
    store: ButtonStore(),
    service: service,
    // Tuya blocks calls from a browser (CORS). The web preview uses a demo runner.
    runner: kIsWeb ? const FakeSceneRunner() : TuyaSceneRunner(service),
    // Self-update works on Android only.
    updater: kIsWeb ? null : UpdateService(flavor: profile.type.name),
  ));
}

class GundilApp extends StatelessWidget {
  const GundilApp({
    super.key,
    required this.profile,
    required this.store,
    required this.runner,
    required this.service,
    this.updater,
  });

  final DeviceProfile profile;
  final ButtonStore store;
  final SceneRunner runner;
  final TuyaService service;
  final UpdateService? updater;

  @override
  Widget build(BuildContext context) {
    final bg = profile.highContrast ? Colors.black : const Color(0xFF101418);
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
        ),
        child: child!,
      ),
      home: HomeScreen(
        profile: profile,
        store: store,
        runner: runner,
        service: service,
        updater: updater,
      ),
    );
  }
}
