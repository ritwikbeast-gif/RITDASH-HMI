import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import '../services/analytics_logger.dart';
import '../services/build_info.dart';
import '../services/prefs_service.dart';
import '../theme_pack/pack_format.dart';
import '../state/pack_inbox.dart' show judgePicturesOffThread;
import '../state/pack_store.dart';

/// RITDASH HMI ships every theme it offers inside the APK. No gallery,
/// download, companion or network is involved in making a theme available.
///
/// The packs are kept under the app's own files directory with the same
/// verification and rollback path OpenDash already uses for rider-installed
/// packs, so a failed copy can never replace a working theme.
abstract final class RitdashOfflineThemes {
  /// Bumped when the bundled set changes, so a new build replaces its own
  /// copies without disturbing anything a rider installed themselves.
  static const version = 4;
  static const installedKey = 'ritdash.offline.themes';
  static const manifestAsset = 'assets/theme-migrations/manifest.json';
  static const _assetRoot = 'assets/theme-migrations';

  /// Installs all bundled packs once per build. A partially completed run is
  /// safe: the marker is only set after every pack has passed verification,
  /// and a later start retries.
  static Future<int> installAll({AssetBundle? bundle, PackStore? store}) async {
    if (PrefsService.getInt(installedKey, 0) >= version) return 0;
    var installed = 0;
    var complete = true;
    try {
      store ??= PackStore.atBoot();
      if (store == null) return 0;
      final assets = bundle ?? rootBundle;
      final manifest = jsonDecode(await assets.loadString(manifestAsset));
      final entries = manifest is Map ? manifest['themes'] : null;
      if (manifest is! Map || manifest['version'] != 1 || entries is! Map) {
        throw const FormatException('bad RITDASH theme manifest');
      }
      for (final id in PackCore.galleryThemeIds) {
        final info = entries[id];
        if (info is! Map ||
            info['version'] is! int ||
            info['sha256'] is! String) {
          complete = false;
          logEvent('theme', 'offline_missing', {'id': id});
          continue;
        }
        final raw = await assets.load('$_assetRoot/$id.odtheme');
        final bytes = Uint8List.sublistView(raw);
        if (sha256Hex(bytes) != info['sha256']) {
          complete = false;
          logEvent('theme', 'offline_hash', {'id': id});
          continue;
        }
        final parsed = parsePack(bytes, fromGallery: true);
        final pack = parsed.pack;
        if (pack == null ||
            pack.id != id ||
            pack.version != info['version'] ||
            pack.assets.isNotEmpty ||
            !pack.galleryCopy) {
          complete = false;
          logEvent('theme', 'offline_format', {'id': id});
          continue;
        }
        final judged = await judgePicturesOffThread(pack, const {});
        if (judged.refusal != null) {
          complete = false;
          logEvent('theme', 'offline_check', {'id': id});
          continue;
        }
        final failure = store.write(
          id,
          bytes,
          const {},
          judged.scrims,
          name: pack.name,
          version: pack.version,
          origin: 'RITDASH',
          build: BuildInfo.number ?? version,
          gallery: true,
        );
        if (failure != null) {
          complete = false;
          logEvent('theme', 'offline_store', {'id': id});
          continue;
        }
        installed++;
      }
    } catch (error) {
      complete = false;
      logEvent('theme', 'offline_unreadable', {
        'error': error.runtimeType.toString(),
      });
    }
    if (complete) PrefsService.setInt(installedKey, version);
    return installed;
  }
}
