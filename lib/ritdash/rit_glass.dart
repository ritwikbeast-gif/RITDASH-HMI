import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

/// RITDASH visual language: frosted obsidian glass with electric violet and
/// neon pink accents. Kept in one place so every screen can share the same
/// lightweight surface instead of re-implementing gradients and blurs.
abstract final class RitColors {
  static const violet = Color(0xFF9B4DFF);
  static const violetDeep = Color(0xFF6D28D9);
  static const pink = Color(0xFFFF5FC8);
  static const magenta = Color(0xFFD946EF);
  static const rose = Color(0xFFFB7185);
  static const cyan = Color(0xFF58E6FF);
  static const mint = Color(0xFF5EEAD4);
  static const ink = Color(0xFF0B0612);
  static const inkLift = Color(0xFF160D22);
  static const inkSoft = Color(0xFF211331);
  static const bone = Color(0xFFF8F1FF);
  static const ash = Color(0xFFC4B3D9);
  static const border = Color(0x66C084FC);
  static const borderHot = Color(0x99FF5FC8);
}

const LinearGradient kRitGlassGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xCC1C102E), Color(0xB8120A1F), Color(0xD01A0E2B)],
);

const LinearGradient kRitAccentGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [RitColors.violet, RitColors.pink],
);

const LinearGradient kRitBackdropGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF0B0612), Color(0xFF160B26), Color(0xFF0D0718)],
);

BoxDecoration ritGlassDecoration({
  double radius = 24,
  bool selected = false,
  bool hot = false,
  Color? tint,
  double borderWidth = 1.25,
}) => BoxDecoration(
  gradient: tint == null
      ? kRitGlassGradient
      : LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            tint.withValues(alpha: 0.86),
            const Color(0xB8120A1F),
          ],
        ),
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(
    color: hot
        ? RitColors.pink
        : selected
        ? RitColors.violet
        : RitColors.border,
    width: selected || hot ? borderWidth + 0.8 : borderWidth,
  ),
  boxShadow: [
    BoxShadow(
      color: (hot ? RitColors.pink : RitColors.violet).withValues(
        alpha: selected || hot ? 0.28 : 0.13,
      ),
      blurRadius: selected || hot ? 26 : 18,
      spreadRadius: selected || hot ? 1 : 0,
      offset: const Offset(0, 8),
    ),
  ],
);

/// A frosted glass panel. Blur is intentionally limited to the panel itself
/// so scrolling lists stay light on the head unit GPU.
class RitGlass extends StatelessWidget {
  const RitGlass({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.margin = EdgeInsets.zero,
    this.radius = 24,
    this.blur = 16,
    this.selected = false,
    this.hot = false,
    this.tint,
    this.width,
    this.height,
    this.alignment,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double radius;
  final double blur;
  final bool selected;
  final bool hot;
  final Color? tint;
  final double? width;
  final double? height;
  final AlignmentGeometry? alignment;

  @override
  Widget build(BuildContext context) => Padding(
    padding: margin,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          width: width,
          height: height,
          alignment: alignment,
          padding: padding,
          decoration: ritGlassDecoration(
            radius: radius,
            selected: selected,
            hot: hot,
            tint: tint,
          ),
          child: child,
        ),
      ),
    ),
  );
}

/// Full-screen RITDASH backdrop used behind the shell pages.
class RitBackdrop extends StatelessWidget {
  const RitBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(gradient: kRitBackdropGradient),
    child: Stack(
      fit: StackFit.expand,
      children: [
        // Soft colour blooms give the glass something to blur without an
        // expensive animated background.
        const Positioned(
          left: -180,
          top: -180,
          child: _Bloom(color: Color(0x559B4DFF), size: 520),
        ),
        const Positioned(
          right: -140,
          bottom: -200,
          child: _Bloom(color: Color(0x44FF5FC8), size: 480),
        ),
        child,
      ],
    ),
  );
}

class _Bloom extends StatelessWidget {
  const _Bloom({required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ),
      ),
    ),
  );
}

/// RITDASH logo + wordmark for headers, Settings, About and the player.
class RitLogo extends StatelessWidget {
  const RitLogo({
    super.key,
    this.size = 42,
    this.showWord = true,
    this.showTagline = false,
    this.wordColor,
    this.tagline = 'Developed by Ritwik.',
  });

  final double size;
  final bool showWord;
  final bool showTagline;
  final Color? wordColor;
  final String tagline;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.3),
          gradient: kRitAccentGradient,
          boxShadow: [
            BoxShadow(
              color: RitColors.violet.withValues(alpha: 0.35),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(size * 0.25),
          child: Image.asset(
            'assets/logo/ritdash_logo.png',
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const Icon(
              Icons.bolt_rounded,
              color: Colors.white,
            ),
          ),
        ),
      ),
      if (showWord) ...[
        const SizedBox(width: 12),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ShaderMask(
              shaderCallback: (rect) => kRitAccentGradient.createShader(rect),
              child: Text(
                'RITDASH',
                style: TextStyle(
                  color: wordColor ?? Colors.white,
                  fontSize: size * 0.47,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2.4,
                  height: 1,
                ),
              ),
            ),
            if (showTagline)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  tagline,
                  style: TextStyle(
                    color: RitColors.ash,
                    fontSize: (size * 0.27).clamp(10, 15),
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
          ],
        ),
      ],
    ],
  );
}
