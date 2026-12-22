import 'package:flutter/services.dart';

/// Opens a locally stored file with an installed Android viewer. This uses
/// Android's own FileProvider/resolver; it does not upload anything and does
/// not require internet access.
Future<bool> openLocalFile(String path) async {
  try {
    return await const MethodChannel('in.abhijithvijayan.opendash.platform')
            .invokeMethod<bool>('openLocalFile', path) ??
        false;
  } catch (_) {
    return false;
  }
}
