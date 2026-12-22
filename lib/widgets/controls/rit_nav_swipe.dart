import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/mock_provider.dart';
import '../../state/apps_state.dart';
import '../../state/screen_state.dart';
import '../../state/settings_state.dart';

/// One horizontal gesture for the whole HMI, as a phone uses edge swipes:
///
/// * right to left on the cluster opens the Apps drawer;
/// * right to left in the drawer opens Settings;
/// * left to right goes back a page (Settings, then the drawer).
///
/// It is a translucent layer: taps still reach the widgets under it, and a
/// control that takes a horizontal drag itself (a slider, the apps pages,
/// the quick controls) wins the gesture arena, so nothing is stolen from it.
class RitNavSwipe extends ConsumerStatefulWidget {
  const RitNavSwipe({super.key});

  /// How far a slow drag must travel, or how fast a flick must be.
  static const distance = 90.0;
  static const velocity = 450.0;

  @override
  ConsumerState<RitNavSwipe> createState() => _RitNavSwipeState();
}

class _RitNavSwipeState extends ConsumerState<RitNavSwipe> {
  double _dx = 0;
  double _dy = 0;

  void _forward() {
    if (ref.read(settingsScreenOpenProvider)) return;
    if (ref.read(appLauncherOpenProvider)) {
      ref.read(settingsScreenOpenProvider.notifier).open();
      return;
    }
    final screen = ref.read(screenStateProvider);
    final onDash =
        screen == ScreenState.parked ||
        screen == ScreenState.ready ||
        screen == ScreenState.riding;
    if (onDash && !ref.read(vehicleProvider).locked) {
      HapticFeedback.lightImpact();
      ref.read(appLauncherOpenProvider.notifier).openBySwipe();
    }
  }

  void _back() {
    if (ref.read(settingsScreenOpenProvider)) {
      ref.read(settingsScreenOpenProvider.notifier).close();
    } else if (ref.read(appLauncherOpenProvider)) {
      ref.read(appLauncherOpenProvider.notifier).close();
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: const ValueKey('rit-nav-swipe'),
    behavior: HitTestBehavior.translucent,
    onHorizontalDragStart: (_) {
      _dx = 0;
      _dy = 0;
    },
    onHorizontalDragUpdate: (d) {
      _dx += d.delta.dx;
      _dy += d.delta.dy;
    },
    onHorizontalDragEnd: (d) {
      // Mostly sideways, or it is a scroll the page under should keep.
      if (_dy.abs() > _dx.abs()) return;
      final v = d.primaryVelocity ?? 0;
      if (_dx < -RitNavSwipe.distance || v < -RitNavSwipe.velocity) {
        _forward();
      } else if (_dx > RitNavSwipe.distance || v > RitNavSwipe.velocity) {
        _back();
      }
    },
    child: const SizedBox.expand(),
  );
}
