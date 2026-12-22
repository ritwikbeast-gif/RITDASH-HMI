import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/mock_provider.dart';
import '../../ritdash/rit_glass.dart';
import '../../services/analytics_logger.dart';
import '../../services/trusted_clock.dart';
import '../../state/apps_state.dart';
import '../../state/hotspot_state.dart';
import '../../state/auto_brightness.dart';
import '../../state/hints.dart';
import '../../state/format_settings.dart';
import '../../state/media_state.dart';
import '../../state/riding_lockout.dart';
import '../../state/riding_settings.dart';
import '../../state/settings_state.dart';
import '../../state/theme_state.dart';
import '../../state/toast_state.dart';
import '../../theme/colors.dart';
import '../../theme/dash_theme.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../themes/engine/theme_api.dart' show ShadeStyle;
import '../status_bar/status_bar.dart';
import '../status_bar/status_icons.dart';
import 'control_panel.dart';
import 'edge_swipe.dart';
import '../../themes/engine/core_kit.dart'
    show shownSocProvider, shownSocTenthProvider, socFigure;

/// Core's quick controls as a shade pulled down from the status strip, for a
/// theme that asks for one (`HostChoices.shade`). Ported from
/// hrishiuttekar's Apex theme (MIT): its shade re-built its own hazard and
/// beam keys; here every key is core's [QuickKey] and every card opens
/// core's screen through core's gate, so a rule changed for the edge panel
/// changes here too.
///
/// At a stop: the time and date, the quick keys (hazard, beam, restart),
/// cards into Wi-Fi, the hotspot, Bluetooth, appearance and Updates (Apps
/// and Settings have their own keys on every theme), and brightness
/// with Auto, over a scrim (never a blur: it costs a full-screen pass on
/// this GPU). On the move: a strip of the keys the ride allows (hazard,
/// beam, a brightness step) under the status strip and above the middle of
/// the screen. Nothing is built while it is shut.
class QuickShade extends ConsumerWidget {
  const QuickShade({
    super.key,
    required this.open,
    required this.shift,
    this.band = 0,
    required this.keys,
    required this.style,
    required this.onClose,
  });
  final bool open;

  /// How far an alert banner reaches below the strip: the shade drops under it.
  final double shift;

  /// The tell-tale row under the strip (`telltaleBandProvider`): the
  /// shade's surface reaches up behind it, its content starts below it.
  final double band;
  final List<QuickKey> keys;
  final ShadeStyle style;
  final VoidCallback onClose;

  static const top = StatusBar.height;
  static const side = 40.0;
  static const gap = 16.0;
  static const keyWidth = 224.0;
  static const keyHeight = DashTouch.primary;
  static const cardHeight = 104.0;
  static const rowHeight = DashTouch.primary;
  static const fullHeight =
      gap + 64 + gap + keyHeight + gap + cardHeight + gap + rowHeight + 30;

  /// The strip on the move: the band's place, clear of the turn-signal
  /// corners and as low as one row of keys.
  static const stripInset = 120.0;
  static const stripPadding = 12.0;

  /// On the move under an alert banner a strip under the banner would reach
  /// the middle of the screen: the keys hang in a column at the right
  /// instead, as the edge panel's do, and the speed stays clear.
  static const columnRight = 40.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final riding = ref.watch(ridingLockoutProvider);
    final p = ref.watch(themeProvider);
    final compact = shift > 0;
    final size = compact ? DashTouch.min : keyHeight;
    final column = riding && compact;
    final height =
        band +
        (column
            ? keys.length * size +
                  (keys.length - 1) * stripPadding +
                  2 * stripPadding
            : riding
            ? size + 2 * stripPadding
            : fullHeight);
    final (double? left, double right, double? width) = column
        ? (null, columnRight, keyWidth + 2 * stripPadding)
        : riding
        ? (stripInset, stripInset, null)
        : (0.0, 0.0, null);
    // A swipe up puts it away, by distance or a flick, as the pull opens it.
    Widget closeOnSwipeUp(Widget child) => EdgeSwipe(
      target: 'ctl-swipe-close',
      down: false,
      claim: true,
      onSwipe: () => swipeClose(onClose),
      child: child,
    );

    return TweenAnimationBuilder<double>(
      tween: Tween(end: open ? 1 : 0),
      duration: DashMotion.normal,
      curve: Curves.easeOutCubic,
      builder: (context, t, child) {
        if (t == 0) return const SizedBox.shrink();
        return Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                ignoring: !open,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onClose,
                  child: closeOnSwipeUp(
                    ColoredBox(
                      key: const ValueKey('ctl-scrim'),
                      color: p.ink.withValues(alpha: (riding ? 0.15 : 0.5) * t),
                    ),
                  ),
                ),
              ),
            ),
            // Clipped at its top: it slides out from under the strip and
            // never over the banner above it.
            Positioned(
              left: left,
              right: right,
              width: width,
              top: top + shift,
              height: height,
              child: ClipRect(
                child: FractionalTranslation(
                  translation: Offset(0, t - 1),
                  child: IgnorePointer(ignoring: !open, child: child),
                ),
              ),
            ),
          ],
        );
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        child: closeOnSwipeUp(
          riding
              ? _Strip(
                  keys: keys,
                  size: size,
                  band: band,
                  style: style,
                  palette: p,
                  column: column,
                )
              : _Full(keys: keys, band: band, style: style, onClose: onClose),
        ),
      ),
    );
  }
}

TextStyle _label(
  ShadeStyle s,
  double size,
  Color color, {
  FontWeight weight = FontWeight.w600,
  double spacing = 2,
}) => TextStyle(
  fontFamily: s.fontFamily ?? DashText.family,
  fontSize: size,
  fontWeight: weight,
  letterSpacing: spacing,
  color: color,
);

BoxDecoration _surface(DashTheme p, Color accent) => BoxDecoration(
  gradient: p.isLight
      ? const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF7F0FF), Color(0xFFFFFFFF), Color(0xFFFCE8F7)],
        )
      : const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF140A22), Color(0xFF1D0F31), Color(0xFF12091E)],
        ),
  border: const Border(
    bottom: BorderSide(color: RitColors.pink, width: 3),
  ),
);

/// RITDASH frosted tile for quick keys, shade cards and the brightness row.
BoxDecoration _ritTile(DashTheme p, {bool active = false, bool lit = false, Color? solid}) {
  final light = p.isLight;
  return BoxDecoration(
    gradient: active && solid == null
        ? kRitAccentGradient
        : LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: light
                ? (lit
                      ? const [Color(0xFFF3E4FF), Color(0xFFFFE4F5)]
                      : const [Color(0xFFFFFFFF), Color(0xFFF5ECFF)])
                : (lit
                      ? const [Color(0xFF2B1644), Color(0xFF231038)]
                      : const [Color(0xCC241338), Color(0xCC180C29)]),
          ),
    color: active ? solid : null,
    borderRadius: BorderRadius.circular(18),
    border: Border.all(
      color: active
          ? (solid ?? RitColors.pink)
          : lit
          ? RitColors.pink
          : (light ? const Color(0x669B4DFF) : RitColors.border.withValues(alpha: 0.55)),
      width: active || lit ? 1.6 : 1.1,
    ),
    boxShadow: active
        ? [
            BoxShadow(
              color: RitColors.violet.withValues(alpha: 0.34),
              blurRadius: 16,
              offset: const Offset(0, 5),
            ),
          ]
        : null,
  );
}

/// On the move: the keys the ride allows, nothing that waits for a stop.
class _Strip extends StatelessWidget {
  const _Strip({
    required this.keys,
    required this.size,
    required this.band,
    required this.style,
    required this.palette,
    required this.column,
  });
  final List<QuickKey> keys;
  final double size;
  final double band;
  final ShadeStyle style;
  final DashTheme palette;
  final bool column;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final decoration = BoxDecoration(
      gradient: p.isLight
          ? const LinearGradient(
              colors: [Color(0xFFF7F0FF), Color(0xFFFCE8F7)],
            )
          : const LinearGradient(
              colors: [Color(0xEE1B0E2E), Color(0xEE12091F)],
            ),
      borderRadius: BorderRadius.vertical(
        bottom: Radius.circular(style.radius),
      ),
      border: const Border(
        bottom: BorderSide(color: RitColors.pink, width: 2),
      ),
    );
    if (column) {
      return Container(
        key: const ValueKey('quick-shade-strip'),
        // The 2 px bottom border is part of the container's layout padding:
        // take it out of the padding so the column fits the height it was
        // given exactly.
        padding: EdgeInsets.fromLTRB(
          QuickShade.stripPadding,
          band + QuickShade.stripPadding,
          QuickShade.stripPadding,
          QuickShade.stripPadding - 2,
        ),
        decoration: decoration,
        child: Column(
          children: [
            for (final (i, k) in keys.indexed) ...[
              if (i > 0) const SizedBox(height: QuickShade.stripPadding),
              _ShadeKey(k, height: size, style: style, palette: p),
            ],
          ],
        ),
      );
    }
    return Container(
      key: const ValueKey('quick-shade-strip'),
      padding: EdgeInsets.fromLTRB(
        QuickShade.stripPadding,
        band,
        QuickShade.stripPadding,
        0,
      ),
      decoration: decoration,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final (i, k) in keys.indexed) ...[
            if (i > 0) const SizedBox(width: QuickShade.gap),
            _ShadeKey(k, height: size, style: style, palette: p),
          ],
        ],
      ),
    );
  }
}

/// At a stop.
class _Full extends ConsumerWidget {
  const _Full({
    required this.keys,
    required this.band,
    required this.style,
    required this.onClose,
  });
  final List<QuickKey> keys;
  final double band;
  final ShadeStyle style;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(themeProvider);
    final live = ref.watch(accentProvider);
    final accent = style.accent?.of(p, live: live) ?? live;
    final v = (
      time: ref.watch(vehicleProvider.select((v) => v.time)),
      soc: ref.watch(shownSocProvider),
      tenth: ref.watch(shownSocTenthProvider),
    );
    final dateOrder = ref.watch(dateOrderProvider);
    // The richer brightness row stands for the step key here, and Settings
    // is a card.
    final shown = keys.where(
      (k) => k.id != 'ctl-brightness' && k.id != 'ctl-settings',
    );
    final cards = shadeCards(ref, palette: p, onClose: onClose);

    return Container(
      key: const ValueKey('quick-shade'),
      padding: EdgeInsets.fromLTRB(
        QuickShade.side,
        band + QuickShade.gap,
        QuickShade.side,
        0,
      ),
      decoration: _surface(p, accent),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 64,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  v.time,
                  key: const ValueKey('shade-clock'),
                  style: _label(style, 48, p.bone, spacing: 0),
                ),
                const SizedBox(width: 20),
                // No date while the clock cannot be right (the time reads --:--).
                if (TrustedClock.trusted)
                  Text(
                    formatDate(
                      TrustedClock.wall(),
                      order: dateOrder,
                    ).toUpperCase(),
                    key: const ValueKey('shade-date'),
                    style: _label(style, 24, p.ash),
                  ),
                const Spacer(),
                Text(
                  v.soc == null ? 'â€”' : '${socFigure(v.soc!, v.tenth)}%',
                  key: const ValueKey('shade-battery'),
                  style: _label(style, 32, p.bone, spacing: 0),
                ),
              ],
            ),
          ),
          const SizedBox(height: QuickShade.gap),
          SizedBox(
            height: QuickShade.keyHeight,
            child: Row(
              children: [
                for (final (i, k) in shown.indexed) ...[
                  if (i > 0) const SizedBox(width: QuickShade.gap),
                  _ShadeKey(
                    k,
                    height: QuickShade.keyHeight,
                    style: style,
                    palette: p,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: QuickShade.gap),
          SizedBox(
            height: QuickShade.cardHeight,
            child: Row(
              children: [
                for (final (i, c) in cards.indexed) ...[
                  if (i > 0) const SizedBox(width: QuickShade.gap),
                  _Card(card: c, style: style, palette: p, accent: accent),
                ],
              ],
            ),
          ),
          const SizedBox(height: QuickShade.gap),
          _BrightnessRow(style: style, palette: p, accent: accent),
          const Spacer(),
          Center(
            child: Container(
              width: 72,
              height: 6,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: p.ash,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A quick key with room for its word.
class _ShadeKey extends StatelessWidget {
  const _ShadeKey(
    this.k, {
    required this.height,
    required this.style,
    required this.palette,
  });
  final QuickKey k;
  final double height;
  final ShadeStyle style;
  final DashTheme palette;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final solid = k.active ? k.activeColor : null;
    final fg = k.foreground;
    final labelColor = k.active
        ? Colors.white
        : (k.captionColor ?? (p.isLight ? RitColors.ink : RitColors.bone));
    return GestureDetector(
      key: ValueKey(k.id),
      behavior: HitTestBehavior.opaque,
      onTap: k.enabled
          ? () {
              HapticFeedback.lightImpact();
              k.onTap();
            }
          : null,
      onLongPress: k.enabled ? k.onLongPress : null,
      child: AnimatedOpacity(
        opacity: k.enabled ? 1 : 0.35,
        duration: DashMotion.fast,
        child: AnimatedContainer(
          duration: DashMotion.fast,
          width: QuickShade.keyWidth,
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            gradient: k.active && solid == null
                ? kRitAccentGradient
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: p.isLight
                        ? const [Color(0xFFFFFFFF), Color(0xFFF5ECFF)]
                        : const [Color(0xCC241338), Color(0xCC180C29)],
                  ),
            color: k.active ? solid : null,
            borderRadius: BorderRadius.circular(style.radius),
            border: k.armed
                ? Border.all(color: p.critical, width: 2.5)
                : Border.all(
                    color: k.active
                        ? (solid ?? RitColors.pink)
                        : (p.isLight
                              ? const Color(0x669B4DFF)
                              : RitColors.border.withValues(alpha: 0.55)),
                    width: k.active ? 1.6 : 1.1,
                  ),
            boxShadow: k.active
                ? [
                    BoxShadow(
                      color: RitColors.violet.withValues(alpha: 0.34),
                      blurRadius: 16,
                      offset: const Offset(0, 5),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              SizedBox(
                width: k.shadeIconWidth,
                child: Center(child: k.icon(fg)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  k.word,
                  key: ValueKey('${k.id}-label'),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.fade,
                  style: _label(style, 24, labelColor),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.card,
    required this.style,
    required this.palette,
    required this.accent,
  });
  final ShadeCard card;
  final ShadeStyle style;
  final DashTheme palette;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final ShadeCard(
      :id,
      :icon,
      :title,
      :status,
      :lit,
      :enabled,
      :onTap,
      :onLongPress,
    ) = card;
    return Expanded(
      child: GestureDetector(
        key: ValueKey(id),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: onLongPress,
        child: AnimatedOpacity(
          opacity: enabled ? 1 : 0.35,
          duration: DashMotion.fast,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: _ritTile(p, lit: lit).copyWith(
              borderRadius: BorderRadius.circular(style.radius),
            ),
            child: Stack(
              children: [
                if (lit)
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: 4,
                    child: ColoredBox(color: accent),
                  ),
                // The glyph over the title: five cards in a row leave a
                // title about 200 px, not room for both side by side
                // ("HOTSP", "BLUET" in 2026-12-06's audit).
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      SizedBox(
                        width: 30,
                        height: 30,
                        child: Center(child: icon),
                      ),
                      Text(
                        title,
                        key: ValueKey('$id-title'),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.fade,
                        style: _label(style, 24, p.bone).copyWith(height: 1.1),
                      ),
                      Text(
                        status,
                        key: ValueKey('$id-status'),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.fade,
                        style: _label(
                          style,
                          20,
                          lit ? p.bone : p.ash,
                          weight: FontWeight.w400,
                          spacing: 0.5,
                        ).copyWith(height: 1.1),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Brightness as Settings â†’ Display has it: the level while auto brightness
/// is off (saved on release, not on every step of the drag), and AUTO, the
/// same auto-brightness feature, with Settings' caption while it is on.
typedef _Brightness = ({
  int level,
  bool auto,
  String caption,
  void Function(double, {bool persist}) set,
  VoidCallback toggleAuto,
});

_Brightness _brightness(WidgetRef ref) {
  final level = ref.watch(brightnessProvider);
  final auto = ref.watch(
    ridingSettingsProvider.select((s) => s.isOn(RidingFeature.autoBrightness)),
  );
  final b = ref.read(brightnessProvider.notifier);
  return (
    level: level,
    auto: auto,
    caption: autoBrightnessCaption(on: auto, level: level),
    set: (x, {persist = true}) => b.set(x.round(), persist: persist),
    toggleAuto: () {
      uiToggle('shade-auto', !auto);
      ref
          .read(ridingSettingsProvider.notifier)
          .setFeature(RidingFeature.autoBrightness, !auto);
    },
  );
}

Widget _slider(_Brightness b, DashTheme p, Color accent) => SizedBox(
  key: const ValueKey('shade-brightness-slider'),
  height: DashTouch.min,
  child: SliderTheme(
    data: SliderThemeData(
      activeTrackColor: accent,
      inactiveTrackColor: p.slate,
      thumbColor: p.bone,
      overlayColor: accent.withValues(alpha: 0.15),
      trackHeight: 8,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 14),
    ),
    child: Slider(
      value: b.level.toDouble(),
      max: 100,
      onChanged: (x) => b.set(x, persist: false),
      onChangeEnd: b.set,
    ),
  ),
);

class _AutoKey extends StatelessWidget {
  const _AutoKey({
    required this.auto,
    required this.width,
    required this.radius,
    required this.style,
    required this.palette,
    required this.onTap,
  });
  final bool auto;
  final double width;
  final double radius;
  final ShadeStyle style;
  final DashTheme palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return GestureDetector(
      key: const ValueKey('shade-auto'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: DashMotion.fast,
        width: width,
        height: DashTouch.min,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: auto ? kRitAccentGradient : null,
          color: auto ? null : (p.isLight ? const Color(0xFFEADDF7) : const Color(0xFF2A1A3E)),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: auto ? RitColors.pink : RitColors.border.withValues(alpha: 0.5),
            width: 1.2,
          ),
        ),
        child: Text(
          'AUTO',
          style: _label(style, 24, auto ? Colors.white : (p.isLight ? RitColors.ink : RitColors.bone)),
        ),
      ),
    );
  }
}

class _BrightnessRow extends ConsumerWidget {
  const _BrightnessRow({
    required this.style,
    required this.palette,
    required this.accent,
  });
  final ShadeStyle style;
  final DashTheme palette;
  final Color accent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = palette;
    final b = _brightness(ref);
    return Container(
      key: const ValueKey('shade-brightness'),
      height: QuickShade.rowHeight,
      padding: const EdgeInsets.only(left: 20, right: 4),
      decoration: _ritTile(p).copyWith(
        borderRadius: BorderRadius.circular(style.radius),
      ),
      child: Row(
        children: [
          SunIcon(color: accent, size: 30),
          const SizedBox(width: 16),
          Text('BRIGHTNESS', style: _label(style, 24, p.bone)),
          const SizedBox(width: 16),
          Expanded(
            child: b.auto
                ? Text(
                    b.caption,
                    key: const ValueKey('shade-brightness-caption'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _label(
                      style,
                      20,
                      p.ash,
                      weight: FontWeight.w400,
                      spacing: 0.5,
                    ),
                  )
                : _slider(b, p, accent),
          ),
          SizedBox(
            width: 88,
            child: Text(
              '${b.level}%',
              key: const ValueKey('shade-brightness-value'),
              textAlign: TextAlign.right,
              style: _label(style, 28, p.bone, spacing: 0),
            ),
          ),
          const SizedBox(width: 16),
          _AutoKey(
            auto: b.auto,
            width: 120,
            radius: style.radius,
            style: style,
            palette: p,
            onTap: b.toggleAuto,
          ),
        ],
      ),
    );
  }
}

/// One of core's cards into a screen: what it says and what a tap does.
/// The quick shade and the edge panel's column both draw these.
class ShadeCard {
  const ShadeCard({
    required this.id,
    required this.icon,
    required this.title,
    required this.status,
    required this.lit,
    required this.enabled,
    required this.onTap,
    this.onLongPress,
  });
  final String id;
  final Widget icon;
  final String title;
  final String status;

  /// Connected, or an update waiting: marked in the accent, and the status
  /// in full white, so it never rests on colour alone.
  final bool lit;
  final bool enabled;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
}

/// The cards into Wi-Fi, the hotspot (its only way on, so always there),
/// Bluetooth, appearance and Updates, each gated
/// on the ride and the lock (dimmed, and a tap says why and opens nothing),
/// logged, and closing the controls before its screen opens.
List<ShadeCard> shadeCards(
  WidgetRef ref, {
  required DashTheme palette,
  required VoidCallback onClose,
}) {
  final v = ref.watch(
    vehicleProvider.select(
      (v) => (
        wifi: v.wifiConnected,
        hotspot: v.hotspotOn,
        bt: v.btConnected,
        locked: v.locked,
      ),
    ),
  );
  final riding = ref.watch(ridingLockoutProvider);
  final interactive = !riding && !v.locked;
  final appearance = ref.watch(appearanceProvider);
  final lightNow = ref.watch(themeProvider).isLight;

  ShadeCard card(
    String id, {
    required Widget icon,
    required String title,
    required String status,
    bool lit = false,
    required VoidCallback run,
    VoidCallback? hold,
    bool closeOnTap = true,
  }) => ShadeCard(
    id: id,
    icon: icon,
    title: title,
    status: status,
    lit: lit,
    enabled: interactive,
    onTap: () {
      uiTap(id, {'allowed': interactive});
      if (!interactive) {
        ref
            .read(toastProvider.notifier)
            .show('Available when the scooter is stopped');
        return;
      }
      HapticFeedback.selectionClick();
      if (closeOnTap) onClose();
      run();
    },
    onLongPress: hold == null || !interactive
        ? null
        : () {
            uiLongPress(id);
            hintUsed(ref, Hint.shadeHold);
            onClose();
            hold();
          },
  );

  return [
    // As the strip's Wi-Fi icon: Android's panel, a long press for
    // Settings â†’ Connectivity.
    card(
      'shade-wifi',
      icon: WifiIcon(on: v.wifi),
      title: 'WI-FI',
      status: v.wifi ? 'Connected' : 'Not connected',
      lit: v.wifi,
      run: () =>
          ref.read(appManagerProvider.notifier).openWifiPanel('quick_shade'),
      hold: () => ref
          .read(settingsScreenOpenProvider.notifier)
          .openAt(SettingsSection.connectivity),
    ),
    // As the strip's hotspot icon: a tap switches it, a long press opens
    // Android's hotspot page.
    card(
      'shade-hotspot',
      icon: HotspotIcon(on: v.hotspot),
      title: 'HOTSPOT',
      status: v.hotspot ? 'On' : 'Off',
      lit: v.hotspot,
      run: () => ref.read(hotspotProvider.notifier).toggle('quick_shade'),
      hold: () => ref.read(hotspotProvider.notifier).openPage(),
    ),
    card(
      'shade-bt',
      icon: BluetoothIcon(on: v.bt, size: 26),
      title: 'BLUETOOTH',
      status: v.bt ? 'Connected' : 'Not connected',
      lit: v.bt,
      run: ref.read(btScreenOpenProvider.notifier).open,
    ),
    // RITDASH: Light / Dark / Auto cycles right from the control centre,
    // and the shade stays open so the change is visible at once.
    card(
      'shade-appearance',
      icon: Icon(
        appearance == Appearance.auto
            ? Icons.brightness_auto_rounded
            : appearance == Appearance.light
            ? Icons.light_mode_rounded
            : Icons.dark_mode_rounded,
        color: appearance == Appearance.auto
            ? RitColors.pink
            : (lightNow ? const Color(0xFFB45309) : RitColors.violet),
        size: 26,
      ),
      title: 'APPEARANCE',
      status: appearance == Appearance.auto
          ? 'Auto · ${lightNow ? 'light' : 'dark'} now'
          : appearance.label,
      lit: appearance != Appearance.auto,
      closeOnTap: false,
      run: () {
        final next = switch (appearance) {
          Appearance.auto => Appearance.light,
          Appearance.light => Appearance.dark,
          Appearance.dark => Appearance.auto,
        };
        ref
            .read(dayNightStylesProvider.notifier)
            .setAppearance(next, source: 'quick_shade');
      },
    ),
    // RITDASH: the OTA/update card is intentionally not shown.
  ];
}

/// The quick shade's cards and brightness as a column beside the edge
/// panel's round keys, at a stop (`HostChoices.shade` with the right edge).
/// Round glyphs, as the keys beside it; the corners, type and accent are the theme's.
class ShadeEdgeColumn extends ConsumerWidget {
  const ShadeEdgeColumn({
    super.key,
    required this.style,
    required this.compact,
    required this.onClose,
  });
  final ShadeStyle style;

  /// Under an alert banner: the cards at the touch floor, as the keys.
  final bool compact;
  final VoidCallback onClose;

  static const width = 296.0;
  static const padding = 20.0;
  static const disc = 56.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(themeProvider);
    final live = ref.watch(accentProvider);
    final accent = style.accent?.of(p, live: live) ?? live;
    final cards = shadeCards(
      ref,
      palette: p,
      onClose: onClose,
    ).where((c) => c.id != 'shade-hotspot');
    final height = compact ? DashTouch.min : DashTouch.primary;
    final b = _brightness(ref);

    Widget cardTile(ShadeCard c) => GestureDetector(
      key: ValueKey(c.id),
      behavior: HitTestBehavior.opaque,
      onTap: c.onTap,
      onLongPress: c.onLongPress,
      child: AnimatedOpacity(
        duration: DashMotion.fast,
        opacity: c.enabled ? 1 : 0.4,
        child: SizedBox(
          height: height,
          child: Row(
            children: [
              Container(
                width: disc,
                height: disc,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: p.slate.withValues(alpha: 0.6),
                  border: c.lit ? Border.all(color: accent, width: 3) : null,
                ),
                child: c.icon,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.title.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _label(style, 20, p.ash),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      c.status,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _label(
                        style,
                        22,
                        c.lit ? p.bone : p.ash,
                        weight: FontWeight.w400,
                        spacing: 0,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return SizedBox(
      width: width,
      child: ColoredBox(
        color: p.ink,
        child: Padding(
          // Under an alert banner the panel loses the banner's height: the
          // same controls are kept, tightened just enough to still fit.
          padding: EdgeInsets.symmetric(
            horizontal: padding,
            vertical: compact ? 8 : 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final c in cards) ...[
                cardTile(c),
                SizedBox(height: compact ? 4 : 10),
              ],
              SizedBox(height: compact ? 2 : 4),
              Text('BRIGHTNESS', style: _label(style, 20, p.ash)),
              SizedBox(height: compact ? 4 : 6),
              Text(
                '${b.level}%',
                key: const ValueKey('shade-brightness-value'),
                style: _label(
                  style,
                  34,
                  p.bone,
                  weight: FontWeight.w600,
                  spacing: 0,
                ),
              ),
              SizedBox(height: compact ? 4 : 8),
              AnimatedSwitcher(
                duration: DashMotion.fast,
                child: b.auto
                    ? Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          b.caption,
                          key: const ValueKey('shade-brightness-caption'),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: _label(
                            style,
                            20,
                            p.ash,
                            weight: FontWeight.w400,
                            spacing: 0,
                          ),
                        ),
                      )
                    : SizedBox(
                        key: const ValueKey('shade-brightness-slider'),
                        height: DashTouch.min,
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 10,
                            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 14),
                            overlayShape: const RoundSliderOverlayShape(overlayRadius: 24),
                            activeTrackColor: accent,
                            inactiveTrackColor: p.slate,
                            thumbColor: p.bone,
                          ),
                          child: Slider(
                            value: b.level.toDouble(),
                            min: 10,
                            max: 100,
                            divisions: 18,
                            onChanged: (double v) => b.set(v.roundToDouble(), persist: false),
                            onChangeEnd: (double v) => b.set(v.roundToDouble(), persist: true),
                          ),
                        ),
                      ),
              ),
              SizedBox(height: compact ? 6 : 10),
              _AutoKey(
                auto: b.auto,
                width: 104,
                radius: DashTouch.min / 2,
                style: style,
                palette: p,
                onTap: b.toggleAuto,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
