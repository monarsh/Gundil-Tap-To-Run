# Release Notes (pre-releases)

Pre-release notes. Production notes are in `releases.md`.

## 0.10.0-beta.1 — 2026-12-12
Power management: the app uses less battery. The battery saver is not changed.
- New setting "Screen off on battery after" (Off, 2, 5, 10, 30 min). Default: 10 min (phone, tablet, universal), Off (car).
- On battery, after this idle time, the app stops holding the screen on. Android then turns the screen off. A touch holds the screen on again.
- The update check at app start runs at most once every 12 hours. "Check for update" still checks at once.
- Settings refreshes the scene list only when it is older than 15 minutes. "Load scenes" still loads at once.
- In the background, the app stops listening to charger events. It reads the charger state again when you open it.
- Backups include the new setting.

## 0.9.0-beta.2 — 2026-12-12
- Remove full-screen mode. The Android status bar and navigation bar stay visible.
- The system bars are black with light icons.
- Remove the clock from the top bar. The Android status bar shows the time.

## 0.9.0-beta.1 — 2026-12-12
- Change the home screen from 8 to 10 buttons.
- Layout: landscape 5 x 2 (car, tablet, universal), portrait 2 x 5 (phone, portrait tablet).
- New buttons 9 and 10: "Scene 9" (plug icon) and "Scene 10" (camera icon).
- Your 8 saved buttons stay. The app adds buttons 9 and 10 after them.
- Import reads old backups with 8 buttons and adds buttons 9 and 10.

## 0.8.0-beta.2 — 2026-12-12
- Change export file name to `gundil-taptorun-settings-YYYYMMDD.json` (was `gundil-tap-to-run-settings-YYYY-MM-DD.json`).
- Import still reads old backup files.

## 0.8.0-beta.1 — 2026-12-12
- Add Settings > Power section.
- Add "Keep screen on": Never / While charging / Always. Defaults: car Always, tablet and universal While charging, phone Never.
- Add "Dim screen when idle": Off / 30 s / 1 min / 2 min / 5 min. Defaults: tablet and universal 1 min. The first touch on a dimmed screen only wakes it.
- Add "Battery saver": Auto (follow Android) / On / Off.
- Battery saver: no screen-on without a charger, dims after 1 min at most, pure black theme, no vibration, no animation, no update check at start. A green leaf icon shows in the top bar.
- In the background, the app releases screen-on and brightness, and stops its timers.
- The clock updates once per minute (was every 15 s), and stops in the background.
- Replace the wakelock plugin with a small native power channel (charging, Android battery saver, brightness, screen-on).
- Export and import now include power settings.

## 0.7.0-beta.1 — 2026-12-11
- Add pre-release process: each change is published as a GitHub pre-release with tag `v<version>`.
- Add "Get pre-releases" switch in Settings > App. Default: on. Off: the app updates to production versions only.
- Self-update now reads the release list and picks the newest version for its flavor.
- Version compare supports pre-releases (0.7.0-beta.1 < 0.7.0-beta.2 < 0.7.0).
- The update dialog shows "(pre-release)" for a pre-release.
- Add `releases.md` for production release notes. Baseline: 0.6.1.

## 0.6.1 — 2026-12-08
- Fix: the scene picker was empty until you tapped "Load scenes".
- The app keeps the last scene list on the device and shows it at once.
- Settings refreshes the scene list in the background when it opens.
- The scene picker shows "Loading scenes…" during the refresh and updates when it ends.

## 0.6.0 — 2026-12-08
- Add settings export and import (Settings > Backup).
- Export saves one JSON file: Tuya account (data center, Access ID, Home ID, optional Access Secret) and all 8 buttons (label, icon, color, linked scene).
- Export asks if the file includes the Access Secret.
- Import checks the file and asks before it replaces all settings. A file without the secret keeps the current secret.

## 0.5.2 — 2026-12-08
- Fix Android build: enable core library desugaring (needed by the self-update plugin).
- First release with self-update. 0.5.0 and 0.5.1 were not released.
- One-time step: uninstall v0.4.0 before you install v0.5.2. The old APK has a different key. Enter the Tuya settings again.

## 0.5.1 — 2026-12-08
- Fix CI workflow YAML error. The 0.5.0 build did not run, so 0.5.1 is the first release with self-update.
- One-time step: uninstall v0.4.0 before you install v0.5.1. The old APK has a different key. Enter the Tuya settings again.

## 0.5.0 — 2026-12-08
- Add self-update from GitHub Releases.
- The app checks for a new version at start. Settings has a "Check for update" button.
- The app asks before it updates, downloads the APK for its flavor, checks SHA-256, and opens the Android installer.
- Sign all release APKs with one fixed key. Android accepts updates only with the same key.
- CI publishes a GitHub Release `v<version>` with 4 APKs when `pubspec.yaml` has a new version.
- One-time step: uninstall v0.4.0 before you install v0.5.0. The old APK has a different key. Enter the Tuya settings again.

## 0.4.0 — 2026-12-08
- Add Tuya Cloud integration. Buttons run SmartLife Tap-to-Run scenes.
- Add Tuya Cloud account settings: data center, Access ID, Access Secret, optional Home ID.
- Add "Test connection" and "Load scenes" buttons.
- Add scene picker in the button edit dialog.
- Store Access Secret in encrypted storage (Android Keystore).
- Find homes from the linked SmartLife account. Use the current scene API, with fallback to the legacy API.
- Show a "link off" badge on buttons with no scene. A tap shows a hint and does not run.
- Show the error reason when a scene fails (Tuya error, no internet, timeout).
- Add in-app help: how to get Access ID and Secret.
- Web preview still uses a demo runner, because Tuya blocks browser calls.

## 0.3.0 — 2026-12-08
- Add confirmation dialog before a scene runs.
- Dialog shows button icon, "Run "<label>"?", and large Cancel and Run buttons (64 px high).
- Tap outside the dialog cancels.

## 0.2.0 — 2026-12-08
- Add app logo and icon: cute button mascot "Gundil" with lightning bolt and tap ripples.
- Add adaptive launcher icon (Android 8+) and rounded legacy icon (Android 7).
- Add web favicon and PWA icons.
- Show logo in the top bar.
- Rename app to "Gundil Tap To Run" in all flavors.
- Rename APK output to `gundil-tap-to-run.apk`. CI uploads one artifact per flavor.
- Fix CI build: replace disabled `resValue` with `manifestPlaceholders`.

## 0.1.0 — 2026-12-08
- Add Flutter app: 8 big full-screen buttons (UI draft).
- Add 4 Android flavors: phone, tablet, car (head unit), universal. Minimum Android 7.0 (API 24).
- Add settings: edit label, icon and color of each button. Data stays on the device.
- Add tap states: running, done, error. Taps use a fake runner (no Tuya yet).
- Car flavor: landscape lock, black background, larger text, screen stays on.
- Settings gear opens on long-press only.
- Add GitHub Actions workflow: analyze, test, build 4 APKs.

## 0.0.1 — 2026-12-08
- Add `handover.md` with working rules.
- Add `update.md` for release notes.
