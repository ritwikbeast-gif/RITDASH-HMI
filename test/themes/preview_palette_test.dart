import 'package:flutter_test/flutter_test.dart';
import 'package:ritdash_hmi/screens/settings/sections/theme_picker.dart';
import 'package:ritdash_hmi/themes/registry.dart';

/// A theme not yet kept is previewed the way the dash would show it now:
/// its day palette while a light one is up (auto theme by day, or a light
/// palette the rider chose), its night palette otherwise.
void main() {
  final apex = themeById('apex');
  final classic = themeById('classic');

  test('by day Apex is previewed light, by night dark', () {
    expect(
      previewPaletteFor(apex, classic.defaultDay!.palette),
      same(apex.defaultDay!.palette),
    );
    expect(
      previewPaletteFor(apex, classic.defaultNight.palette),
      same(apex.defaultNight.palette),
    );
  });
}
