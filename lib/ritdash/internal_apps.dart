import 'package:flutter_riverpod/flutter_riverpod.dart';

/// RITDASH apps that live inside the HMI process. They are not Android
/// packages and must never be handed to `platform.launchApp`: the existing
/// OpenDash catalogue/overlay/access rules for external apps stay untouched.
enum RitInternalApp { ritPlayer, documentVault }

final ritInternalAppProvider =
    NotifierProvider<RitInternalAppNotifier, RitInternalApp?>(
      RitInternalAppNotifier.new,
    );

class RitInternalAppNotifier extends Notifier<RitInternalApp?> {
  @override
  RitInternalApp? build() => null;

  void open(RitInternalApp app) => state = app;
  void close() => state = null;
}

/// True while RIT Player owns the head unit's local audio session. Kept
/// separate from [ritPlayerProvider] so vehicle media keys can be routed
/// without constructing the audio engine before RIT Player is ever opened.
final ritPlayerAudioActiveProvider =
    NotifierProvider<RitPlayerAudioActive, bool>(RitPlayerAudioActive.new);

class RitPlayerAudioActive extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool active) => state = active;
}

/// Whether the scooter's media controls should drive RIT Player right now:
/// while its screen is open, or while local audio is playing/loaded.
bool ritPlayerIsEngaged(Ref ref) =>
    ref.read(ritInternalAppProvider) == RitInternalApp.ritPlayer ||
    ref.read(ritPlayerAudioActiveProvider);
