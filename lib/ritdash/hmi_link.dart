import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/mock_provider.dart';
import '../services/analytics_logger.dart';
import '../services/prefs_service.dart';
import '../constants.dart';
import 'local_files.dart' show ritPlayerProvider, vaultProvider;
import '../state/wallpaper_state.dart';

/// The RITDASH phone link: a small HTTP server on the scooter's Wi-Fi so the
/// RITDASH companion app can read the scooter's state and ask it to lock,
/// unlock or open the boot. Off until the rider turns it on in Settings, and
/// meant only for the rider's own network.
final hmiLinkProvider = NotifierProvider<HmiLink, HmiLinkState>(HmiLink.new);

/// The whole HMI under a repaint boundary, so the phone link can send a
/// still of the screen (`/screen`).
final hmiScreenKey = GlobalKey();

/// The screen as PNG bytes, or null before the first frame.
Future<Uint8List?> captureHmiScreen() async {
  final boundary =
      hmiScreenKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
  if (boundary == null) return null;
  final image = await boundary.toImage(pixelRatio: 1);
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}

class HmiLinkState {
  const HmiLinkState({
    this.running = false,
    this.address = '',
    this.port = HmiLink.port,
    this.requests = 0,
  });

  final bool running;
  final String address;
  final int port;
  final int requests;

  String get url => running ? 'http://$address:$port' : '';

  HmiLinkState copyWith({
    bool? running,
    String? address,
    int? port,
    int? requests,
  }) => HmiLinkState(
    running: running ?? this.running,
    address: address ?? this.address,
    port: port ?? this.port,
    requests: requests ?? this.requests,
  );
}

class HmiLink extends Notifier<HmiLinkState> {
  static const port = 8765;
  static const enabledKey = 'ritdash.hmi.link';

  HttpServer? _server;

  @override
  HmiLinkState build() {
    ref.onDispose(() {
      _server?.close(force: true);
      _server = null;
    });
    return const HmiLinkState();
  }

  /// Starts listening on every interface of the scooter's Wi-Fi.
  Future<bool> start() async {
    if (_server != null) return true;
    try {
      final server = await HttpServer.bind(
        InternetAddress.anyIPv4,
        port,
        shared: true,
      );
      _server = server;
      server.listen(_handle);
      await PrefsService.setBool(enabledKey, true);
      final address = await _address();
      state = state.copyWith(running: true, address: address);
      logEvent('link', 'start', {'port': port});
      return true;
    } catch (e) {
      logEvent('link', 'start_failed', {'error': '$e'});
      return false;
    }
  }

  Future<void> stop() async {
    final server = _server;
    _server = null;
    await server?.close(force: true);
    await PrefsService.setBool(enabledKey, false);
    state = const HmiLinkState();
    logEvent('link', 'stop', const {});
  }

  Future<String> _address() async {
    try {
      for (final list in await NetworkInterface.list(
        type: InternetAddressType.IPv4,
      )) {
        for (final a in list.addresses) {
          if (!a.isLoopback) return a.address;
        }
      }
    } catch (_) {}
    return '127.0.0.1';
  }

  void _reply(HttpRequest req, Object json, {int status = 200}) {
    final res = req.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..headers.set('Access-Control-Allow-Origin', '*')
      ..headers.set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS')
      ..headers.set('Access-Control-Allow-Headers', 'Content-Type');
    res.write(jsonEncode(json));
    res.close();
  }

  Future<Uint8List> _body(HttpRequest req) async {
    final out = BytesBuilder(copy: false);
    await for (final chunk in req) {
      out.add(chunk);
    }
    return out.takeBytes();
  }

  Future<void> _handle(HttpRequest req) async {
    state = state.copyWith(requests: state.requests + 1);
    if (req.method == 'OPTIONS') {
      _reply(req, const {'ok': true});
      return;
    }
    final path = req.uri.path.replaceAll(RegExp(r'/+$'), '');
    final v = ref.read(vehicleProvider);
    final n = ref.read(vehicleProvider.notifier);
    final player = ref.read(ritPlayerProvider.notifier);
    switch (path) {
      case '/ping':
        _reply(req, {'app': appName, 'version': appVersion, 'ok': true});
      case '/status':
        _reply(req, {
          'connected': v.hhmisConnected,
          'locked': v.locked,
          'soc': v.batterySoc,
          'speed': v.speed,
          'charging': v.isCharging,
          'trunkOpen': v.trunkOpen,
          'parked': v.provenStopped,
        });
      case '/lock':
        n.lockScooter();
        _reply(req, {'ok': true, 'sent': 'lock'});
      case '/unlock':
        n.retryUnlock();
        _reply(req, {'ok': true, 'sent': 'unlock'});
      case '/boot':
        n.openTrunk();
        _reply(req, {'ok': true, 'sent': 'boot'});
      case '/screen':
        final png = await captureHmiScreen();
        if (png == null) {
          _reply(req, {'ok': false, 'error': 'no frame'}, status: 503);
          return;
        }
        final res = req.response
          ..statusCode = 200
          ..headers.contentType = ContentType('image', 'png')
          ..headers.set('Access-Control-Allow-Origin', '*')
          ..add(png);
        await res.close();
      case '/media/toggle':
        await player.toggle();
        _reply(req, {'ok': true});
      case '/media/next':
        await player.next();
        _reply(req, {'ok': true});
      case '/media/prev':
        await player.previous();
        _reply(req, {'ok': true});
      case '/media/volup' || '/media/voldown':
        final now = ref.read(ritPlayerProvider).volume;
        final step = path == '/media/volup' ? 0.05 : -0.05;
        await player.setVolume((now + step).clamp(0.0, 1.0));
        _reply(req, {'ok': true, 'volume': (now + step).clamp(0.0, 1.0)});
      case '/wallpaper':
        final bytes = await _body(req);
        if (bytes.isEmpty) {
          _reply(req, {'ok': false, 'error': 'empty'}, status: 400);
          return;
        }
        final dir = Directory.systemTemp.createTempSync('ritdash_wall');
        final file = File('${dir.path}/wallpaper.png')
          ..writeAsBytesSync(bytes);
        final ok = await ref
            .read(customWallpaperProvider.notifier)
            .set(file.path);
        try {
          dir.deleteSync(recursive: true);
        } catch (_) {}
        _reply(req, {'ok': ok}, status: ok ? 200 : 409);
      case '/vault':
        final bytes = await _body(req);
        final name =
            req.uri.queryParameters['name'] ?? 'document-${DateTime.now().millisecondsSinceEpoch}';
        if (bytes.isEmpty) {
          _reply(req, {'ok': false, 'error': 'empty'}, status: 400);
          return;
        }
        final dir = Directory.systemTemp.createTempSync('ritdash_vault');
        final file = File('${dir.path}/$name')..writeAsBytesSync(bytes);
        await ref.read(vaultProvider.notifier).importFiles([file.path]);
        try {
          dir.deleteSync(recursive: true);
        } catch (_) {}
        _reply(req, {'ok': true, 'name': name});
      default:
        _reply(req, {'ok': false, 'error': 'unknown path'}, status: 404);
    }
  }
}
