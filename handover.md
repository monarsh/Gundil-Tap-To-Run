# Handover

## Current state
- Version: 0.3.0 (UI draft + logo + confirmation dialog). Shown to user as screenshots. Waiting for UI feedback.
- Buttons do NOT control SmartLife yet. `FakeSceneRunner` waits 1 s and reports success.
- Next step: v0.4.0 = Tuya Cloud integration (after user approves UI).

## Decisions (from user)
- Control method: Tuya Cloud API, SmartLife "Tap-to-Run" scenes.
- Car device: Android head unit with full Android 7 (not Android Auto).
- Button labels: placeholders "Scene 1".."Scene 8", editable in app.
- App name: "Gundil Tap To Run" (all flavors).
- Each button tap asks for confirmation before the scene runs (`lib/ui/confirm_dialog.dart`).
- APK file name: `gundil-tap-to-run.apk`. CI artifact per flavor: `gundil-tap-to-run-<flavor>`.

## Structure
- `lib/main.dart` — app entry. Sets orientation, immersive mode, wakelock (car).
- `lib/config/device_profile.dart` — flavor detection and grid shape per device.
- `lib/models/scene_button.dart` — button model, icon set, color set.
- `lib/data/button_store.dart` — saves buttons in `shared_preferences`.
- `lib/services/scene_runner.dart` — `SceneRunner` interface + `FakeSceneRunner`.
- `lib/ui/` — `home_screen.dart`, `big_button.dart`, `confirm_dialog.dart`, `settings_screen.dart`.
- `test/widget_test.dart` — layout, tap state, settings save.
- `android/app/build.gradle.kts` — `minSdk = 24`, flavors phone/tablet/car/universal.
- `.github/workflows/build.yml` — GitHub-hosted runner, matrix of 4 flavors, on push to `main`.

## Branding
- Source: `assets/branding/logo_foreground.svg` + `logo_background.svg`.
- PNGs (`icon.png`, `logo.png`, `icon_foreground.png`, `icon_background.png`, `logo_wordmark.png`) are rendered from the SVGs with Playwright (Chromium).
- Launcher icons: `dart run flutter_launcher_icons` (config in `pubspec.yaml`).

## Flavor detection order
`--dart-define=FLAVOR` → Android flavor (`appFlavor`) → web `?flavor=` → universal.

## Build commands
- `flutter test`
- `flutter build apk --release --flavor car --dart-define=FLAVOR=car` → rename to `gundil-tap-to-run.apk`
- Web preview: `flutter build web`, then open `build/web/index.html?flavor=car`.

## Notes
- Flutter 3.50 deprecates `package:flutter/material.dart`. Use `package:material_ui/material_ui.dart`.
- Git tags are refused by the push proxy. Versions are recorded in `update.md` and `pubspec.yaml`.
- Flutter is not preinstalled in new sessions. Install: `git clone --depth 1 -b stable https://github.com/flutter/flutter.git /opt/flutter`.

## v0.4.0 plan (Tuya)
- `TuyaSceneRunner`: region endpoint (EU/US/CN/IN), Access ID + Secret in `flutter_secure_storage`.
- HMAC-SHA256 request signing. Token: `GET /v1.0/token?grant_type=1`.
- List scenes and trigger scene. Settings: "Load scenes" to link each button.

## Working rules (from user)
1. Reply in English. Use Simplified Technical English:
   - Answer first. Then reason. Then steps.
   - Fit in one screen. Maximum 15 lines.
   - One idea per sentence. Maximum 20 words.
   - Use active voice. Write steps as commands.
   - One word for one meaning. No synonyms.
   - No intro, proverbs or empty sentences.
   - Do not repeat the question.
2. For each fix or change, publish a new version. Use semantic versioning.
3. For each published version, add release notes to `update.md`.
4. Keep `handover.md` updated for the next session.
5. For each fix or change, commit and push to the `main` branch.
6. Use a GitHub-hosted runner (GitHub Actions) if CI is needed.
