import 'package:ritdash_hmi/services/prefs_service.dart';
import 'package:ritdash_hmi/state/terms.dart';

/// Seeded into the settings store of a test that pumps the dashboard, so
/// the terms prompt (`test/terms_test.dart`) does not cover what it taps.
const acceptedTerms = <String, Object>{PrefsKeys.termsAccepted: kTermsVersion};
