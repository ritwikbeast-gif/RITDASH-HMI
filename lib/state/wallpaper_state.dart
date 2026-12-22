import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../theme_pack/core_data.dart' show PackCore;
import '../services/prefs_service.dart';
import 'active_theme.dart';
import 'ground.dart';
import 'theme_choice.dart';

/// The rider's own wallpaper, used behind the dash and the lock screen.
///
/// The picture is copied into the app's own files, then stored as the
/// theme's dash and lock grounds with a scrim over each readout, so the
/// theme engine reads it exactly as it reads a picture a companion sent.
/// The companion app will be able to send pictures too; until then the
/// rider picks one on the scooter itself.
final customWallpaperProvider = NotifierProvider<CustomWallpaper, String?>(
  CustomWallpaper.new,
);

class CustomWallpaper extends Notifier<String?> {
  @override
  String? build() {
    final grounds = ThemeChoice.groundsFor(ref.watch(activeSkinProvider).id);
    final dash = grounds['dash'];
    return dash is Map && dash['file'] is String ? dash['file'] as String : null;
  }

  /// Asks for a picture and sets it; false when the rider cancels or it
  /// cannot be read.
  Future<bool> pick() async {
    final result = await FilePicker.pickFiles(type: FileType.image);
    final path = result?.files.single.path;
    if (path == null) return false;
    return set(path);
  }

  Future<bool> set(String sourcePath) async {
    final skin = ref.read(activeSkinProvider);
    if (!skin.ownPicture) return false;
    final dir = await getApplicationDocumentsDirectory();
    final dot = sourcePath.lastIndexOf('.');
    final ext = dot > sourcePath.lastIndexOf(Platform.pathSeparator)
        ? sourcePath.substring(dot)
        : '.png';
    // A new file name every time: the picture cache is keyed by path, so
    // writing over one name kept showing the first wallpaper.
    final dest = File(
      '${dir.path}${Platform.pathSeparator}ritdash_wallpaper_'
      '${DateTime.now().microsecondsSinceEpoch}$ext',
    );
    await File(sourcePath).copy(dest.path);
    final existing = ThemeChoice.groundsFor(skin.id);
    // The picture this replaces is ours to remove.
    final old = existing['dash'];
    final oldPath = old is Map ? old['file'] : null;
    if (oldPath is String && oldPath != dest.path) {
      try {
        final f = File(oldPath);
        if (f.parent.path == dir.path && f.existsSync()) await f.delete();
      } catch (_) {}
    }
    final lockRegions = PackCore.lockRegionsFor(
      skin.host.lock.layout.name,
      faceLeft: skin.host.lock.faceLeft,
    );
    ThemeChoice.setGroundsFor(skin.id, {
      ...existing,
      'dash': {
        'file': dest.path,
        'scrims': {for (final r in skin.groundRegions) r.id: 0.45},
      },
      'lock': {
        'file': dest.path,
        'scrims': {for (final r in lockRegions) r.id: 0.5},
      },
    });
    ref.read(groundsRevisionProvider.notifier).bump();
    state = dest.path;
    return true;
  }

  Future<void> clear() async {
    final skin = ref.read(activeSkinProvider);
    final existing = Map<String, Object?>.from(
      ThemeChoice.groundsFor(skin.id),
    )..remove('dash')
     ..remove('lock');
    ThemeChoice.setGroundsFor(skin.id, existing);
    ref.read(groundsRevisionProvider.notifier).bump();
    state = null;
  }
}

/// How far the rider's own wallpaper is faded to the dark side, 0..1, so
/// the screen stays readable over a bright picture. Kept across starts.
final wallpaperDarkenProvider = NotifierProvider<WallpaperDarken, double>(
  WallpaperDarken.new,
);

class WallpaperDarken extends Notifier<double> {
  static const _key = 'ritdash.wallpaper.darken';

  @override
  double build() => PrefsService.getDouble(_key, 0);

  Future<void> set(double v) async {
    state = v.clamp(0.0, 1.0);
    await PrefsService.setDouble(_key, state);
  }
}
