import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'local_files.dart'
    show
        kSupportedAudioExtensions,
        kSupportedDocumentExtensions,
        musicLibraryProvider,
        vaultProvider;

/// Where the RITDASH phone app puts what it sends: the scooter's Download
/// folder, in one folder per kind. The HMI takes them from there itself,
/// so nothing on the phone needs the scooter's private storage.
Directory downloadsDir() => Directory(
  Platform.isAndroid
      ? '/storage/emulated/0/Download/RITDASH'
      : '${Directory.systemTemp.path}${Platform.pathSeparator}RITDASH-Downloads',
);

Directory _part(String name) =>
    Directory('${downloadsDir().path}${Platform.pathSeparator}$name');

String _ext(String path) {
  final i = path.lastIndexOf('.');
  return i < 0 ? '' : path.substring(i).toLowerCase();
}

bool _image(String path) => const {
  '.png', '.jpg', '.jpeg', '.webp', '.bmp', '.gif',
}.contains(_ext(path));

/// Pictures waiting in Download/RITDASH/Wallpapers, for the wallpaper section.
final downloadsWallpapersProvider = FutureProvider<List<File>>((ref) async {
  final dir = _part('Wallpapers');
  if (!dir.existsSync()) return const [];
  final files = dir
      .listSync()
      .whereType<File>()
      .where((f) => _image(f.path))
      .toList()
    ..sort((a, b) => b.statSync().modified.compareTo(a.statSync().modified));
  return files;
});

/// Takes what the phone sent out of the Download folder into RITDASH's own
/// libraries: music into RIT Player, documents into Document Vault. Moves
/// each file aside once it is handled, so one file is never added twice.
class DownloadsImport extends ConsumerStatefulWidget {
  const DownloadsImport({super.key});

  static const every = Duration(seconds: 15);

  @override
  ConsumerState<DownloadsImport> createState() => _DownloadsImportState();
}

class _DownloadsImportState extends ConsumerState<DownloadsImport> {
  Timer? _timer;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scan());
    _timer = Timer.periodic(DownloadsImport.every, (_) => _scan());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  List<File> _take(String part, bool Function(String) keep) {
    final dir = _part(part);
    if (!dir.existsSync()) return const [];
    return [
      for (final f in dir.listSync().whereType<File>())
        if (keep(f.path)) f,
    ];
  }

  /// Moves handled files to Imported/, beside the source folders.
  void _done(Iterable<File> files) {
    final dir = _part('Imported')..createSync(recursive: true);
    for (final f in files) {
      try {
        final name = f.uri.pathSegments.last;
        final target = File('${dir.path}${Platform.pathSeparator}$name');
        f.renameSync(
          target.existsSync()
              ? '${target.path}.${DateTime.now().millisecondsSinceEpoch}'
              : target.path,
        );
      } catch (_) {}
    }
  }

  Future<void> _scan() async {
    if (_busy || !mounted) return;
    _busy = true;
    try {
      final music = _take(
        'Music',
        (p) => kSupportedAudioExtensions.contains(_ext(p)),
      );
      if (music.isNotEmpty) {
        await ref
            .read(musicLibraryProvider.notifier)
            .importFiles(
              [for (final f in music) f.path],
              label: 'Importing music from the phone',
            );
        _done(music);
      }
      final documents = _take(
        'Documents',
        (p) => kSupportedDocumentExtensions.contains(_ext(p)),
      );
      if (documents.isNotEmpty) {
        await ref
            .read(vaultProvider.notifier)
            .importFiles([for (final f in documents) f.path]);
        _done(documents);
      }
      if (mounted) ref.invalidate(downloadsWallpapersProvider);
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
