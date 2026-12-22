
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/mock_provider.dart';
import '../../ritdash/internal_apps.dart';
import '../../state/media_state.dart';
import '../../state/overlay_state.dart';
import '../../state/riding_lockout.dart';
import '../../state/screen_state.dart';
import '../../state/active_theme.dart';
import '../../state/theme_state.dart';
import '../../themes/engine/theme_api.dart'
    show PaletteRole, VolumeStyle, VolumeLook;
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../theme/tokens.dart';

IconData volumeIconFor(int level) => switch (level) {
  0 => Icons.volume_off_rounded,
  <= 33 => Icons.volume_mute_rounded,
  <= 66 => Icons.volume_down_rounded,
  _ => Icons.volume_up_rounded,
};

/// Volume popup: RITDASH draws it as a top-centre audio card, except where a
/// theme's own dashboard volume meter takes over. While RIT Player owns the
/// audio session the top audio card is always used, so scooter volume steps
/// stay visible above the player.
class VolumeOverlay extends ConsumerWidget {
  const VolumeOverlay({super.key});

  static const popupWidth = 224.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(volumeOverlayProvider);
    final volume = ref.watch(vehicleProvider.select((v) => v.volume));
    final notifier = ref.read(volumeOverlayProvider.notifier);
    // Shown while riding for a level changed on the handlebar: look, not touch.
    final moving = ref.watch(ridingLockoutProvider);
    // On a full page (Settings, Bluetooth, Apps) there is no now-playing
    // bar for it to sit on, and in the corner it looked lost: there it is
    // centred at the bottom.
    final onPage = ref.watch(overlayTitleProvider) != null;
    // A theme's meter, on its dashboard (and on its own charging face when
    // it asks); pages and core's own charging screen keep the popup.
    final look = ref.watch(activeSkinProvider.select((t) => t.host.volume));
    final dashboard = ref.watch(
      screenStateProvider.select(
        (s) =>
            s == ScreenState.parked ||
            s == ScreenState.ready ||
            s == ScreenState.riding ||
            (look.onCharging && s == ScreenState.charging),
      ),
    );
    final ritAudio =
        ref.watch(ritInternalAppProvider) == RitInternalApp.ritPlayer ||
        ref.watch(ritPlayerAudioActiveProvider);
    final meterAt =
        look.style == VolumeStyle.meter && dashboard && !onPage && !ritAudio
        ? look.at
        : null;

    return Stack(
      children: [
        if (open && !moving)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: notifier.dismiss,
            ),
          ),
        if (meterAt != null)
          Positioned(
            left: meterAt.dx,
            top: meterAt.dy,
            child: AnimatedOpacity(
              opacity: open ? 1 : 0,
              duration: DashMotion.fast,
              child: IgnorePointer(
                ignoring: !open || moving,
                child: VolumeMeter(
                  volume: volume,
                  fontFamily: look.fontFamily,
                  accent: look.accent,
                  onLevel: notifier.setLevel,
                ),
              ),
            ),
          )
        else
          Positioned(
            left: (1280 - 360) / 2,
            top: 18,
            child: AnimatedOpacity(
              opacity: open ? 1 : 0,
              duration: DashMotion.fast,
              child: IgnorePointer(
                ignoring: !open || moving,
                child: Container(
                  key: const ValueKey('volume-popup'),
                  width: 360,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xCC1A1024),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFFF6FD8), width: 1.5),
                    boxShadow: const [BoxShadow(color: Color(0x553A145A), blurRadius: 18, offset: Offset(0, 8))],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34, height: 34,
                        decoration: BoxDecoration(color: const Color(0xFFB04CFF), borderRadius: BorderRadius.circular(10)),
                        child: Icon(volumeIconFor(volume), size: 20, color: Colors.white),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('AUDIO VOLUME', style: DashText.caption(14, color: const Color(0xFFFFB3EC)).copyWith(letterSpacing: 1.4, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            SizedBox(
                              key: const ValueKey('volume-slider-target'),
                              height: 24,
                              child: SliderTheme(
                                data: SliderThemeData(
                                  activeTrackColor: const Color(0xFFFF6FD8),
                                  inactiveTrackColor: const Color(0xFF4A2A5E),
                                  thumbColor: Colors.white,
                                  overlayColor: const Color(0x33FF6FD8),
                                  trackHeight: 4,
                                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                                ),
                                child: Slider(
                                  value: volume.toDouble(),
                                  max: 100,
                                  onChanged: (x) => notifier.setLevel(x.round()),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '$volume%',
                        key: const ValueKey('volume-popup-level'),
                        style: DashText.value(24, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The volume as an upright meter: ten segments, the level above them, the
/// speaker below. A tap or a drag on the segments sets the level, the top
/// being 100. Ported from hrishiuttekar's Apex theme (MIT), in the
/// palette's colours: the lit segments take the theme's accent role, else
/// the live accent.
class VolumeMeter extends ConsumerWidget {
  const VolumeMeter({
    super.key,
    required this.volume,
    required this.onLevel,
    this.fontFamily,
    this.accent,
  });
  final int volume;
  final ValueChanged<int> onLevel;
  final String? fontFamily;
  final PaletteRole? accent;

  static const segments = 10;
  static const trackHeight = 104.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(uiThemeProvider);
    final live = ref.watch(accentProvider);
    final accent = this.accent?.of(p, live: live) ?? live;
    final lit = (volume / 100 * segments).ceil().clamp(0, segments);
    void setFrom(double dy) =>
        onLevel(((1 - dy / trackHeight) * 100).round().clamp(0, 100));
    return Container(
      key: const ValueKey('volume-meter'),
      width: VolumeLook.meterSize.width,
      height: VolumeLook.meterSize.height,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: p.inkLift,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: accent, width: 2),
      ),
      child: Column(
        children: [
          Text(
            '$volume',
            key: const ValueKey('volume-meter-level'),
            style: TextStyle(
              fontFamily: fontFamily ?? DashText.family,
              fontSize: 32,
              height: 1.1,
              fontWeight: FontWeight.w600,
              color: p.bone,
            ),
          ),
          const SizedBox(height: 4),
          GestureDetector(
            key: const ValueKey('volume-meter-track'),
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => setFrom(d.localPosition.dy),
            onVerticalDragUpdate: (d) => setFrom(d.localPosition.dy),
            child: SizedBox(
              width: VolumeLook.meterSize.width - 4,
              height: trackHeight,
              child: Column(
                children: [
                  for (var i = segments - 1; i >= 0; i--)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 30,
                          vertical: 2,
                        ),
                        child: AnimatedContainer(
                          duration: DashMotion.fast,
                          decoration: BoxDecoration(
                            color: i < lit ? accent : p.slate,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Icon(volumeIconFor(volume), size: 26, color: p.ash),
        ],
      ),
    );
  }
}
