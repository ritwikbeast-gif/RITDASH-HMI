import 'package:material_ui/material_ui.dart';

import '../theme/dash_theme.dart';
import 'rit_glass.dart';

/// RITDASH accent pass. Theme packs keep their own backgrounds and layouts,
/// while drive-mode accents and action buttons stay in the RITDASH violet /
/// pink family. A rider's saved custom accents are applied afterwards, so
/// the accent picker still works as before.
///
/// Classic's built-in palettes carry no brand role and stay exactly as
/// OpenDash shipped them; every bundled RITDASH pack declares one.
DashTheme ritDashTint(DashTheme p) {
  if (p.brand == null) return p;
  return p.copyWith(
    normal: RitColors.violet,
    sport: RitColors.pink,
    hyper: RitColors.magenta,
    brand: RitColors.violet,
    diyColor: RitColors.violet,
    parked: const Color(0xFF8B6BAE),
  );
}
