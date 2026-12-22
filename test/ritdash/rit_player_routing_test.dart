import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ritdash_hmi/providers/media_bridge.dart'
    show defaultVolumeSteps, volumePercentFor;
import 'package:ritdash_hmi/providers/mock_provider.dart';
import 'package:ritdash_hmi/providers/vehicle_provider.dart';
import 'package:ritdash_hmi/ritdash/internal_apps.dart';
import 'package:ritdash_hmi/ritdash/local_files.dart';
import 'package:ritdash_hmi/services/analytics_logger.dart';
import 'package:ritdash_hmi/services/prefs_service.dart';
import 'package:ritdash_hmi/state/toast_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/stock.dart';

/// Records RIT Player transport calls without constructing the real audio
/// engine, so scooter key routing can be tested headlessly.
class _FakeRitPlayer extends RitPlayerNotifier {
  int toggles = 0;
  int nexts = 0;
  int previouses = 0;
  final volumes = <double>[];

  @override
  RitPlayerState build() => const RitPlayerState();

  @override
  Future<void> toggle() async => toggles++;

  @override
  Future<void> next() async => nexts++;

  @override
  Future<void> previous() async => previouses++;

  @override
  Future<void> setVolume(double v) async => volumes.add(v);
}

class _Harness {
  _Harness() {
    container = ProviderContainer(
      overrides: [
        ritPlayerProvider.overrideWith(_FakeRitPlayer.new),
        vehicleProvider.overrideWith(
          () => AidlVehicleNotifier(
            identity: stockIdentity('gen1-moveos4-4.6.14'),
            events: events.stream,
            invoke: (method, args) async {
              calls.add('$method $args');
              return true;
            },
          ),
        ),
      ],
    );
  }

  final events = StreamController<dynamic>();
  final calls = <String>[];
  late final ProviderContainer container;

  _FakeRitPlayer get player =>
      container.read(ritPlayerProvider.notifier) as _FakeRitPlayer;
  AidlVehicleNotifier get notifier =>
      container.read(vehicleProvider.notifier) as AidlVehicleNotifier;

  void openPlayer() =>
      container.read(ritInternalAppProvider.notifier).open(RitInternalApp.ritPlayer);
  void closePlayer() =>
      container.read(ritInternalAppProvider.notifier).close();

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  void dispose() {
    container.dispose();
    events.close();
  }
}

void main() {
  setUp(() async {
    AnalyticsLogger.instance.resetForTest();
    SharedPreferences.setMockInitialValues({});
    await PrefsService.init();
  });

  tearDown(() {
    AnalyticsLogger.instance.monoOverride = null;
    PrefsService.resetForTest();
  });

  test(
    'scooter play/pause, next and previous keys drive RIT Player while its screen is open, never the phone',
    () async {
      final h = _Harness();
      h.openPlayer();

      h.notifier.onEvent({'INT_BT_MUSIC_COMMAND': 0});
      h.notifier.onEvent({'INT_BT_MUSIC_COMMAND': 1});
      h.notifier.onEvent({'INT_BT_MUSIC_COMMAND': 2});
      await h.settle();

      expect(h.player.toggles, 1);
      expect(h.player.nexts, 1);
      expect(h.player.previouses, 1);
      expect(
        h.calls.where((c) => c.startsWith('mediaKey')),
        isEmpty,
        reason: 'the phone/AVRCP path is suppressed',
      );
      expect(
        h.container.read(toastProvider),
        isNull,
        reason: 'no "No phone connected" warning for local playback',
      );
      h.dispose();
    },
  );

  test('without RIT Player engaged the same keys keep the phone path', () async {
    final h = _Harness();
    h.notifier.onEvent({'INT_BT_MUSIC_COMMAND': 0});
    h.notifier.onEvent({'INT_BT_MUSIC_COMMAND': 1});
    await h.settle();

    expect(h.player.toggles, 0);
    expect(h.calls, containsAll(['mediaKey playPause', 'mediaKey next']));
    h.dispose();
  });

  test(
    'local audio playing keeps the keys on RIT Player after its screen closes',
    () async {
      final h = _Harness();
      h.container.read(ritPlayerAudioActiveProvider.notifier).set(true);
      h.notifier.onEvent({'INT_BT_MUSIC_COMMAND': 0});
      await h.settle();
      expect(h.player.toggles, 1);
      expect(h.calls.where((c) => c.startsWith('mediaKey')), isEmpty);

      h.container.read(ritPlayerAudioActiveProvider.notifier).set(false);
      h.notifier.onEvent({'INT_BT_MUSIC_COMMAND': 0});
      await h.settle();
      expect(h.player.toggles, 1, reason: 'no longer engaged');
      expect(h.calls, contains('mediaKey playPause'));
      h.dispose();
    },
  );

  test('the scooter media volume mirrors into RIT Player while engaged', () async {
    final h = _Harness();
    h.openPlayer();

    h.notifier.setVolume(64, announce: false);
    await h.settle();
    expect(h.player.volumes.last, closeTo(0.64, 1e-9));

    // External HHMIS stream steps (handlebar buttons) follow the same path.
    h.notifier.onEvent({'_volume': 4});
    h.notifier.onEvent({'_volume': 8});
    await h.settle();
    expect(
      h.player.volumes.last,
      closeTo(volumePercentFor(8, defaultVolumeSteps) / 100.0, 1e-9),
    );
    h.dispose();
  });

  test('volume moved while RIT Player is NOT engaged never constructs or touches it', () async {
    final h = _Harness();
    h.notifier.setVolume(30, announce: false);
    h.notifier.onEvent({'_volume': 3});
    await h.settle();
    expect(h.player.volumes, isEmpty);
    h.dispose();
  });

  test(
    'a rapid same-direction burst of 5 volume steps skips once; a slow set of steps does not',
    () async {
      var now = 0;
      AnalyticsLogger.instance.monoOverride = () => now;
      final h = _Harness();
      h.openPlayer();

      // Slow steps (700 ms apart) never reach the hold threshold.
      h.notifier.onEvent({'_volume': 2});
      for (var i = 3; i <= 8; i++) {
        now += 700000;
        h.notifier.onEvent({'_volume': i});
      }
      await h.settle();
      expect(h.player.nexts, 0);
      expect(h.player.previouses, 0);

      // A fast upward burst: five steps in well under 650 ms.
      now += 1000;
      h.notifier.onEvent({'_volume': 2});
      for (var i = 3; i <= 9; i++) {
        now += 10000;
        h.notifier.onEvent({'_volume': i});
      }
      await h.settle();
      expect(h.player.nexts, 1, reason: 'one skip per held gesture');
      expect(h.player.previouses, 0);

      // A fast downward burst: previous once.
      now += 1000;
      for (var i = 8; i >= 1; i--) {
        now += 10000;
        h.notifier.onEvent({'_volume': i});
      }
      await h.settle();
      expect(h.player.previouses, 1);
      expect(h.player.nexts, 1, reason: 'no extra skip after the direction change');
      h.dispose();
    },
  );
}
