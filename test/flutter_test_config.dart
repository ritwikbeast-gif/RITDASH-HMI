import 'dart:async';
import 'dart:io';

import 'package:ritdash_hmi/models/app_catalog.dart';
import 'package:ritdash_hmi/state/access_state.dart';
import 'package:ritdash_hmi/state/auto_brightness.dart';
import 'package:ritdash_hmi/state/pack_registry.dart';
import 'package:ritdash_hmi/state/riding_lockout.dart';
import 'package:ritdash_hmi/state/riding_settings.dart';
import 'package:ritdash_hmi/state/theme_choice.dart';
import 'package:ritdash_hmi/state/theme_state.dart';
import 'package:ritdash_hmi/screens/ritdash/welcome_overlay.dart';

import 'theme_pack/gallery_fixtures.dart';

/// Time-based theme switching and auto brightness are on by default, so
/// every test would otherwise look different after dark. Noon unless a
/// test pins its own.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  AutoThemeScheduler.clock = () => DateTime(2026, 1, 1, 12);
  AutoBrightness.clock = () => DateTime(2026, 1, 1, 12);
  RidingFeature.debugDefaults = const {RidingFeature.autoBrightness: false};
  AccessNotifier.debugAskAfterUnlock = false;
  RidingLockout.settle = Duration.zero;
  // The pre-RITDASH suite assumes Classic's fresh theme and taps the dashboard
  // straight away. The shipped app defaults to Apex and always shows the
  // startup welcome; test/ritdash covers both, opting back in explicitly.
  ThemeChoice.debugLegacyFreshTheme = true;
  WelcomeOverlay.debugShowOnStart = false;
  // A frozen copy of catalog/catalog.json, so changing the app list (which
  // needs no release) never turns a test red. test/catalog/ checks the
  // real file.
  // Themes are sourced from the gallery repo. CI checks it out and assembles
  // the signed gallery's pack sources before running the conformance suite.
  PackRegistry.clear();
  if (!PackRegistry.registerSystemClassic(
    File('assets/system/classic.odtheme').readAsBytesSync(),
  )) {
    throw StateError('The bundled Classic system pack did not load in tests');
  }
  GalleryFixtures.loadIntoRegistry();
  CatalogStore.debugUseBundled(
    File('test/fixtures/catalog/bundled.json').readAsStringSync(),
  );
  await testMain();
}
