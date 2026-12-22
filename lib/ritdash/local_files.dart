import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import '../services/prefs_service.dart';
import 'internal_apps.dart';

/// RITDASH local media allocation. This is a library cap, not a claim about
/// the scooter's free disk space: the host OS still owns the device.
const int kMusicQuotaBytes = 800 * 1024 * 1024;

const Set<String> kSupportedAudioExtensions = {
  '.mp3',
  '.wav',
  '.aac',
  '.m4a',
  '.flac',
};

const Set<String> kSupportedDocumentExtensions = {
  '.pdf',
  '.png',
  '.jpg',
  '.jpeg',
  '.gif',
  '.txt',
  '.doc',
  '.docx',
  '.xls',
  '.xlsx',
  '.csv',
};

Future<Directory> _subDir(String name) async {
  Directory base;
  try {
    base = await getApplicationDocumentsDirectory();
  } catch (_) {
    base = Directory.systemTemp;
  }
  final dir = Directory(
    '${base.path}${Platform.pathSeparator}ritdash${Platform.pathSeparator}$name',
  );
  await dir.create(recursive: true);
  return dir;
}

final ritMusicDirProvider = FutureProvider<Directory>(
  (ref) => _subDir('music'),
);
final ritVaultDirProvider = FutureProvider<Directory>(
  (ref) => _subDir('vault'),
);
final ritInboxDirProvider = FutureProvider<Directory>(
  (ref) => _subDir('inbox'),
);

String _sha256(String path) {
  final bytes = File(path).readAsBytesSync();
  return sha256.convert(bytes).toString();
}

String _displayName(String path, String fallback) {
  final name = Uri.parse(path).pathSegments.isEmpty
      ? fallback
      : Uri.parse(path).pathSegments.last;
  if (name.isEmpty) return fallback;
  return name.length > 72 ? '${name.substring(0, 69)}…' : name;
}

String _titleFromName(String name) {
  var title = name.replaceFirst(RegExp(r'\.[^.]+$'), '').replaceAll('_', ' ');
  final dash = title.indexOf(' - ');
  if (dash > 0) title = title.substring(dash + 3).trim();
  return title.isEmpty ? 'Untitled track' : title;
}

String _artistFromName(String name) {
  final dash = name.indexOf(' - ');
  if (dash > 0) return name.substring(0, dash).trim();
  return 'Unknown artist';
}

String _safeName(String name) =>
    name.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_');

Future<String> _uniquePath(Directory dir, String name) async {
  var target = File('${dir.path}${Platform.pathSeparator}${_safeName(name)}');
  if (!target.existsSync()) return target.path;
  final dot = name.lastIndexOf('.');
  final stem = dot > 0 ? name.substring(0, dot) : name;
  final ext = dot > 0 ? name.substring(dot) : '';
  for (var i = 1; i < 1000; i++) {
    target = File(
      '${dir.path}${Platform.pathSeparator}${_safeName("$stem ($i)$ext")}',
    );
    if (!target.existsSync()) return target.path;
  }
  return target.path;
}

class AudioTrack {
  const AudioTrack({
    required this.id,
    required this.path,
    required this.title,
    required this.artist,
    required this.size,
    required this.addedAt,
  });

  final String id;
  final String path;
  final String title;
  final String artist;
  final int size;
  final int addedAt;

  Map<String, Object?> toJson() => {
    'id': id,
    'path': path,
    'title': title,
    'artist': artist,
    'size': size,
    'addedAt': addedAt,
  };

  factory AudioTrack.fromJson(Map<String, Object?> j) => AudioTrack(
    id: '${j['id'] ?? ''}',
    path: '${j['path'] ?? ''}',
    title: '${j['title'] ?? 'Untitled track'}',
    artist: '${j['artist'] ?? 'Unknown artist'}',
    size: j['size'] is int
        ? j['size']! as int
        : int.tryParse('${j['size']}') ?? 0,
    addedAt: j['addedAt'] is int ? j['addedAt']! as int : 0,
  );

  String get extension {
    final i = path.lastIndexOf('.');
    return i < 0 ? '' : path.substring(i).toLowerCase();
  }
}

class MediaPlaylist {
  const MediaPlaylist({
    required this.id,
    required this.name,
    required this.trackIds,
  });

  final String id;
  final String name;
  final List<String> trackIds;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'trackIds': trackIds,
  };

  factory MediaPlaylist.fromJson(Map<String, Object?> j) => MediaPlaylist(
    id: '${j['id'] ?? ''}',
    name: '${j['name'] ?? 'Playlist'}',
    trackIds: (j['trackIds'] as List? ?? const []).map((e) => '$e').toList(),
  );
}

class TransferProgress {
  const TransferProgress({
    this.active = false,
    this.label = '',
    this.transferred = 0,
    this.total = 0,
    this.filesDone = 0,
    this.filesTotal = 0,
    this.speedBytesPerSecond = 0,
    this.etaSeconds = 0,
    this.cancelled = false,
    this.message = '',
  });

  final bool active;
  final String label;
  final int transferred;
  final int total;
  final int filesDone;
  final int filesTotal;
  final double speedBytesPerSecond;
  final int etaSeconds;
  final bool cancelled;
  final String message;

  double get fraction => total <= 0 ? 0 : (transferred / total).clamp(0.0, 1.0);

  TransferProgress copyWith({
    bool? active,
    String? label,
    int? transferred,
    int? total,
    int? filesDone,
    int? filesTotal,
    double? speedBytesPerSecond,
    int? etaSeconds,
    bool? cancelled,
    String? message,
  }) => TransferProgress(
    active: active ?? this.active,
    label: label ?? this.label,
    transferred: transferred ?? this.transferred,
    total: total ?? this.total,
    filesDone: filesDone ?? this.filesDone,
    filesTotal: filesTotal ?? this.filesTotal,
    speedBytesPerSecond: speedBytesPerSecond ?? this.speedBytesPerSecond,
    etaSeconds: etaSeconds ?? this.etaSeconds,
    cancelled: cancelled ?? this.cancelled,
    message: message ?? this.message,
  );
}

class MusicLibraryState {
  const MusicLibraryState({
    this.tracks = const [],
    this.playlists = const [],
    this.recentIds = const [],
    this.progress = const TransferProgress(),
    this.error = '',
    this.notice = '',
  });

  final List<AudioTrack> tracks;
  final List<MediaPlaylist> playlists;
  final List<String> recentIds;
  final TransferProgress progress;
  final String error;
  final String notice;

  int get usedBytes => tracks.fold<int>(0, (sum, t) => sum + t.size);
  int get remainingBytes => kMusicQuotaBytes - usedBytes;

  MusicLibraryState copyWith({
    List<AudioTrack>? tracks,
    List<MediaPlaylist>? playlists,
    List<String>? recentIds,
    TransferProgress? progress,
    String? error,
    String? notice,
  }) => MusicLibraryState(
    tracks: tracks ?? this.tracks,
    playlists: playlists ?? this.playlists,
    recentIds: recentIds ?? this.recentIds,
    progress: progress ?? this.progress,
    error: error ?? this.error,
    notice: notice ?? this.notice,
  );
}

final musicLibraryProvider =
    NotifierProvider<MusicLibraryNotifier, MusicLibraryState>(
      MusicLibraryNotifier.new,
    );

class MusicLibraryNotifier extends Notifier<MusicLibraryState> {
  static const _key = 'ritdash.music.library.v1';
  static const _playlistsKey = 'ritdash.music.playlists.v1';
  static const _recentKey = 'ritdash.music.recent.v1';
  bool _cancel = false;

  @override
  MusicLibraryState build() => MusicLibraryState(
    tracks: _readTracks(),
    playlists: _readPlaylists(),
    recentIds: PrefsService.getString(
      _recentKey,
      '',
    ).split(',').where((e) => e.isNotEmpty).toList(),
  );

  static List<AudioTrack> _readTracks() {
    final raw = PrefsService.getString(_key, '');
    if (raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw) as List;
      return decoded
          .whereType<Map>()
          .map((e) => AudioTrack.fromJson(Map<String, Object?>.from(e)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static List<MediaPlaylist> _readPlaylists() {
    final raw = PrefsService.getString(_playlistsKey, '');
    if (raw.isEmpty)
      return const [
        MediaPlaylist(id: 'favourites', name: 'Favourites', trackIds: []),
      ];
    try {
      final decoded = jsonDecode(raw) as List;
      final list = decoded
          .whereType<Map>()
          .map((e) => MediaPlaylist.fromJson(Map<String, Object?>.from(e)))
          .toList();
      if (list.isEmpty)
        return const [
          MediaPlaylist(id: 'favourites', name: 'Favourites', trackIds: []),
        ];
      return list;
    } catch (_) {
      return const [
        MediaPlaylist(id: 'favourites', name: 'Favourites', trackIds: []),
      ];
    }
  }

  void _saveTracks() => PrefsService.setString(
    _key,
    jsonEncode(state.tracks.map((t) => t.toJson()).toList()),
  );
  void _savePlaylists() => PrefsService.setString(
    _playlistsKey,
    jsonEncode(state.playlists.map((p) => p.toJson()).toList()),
  );
  void _saveRecent() =>
      PrefsService.setString(_recentKey, state.recentIds.take(30).join(','));

  /// Drops metadata for files removed outside the app.
  Future<void> refresh() async {
    final dir = await ref.read(ritMusicDirProvider.future);
    final live = state.tracks.where((t) => File(t.path).existsSync()).toList();
    for (final f in dir.listSync(followLinks: false)) {
      if (f is File &&
          kSupportedAudioExtensions.contains(_extension(f.path)) &&
          !live.any((t) => t.path == f.path)) {
        try {
          live.add(
            AudioTrack(
              id: _sha256(f.path),
              path: f.path,
              title: _titleFromName(_displayName(f.path, 'Track')),
              artist: _artistFromName(_displayName(f.path, 'Track')),
              size: f.lengthSync(),
              addedAt: f.statSync().modified.millisecondsSinceEpoch,
            ),
          );
        } catch (_) {}
      }
    }
    state = state.copyWith(tracks: live, error: '');
    _saveTracks();
  }

  static String _extension(String path) {
    final i = path.lastIndexOf('.');
    return i < 0 ? '' : path.substring(i).toLowerCase();
  }

  void cancelTransfer() {
    _cancel = true;
    state = state.copyWith(
      progress: state.progress.copyWith(message: 'Cancelling…'),
    );
  }

  Future<void> importFiles(
    Iterable<String> paths, {
    String label = 'Adding music',
  }) async {
    final dir = await ref.read(ritMusicDirProvider.future);
    final candidates = paths.toList();
    if (candidates.isEmpty) return;
    _cancel = false;
    final sizes = <String, int>{};
    for (final path in candidates) {
      try {
        sizes[path] = File(path).lengthSync();
      } catch (_) {}
    }
    final total = sizes.values.fold<int>(0, (a, b) => a + b);
    final room = state.remainingBytes;
    if (total > room) {
      state = state.copyWith(
        error:
            'Not enough music storage. ${_mb(total)} MB requested, ${_mb(room)} MB available.',
        notice: '',
      );
      return;
    }
    final started = DateTime.now().millisecondsSinceEpoch;
    var doneBytes = 0;
    var doneFiles = 0;
    final added = <AudioTrack>[];
    final errors = <String>[];
    state = state.copyWith(
      error: '',
      notice: '',
      progress: TransferProgress(
        active: true,
        label: label,
        total: total,
        filesTotal: candidates.length,
      ),
    );
    for (final path in candidates) {
      if (_cancel) break;
      final name = _displayName(path, 'track');
      final ext = _extension(name);
      if (!kSupportedAudioExtensions.contains(ext)) {
        errors.add('$name: unsupported format');
        doneBytes += sizes[path] ?? 0;
        doneFiles++;
        _progress(
          started,
          doneBytes,
          total,
          doneFiles,
          candidates.length,
          label,
        );
        continue;
      }
      try {
        final source = File(path);
        if (!source.existsSync()) throw const FileSystemException('missing');
        final hash = _sha256(path);
        if (state.tracks.any((t) => t.id == hash) ||
            added.any((t) => t.id == hash)) {
          errors.add('$name: duplicate (already in library)');
          doneBytes += sizes[path] ?? 0;
          doneFiles++;
          _progress(
            started,
            doneBytes,
            total,
            doneFiles,
            candidates.length,
            label,
          );
          continue;
        }
        final target = await _uniquePath(dir, name);
        final temp = File('$target.part');
        await source.copy(temp.path);
        // A partial file is never indexed: verify the copy before the rename.
        if (_sha256(temp.path) != hash) {
          await temp.delete();
          throw const FileSystemException('verification failed');
        }
        await temp.rename(target);
        added.add(
          AudioTrack(
            id: hash,
            path: target,
            title: _titleFromName(name),
            artist: _artistFromName(name),
            size: File(target).lengthSync(),
            addedAt: DateTime.now().millisecondsSinceEpoch,
          ),
        );
      } catch (e) {
        errors.add(
          '$name: ${e is FileSystemException ? e.message : e.toString()}',
        );
      }
      doneBytes += sizes[path] ?? 0;
      doneFiles++;
      _progress(started, doneBytes, total, doneFiles, candidates.length, label);
    }
    if (added.isNotEmpty) {
      final tracks = [...state.tracks, ...added];
      state = state.copyWith(tracks: tracks);
      _saveTracks();
    }
    final cancelled = _cancel;
    _cancel = false;
    final message = cancelled
        ? 'Transfer cancelled. Verified songs were kept.'
        : errors.isEmpty
        ? '${added.length} song${added.length == 1 ? '' : 's'} added.'
        : '${added.length} added, ${errors.length} skipped. ${errors.take(2).join(' · ')}';
    state = state.copyWith(
      error: errors.isEmpty ? '' : errors.take(3).join('\n'),
      notice: message,
      progress: state.progress.copyWith(
        active: false,
        cancelled: cancelled,
        message: message,
        transferred: doneBytes,
        filesDone: doneFiles,
      ),
    );
  }

  void _progress(
    int started,
    int done,
    int total,
    int filesDone,
    int filesTotal,
    String label,
  ) {
    final elapsed = (DateTime.now().millisecondsSinceEpoch - started) / 1000.0;
    final speed = elapsed <= 0 ? 0.0 : done / elapsed;
    state = state.copyWith(
      progress: TransferProgress(
        active: true,
        label: label,
        transferred: done,
        total: total,
        filesDone: filesDone,
        filesTotal: filesTotal,
        speedBytesPerSecond: speed,
        etaSeconds: speed <= 0 ? 0 : ((total - done) / speed).round(),
      ),
    );
  }

  static String _mb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

  Future<void> deleteTracks(Iterable<String> ids) async {
    final remove = ids.toSet();
    for (final t in state.tracks.where((t) => remove.contains(t.id))) {
      try {
        final f = File(t.path);
        if (f.existsSync()) await f.delete();
      } catch (_) {}
    }
    final tracks = state.tracks.where((t) => !remove.contains(t.id)).toList();
    final playlists = state.playlists
        .map(
          (p) => MediaPlaylist(
            id: p.id,
            name: p.name,
            trackIds: p.trackIds.where((id) => !remove.contains(id)).toList(),
          ),
        )
        .toList();
    state = state.copyWith(
      tracks: tracks,
      playlists: playlists,
      recentIds: state.recentIds.where((id) => !remove.contains(id)).toList(),
      notice: '${remove.length} song${remove.length == 1 ? '' : 's'} deleted.',
      error: '',
    );
    _saveTracks();
    _savePlaylists();
    _saveRecent();
  }

  void renameTrack(String id, String title, String artist) {
    final tracks = state.tracks
        .map(
          (t) => t.id == id
              ? AudioTrack(
                  id: t.id,
                  path: t.path,
                  title: title.trim().isEmpty ? t.title : title.trim(),
                  artist: artist.trim().isEmpty ? t.artist : artist.trim(),
                  size: t.size,
                  addedAt: t.addedAt,
                )
              : t,
        )
        .toList();
    state = state.copyWith(tracks: tracks, notice: 'Song details updated.');
    _saveTracks();
  }

  void notePlayed(String id) {
    final recent = [
      id,
      ...state.recentIds.where((e) => e != id),
    ].take(30).toList();
    state = state.copyWith(recentIds: recent);
    _saveRecent();
  }

  void clearNotice() => state = state.copyWith(notice: '', error: '');

  void createPlaylist(String name) {
    final n = name.trim();
    if (n.isEmpty) return;
    final id = 'pl-${DateTime.now().microsecondsSinceEpoch}';
    state = state.copyWith(
      playlists: [
        ...state.playlists,
        MediaPlaylist(id: id, name: n, trackIds: const []),
      ],
      notice: 'Playlist "$n" created.',
    );
    _savePlaylists();
  }

  void togglePlaylistTrack(String playlistId, String trackId) {
    final playlists = state.playlists.map((p) {
      if (p.id != playlistId) return p;
      final ids = p.trackIds.contains(trackId)
          ? p.trackIds.where((e) => e != trackId).toList()
          : [...p.trackIds, trackId];
      return MediaPlaylist(id: p.id, name: p.name, trackIds: ids);
    }).toList();
    state = state.copyWith(playlists: playlists);
    _savePlaylists();
  }

  void deletePlaylist(String id) {
    state = state.copyWith(
      playlists: state.playlists.where((p) => p.id != id).toList(),
      notice: 'Playlist deleted.',
    );
    _savePlaylists();
  }
}

class VaultDocument {
  const VaultDocument({
    required this.id,
    required this.path,
    required this.name,
    required this.size,
    required this.addedAt,
  });

  final String id;
  final String path;
  final String name;
  final int size;
  final int addedAt;

  String get extension {
    final i = name.lastIndexOf('.');
    return i < 0 ? '' : name.substring(i).toLowerCase();
  }

  bool get isImage => ['.png', '.jpg', '.jpeg', '.gif'].contains(extension);

  Map<String, Object?> toJson() => {
    'id': id,
    'path': path,
    'name': name,
    'size': size,
    'addedAt': addedAt,
  };

  factory VaultDocument.fromJson(Map<String, Object?> j) => VaultDocument(
    id: '${j['id'] ?? ''}',
    path: '${j['path'] ?? ''}',
    name: '${j['name'] ?? 'Document'}',
    size: j['size'] is int ? j['size']! as int : 0,
    addedAt: j['addedAt'] is int ? j['addedAt']! as int : 0,
  );
}

class VaultState {
  const VaultState({
    this.documents = const [],
    this.error = '',
    this.notice = '',
  });
  final List<VaultDocument> documents;
  final String error;
  final String notice;
  VaultState copyWith({
    List<VaultDocument>? documents,
    String? error,
    String? notice,
  }) => VaultState(
    documents: documents ?? this.documents,
    error: error ?? this.error,
    notice: notice ?? this.notice,
  );
  int get usedBytes => documents.fold<int>(0, (s, d) => s + d.size);
}

final vaultProvider = NotifierProvider<VaultNotifier, VaultState>(
  VaultNotifier.new,
);

class VaultNotifier extends Notifier<VaultState> {
  static const _key = 'ritdash.vault.documents.v1';

  @override
  VaultState build() {
    final raw = PrefsService.getString(_key, '');
    if (raw.isEmpty) return const VaultState();
    try {
      final decoded = jsonDecode(raw) as List;
      return VaultState(
        documents: decoded
            .whereType<Map>()
            .map((e) => VaultDocument.fromJson(Map<String, Object?>.from(e)))
            .toList(),
      );
    } catch (_) {
      return const VaultState();
    }
  }

  void _save() => PrefsService.setString(
    _key,
    jsonEncode(state.documents.map((d) => d.toJson()).toList()),
  );

  Future<void> refresh() async {
    final dir = await ref.read(ritVaultDirProvider.future);
    final docs = state.documents
        .where((d) => File(d.path).existsSync())
        .toList();
    for (final f in dir.listSync(followLinks: false)) {
      if (f is! File) continue;
      final name = _displayName(f.path, 'Document');
      if (!kSupportedDocumentExtensions.contains(_extension(name))) continue;
      if (docs.any((d) => d.path == f.path)) continue;
      docs.add(
        VaultDocument(
          id: _sha256(f.path),
          path: f.path,
          name: name,
          size: f.lengthSync(),
          addedAt: f.statSync().modified.millisecondsSinceEpoch,
        ),
      );
    }
    state = state.copyWith(documents: docs);
    _save();
  }

  static String _extension(String name) {
    final i = name.lastIndexOf('.');
    return i < 0 ? '' : name.substring(i).toLowerCase();
  }

  Future<void> importFiles(Iterable<String> paths) async {
    final dir = await ref.read(ritVaultDirProvider.future);
    final added = <VaultDocument>[];
    final errors = <String>[];
    for (final path in paths) {
      final name = _displayName(path, 'Document');
      if (!kSupportedDocumentExtensions.contains(_extension(name))) {
        errors.add('$name: unsupported document type');
        continue;
      }
      try {
        final hash = _sha256(path);
        if (state.documents.any((d) => d.id == hash) ||
            added.any((d) => d.id == hash)) {
          errors.add('$name: duplicate');
          continue;
        }
        final target = await _uniquePath(dir, name);
        final temp = File('$target.part');
        await File(path).copy(temp.path);
        if (_sha256(temp.path) != hash) {
          await temp.delete();
          throw const FileSystemException('verification failed');
        }
        await temp.rename(target);
        added.add(
          VaultDocument(
            id: hash,
            path: target,
            name: name,
            size: File(target).lengthSync(),
            addedAt: DateTime.now().millisecondsSinceEpoch,
          ),
        );
      } catch (e) {
        errors.add('$name: could not be stored safely');
      }
    }
    if (added.isNotEmpty)
      state = state.copyWith(documents: [...state.documents, ...added]);
    state = state.copyWith(
      notice: '${added.length} document${added.length == 1 ? '' : 's'} added.',
      error: errors.join('\n'),
    );
    _save();
  }

  Future<void> deleteDocuments(Iterable<String> ids) async {
    final remove = ids.toSet();
    for (final d in state.documents.where((d) => remove.contains(d.id))) {
      try {
        final f = File(d.path);
        if (f.existsSync()) await f.delete();
      } catch (_) {}
    }
    state = state.copyWith(
      documents: state.documents.where((d) => !remove.contains(d.id)).toList(),
      notice:
          '${remove.length} document${remove.length == 1 ? '' : 's'} deleted.',
      error: '',
    );
    _save();
  }

  void renameDocument(String id, String name) {
    final n = name.trim();
    if (n.isEmpty) return;
    state = state.copyWith(
      documents: state.documents
          .map(
            (d) => d.id == id
                ? VaultDocument(
                    id: d.id,
                    path: d.path,
                    name: n,
                    size: d.size,
                    addedAt: d.addedAt,
                  )
                : d,
          )
          .toList(),
      notice: 'Document renamed.',
    );
    _save();
  }

  void clearNotice() => state = state.copyWith(notice: '', error: '');
}

/// HMI side of the future phone-to-HMI transfer interface. Nothing in this
/// file opens a network socket or contacts the internet. A future RITDASH
/// Companion may place files in the supported local inbox folder using an
/// existing local connection; the HMI verifies and imports them here.
final companionInboxProvider = Provider<Future<List<String>> Function()>((ref) {
  return () async {
    final dir = await ref.read(ritInboxDirProvider.future);
    return dir
        .listSync(followLinks: false)
        .whereType<File>()
        .map((f) => f.path)
        .where(
          (p) =>
              kSupportedAudioExtensions.contains(_extension(p)) ||
              kSupportedDocumentExtensions.contains(_extension(p)),
        )
        .toList()
      ..sort();
  };
});

String _extension(String path) {
  final i = path.lastIndexOf('.');
  return i < 0 ? '' : path.substring(i).toLowerCase();
}

class RitPlayerState {
  const RitPlayerState({
    this.currentId = '',
    this.playing = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.shuffle = false,
    this.repeat = 0,
    this.volume = 1.0,
    this.error = '',
    this.queueIds = const [],
    this.queueIndex = -1,
  });

  final String currentId;
  final bool playing;
  final Duration position;
  final Duration duration;
  final bool shuffle;
  final int repeat;
  final double volume;
  final String error;
  final List<String> queueIds;
  final int queueIndex;

  RitPlayerState copyWith({
    String? currentId,
    bool? playing,
    Duration? position,
    Duration? duration,
    bool? shuffle,
    int? repeat,
    double? volume,
    String? error,
    List<String>? queueIds,
    int? queueIndex,
  }) => RitPlayerState(
    currentId: currentId ?? this.currentId,
    playing: playing ?? this.playing,
    position: position ?? this.position,
    duration: duration ?? this.duration,
    shuffle: shuffle ?? this.shuffle,
    repeat: repeat ?? this.repeat,
    volume: volume ?? this.volume,
    error: error ?? this.error,
    queueIds: queueIds ?? this.queueIds,
    queueIndex: queueIndex ?? this.queueIndex,
  );
}

final ritPlayerProvider = NotifierProvider<RitPlayerNotifier, RitPlayerState>(
  RitPlayerNotifier.new,
);

class RitPlayerNotifier extends Notifier<RitPlayerState> {
  late final AudioPlayer _player;
  final List<StreamSubscription<dynamic>> _subs = [];
  List<AudioTrack> _queue = [];

  /// Keeps the lightweight vehicle-routing flag in step with playback
  /// without forcing vehicles to construct the audio engine.
  void _apply(RitPlayerState next) {
    state = next;
    try {
      ref.read(ritPlayerAudioActiveProvider.notifier).set(next.playing);
    } catch (_) {}
  }

  @override
  RitPlayerState build() {
    _player = AudioPlayer();
    _subs.add(
      _player.positionStream.listen(
        (p) => _apply(state.copyWith(position: p)),
      ),
    );
    _subs.add(
      _player.durationStream.listen(
        (d) => _apply(state.copyWith(duration: d ?? Duration.zero)),
      ),
    );
    _subs.add(
      _player.playerStateStream.listen(
        (s) => _apply(state.copyWith(playing: s.playing)),
      ),
    );
    _subs.add(
      _player.errorStream.listen(
        (e) => _apply(state.copyWith(error: e.message, playing: false)),
      ),
    );
    ref.onDispose(() {
      for (final s in _subs) {
        s.cancel();
      }
      unawaited(_player.dispose());
    });
    return const RitPlayerState();
  }

  List<AudioTrack> get queue => List.unmodifiable(_queue);

  Future<void> playQueue(List<AudioTrack> tracks, int index) async {
    if (index < 0 || index >= tracks.length) return;
    _queue = List.of(tracks);
    state = state.copyWith(
      queueIds: tracks.map((t) => t.id).toList(),
      queueIndex: index,
      error: '',
    );
    await _load(index);
  }

  Future<void> playTrack(AudioTrack track) => playQueue([track], 0);

  Future<void> _load(int index) async {
    if (index < 0 || index >= _queue.length) return;
    final track = _queue[index];
    if (!File(track.path).existsSync()) {
      _apply(
        state.copyWith(
          error: '${track.title} is no longer on this device.',
          playing: false,
        ),
      );
      return;
    }
    try {
      await _player.setFilePath(track.path);
      await _player.setLoopMode(
        state.repeat == 2 ? LoopMode.one : LoopMode.off,
      );
      await _player.play();
      _apply(
        state.copyWith(
          currentId: track.id,
          queueIndex: index,
          position: Duration.zero,
          duration: _player.duration ?? Duration.zero,
          playing: true,
          error: '',
        ),
      );
      ref.read(musicLibraryProvider.notifier).notePlayed(track.id);
    } catch (e) {
      _apply(
        state.copyWith(
          error:
              'Cannot play ${track.title}. The file may be unsupported or corrupted.',
          playing: false,
        ),
      );
    }
  }

  Future<void> toggle() async {
    if (_queue.isEmpty) {
      final tracks = ref.read(musicLibraryProvider).tracks;
      if (tracks.isEmpty) return;
      await playQueue(tracks, 0);
      return;
    }
    try {
      if (_player.playing) {
        await _player.pause();
      } else {
        await _player.play();
      }
    } catch (_) {
      _apply(state.copyWith(error: 'Playback could not continue.'));
    }
  }

  Future<void> next() async {
    if (_queue.isEmpty) return;
    var index = state.queueIndex + 1;
    if (index >= _queue.length) {
      if (state.repeat == 1) {
        index = 0;
      } else {
        await _player.stop();
        _apply(state.copyWith(playing: false, position: Duration.zero));
        return;
      }
    }
    await _load(index);
  }

  Future<void> previous() async {
    if (_queue.isEmpty) return;
    if (_player.position.inSeconds > 3) {
      await _player.seek(Duration.zero);
      return;
    }
    var index = state.queueIndex - 1;
    if (index < 0) index = state.repeat == 1 ? _queue.length - 1 : 0;
    await _load(index);
  }

  Future<void> seek(Duration position) async {
    try {
      await _player.seek(position);
    } catch (_) {}
  }

  Future<void> setShuffle(bool on) async {
    await _player.setShuffleModeEnabled(on);
    state = state.copyWith(shuffle: on);
  }

  Future<void> cycleRepeat() async {
    final next = (state.repeat + 1) % 3;
    await _player.setLoopMode(next == 2 ? LoopMode.one : LoopMode.off);
    state = state.copyWith(repeat: next);
  }

  Future<void> setVolume(double v) async {
    final value = v.clamp(0.0, 1.0);
    if ((state.volume - value).abs() < 0.005) return;
    try {
      await _player.setVolume(value);
    } catch (_) {}
    state = state.copyWith(volume: value);
  }

  Future<void> stop() async {
    await _player.stop();
    _apply(state.copyWith(playing: false, position: Duration.zero));
  }
}

String formatDuration(Duration d) {
  final s = d.inSeconds;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

String formatBytes(int bytes) {
  if (bytes >= 1024 * 1024)
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  if (bytes >= 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '$bytes B';
}
