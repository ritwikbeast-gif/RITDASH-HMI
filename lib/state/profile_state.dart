import '../services/prefs_service.dart';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/scooter_model.dart';
import '../providers/mock_provider.dart';
import 'scooter_capabilities.dart';

class UserProfile {
  const UserProfile({
    this.name = 'Owner',
    this.scooterName = 'My S1 Pro',
    this.vehicleModel = 'S1 Pro',
  });

  final String name;
  final String scooterName;
  final String vehicleModel;
}

final profileProvider = NotifierProvider<ProfileNotifier, UserProfile>(
  ProfileNotifier.new,
);

/// Only the two names HHMIS sends are real (`STR_PROFILE_USER_NAME`,
/// `STR_PROFILE_SCOOTER_NAME`); the mock build shows demo names. Registration,
/// purchase date and the owner flag arrive in stock through callback TX 5
/// `onNewProfileDetailFetched`, which no log has captured yet, so they are
/// not shown.
// TODO(profile-details): registration, purchase date and the owner flag wait until a log captures
// callback TX 5 (onNewProfileDetailFetched) and its layout is read.
class ProfileNotifier extends Notifier<UserProfile> {
  @override
  UserProfile build() {
    if (!useAidlVehicle) return const UserProfile();
    final (name, scooter, type) = ref.watch(
      vehicleProvider.select(
        (v) => (v.profileUserName, v.scooterBtName, v.vehicleType),
      ),
    );
    return UserProfile(
      name: name,
      scooterName: scooter,
      vehicleModel: ScooterModel.label(
        type,
        ref.watch(scooterCapabilitiesProvider).software,
      ),
    );
  }
}

/// Rider-entered display name for RITDASH welcome/personalization.
final riderNameProvider = NotifierProvider<RiderNameNotifier, String>(
  RiderNameNotifier.new,
);

class RiderNameNotifier extends Notifier<String> {
  static const _key = 'ritdash_rider_name';

  /// Session fallback: a prefs write must never take the dashboard down or
  /// show the error screen just because the rider typed a name.
  static String _memory = '';

  /// A real process starts with an empty fallback; tests sharing the isolate
  /// clear it between cases.
  @visibleForTesting
  static void resetMemoryForTest() => _memory = '';

  @override
  String build() {
    final saved = PrefsService.getString(_key, _memory);
    _memory = saved;
    return saved;
  }

  Future<void> setName(String name) async {
    final v = name.trim();
    _memory = v;
    state = v;
    try {
      await PrefsService.setString(_key, v);
    } catch (_) {
      // Keep the in-memory name for the welcome animation this session.
    }
  }

  Future<void> clear() async {
    _memory = '';
    state = '';
    try {
      await PrefsService.setString(_key, '');
    } catch (_) {
      // Nothing else to clear.
    }
  }
}

/// The owner's name and phone, shown by CONTACT OWNER on the lock screen.
class OwnerContact {
  const OwnerContact({this.name = '', this.phone = ''});
  final String name;
  final String phone;
  bool get isEmpty => name.isEmpty && phone.isEmpty;
}

final ownerContactProvider =
    NotifierProvider<OwnerContactNotifier, OwnerContact>(
      OwnerContactNotifier.new,
    );

class OwnerContactNotifier extends Notifier<OwnerContact> {
  static const _nameKey = 'ritdash_owner_name';
  static const _phoneKey = 'ritdash_owner_phone';

  // Session fallback, as the rider name: a prefs failure never takes the
  // lock screen down.
  static String _name = '';
  static String _phone = '';

  @override
  OwnerContact build() {
    _name = PrefsService.getString(_nameKey, _name);
    _phone = PrefsService.getString(_phoneKey, _phone);
    return OwnerContact(name: _name, phone: _phone);
  }

  Future<void> set({required String name, required String phone}) async {
    _name = name.trim();
    _phone = phone.trim();
    state = OwnerContact(name: _name, phone: _phone);
    try {
      await PrefsService.setString(_nameKey, _name);
      await PrefsService.setString(_phoneKey, _phone);
    } catch (_) {
      // Keep this session's values.
    }
  }
}
