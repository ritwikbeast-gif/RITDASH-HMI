import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ritdash_hmi/state/active_theme.dart';
import 'package:ritdash_hmi/themes/registry.dart';

// A crash is blamed on a theme by the folder its code lives in; the Motion
// themes share lib/themes/motion, and once were looked for under their ids.
void main() {
  for (final t in themeRegistry) {
    test('${t.id}: its source folder exists', () {
      expect(
        Directory('lib${themeSource(t)}').existsSync(),
        isTrue,
        reason: themeSource(t),
      );
    });
  }

  test("a stack through a Motion theme's code is that theme's", () {
    // The Motion themes are packs now: what draws them is the interpreter.
    expect(
      'package:ritdash_hmi/themes/pack/pack_face.dart:40:3'.contains(
        themeSource(themeById('pulse')),
      ),
      isTrue,
    );
  });
}
