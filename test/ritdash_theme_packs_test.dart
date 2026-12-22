import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ritdash_hmi/state/pack_inbox.dart' show judgePicturesOffThread;
import 'package:ritdash_hmi/theme_pack/pack_format.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every bundled RITDASH offline theme passes the pack checks', () async {
    final dir = Directory('assets/theme-migrations');
    final manifest =
        jsonDecode(File('${dir.path}/manifest.json').readAsStringSync())
            as Map<String, Object?>;
    final entries = manifest['themes']! as Map<String, Object?>;
    expect(entries.keys, isNotEmpty);
    final failures = <String>[];
    for (final id in entries.keys) {
      final file = File('${dir.path}/$id.odtheme');
      if (!file.existsSync()) {
        failures.add('$id is missing');
        continue;
      }
      final bytes = file.readAsBytesSync();
      final parsed = parsePack(bytes, fromGallery: true);
      if (parsed.pack == null) {
        failures.add('$id did not parse: ${parsed.refusals.join('; ')}');
        continue;
      }
      final pack = parsed.pack!;
      if (!pack.galleryCopy) {
        failures.add('$id is not a gallery copy');
        continue;
      }
      final judged = await judgePicturesOffThread(pack, const {});
      if (judged.refusal != null) {
        failures.add('$id failed the full check: ${judged.refusal}');
      }
    }
    expect(failures, isEmpty, reason: failures.join('\n'));
  });
}
