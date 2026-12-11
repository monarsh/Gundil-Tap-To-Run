# Production Releases

Each production version concludes its pre-releases. Pre-release notes are in `update.md`.

## 0.6.1 — 2026-12-08
Baseline. Versions 0.1.0 to 0.6.1 were published before the pre-release process. This entry concludes them.
- 8 big full-screen buttons. Each button runs a SmartLife Tap-to-Run scene through Tuya Cloud.
- 4 Android flavors: phone, tablet, car head unit (Android 7+), universal. APK: `gundil-tap-to-run.apk`.
- Confirmation dialog before a scene runs. Buttons with no scene show a "link off" badge and a hint.
- Settings: Tuya account (data center, Access ID, encrypted Access Secret, optional Home ID), Test connection, Load scenes.
- Button editor: label, icon, color, linked scene. Scene list is cached and refreshes when settings opens.
- Settings export and import as one JSON file, with optional Access Secret.
- Self-update from GitHub Releases. All APKs are signed with one fixed key.
- App logo and launcher icon (Gundil mascot).
