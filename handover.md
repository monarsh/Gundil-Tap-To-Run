# Handover

## Current state
- Version: 0.10.0-beta.1 (pre-release, power use: screen off on battery, fewer network calls). Update check at start: max once per 12 h (`UpdateService.checkIfDue`). Latest production: 0.6.1.
- Android: buttons run SmartLife Tap-to-Run scenes through Tuya Cloud (`TuyaSceneRunner`).
- Web preview: `FakeSceneRunner` (Tuya blocks browser calls, CORS).
- User confirmed v0.4.0 works on a real device with real Tuya scenes.
- Self-update (v0.5.0): app checks GitHub Releases at start and from settings.
- Next step: wait for user request.

## Decisions (from user)
- Control method: Tuya Cloud API, SmartLife "Tap-to-Run" scenes.
- Car device: Android head unit with full Android 7 (not Android Auto).
- Buttons: 10 (`kButtonCount` in `lib/models/scene_button.dart`). Placeholders "Scene 1".."Scene 10", editable. Grid 5 x 2 landscape, 2 x 5 portrait (`DeviceProfile.gridFor`). `SceneButton.fill()` pads older saved lists and backups (8 buttons) to 10.
- App name: "Gundil Tap To Run" (all flavors).
- Each button tap asks for confirmation before the scene runs (`lib/ui/confirm_dialog.dart`).
- APK file name: `gundil-tap-to-run.apk`. CI artifact per flavor: `gundil-tap-to-run-<flavor>`.

## Structure
- `lib/main.dart` — app entry. Sets orientation, immersive mode, wakelock (car).
- `lib/config/device_profile.dart` — flavor detection and grid shape per device.
- `lib/models/scene_button.dart` — button model, icon set, color set.
- `lib/data/button_store.dart` — saves buttons in `shared_preferences`.
- `lib/services/scene_runner.dart` — `SceneRunner` interface, `FakeSceneRunner`, `TuyaSceneRunner`, `NoSceneLinked`.
- `lib/services/error_text.dart` — error → short user text.
- `lib/services/update_service.dart` — GitHub `releases/latest` check, version compare, install via `ota_update`.
- `lib/ui/update_dialog.dart` — update prompt + download progress.
- `lib/data/scene_cache.dart` — last scene list in `shared_preferences`. Settings shows it, then refreshes in the background (`_initScenes`) only when the list is missing or older than 15 min (`SceneCache.isStale`). Edit dialog listens to a `ValueNotifier`.
- Power (0.8.0-beta.1):
  - `android/app/src/main/kotlin/.../MainActivity.kt` — channel `gundil/power` (getState, setBrightness, setKeepScreenOn) + event channel `gundil/power/events` (charging, Android power save). No plugin: `battery_plus` conflicts with `flutter_secure_storage` (dbus versions). `wakelock_plus` removed.
  - `lib/services/power/power_platform.dart` — `AndroidPowerPlatform`, `NoopPowerPlatform` (web/tests).
  - `lib/services/power/power_settings.dart` — keep screen on, dim after, screen off on battery after (0.10.0), battery saver; per-device defaults; prefs.
  - `lib/services/power/power_controller.dart` — rules: screen-on, idle dim, saver, background release. 0.10.0: on battery, releases screen-on after `screenOffAfterSeconds` idle (`released`; default 10 min, car 0); stops charger events in the background and listens again at resume. `userActivity()` from a root `Listener` in `main.dart` (`_PowerOverlay`).
- `lib/services/settings_backup.dart` — JSON backup format (`app: gundil-tap-to-run`, `format: 1`, `tuya`, `buttons`). Bump `format` only for breaking changes; decode refuses newer formats. Export file name: `gundil-taptorun-settings-YYYYMMDD.json`. Keep the JSON `app` id `gundil-tap-to-run` (old backups need it).
- Export/import UI in `settings_screen.dart` uses `file_picker` (save dialog / file picker). Import saves directly to `ButtonStore` and `TuyaService`.
- `lib/services/tuya/` — `tuya_region.dart` (7 data centers), `tuya_credentials.dart` (model + `SecureCredentialStore` / `MemoryCredentialStore`), `tuya_signer.dart`, `tuya_client.dart`, `tuya_service.dart` (credentials + shared client).
- `lib/models/tuya_scene.dart` — scene id, name, homeId, api (v2 / legacy).
- `lib/ui/` — `home_screen.dart`, `big_button.dart`, `confirm_dialog.dart`, `settings_screen.dart`.
- `test/` — `widget_test.dart` (UI), `tuya_signer_test.dart` (signature vs Python vector), `tuya_client_test.dart` (MockClient).
- `android/app/build.gradle.kts` — `minSdk = 24`, flavors phone/tablet/car/universal.
- `.github/workflows/build.yml` — GitHub-hosted runner, matrix of 4 flavors, then `release` job, on push to `main`.

## Release process (IMPORTANT)
- Each fix or change = new PRE-RELEASE version, e.g. `0.7.0-beta.1`, then `0.7.0-beta.2`.
  - Bump `version:` in `pubspec.yaml` (e.g. `0.7.0-beta.2+11`, build number always +1).
  - Add `## 0.7.0-beta.2 — date` section to `update.md`.
  - Commit and push to `main`. CI creates GitHub pre-release with tag `v0.7.0-beta.2`.
- Production release ONLY when the user asks:
  - Version without suffix (e.g. `0.7.0+N`). Concludes all its pre-releases.
  - Add `## 0.7.0 — date` section to `releases.md` that sums up all pre-releases since the last production.
  - Push. CI creates a normal release, marked latest.
- Next pre-release after a production 0.7.0: `0.7.1-beta.1` (fix) or `0.8.0-beta.1` (feature).
- CI fails if the version section is missing in `update.md` / `releases.md`. Same version twice = no new release.
- Release assets: `gundil-tap-to-run-<flavor>.apk`. The app saves the file as `gundil-tap-to-run.apk`, checks the SHA-256 digest, and opens the installer.
- Self-update channel: Settings > App > "Get pre-releases" (default on). On: newest of all releases. Off: production only.
- Validate workflow YAML before push: `python3 -c "import yaml;yaml.safe_load(open('.github/workflows/build.yml'))"`.
- `ota_update` needs core library desugaring (`android/app/build.gradle.kts`).
- Signing: `android/app/gundil-release.jks` + `android/key.properties` are committed on purpose (user choice; proxy blocks setting GitHub secrets). NEVER change or regenerate this key: installed apps would reject every update.
- Android needs "Install unknown apps" permission for the app (asked by the system on first update).
- Git tags cannot be pushed from the session (proxy). CI makes the tags through releases.
- Runner: GitHub-hosted (`ubuntu-latest`) because the repo is public. If the repo becomes private, use a self-hosted runner.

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
- Flutter is not preinstalled in new sessions. Install: `git clone --depth 1 -b stable https://github.com/flutter/flutter.git /opt/flutter`.

## Tuya Cloud API (verified on developer.tuya.com, 2026-12)
- Hosts: see `tuya_region.dart`.
- Sign: `stringToSign = METHOD
SHA256(body)

URL` (query sorted). Token call: `client_id + t + nonce + stringToSign`. Business call: `client_id + access_token + t + nonce + stringToSign`. HMAC-SHA256 with secret, upper-case hex.
- Token: `GET /v1.0/token?grant_type=1`. Client gets a new token 60 s before expiry, and retries once on codes 1010/1011/1012.
- List scenes: `GET /v2.0/cloud/scene/rule?space_id=<home>&type=scene` → fallback `GET /v1.1/homes/<home>/scenes`.
- Trigger: `POST /v2.0/cloud/scene/rule/<id>/actions/trigger` (v2) or `POST /v1.0/homes/<home>/scenes/<id>/trigger` (legacy).
- NOT verified: home lookup `GET /v1.0/iot-01/associated-users/devices` → `owner_id`. Manual Home ID field is the fallback.

## User setup (Tuya)
1. platform.tuya.com → Cloud → Create Cloud Project (Smart Home, same data center as SmartLife account).
2. Project → Devices → Link App Account → scan QR with SmartLife app.
3. Copy Access ID and Access Secret into app settings. Test connection → Load scenes → link each button.
4. IoT Core free trial must be renewed when it ends.

## Working rules (from user, updated 2026-12-11)
1. Reply in English. Use Simplified Technical English:
   - Answer first. Then reason. Then steps.
   - Fit in one screen. Maximum 15 lines.
   - One idea per sentence. Maximum 20 words.
   - Use active voice. Write steps as commands.
   - One word for one meaning. No synonyms.
   - No intro, proverbs or empty sentences.
   - Do not repeat the question.
2. Use semantic versioning.
3. Publish every fix and change as a pre-release version, with a tag.
4. Release a production version only when the user asks. It concludes its pre-releases.
5. Put production release notes in `releases.md`. Pre-release notes go in `update.md`.
6. After every fix or change, update `handover.md`.
7. After every fix or change, commit and push to `main`.
8. Use a GitHub-hosted runner if the repo is public. Use a self-hosted runner if the repo is private.
