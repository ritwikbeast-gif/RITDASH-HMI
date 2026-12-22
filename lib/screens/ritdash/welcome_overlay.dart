import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants.dart';
import '../../ritdash/rit_glass.dart';
import '../../state/profile_state.dart';
import '../../theme/typography.dart';

/// Shown once per HMI process start, not on every return to the dashboard.
/// Keeping the state process-local is deliberate: a restart shows it again,
/// a trip between screens does not.
final welcomeOverlayProvider = NotifierProvider<WelcomeOverlayNotifier, bool>(
  WelcomeOverlayNotifier.new,
);

class WelcomeOverlayNotifier extends Notifier<bool> {
  @override
  bool build() => WelcomeOverlay.debugShowOnStart;

  void close() => state = false;
}

/// Full-screen RITDASH startup welcome: frosted violet/pink glass, the
/// rider's saved name, and a short entry animation on every HMI launch.
class WelcomeOverlay extends ConsumerStatefulWidget {
  const WelcomeOverlay({super.key});

  static const showFor = Duration(milliseconds: 3000);

  /// Legacy widget tests that tap the dashboard immediately opt out in the
  /// shared test config. Production always starts with the welcome.
  @visibleForTesting
  static bool debugShowOnStart = true;

  @override
  ConsumerState<WelcomeOverlay> createState() => _WelcomeOverlayState();
}

class _WelcomeOverlayState extends ConsumerState<WelcomeOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: WelcomeOverlay.showFor,
  )..forward();
  Timer? _close;

  @override
  void initState() {
    super.initState();
    _close = Timer(WelcomeOverlay.showFor, () {
      if (mounted) ref.read(welcomeOverlayProvider.notifier).close();
    });
  }

  @override
  void dispose() {
    _close?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String name = '';
    try {
      name = ref.read(riderNameProvider).trim();
    } catch (_) {}
    final greeting = name.isEmpty ? 'Welcome to RITDASH' : 'Welcome, $name';
    return Positioned.fill(
      key: const ValueKey('ritdash-welcome'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => ref.read(welcomeOverlayProvider.notifier).close(),
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final raw = _controller.value.clamp(0.0, 1.0);
            final enter = Curves.easeOutCubic.transform(
              (raw / 0.38).clamp(0.0, 1.0),
            );
            final exit = raw < 0.82
                ? 1.0
                : Curves.easeInCubic.transform(
                    ((1 - raw) / 0.18).clamp(0.0, 1.0),
                  );
            final rings = Curves.easeOut.transform(
              (raw / 0.7).clamp(0.0, 1.0),
            );
            return Opacity(
              opacity: (enter * exit).clamp(0.0, 1.0),
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xF20B0612),
                      Color(0xF5160B26),
                      Color(0xF20D0718),
                    ],
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const Positioned(
                      left: -160,
                      top: -180,
                      child: _Glow(color: Color(0x669B4DFF), size: 560),
                    ),
                    const Positioned(
                      right: -160,
                      bottom: -200,
                      child: _Glow(color: Color(0x55FF5FC8), size: 520),
                    ),
                    Positioned(
                      left: 190,
                      top: 80,
                      child: _Glow(
                        color: Color(
                          (0x33FF5FC8 * (0.4 + rings * 0.6)).round(),
                        ),
                        size: 420 * (0.72 + rings * 0.34),
                      ),
                    ),
                    Center(
                      child: Transform.scale(
                        scale: 0.9 + enter * 0.1,
                        child: Transform.translate(
                          offset: Offset(0, 18 * (1 - enter)),
                          child: RitGlass(
                            radius: 38,
                            blur: 24,
                            padding: const EdgeInsets.fromLTRB(56, 34, 56, 30),
                            width: 760,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _LogoStage(progress: rings),
                                const SizedBox(height: 22),
                                ShaderMask(
                                  shaderCallback: (rect) =>
                                      kRitAccentGradient.createShader(rect),
                                  child: Text(
                                    appName,
                                    style: DashText.title(48, color: Colors.white)
                                        .copyWith(
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 5,
                                        ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'RIDE · CONNECT · CONTROL',
                                  style: DashText.caption(18, color: RitColors.ash)
                                      .copyWith(
                                        letterSpacing: 4,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                                const SizedBox(height: 22),
                                Container(
                                  height: 34,
                                  width: 1,
                                  color: RitColors.border,
                                ),
                                const SizedBox(height: 18),
                                Text(
                                  greeting,
                                  key: const ValueKey('welcome-name'),
                                  style: DashText.value(32, color: RitColors.bone)
                                      .copyWith(fontWeight: FontWeight.w800),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: kRitAccentGradient,
                                    borderRadius: BorderRadius.circular(20),
                                    boxShadow: [
                                      BoxShadow(
                                        color: RitColors.violet.withValues(
                                          alpha: 0.35,
                                        ),
                                        blurRadius: 16,
                                        offset: const Offset(0, 5),
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    '$appVersionLabel · Developed by Ritwik.',
                                    style: DashText.caption(
                                      16,
                                      color: Colors.white,
                                    ).copyWith(
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 26,
                      child: Center(
                        child: Opacity(
                          opacity: (0.65 * enter * exit).clamp(0.0, 1.0),
                          child: Text(
                            'Local-first HMI · OpenDash community edition',
                            style: DashText.caption(15, color: RitColors.ash),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _LogoStage extends StatelessWidget {
  const _LogoStage({required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 170,
    height: 170,
    child: Stack(
      alignment: Alignment.center,
      children: [
        for (final (i, factor) in const [(0, 1.0), (1, 0.8), (2, 0.62)])
          Transform.scale(
            scale: (factor + (progress * 0.12 * (i + 1))),
            child: Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: (i.isEven ? RitColors.violet : RitColors.pink)
                      .withValues(alpha: 0.16 + 0.1 * progress),
                  width: 1.5,
                ),
              ),
            ),
          ),
        Transform.rotate(
          angle: (progress - 0.5) * math.pi * 0.12,
          child: Container(
            width: 116,
            height: 116,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(34),
              gradient: kRitAccentGradient,
              boxShadow: [
                BoxShadow(
                  color: RitColors.violet.withValues(alpha: 0.55),
                  blurRadius: 32,
                  spreadRadius: 2,
                  offset: const Offset(0, 10),
                ),
                BoxShadow(
                  color: RitColors.pink.withValues(alpha: 0.35),
                  blurRadius: 44,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: Image.asset(
                'assets/logo/ritdash_logo.png',
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const Icon(
                  Icons.bolt_rounded,
                  color: Colors.white,
                  size: 58,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});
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
