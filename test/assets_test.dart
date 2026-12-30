import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/core/brand/brand_widgets.dart';

void main() {
  // Gambar yang hilang tidak menggagalkan build, hanya tampil rusak di HP.
  test('semua gambar yang disebut di kode ada di repo', () {
    final missing = <String>{};
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final code = f
          .readAsLinesSync()
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');
      for (final m in RegExp(r"'(assets/[^'$]+\.(?:png|webp|jpg|jpeg))'")
          .allMatches(code)) {
        if (!File(m[1]!).existsSync()) missing.add('${f.path}: ${m[1]}');
      }
    }
    expect(missing, isEmpty);
  });

  test('setiap pose Rexi punya gambar', () {
    for (final p in RexiPose.values) {
      expect(File('assets/images/rexi/${p.name}.webp').existsSync(), isTrue,
          reason: p.name);
    }
  });
}
