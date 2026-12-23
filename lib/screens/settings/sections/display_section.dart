import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/mock_provider.dart';
import '../../../theme/colors.dart';
import '../../../theme/typography.dart';
import '../widgets.dart';
import 'general_section.dart' show ShortcutChoiceSection;
import '../../../state/active_theme.dart';
import '../../../state/apps_state.dart' show appManagerProvider;
import '../../../state/auto_brightness.dart';
import '../../../ritdash/downloads_import.dart';
import '../../../state/theme_state.dart';
import '../../../state/toast_state.dart';
import '../../../state/wallpaper_state.dart';
import '../../../state/riding_settings.dart';
import '../../../state/settings_state.dart';

class DisplaySection extends ConsumerWidget {
  const DisplaySection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = ref.watch(brightnessProvider);
    final autoBrightnessOn = ref.watch(
      ridingSettingsProvider.select(
        (r) => r.isOn(RidingFeature.autoBrightness),
      ),
    );
    final levels = ref.watch(autoBrightnessProvider);
    final sensorDrives = ref.watch(
      vehicleProvider.select((v) => v.ambientReading != null),
    );
    final ambientMode =
        ref.watch(autoDarkModeProvider).mode == AutoThemeMode.ambientSensor;
    final ambientUsable = ref.watch(
      vehicleProvider.select((v) => v.ambientUsable),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // RITDASH: Classic is the theme; there is no theme picker here.
        const SectionHeader('Screen'),
        ToggleRow(
          key: const ValueKey('display-autoBrightness'),
          label: RidingFeature.autoBrightness.label,
          // What it does; the level now is said once, under the sliders.
          caption: RidingFeature.autoBrightness.caption,
          value: autoBrightnessOn,
          onChanged: (on) => ref
              .read(ridingSettingsProvider.notifier)
              .setFeature(RidingFeature.autoBrightness, on),
        ),
        const SizedBox(height: 8),
        if (!autoBrightnessOn)
          SliderRow(
            label: 'Brightness',
            value: brightness.toDouble(),
            display: '$brightness%',
            onChanged: (x) => ref
                .read(brightnessProvider.notifier)
                .set(x.round(), persist: false),
            onChangeEnd: (x) =>
                ref.read(brightnessProvider.notifier).set(x.round()),
          )
        else if (!sensorDrives) ...[
          SliderRow(
            key: const ValueKey('auto-brightness-day'),
            label: 'Day brightness',
            value: levels.day.toDouble(),
            display: '${levels.day}%',
            onChanged: (x) => ref
                .read(autoBrightnessProvider.notifier)
                .setDay(x.round(), commit: false),
            onChangeEnd: (x) =>
                ref.read(autoBrightnessProvider.notifier).setDay(x.round()),
          ),
          SliderRow(
            key: const ValueKey('auto-brightness-night'),
            label: 'Night brightness',
            value: levels.night.toDouble(),
            display: '${levels.night}%',
            onChanged: (x) => ref
                .read(autoBrightnessProvider.notifier)
                .setNight(x.round(), commit: false),
            onChangeEnd: (x) =>
                ref.read(autoBrightnessProvider.notifier).setNight(x.round()),
          ),
          _BrightnessNote(
            'Now $brightness%. The screen moves between the two around sunrise and in the hour before sunset.',
          ),
        ],
        const SettingsDivider(),
        const SectionHeader('Appearance'),
        const SizedBox(height: 8),
        const _AppearancePicker(),
        const SizedBox(height: 24),
        const SectionHeader('Wallpaper'),
        Text(
          'Your own picture behind the dash and the lock screen. '
          'The RITDASH companion app can send pictures too.',
          style: DashText.caption(20, color: DashColors.ash),
        ),
        const SizedBox(height: 12),
        const _WallpaperButtons(),
        if (ambientMode && !ambientUsable)
          Padding(
            key: const ValueKey('auto-theme-sensor-note'),
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              "The scooter's ambient sensor is not proven yet: "
              'time-based switching decides until it is.',
              style: DashText.caption(20, color: DashColors.ash),
            ),
          ),
        const SizedBox(height: 24),
        const SectionHeader('Shortcut key'),
        const ShortcutChoiceSection(),
      ],
    );
  }
}

class _BrightnessNote extends StatelessWidget {
  const _BrightnessNote(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    key: const ValueKey('auto-brightness-note'),
    padding: const EdgeInsets.only(top: 6),
    child: Text(text, style: DashText.caption(20, color: DashColors.ash)),
  );
}


class _AppearancePicker extends ConsumerWidget {
  const _AppearancePicker();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(appearanceProvider);
    Widget chip(String label, Appearance value) {
      final selected = appearance == value;
      return GestureDetector(
        key: ValueKey('appearance-${value.name}'),
        onTap: () => ref.read(dayNightStylesProvider.notifier).setAppearance(value, source: 'display'),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFB04CFF) : DashColors.inkLift,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? const Color(0xFFFF6FD8) : DashColors.slate),
          ),
          child: Text(label, style: DashText.value(20, color: selected ? Colors.white : DashColors.bone)),
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Choose Light / Dark / Auto for supported themes.', style: DashText.caption(20, color: DashColors.ash)),
      const SizedBox(height: 12),
      Wrap(spacing: 10, runSpacing: 10, children: [
        chip('Dark', Appearance.dark),
        chip('Light', Appearance.light),
        chip('Auto', Appearance.auto),
      ]),
    ]);
  }
}

/// The rider's own wallpaper: pick it on the scooter, or clear it.
class _WallpaperButtons extends ConsumerWidget {
  const _WallpaperButtons();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallpaper = ref.watch(customWallpaperProvider);
    final darken = ref.watch(wallpaperDarkenProvider);
    final fromPhone = ref.watch(downloadsWallpapersProvider).value ?? [];
    final ownPicture = ref.watch(
      activeSkinProvider.select((s) => s.ownPicture),
    );
    Future<void> pick() async {
      final ok = await ref.read(customWallpaperProvider.notifier).pick();
      if (!ok) return;
      ref.read(toastProvider.notifier).show('Wallpaper set');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (ownPicture)
              PrimaryButton(
                wallpaper == null ? 'Choose picture' : 'Change picture',
                key: const ValueKey('wallpaper-pick'),
                onTap: pick,
              ),
            if (wallpaper != null)
              PrimaryButton(
                'Clear picture',
                key: const ValueKey('wallpaper-clear'),
                onTap: () {
                  ref.read(customWallpaperProvider.notifier).clear();
                  ref.read(toastProvider.notifier).show('Wallpaper cleared');
                },
              ),
            if (!ownPicture)
              Text(
                'This theme keeps its own background.',
                key: const ValueKey('wallpaper-not-supported'),
                style: DashText.caption(20, color: DashColors.ash),
              ),
          ],
        ),
        // Pictures the phone app put in Download/RITDASH/Wallpapers.
        if (fromPhone.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            'Pictures sent from your phone',
            style: DashText.caption(20, color: DashColors.ash),
          ),
          const SizedBox(height: 6),
          for (final f in fromPhone)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      f.uri.pathSegments.last,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DashText.caption(20, color: DashColors.bone),
                    ),
                  ),
                  const SizedBox(width: 12),
                  PrimaryButton(
                    'Use',
                    key: ValueKey(
                      'phone-wallpaper-${f.uri.pathSegments.last}',
                    ),
                    onTap: () async {
                      final ok = await ref
                          .read(customWallpaperProvider.notifier)
                          .set(f.path);
                      if (ok) {
                        ref
                            .read(toastProvider.notifier)
                            .show('Wallpaper set');
                      }
                    },
                  ),
                ],
              ),
            ),
        ],
        const SizedBox(height: 8),
        PrimaryButton(
          'Allow files access',
          key: const ValueKey('wallpaper-files-access'),
          onTap: () => ref
              .read(appManagerProvider.notifier)
              .openSystemPage('all_files', 'Files access'),
        ),
        // A bright picture can wash the words out: fade it to the dark side.
        if (wallpaper != null)
          SliderRow(
            key: const ValueKey('wallpaper-darken'),
            label: 'Darken picture',
            value: (darken * 100).roundToDouble(),
            display: '${(darken * 100).round()}%',
            onChanged: (x) =>
                ref.read(wallpaperDarkenProvider.notifier).set(x / 100),
          ),
      ],
    );
  }
}
