# RITDASH HMI V1.0 BETA - Build Log

## Final build (2026-12-22)

- Flutter 3.50.3 / Dart 3.14.3, JDK 17, Android SDK 36.
- `flutter analyze --no-pub`: clean.
- `flutter build apk --debug`: succeeded (`assembleDebug`, ~237 s).
- Output copied to:
  - `build/app/outputs/flutter-apk/RITDASH-HMI-V1.0-BETA.apk`
  - `deliverables/RITDASH-HMI-V1.0-BETA.apk`
- SHA-256: `21EC848EE6E5DC3DB0CB429A06C962FEAD6A74130129B20C660195D8571EDBA6`
- Size: `76748955` bytes
- `aapt dump badging`: package `in.abhijithvijayan.opendash`,
  versionName `1.0.0-beta.0`, versionCode 1, label `RITDASH HMI`,
  minSdk 24, targetSdk 36.
- Signed with the Android debug key. No release key exists for this project.

## Project history

- New project `RITDASH-HMI-NEW` created from a clean OpenDash clone (the
  upstream repository was not modified).
- RITDASH identity, logo, About/credits, Rider Profile, welcome overlay,
  offline theme packs, light/dark switch, RIT Player and the glass purple-pink
  redesign were implemented in this tree.
- OTA/update UI was removed for riders; platform, companion and recovery
  internals remain.
- Earlier checkpoint builds produced a stale APK; the final build above
  replaces it.
