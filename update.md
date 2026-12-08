# Release Notes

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
