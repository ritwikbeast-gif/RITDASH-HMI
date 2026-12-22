import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/mock_provider.dart';
import '../../ritdash/internal_apps.dart';
import '../../ritdash/local_files.dart';
import '../../ritdash/rit_glass.dart';
import '../../state/riding_lockout.dart';
import '../../state/theme_state.dart';
import '../../theme/dash_theme.dart';
import '../../theme/typography.dart';

/// RIT Player. A local-only music app that lives inside RITDASH HMI; no cloud,
/// no streaming, no online sign-in, and no Android package launch.
///
/// The scooter's media volume is the single volume source: the physical
/// volume buttons move it, this screen mirrors it, and a held volume press
/// skips to the next/previous track. The switch-cube play/pause key toggles
/// local playback while RIT Player is open or playing.
class RitPlayerScreen extends ConsumerStatefulWidget {
  const RitPlayerScreen({super.key});

  @override
  ConsumerState<RitPlayerScreen> createState() => _RitPlayerScreenState();
}

class _RitPlayerScreenState extends ConsumerState<RitPlayerScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entry = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  )..forward();
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);
  String _search = '';
  bool _selection = false;
  final Set<String> _selected = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final level = ref.read(vehicleProvider).volume;
      ref.read(ritPlayerProvider.notifier).setVolume(level / 100.0);
    });
  }

  @override
  void dispose() {
    _entry.dispose();
    _pulse.dispose();
    super.dispose();
  }

  bool get _lockedInteractions =>
      ref.read(ridingLockoutProvider) || ref.read(vehicleProvider).speed > 0;

  Future<void> _pick() async {
    if (_lockedInteractions) return;
    final result = await FilePicker.pickFiles(
      allowMultiple: true,
      type: FileType.audio,
    );
    final paths =
        result?.files.map((f) => f.path).whereType<String>().toList() ??
        const <String>[];
    if (paths.isEmpty) return;
    await ref.read(musicLibraryProvider.notifier).importFiles(paths);
  }

  Future<void> _scanInbox() async {
    if (_lockedInteractions) return;
    final paths = await ref.read(companionInboxProvider)();
    final audio = paths
        .where((p) => kSupportedAudioExtensions.contains(_extension(p)))
        .toList();
    if (audio.isEmpty) {
      ref.read(musicLibraryProvider.notifier).clearNotice();
      return;
    }
    await ref
        .read(musicLibraryProvider.notifier)
        .importFiles(audio, label: 'Importing local inbox');
  }

  static String _extension(String path) {
    final i = path.lastIndexOf('.');
    return i < 0 ? '' : path.substring(i).toLowerCase();
  }

  void _toggleSelected(String id) => setState(() {
    if (_selected.contains(id)) {
      _selected.remove(id);
    } else {
      _selected.add(id);
    }
  });

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(uiThemeProvider);
    final library = ref.watch(musicLibraryProvider);
    final player = ref.watch(ritPlayerProvider);
    final volume = ref.watch(vehicleProvider.select((v) => v.volume));
    final current = library.tracks
        .where((t) => t.id == player.currentId)
        .firstOrNull;
    final filtered = library.tracks
        .where(
          (t) =>
              t.title.toLowerCase().contains(_search.toLowerCase()) ||
              t.artist.toLowerCase().contains(_search.toLowerCase()),
        )
        .toList();

    return Positioned.fill(
      key: const ValueKey('rit-player-screen'),
      child: _PlayerBackdrop(
        light: theme.isLight,
        child: AnimatedBuilder(
          animation: _entry,
          builder: (context, _) => Opacity(
            opacity: Curves.easeOut.transform(_entry.value),
            child: Transform.translate(
              offset: Offset(0, 22 * (1 - _entry.value)),
              child: SafeArea(
                child: DefaultTabController(
                  length: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Header(
                        theme: theme,
                        used: library.usedBytes,
                        onClose: () =>
                            ref.read(ritInternalAppProvider.notifier).close(),
                      ),
                      const _PlayerTabs(),
                      if (library.notice.isNotEmpty)
                        _Notice(
                          text: library.notice,
                          color: RitColors.mint,
                          onDone: () => ref
                              .read(musicLibraryProvider.notifier)
                              .clearNotice(),
                        ),
                      if (library.error.isNotEmpty)
                        _Notice(
                          text: library.error,
                          color: RitColors.rose,
                          onDone: () => ref
                              .read(musicLibraryProvider.notifier)
                              .clearNotice(),
                        ),
                      if (library.progress.active)
                        _TransferBar(progress: library.progress, theme: theme),
                      Expanded(
                        child: TabBarView(
                          children: [
                            _NowPlaying(
                              theme: theme,
                              pulse: _pulse,
                              library: library,
                              player: player,
                              volume: volume,
                              current: current,
                              onVolume: (v) {
                                ref
                                    .read(vehicleProvider.notifier)
                                    .setVolume(v.round(), announce: false);
                              },
                            ),
                            _LibraryTab(
                              theme: theme,
                              tracks: filtered,
                              library: library,
                              player: player,
                              search: _search,
                              selection: _selection,
                              selected: _selected,
                              locked: _lockedInteractions,
                              onSearch: (v) => setState(() => _search = v),
                              onPick: _pick,
                              onInbox: _scanInbox,
                              onToggleSelection: () => setState(() {
                                _selection = !_selection;
                                _selected.clear();
                              }),
                              onCreatePlaylist: (name) => ref
                                  .read(musicLibraryProvider.notifier)
                                  .createPlaylist(name),
                              onSelect: _toggleSelected,
                              onPlay: (index) => ref
                                  .read(ritPlayerProvider.notifier)
                                  .playQueue(filtered, index),
                            ),
                            _StorageTab(
                              theme: theme,
                              library: library,
                              selection: _selection,
                              selected: _selected.length,
                              locked: _lockedInteractions,
                              onPick: _pick,
                              onInbox: _scanInbox,
                              onDelete: () async {
                                await ref
                                    .read(musicLibraryProvider.notifier)
                                    .deleteTracks(_selected);
                                setState(() {
                                  _selected.clear();
                                  _selection = false;
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                      _Transport(
                        theme: theme,
                        pulse: _pulse,
                        player: player,
                        current: current,
                        locked: _lockedInteractions,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayerBackdrop extends StatelessWidget {
  const _PlayerBackdrop({required this.light, required this.child});
  final bool light;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!light) return RitBackdrop(child: child);
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF7F0FF), Color(0xFFEDE3FA), Color(0xFFFCE8F7)],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const Positioned(
            left: -160,
            top: -180,
            child: _LightBloom(color: Color(0x559B4DFF), size: 480),
          ),
          const Positioned(
            right: -150,
            bottom: -190,
            child: _LightBloom(color: Color(0x44FF5FC8), size: 460),
          ),
          child,
        ],
      ),
    );
  }
}

class _LightBloom extends StatelessWidget {
  const _LightBloom({required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
      ),
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header({
    required this.theme,
    required this.used,
    required this.onClose,
  });
  final DashTheme theme;
  final int used;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
    child: RitGlass(
      radius: 24,
      blur: 18,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      child: Row(
        children: [
          const RitLogo(size: 46, showWord: false),
          const SizedBox(width: 12),
          SizedBox(
            width: 150,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'RIT Player',
                  key: const ValueKey('rit-player-title'),
                  style: DashText.title(30, color: RitColors.bone),
                ),
                Text(
                  'FUTURE SOUND · OFFLINE',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DashText.caption(12, color: RitColors.ash).copyWith(
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: RitColors.border, width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.sd_storage_rounded,
                  size: 18,
                  color: RitColors.pink,
                ),
                const SizedBox(width: 8),
                Text(
                  '${formatBytes(used)} / 800 MB',
                  style: DashText.caption(16, color: RitColors.bone),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _NeonPill(label: 'LOCAL'),
          const SizedBox(width: 10),
          _GlassIcon(
            key: const ValueKey('rit-player-close'),
            icon: Icons.close_rounded,
            tooltip: 'Back to RITDASH',
            onTap: onClose,
          ),
        ],
      ),
    ),
  );
}

class _NeonPill extends StatelessWidget {
  const _NeonPill({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      gradient: kRitAccentGradient,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
          color: RitColors.violet.withValues(alpha: 0.4),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: Text(
      label,
      style: DashText.caption(14, color: Colors.white).copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: 1.6,
      ),
    ),
  );
}

class _GlassIcon extends StatelessWidget {
  const _GlassIcon({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.size = 44,
    this.iconSize = 24,
    this.color,
    this.active = false,
  });
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final double size;
  final double iconSize;
  final Color? color;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final tile = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: active ? kRitAccentGradient : null,
          color: active ? null : Colors.white.withValues(alpha: 0.06),
          border: Border.all(
            color: active ? RitColors.pink : RitColors.border,
            width: active ? 1.6 : 1,
          ),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: RitColors.pink.withValues(alpha: 0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Icon(
          icon,
          size: iconSize,
          color: color ?? (active ? Colors.white : RitColors.bone),
        ),
      ),
    );
    return tooltip == null ? tile : Tooltip(message: tooltip!, child: tile);
  }
}

class _PlayerTabs extends StatelessWidget {
  const _PlayerTabs();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          height: 46,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: RitColors.border.withValues(alpha: 0.5)),
          ),
          child: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            dividerColor: Colors.transparent,
            indicatorSize: TabBarIndicatorSize.tab,
            indicator: BoxDecoration(
              gradient: kRitAccentGradient,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: RitColors.violet.withValues(alpha: 0.35),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            labelColor: Colors.white,
            unselectedLabelColor: RitColors.ash,
            labelStyle: DashText.caption(18, color: Colors.white).copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
            unselectedLabelStyle: DashText.caption(18, color: RitColors.ash)
                .copyWith(fontWeight: FontWeight.w700, letterSpacing: 1.2),
            padding: EdgeInsets.zero,
            labelPadding: const EdgeInsets.symmetric(horizontal: 26),
            tabs: const [
              Tab(
                height: 38,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.graphic_eq_rounded, size: 18),
                    SizedBox(width: 8),
                    Text('NOW PLAYING'),
                  ],
                ),
              ),
              Tab(
                height: 38,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.library_music_rounded, size: 18),
                    SizedBox(width: 8),
                    Text('LIBRARY'),
                  ],
                ),
              ),
              Tab(
                height: 38,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.storage_rounded, size: 18),
                    SizedBox(width: 8),
                    Text('STORAGE'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.text,
    required this.color,
    required this.onDone,
  });
  final String text;
  final Color color;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onDone,
    behavior: HitTestBehavior.opaque,
    child: Container(
      margin: const EdgeInsets.fromLTRB(20, 6, 20, 2),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: DashText.caption(18, color: color),
            ),
          ),
        ],
      ),
    ),
  );
}

class _TransferBar extends StatelessWidget {
  const _TransferBar({required this.progress, required this.theme});
  final TransferProgress progress;
  final DashTheme theme;

  @override
  Widget build(BuildContext context) => RitGlass(
    margin: const EdgeInsets.fromLTRB(20, 8, 20, 4),
    padding: const EdgeInsets.all(14),
    radius: 18,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                progress.label,
                style: DashText.value(20, color: RitColors.bone),
              ),
            ),
            Text(
              '${(progress.fraction * 100).round()}%  ${progress.filesDone}/${progress.filesTotal}',
              style: DashText.caption(18, color: RitColors.ash),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: progress.fraction,
            minHeight: 8,
            color: RitColors.pink,
            backgroundColor: Colors.white.withValues(alpha: 0.08),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${formatBytes(progress.transferred)} / ${formatBytes(progress.total)}  ·  '
          '${formatBytes(progress.speedBytesPerSecond.round())}/s  ·  '
          '${progress.etaSeconds > 0 ? '${progress.etaSeconds}s left' : 'finishing'}',
          style: DashText.caption(16, color: RitColors.ash),
        ),
      ],
    ),
  );
}

class _Artwork extends StatelessWidget {
  const _Artwork({
    required this.title,
    required this.theme,
    this.size = 120,
    this.glow = 0,
  });
  final String title;
  final DashTheme theme;
  final double size;
  final double glow;

  @override
  Widget build(BuildContext context) {
    final initial = title.trim().isEmpty ? 'R' : title.trim()[0].toUpperCase();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.2),
        gradient: const LinearGradient(
          colors: [Color(0xFF2A1450), Color(0xFF4C1D95), Color(0xFFFF5FC8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.28),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: RitColors.violet.withValues(alpha: 0.38 + glow * 0.22),
            blurRadius: 36 + glow * 28,
            spreadRadius: glow * 4,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: RitColors.pink.withValues(alpha: 0.22),
            blurRadius: 60,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.19),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              left: -size * 0.18,
              top: -size * 0.2,
              child: Container(
                width: size * 0.72,
                height: size * 0.72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.10),
                ),
              ),
            ),
            Positioned(
              right: -size * 0.12,
              bottom: -size * 0.2,
              child: Container(
                width: size * 0.66,
                height: size * 0.66,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                    width: 2,
                  ),
                ),
              ),
            ),
            Opacity(
              opacity: 0.20,
              child: Image.asset(
                'assets/logo/ritdash_logo.png',
                width: size * 0.86,
                height: size * 0.86,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
            Container(
              width: size * 0.42,
              height: size * 0.42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0x66150A28),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.3),
                  width: 1,
                ),
              ),
              child: Text(
                initial,
                style: DashText.title(size * 0.22, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NowPlaying extends ConsumerWidget {
  const _NowPlaying({
    required this.theme,
    required this.pulse,
    required this.library,
    required this.player,
    required this.volume,
    required this.current,
    required this.onVolume,
  });
  final DashTheme theme;
  final AnimationController pulse;
  final MusicLibraryState library;
  final RitPlayerState player;
  final int volume;
  final AudioTrack? current;
  final ValueChanged<double> onVolume;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = current?.title ?? 'Nothing selected';
    final artist = current?.artist ?? 'Choose a track from your local library';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 5,
            child: RitGlass(
              radius: 30,
              blur: 20,
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  Expanded(
                    child: Center(
                      child: LayoutBuilder(
                        builder: (context, box) {
                          final side = math.min(
                            box.maxWidth - 16,
                            box.maxHeight - 16,
                          ).clamp(140.0, 310.0);
                          return AnimatedBuilder(
                            animation: pulse,
                            builder: (context, _) => _Artwork(
                              title: title,
                              theme: theme,
                              size: side,
                              glow: pulse.value,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _Visualizer(pulse: pulse, playing: player.playing),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const _NeonPill(label: 'OFFLINE'),
                      const SizedBox(width: 10),
                      _NeonPill(
                        label: player.playing ? 'PLAYING' : 'READY',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            flex: 7,
            child: RitGlass(
              radius: 30,
              blur: 20,
              padding: const EdgeInsets.fromLTRB(26, 20, 26, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: RitColors.pink,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'NOW PLAYING',
                        style: DashText.caption(18, color: RitColors.pink)
                            .copyWith(
                              letterSpacing: 2.0,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const Spacer(),
                      Icon(
                        Icons.bluetooth_audio_rounded,
                        size: 20,
                        color: RitColors.ash.withValues(alpha: 0.7),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'SCOOTER AUDIO',
                        style: DashText.caption(15, color: RitColors.ash)
                            .copyWith(
                              letterSpacing: 1.2,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    title,
                    key: const ValueKey('rit-player-track'),
                    style: DashText.title(38, color: RitColors.bone).copyWith(
                      fontWeight: FontWeight.w800,
                      height: 1.05,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    artist,
                    style: DashText.value(22, color: RitColors.ash),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (player.error.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      player.error,
                      style: DashText.caption(18, color: RitColors.rose),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const Spacer(),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: RitColors.pink,
                      inactiveTrackColor: Colors.white.withValues(alpha: 0.12),
                      thumbColor: Colors.white,
                      overlayColor: RitColors.pink.withValues(alpha: 0.18),
                      trackHeight: 6,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 8,
                      ),
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 18,
                      ),
                    ),
                    child: Slider(
                      value: player.duration.inMilliseconds <= 0
                          ? 0
                          : player.position.inMilliseconds.toDouble().clamp(
                              0,
                              player.duration.inMilliseconds.toDouble(),
                            ),
                      max: player.duration.inMilliseconds <= 0
                          ? 1
                          : player.duration.inMilliseconds.toDouble(),
                      onChanged: current == null
                          ? null
                          : (v) => ref
                                .read(ritPlayerProvider.notifier)
                                .seek(Duration(milliseconds: v.round())),
                    ),
                  ),
                  Row(
                    children: [
                      Text(
                        formatDuration(player.position),
                        style: DashText.caption(18, color: RitColors.pink),
                      ),
                      const Spacer(),
                      Text(
                        formatDuration(player.duration),
                        style: DashText.caption(18, color: RitColors.ash),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _GlassIcon(
                        icon: Icons.shuffle_rounded,
                        active: player.shuffle,
                        tooltip: 'Shuffle',
                        onTap: () => ref
                            .read(ritPlayerProvider.notifier)
                            .setShuffle(!player.shuffle),
                      ),
                      const SizedBox(width: 10),
                      _GlassIcon(
                        icon: Icons.repeat_rounded,
                        active: player.repeat > 0,
                        color: player.repeat == 2 ? RitColors.pink : null,
                        tooltip: player.repeat == 2
                            ? 'Repeat one'
                            : player.repeat == 1
                            ? 'Repeat queue'
                            : 'Repeat off',
                        onTap: () => ref
                            .read(ritPlayerProvider.notifier)
                            .cycleRepeat(),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.volume_up_rounded,
                                  color: RitColors.ash,
                                  size: 18,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'SCOOTER MEDIA VOLUME',
                                  style: DashText.caption(13, color: RitColors.ash)
                                      .copyWith(
                                        letterSpacing: 1.1,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                                const Spacer(),
                                Text(
                                  '$volume%',
                                  key: const ValueKey('rit-player-volume'),
                                  style: DashText.value(
                                    20,
                                    color: RitColors.bone,
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(
                              height: 26,
                              child: SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  activeTrackColor: RitColors.violet,
                                  inactiveTrackColor: Colors.white.withValues(
                                    alpha: 0.12,
                                  ),
                                  thumbColor: Colors.white,
                                  overlayColor: RitColors.violet.withValues(
                                    alpha: 0.18,
                                  ),
                                  trackHeight: 4,
                                  thumbShape: const RoundSliderThumbShape(
                                    enabledThumbRadius: 6,
                                  ),
                                ),
                                child: Slider(
                                  value: volume.toDouble().clamp(0, 100),
                                  max: 100,
                                  onChanged: onVolume,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Hold volume + / − on the scooter to skip tracks. Ride alerts always override music.',
                    style: DashText.caption(15, color: RitColors.ash),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Visualizer extends StatelessWidget {
  const _Visualizer({required this.pulse, required this.playing});
  final AnimationController pulse;
  final bool playing;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 28,
    child: AnimatedBuilder(
      animation: pulse,
      builder: (context, _) {
        final t = pulse.value;
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < 26; i++)
              Container(
                width: 5,
                height: playing
                    ? 8 +
                          math
                              .max(
                                0,
                                math.sin((i * 0.9) + t * math.pi * 2) * 18,
                              )
                              .toDouble()
                    : 6,
                margin: const EdgeInsets.symmetric(horizontal: 2.5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      RitColors.violet.withValues(alpha: 0.45),
                      i.isEven ? RitColors.pink : RitColors.violet,
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class _LibraryTab extends StatelessWidget {
  const _LibraryTab({
    required this.theme,
    required this.tracks,
    required this.library,
    required this.player,
    required this.search,
    required this.selection,
    required this.selected,
    required this.locked,
    required this.onSearch,
    required this.onPick,
    required this.onInbox,
    required this.onToggleSelection,
    required this.onCreatePlaylist,
    required this.onSelect,
    required this.onPlay,
  });
  final DashTheme theme;
  final List<AudioTrack> tracks;
  final MusicLibraryState library;
  final RitPlayerState player;
  final String search;
  final bool selection;
  final Set<String> selected;
  final bool locked;
  final ValueChanged<String> onSearch;
  final VoidCallback onPick;
  final VoidCallback onInbox;
  final VoidCallback onToggleSelection;
  final void Function(String) onCreatePlaylist;
  final void Function(String) onSelect;
  final void Function(int) onPlay;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
    child: RitGlass(
      radius: 28,
      blur: 18,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: RitColors.border),
                  ),
                  child: TextField(
                    enabled: !locked,
                    onChanged: onSearch,
                    style: DashText.value(20, color: RitColors.bone),
                    cursorColor: RitColors.pink,
                    decoration: InputDecoration(
                      hintText: 'Search songs or artists',
                      hintStyle: DashText.caption(19, color: RitColors.ash),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: RitColors.ash,
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _GradientButton(
                key: const ValueKey('rit-player-add'),
                icon: Icons.add_rounded,
                label: 'Add music',
                onTap: locked ? null : onPick,
              ),
              const SizedBox(width: 8),
              _OutlineButton(
                icon: Icons.inbox_rounded,
                label: 'Import inbox',
                onTap: locked ? null : onInbox,
              ),
              if (locked) ...[
                const SizedBox(width: 12),
                const _LockedBadge(),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(
                Icons.queue_music_rounded,
                size: 22,
                color: RitColors.pink,
              ),
              const SizedBox(width: 8),
              Text(
                'All songs (${tracks.length})',
                style: DashText.title(24, color: RitColors.bone),
              ),
              const Spacer(),
              _TextAction(
                label: selection ? 'Done' : 'Select',
                onTap: locked ? null : onToggleSelection,
              ),
              const SizedBox(width: 14),
              _TextAction(
                label: '+ New playlist',
                onTap: locked ? null : () => _createPlaylist(context),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: tracks.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 78,
                          height: 78,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: RitColors.violet.withValues(alpha: 0.16),
                            border: Border.all(color: RitColors.border),
                          ),
                          child: const Icon(
                            Icons.music_note_rounded,
                            size: 38,
                            color: RitColors.pink,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Your offline library is empty',
                          style: DashText.title(24, color: RitColors.bone),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Add local audio files or import the RITDASH local inbox.',
                          style: DashText.caption(19, color: RitColors.ash),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    itemCount: tracks.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 7),
                    itemBuilder: (context, index) {
                      final t = tracks[index];
                      final active = t.id == player.currentId;
                      return _TrackTile(
                        key: ValueKey('rit-track-${t.id}'),
                        track: t,
                        theme: theme,
                        active: active,
                        playing: active && player.playing,
                        selection: selection,
                        selected: selected.contains(t.id),
                        locked: locked,
                        onTap: locked
                            ? null
                            : () => selection ? onSelect(t.id) : onPlay(index),
                        onSelect: locked ? null : () => onSelect(t.id),
                      );
                    },
                  ),
          ),
        ],
      ),
    ),
  );

  void _createPlaylist(BuildContext context) {
    final controller = TextEditingController();
    showDialog<bool>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        child: RitGlass(
          radius: 26,
          blur: 22,
          padding: const EdgeInsets.all(24),
          width: 520,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.playlist_add_rounded,
                    color: RitColors.pink,
                    size: 28,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'New playlist',
                    style: DashText.title(26, color: RitColors.bone),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                autofocus: true,
                style: DashText.value(22, color: RitColors.bone),
                cursorColor: RitColors.pink,
                decoration: InputDecoration(
                  hintText: 'Playlist name',
                  hintStyle: DashText.caption(20, color: RitColors.ash),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.06),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: RitColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: RitColors.border),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _TextAction(
                    label: 'Cancel',
                    onTap: () => Navigator.pop(dialogContext, false),
                  ),
                  const SizedBox(width: 14),
                  _GradientButton(
                    icon: Icons.check_rounded,
                    label: 'Create',
                    onTap: () => Navigator.pop(dialogContext, true),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ).then((ok) {
      if (ok == true && controller.text.trim().isNotEmpty) {
        onCreatePlaylist(controller.text.trim());
      }
    });
  }
}

class _TrackTile extends StatelessWidget {
  const _TrackTile({
    super.key,
    required this.track,
    required this.theme,
    required this.active,
    required this.playing,
    required this.selection,
    required this.selected,
    required this.locked,
    required this.onTap,
    required this.onSelect,
  });
  final AudioTrack track;
  final DashTheme theme;
  final bool active;
  final bool playing;
  final bool selection;
  final bool selected;
  final bool locked;
  final VoidCallback? onTap;
  final VoidCallback? onSelect;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      height: 70,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        gradient: active
            ? const LinearGradient(
                colors: [Color(0x449B4DFF), Color(0x33FF5FC8)],
              )
            : null,
        color: active ? null : Colors.white.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: selected
              ? RitColors.pink
              : active
              ? RitColors.violet
              : Colors.white.withValues(alpha: 0.07),
          width: selected || active ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          _Artwork(title: track.title, theme: theme, size: 50),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  track.title,
                  style: DashText.value(
                    21,
                    color: active ? RitColors.bone : RitColors.bone,
                  ).copyWith(fontWeight: active ? FontWeight.w800 : FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
                const SizedBox(height: 2),
                Text(
                  '${track.artist}  ·  ${formatBytes(track.size)}  ·  ${track.extension.toUpperCase()}',
                  style: DashText.caption(16, color: RitColors.ash),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ],
            ),
          ),
          if (active)
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child: _NeonPill(label: 'ON AIR'),
            ),
          if (selection)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onSelect,
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: selected ? kRitAccentGradient : null,
                  color: selected ? null : Colors.transparent,
                  border: Border.all(
                    color: selected ? RitColors.pink : RitColors.ash,
                    width: 2,
                  ),
                ),
                child: selected
                    ? const Icon(
                        Icons.check_rounded,
                        size: 20,
                        color: Colors.white,
                      )
                    : null,
              ),
            )
          else
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: active
                    ? RitColors.pink.withValues(alpha: 0.2)
                    : Colors.white.withValues(alpha: 0.05),
              ),
              child: Icon(
                playing
                    ? Icons.graphic_eq_rounded
                    : Icons.play_arrow_rounded,
                color: active ? RitColors.pink : RitColors.ash,
                size: 24,
              ),
            ),
        ],
      ),
    ),
  );
}

class _StorageTab extends StatelessWidget {
  const _StorageTab({
    required this.theme,
    required this.library,
    required this.selection,
    required this.selected,
    required this.locked,
    required this.onPick,
    required this.onInbox,
    required this.onDelete,
  });
  final DashTheme theme;
  final MusicLibraryState library;
  final bool selection;
  final int selected;
  final bool locked;
  final VoidCallback onPick;
  final VoidCallback onInbox;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final used = library.usedBytes / kMusicQuotaBytes;
    final pct = (used.clamp(0.0, 1.0) * 100).round();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 7,
            child: RitGlass(
              radius: 28,
              blur: 18,
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          gradient: kRitAccentGradient,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: const Icon(
                          Icons.sd_storage_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Music storage',
                            style: DashText.title(28, color: RitColors.bone),
                          ),
                          Text(
                            'Local allocation · no cloud',
                            style: DashText.caption(17, color: RitColors.ash),
                          ),
                        ],
                      ),
                      const Spacer(),
                      _NeonPill(label: '$pct% USED'),
                    ],
                  ),
                  const SizedBox(height: 26),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      ShaderMask(
                        shaderCallback: (rect) =>
                            kRitAccentGradient.createShader(rect),
                        child: Text(
                          formatBytes(library.usedBytes),
                          style: DashText.title(52, color: Colors.white),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          '/ 800 MB used',
                          style: DashText.caption(21, color: RitColors.ash),
                        ),
                      ),
                      const Spacer(),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          '${formatBytes(library.remainingBytes)} free',
                          style: DashText.value(22, color: RitColors.mint),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: (library.usedBytes / kMusicQuotaBytes).clamp(
                        0.0,
                        1.0,
                      ),
                      minHeight: 14,
                      color: RitColors.pink,
                      backgroundColor: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Music is stored separately from app assets and Document Vault files. Transfers never exceed this allocation.',
                    style: DashText.caption(18, color: RitColors.ash),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      _GradientButton(
                        icon: Icons.upload_file_rounded,
                        label: 'Add from device',
                        onTap: locked ? null : onPick,
                      ),
                      const SizedBox(width: 12),
                      _OutlineButton(
                        icon: Icons.inbox_rounded,
                        label: 'Import local inbox',
                        onTap: locked ? null : onInbox,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Supported: MP3, WAV, AAC, M4A and FLAC where Android’s audio stack supports it.',
                    style: DashText.caption(17, color: RitColors.ash),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            flex: 4,
            child: RitGlass(
              radius: 28,
              blur: 18,
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.auto_awesome_rounded,
                    color: RitColors.pink,
                    size: 28,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Manage library',
                    style: DashText.title(24, color: RitColors.bone),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    selection && selected > 0
                        ? '$selected selected. Delete removes their local copies from RITDASH.'
                        : 'Use Select on the Library tab to choose songs, then delete them here.',
                    style: DashText.caption(18, color: RitColors.ash),
                  ),
                  const Spacer(),
                  _DangerButton(
                    key: const ValueKey('rit-player-delete'),
                    icon: Icons.delete_outline_rounded,
                    label: selection && selected > 0
                        ? 'Delete $selected selected songs'
                        : 'Delete selected songs',
                    onTap: locked || selected == 0 ? null : onDelete,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(
                        Icons.lock_outline_rounded,
                        size: 17,
                        color: RitColors.ash,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Deletion waits until the scooter is stopped.',
                          style: DashText.caption(16, color: RitColors.ash),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LockedBadge extends StatelessWidget {
  const _LockedBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: RitColors.rose.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: RitColors.rose.withValues(alpha: 0.5)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.lock_rounded, size: 16, color: RitColors.rose),
        const SizedBox(width: 6),
        Text(
          'Paused while riding',
          style: DashText.caption(16, color: RitColors.rose),
        ),
      ],
    ),
  );
}

class _GradientButton extends StatelessWidget {
  const _GradientButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Opacity(
      opacity: onTap == null ? 0.4 : 1,
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          gradient: kRitAccentGradient,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: RitColors.violet.withValues(alpha: 0.32),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: Colors.white),
            const SizedBox(width: 7),
            Text(
              label,
              style: DashText.value(18, color: Colors.white).copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _OutlineButton extends StatelessWidget {
  const _OutlineButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Opacity(
      opacity: onTap == null ? 0.4 : 1,
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: RitColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: RitColors.bone),
            const SizedBox(width: 7),
            Text(
              label,
              style: DashText.value(18, color: RitColors.bone).copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DangerButton extends StatelessWidget {
  const _DangerButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Opacity(
      opacity: onTap == null ? 0.4 : 1,
      child: Container(
        height: 52,
        width: double.infinity,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: RitColors.rose.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: RitColors.rose.withValues(alpha: 0.6)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: RitColors.rose),
            const SizedBox(width: 8),
            Text(
              label,
              style: DashText.value(19, color: RitColors.rose).copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _TextAction extends StatelessWidget {
  const _TextAction({required this.label, required this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Text(
        label,
        style: DashText.value(19, color: RitColors.pink).copyWith(
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );
}

class _Transport extends ConsumerWidget {
  const _Transport({
    required this.theme,
    required this.pulse,
    required this.player,
    required this.current,
    required this.locked,
  });
  final DashTheme theme;
  final AnimationController pulse;
  final RitPlayerState player;
  final AudioTrack? current;
  final bool locked;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
    child: RitGlass(
      radius: 28,
      blur: 20,
      hot: player.playing,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      child: Row(
        children: [
          _Artwork(title: current?.title ?? '', theme: theme, size: 54),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  current == null
                      ? 'Select a song to begin'
                      : current!.title,
                  style: DashText.value(21, color: RitColors.bone).copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
                const SizedBox(height: 2),
                Text(
                  current == null
                      ? 'RIT Player · local files only'
                      : '${current!.artist}  ·  ${current!.extension.toUpperCase()}',
                  style: DashText.caption(17, color: RitColors.ash),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ],
            ),
          ),
          if (locked) ...[
            const _LockedBadge(),
            const SizedBox(width: 14),
          ],
          const _ShuffleHint(),
          const SizedBox(width: 12),
          _GlassIcon(
            key: const ValueKey('rit-player-previous'),
            icon: Icons.skip_previous_rounded,
            size: 54,
            iconSize: 30,
            tooltip: 'Previous',
            onTap: locked
                ? null
                : () => ref.read(ritPlayerProvider.notifier).previous(),
          ),
          const SizedBox(width: 12),
          AnimatedBuilder(
            animation: pulse,
            builder: (context, _) => GestureDetector(
              key: const ValueKey('rit-player-play'),
              behavior: HitTestBehavior.opaque,
              onTap: locked
                  ? null
                  : () => ref.read(ritPlayerProvider.notifier).toggle(),
              child: Opacity(
                opacity: locked ? 0.45 : 1,
                child: Container(
                  width: 66,
                  height: 66,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: kRitAccentGradient,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.35),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: RitColors.pink.withValues(
                          alpha: 0.35 + pulse.value * 0.25,
                        ),
                        blurRadius: 22 + pulse.value * 12,
                        spreadRadius: pulse.value * 2,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Icon(
                    player.playing
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 38,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          _GlassIcon(
            key: const ValueKey('rit-player-next'),
            icon: Icons.skip_next_rounded,
            size: 54,
            iconSize: 30,
            tooltip: 'Next',
            onTap: locked
                ? null
                : () => ref.read(ritPlayerProvider.notifier).next(),
          ),
        ],
      ),
    ),
  );
}

class _ShuffleHint extends StatelessWidget {
  const _ShuffleHint();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.05),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.tune_rounded,
          size: 16,
          color: RitColors.pink,
        ),
        const SizedBox(width: 7),
        Text(
          'HOLD VOL ± TO SKIP',
          style: DashText.caption(13, color: RitColors.ash).copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
        ),
      ],
    ),
  );
}
