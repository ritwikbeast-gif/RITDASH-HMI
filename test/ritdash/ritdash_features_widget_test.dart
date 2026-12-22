import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ritdash_hmi/models/vehicle_data.dart';
import 'package:ritdash_hmi/providers/mock_provider.dart';
import 'package:ritdash_hmi/ritdash/internal_apps.dart';
import 'package:ritdash_hmi/screens/ritdash/welcome_overlay.dart';
import 'package:ritdash_hmi/screens/settings/sections/display_section.dart';
import 'package:ritdash_hmi/screens/settings/sections/profile_section.dart';
import 'package:ritdash_hmi/screens/settings/settings_look.dart';
import 'package:ritdash_hmi/services/analytics_logger.dart';
import 'package:ritdash_hmi/services/prefs_service.dart';
import 'package:ritdash_hmi/state/active_theme.dart';
import 'package:ritdash_hmi/state/media_state.dart';
import 'package:ritdash_hmi/state/pack_registry.dart';
import 'package:ritdash_hmi/state/profile_state.dart';
import 'package:ritdash_hmi/state/settings_state.dart';
import 'package:ritdash_hmi/state/theme_choice.dart';
import 'package:ritdash_hmi/state/theme_state.dart';
import 'package:ritdash_hmi/theme_pack/pack_format.dart';
import 'package:ritdash_hmi/themes/registry.dart';
import 'package:ritdash_hmi/widgets/overlays/volume_overlay.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../conformance/support.dart' show loadDashFonts;
import '../helpers/apex.dart';

Finder k(String key) => find.byKey(ValueKey(key));

/// The test config registers the original gallery fixtures; this file checks
/// the actual bundled RITDASH Apex pack (which adds the light palette).
void _registerBundledApex() {
  final parsed = parsePack(
    File('assets/theme-migrations/apex.odtheme').readAsBytesSync(),
    fromGallery: true,
  );
  final pack = parsed.pack;
  expect(pack, isNotNull, reason: parsed.refusals.join('; '));
  final theme = PackRegistry.fromPack(
    'apex',
    pack!,
    const {},
    const {},
    origin: 'RITDASH',
  );
  expect(theme, isNotNull);
  expect(registerGalleryTheme(theme!), isTrue);
  expect(themeById('apex').palettes.any((p) => p.palette.isLight), isTrue);
}

class _WelcomeHost extends ConsumerWidget {
  const _WelcomeHost();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: Stack(
      children: [
        const SizedBox.expand(),
        if (ref.watch(welcomeOverlayProvider)) const WelcomeOverlay(),
      ],
    ),
  );
}

void main() {
  setUpAll(() async {
    await loadDashFonts();
    _registerBundledApex();
  });

  setUp(() async {
    WelcomeOverlay.debugShowOnStart = true;
    ThemeChoice.debugLegacyFreshTheme = false;
    AnalyticsLogger.instance.resetForTest();
    SharedPreferences.setMockInitialValues({});
    PrefsService.resetForTest();
    await PrefsService.init();
    // Keep UI taps silent and headless: no audio engine in widget tests.
    await PrefsService.setString(
      PrefsKeys.sound,
      jsonEncode({'buttonSounds': false}),
    );
  });

  tearDown(() {
    RiderNameNotifier.resetMemoryForTest();
    PrefsService.resetForTest();
    AnalyticsLogger.instance.monoOverride = null;
    WelcomeOverlay.debugShowOnStart = false;
    ThemeChoice.debugLegacyFreshTheme = true;
  });

  group('RITDASH startup welcome', () {
    testWidgets(
      'shows the saved rider name and dismisses itself after 3 seconds',
      (tester) async {
        final container = ProviderContainer();
        addTearDown(container.dispose);
        await container.read(riderNameProvider.notifier).setName('Ritwik');

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: _WelcomeHost()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));
        expect(k('ritdash-welcome'), findsOneWidget);
        expect(
          (k('welcome-name').evaluate().single.widget as Text).data,
          'Welcome, Ritwik',
        );
        expect(find.text('RITDASH HMI'), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 2600));
        await tester.pump();
        expect(k('ritdash-welcome'), findsNothing);
      },
    );

    testWidgets('a tap dismisses it early, and it comes back on the next process start', (
      tester,
    ) async {
      final first = ProviderContainer();
      addTearDown(first.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: first,
          child: const MaterialApp(home: _WelcomeHost()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(k('ritdash-welcome'), findsOneWidget);
      await tester.tap(k('ritdash-welcome'));
      await tester.pump();
      expect(k('ritdash-welcome'), findsNothing);
      expect(first.read(welcomeOverlayProvider), isFalse);

      // A fresh HMI start is a fresh provider container: the welcome is on
      // again even though it was dismissed in the previous session.
      final restarted = ProviderContainer();
      addTearDown(restarted.dispose);
      expect(restarted.read(welcomeOverlayProvider), isTrue);
    });

    testWidgets('with no rider name it greets generically', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: _WelcomeHost())),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        (k('welcome-name').evaluate().single.widget as Text).data,
        'Welcome to RITDASH',
      );
      await tester.pump(const Duration(seconds: 4));
      expect(k('ritdash-welcome'), findsNothing);
    });
  });

  group('Rider Profile', () {
    Future<ProviderContainer> pumpProfile(WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: SettingsLookScope(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: ProfileSection(),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      return ProviderScope.containerOf(tester.element(find.byType(ProfileSection)));
    }

    testWidgets(
      'Save updates the name, preview and persisted prefs immediately with no error or reboot',
      (tester) async {
        final c = await pumpProfile(tester);
        expect(
          (k('rider-name-preview').evaluate().single.widget as Text).data,
          'Welcome to RITDASH',
        );

        await tester.enterText(k('rider-name-input'), '  Ritwik  ');
        await tester.tap(k('rider-name-save'));
        await tester.pumpAndSettle();

        expect(c.read(riderNameProvider), 'Ritwik');
        expect(
          (k('rider-name-preview').evaluate().single.widget as Text).data,
          'Welcome, Ritwik!',
        );
        expect(PrefsService.getString('ritdash_rider_name', ''), 'Ritwik');
        expect(tester.takeException(), isNull);

        await tester.tap(k('rider-name-clear'));
        await tester.pumpAndSettle();
        expect(c.read(riderNameProvider), '');
        expect(
          (k('rider-name-preview').evaluate().single.widget as Text).data,
          'Welcome to RITDASH',
        );
        expect(PrefsService.getString('ritdash_rider_name', 'x'), '');
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('RITDASH volume popup', () {
    testWidgets(
      'Apex keeps its dashboard meter normally, but RIT Player always gets the top audio card',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 768);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [chosenSkinProvider.overrideWithValue(apexTheme)],
            child: MaterialApp(
              home: Scaffold(
                body: Stack(children: const [VolumeOverlay()]),
              ),
            ),
          ),
        );
        final c = ProviderScope.containerOf(tester.element(find.byType(VolumeOverlay)));
        c.listen(volumeOverlayProvider, (_, _) {});
        c.read(vehicleProvider.notifier)
          ..setLocked(false)
          ..setVehicleState(VehicleState.ready);
        await tester.pump(const Duration(seconds: 2));
        c.read(volumeOverlayProvider.notifier).open();
        await tester.pump();
        expect(k('volume-meter'), findsOneWidget);
        expect(k('volume-popup'), findsNothing);

        // Opening RIT Player switches the same popup to the top audio card.
        c.read(ritInternalAppProvider.notifier).open(RitInternalApp.ritPlayer);
        await tester.pump();
        expect(k('volume-popup'), findsOneWidget);
        expect(k('volume-meter'), findsNothing);
        expect(tester.getRect(k('volume-popup')).top, closeTo(18, 0.01));

        // Every scooter volume step shows it while RIT Player is engaged,
        // even immediately after a media-state change's guard block.
        c.read(volumeOverlayProvider.notifier).dismiss();
        await tester.pump();
        expect(c.read(volumeOverlayProvider), isFalse);
        c.read(vehicleProvider.notifier).setMediaPlaying(true);
        await tester.pump();
        c.read(volumeOverlayProvider.notifier).flash();
        await tester.pump();
        expect(c.read(volumeOverlayProvider), isTrue);
        expect(k('volume-popup'), findsOneWidget);

        // Leave no pending timers behind.
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpWidget(const SizedBox());
      },
    );
  });

  group('Display appearance and themes', () {
    test('a fresh install ships on the bundled Apex dark theme', () {
      final choice = ThemeChoice.load();
      expect(choice.theme, 'apex');
      expect(choice.shownPalette.isLight, isFalse);
    });

    testWidgets(
      'the Light and Dark chips switch the dash palette both ways, and MORE THEMES opens the offline library',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [chosenSkinProvider.overrideWithValue(apexTheme)],
            child: MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: SettingsLookScope(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: DisplaySection(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final c = ProviderScope.containerOf(tester.element(find.byType(DisplaySection)));
        c.listen(themeProvider, (_, _) {});
        // DisplaySection lives inside Settings, and More Themes is guarded by
        // the Settings screen being open (unlocked and stopped).
        c.read(vehicleProvider.notifier)
          ..setLocked(false)
          ..setVehicleState(VehicleState.ready);
        c.read(settingsScreenOpenProvider.notifier).open();
        expect(c.read(settingsScreenOpenProvider), isTrue);
        await tester.pump(const Duration(milliseconds: 600));

        expect(k('appearance-dark'), findsOneWidget);
        expect(k('appearance-light'), findsOneWidget);
        expect(k('appearance-auto'), findsOneWidget);
        expect(k('more-themes-button'), findsOneWidget);

        await tester.tap(k('appearance-light'));
        await tester.pump(const Duration(seconds: 6));
        expect(c.read(appearanceProvider), Appearance.light);
        expect(c.read(dayNightStylesProvider).day.isLight, isTrue);

        await tester.tap(k('appearance-dark'));
        await tester.pump(const Duration(seconds: 6));
        expect(c.read(appearanceProvider), Appearance.dark);
        expect(c.read(dayNightStylesProvider).night.isLight, isFalse);

        expect(c.read(themeLibraryOpenProvider), isFalse);
        // The standalone container's session settles asynchronously and closes
        // Settings; in the app the rider opens Settings after that.
        c.read(settingsScreenOpenProvider.notifier).open();
        expect(c.read(settingsScreenOpenProvider), isTrue);
        await tester.ensureVisible(k('more-themes-button'));
        await tester.tap(k('more-themes-button'));
        await tester.pump();
        expect(c.read(themeLibraryOpenProvider), isTrue);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  });
}
