# Test Report

## Environment

- OS: Windows 10/11 (`win32`)
- Date: 2026-12-22
- Flutter 3.50.3 stable, Dart 3.14.3
- JDK 17 (Temurin, `C:\Program Files\Eclipse Adoptium\jdk-17.0.19.10-hotspot`)
- Android SDK at `C:\Android\sdk` (build-tools 36.0.0, platform-tools)
- Git for Windows (`bash`) on PATH for the release-script tests

## Executed and passing

- `flutter analyze --no-pub`: **clean, no issues**.
- `flutter build apk --debug`: **succeeded**; APK verified with
  `aapt dump badging`.
- Targeted test files, all passing:
  - `test/ritdash/rit_player_routing_test.dart` (new: scooter media keys drive
    RIT Player when engaged, the phone path stays otherwise, volume mirrors,
    hold-to-skip inference)
  - `test/ritdash/ritdash_features_widget_test.dart` (new: startup welcome,
    Rider Profile save/clear, RITDASH volume popup, Apex default, Light/Dark
    switch and More Themes)
  - `test/providers/vehicle_provider_test.dart`
  - `test/screens/apps/apps_sheet_test.dart`,
    `test/screens/apps/apps_sheet_dash_test.dart`
  - `test/state/media_state_test.dart`, `test/state/access_state_test.dart`
  - `test/providers/profile_save_back_test.dart`,
    `test/providers/media_bridge_test.dart`
  - `test/themes/apex_shade_test.dart`,
    `test/themes/right_edge_quick_controls_test.dart`
  - `test/theme_pack/waivers_test.dart`, `test/catalog/catalog_file_test.dart`
  - `test/alert_banner_lock_gating_widget_test.dart`,
    `test/boot_splash_test.dart`, `test/build_config_release_test.dart`
  - `test/settings_widget_test.dart`, `test/media_widget_test.dart`
  - `test/screens/settings/settings_search_test.dart`,
    `test/screens/settings/settings_structure_test.dart`,
    `test/screens/settings/general_section_test.dart`,
    `test/screens/settings/sound_section_test.dart`
  - `test/overlay_order_test.dart`
  - `test/conformance/apps_sheet_layout_test.dart`
  - `test/theme_pack/waivers_test.dart`

## Full suite: not fully green

The whole legacy suite does not pass, and one complete run exceeds the
10-minute command cap in this environment (runs were killed at 600 s). Known
remaining failures:

- `test/screens/settings/theme_list_test.dart`: legacy assertions that compare
  `DashTheme` instances by identity (RITDASH now tints palette copies), and one
  that expects the upstream Apex author credit while the bundled pack carries
  its own. The style rows were restored as `styles-day` / `styles-night`.
- `test/state/companion_setup_test.dart` and `test/prompt_turn_test.dart`: the
  terms prompt is auto-accepted by RITDASH, so its widget never appears.
- `test/screens/locked/lock_picture_set_test.dart`,
  `test/screens/locked/lock_critical_solid_test.dart` and
  `test/screens/settings/picture_set_picker_test.dart`: on Windows, tearDown
  fails deleting a temp picture directory still held open
  (`PathAccessException`, errno 32). The assertions themselves run first.
- Parts of `test/conformance/dashboard_layout_test.dart` were still failing in
  the last partial run (its full run did not finish). The What's New, theme
  guide, edge panel and quick shade failures found earlier were fixed and
  re-checked individually.

These are recorded rather than claimed as passing.

## Not performed

- No hardware tests on an Ola S1 HMI.
- No emulator/physical-device install test.
- No release-signed build (no release key).
