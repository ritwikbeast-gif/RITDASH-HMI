import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart' show ServicesBinding;
import 'package:just_audio/just_audio.dart';

import '../services/prefs_service.dart';

/// RITDASH UI click feedback. Purely local: one bundled WAV asset, no
/// vibration, no network, no analytics payload. The Sound settings switch
/// writes the same persisted `sound` JSON that the rest of Settings uses.
class RitButtonSound {
  RitButtonSound._();

  static final RitButtonSound instance = RitButtonSound._();

  // Players are only created on the first audible tap, inside [play]'s
  // try/catch: a headless/test caller or a tap before the binding is ready
  // must never crash the control it is attached to.
  final List<AudioPlayer> _players = [];
  int _next = 0;
  int _lastAt = 0;

  static bool get enabled {
    try {
      final raw = PrefsService.getString(PrefsKeys.sound, '');
      if (raw.isEmpty) return true;
      final map = jsonDecode(raw);
      if (map is! Map) return true;
      final value = map['buttonSounds'];
      return value is! bool || value;
    } catch (_) {
      return true;
    }
  }

  static bool get _bindingReady {
    try {
      ServicesBinding.instance;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> play() async {
    if (!enabled || !_bindingReady) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastAt < 25) return;
    _lastAt = now;
    try {
      if (_players.isEmpty) {
        for (var i = 0; i < 3; i++) {
          _players.add(AudioPlayer());
        }
      }
      final player = _players[_next % _players.length];
      _next++;
      await player.setAsset('assets/sounds/rit_tap.wav');
      await player.play();
    } catch (_) {
      // Sound feedback is optional: never block a control or crash the HMI.
    }
  }
}

Future<void> ritTap() => RitButtonSound.instance.play();
