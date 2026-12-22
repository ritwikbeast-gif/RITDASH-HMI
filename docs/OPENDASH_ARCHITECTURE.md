# OpenDash Architecture (inspected)

## Source basis
- Upstream: https://github.com/abhijithvijayan/opendash (cloned clean, depth 1)
- Local project: `RITDASH-HMI-NEW` (independent copy; no upstream remote changes)

## High-level structure
- `lib/main.dart` - app bootstrap, provider scope, overlays, screen routing, lifecycle.
- `lib/constants.dart` - app identity/version/repo/package constants.
- `lib/providers/` - vehicle/mock/providers; AIDL vehicle integration.
- `lib/state/` - Riverpod state (theme, settings, OTA, greeting, profile, passcode, etc.).
- `lib/screens/` - UI screens: boot, locked, dashboard, settings, diagnostics, apps, charging, safety, OTA etc.
- `lib/services/` - platform/prefs/analytics/update/logging services.
- `lib/widgets/` - reusable UI components.
- `android/` - Android app, Kotlin services/receivers, AIDL/contract modules (`helper`, `link-contract`, `island`).
- `assets/` - fonts, themes, diagnostics data, icons/images.

## Key areas relevant to RITDASH changes
- Branding: `lib/constants.dart`, `android/app/src/main/AndroidManifest.xml`, launcher resources, boot/about screens.
- Boot/welcome: `lib/screens/boot/boot_screen.dart`, `lib/state/greeting_state.dart`.
- Rider profile persistence: `lib/state/profile_state.dart` + SharedPreferences (`lib/services/prefs_service.dart`).
- Settings: `lib/screens/settings/*` and `lib/state/settings_state.dart`.
- OTA UI: `lib/screens/ota/` and `lib/state/ota_state.dart` (user-facing entry points removed in this checkpoint).
- Themes: `lib/state/theme_*`, `lib/themes/engine/*`, `assets/system/classic.odtheme`.
- Lock screen: `lib/screens/locked/*`.
- Dashboard: `lib/screens/dashboard/*`.
- Control/apps: `lib/screens/apps/*`, control panel widgets.

## RITDASH notes
- Keep original OpenDash vehicle communication/data bindings intact.
- Do not add fake telemetry or bypass security.
- Preserve GPLv3 and OpenDash attribution.
