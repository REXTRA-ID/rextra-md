import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/core/brand/brand_widgets.dart';
import 'package:rextra_app/features/kamus_karier/presentation/kamus_widgets.dart';
import 'package:rextra_app/features/kenalidiri/presentation/kenali_widgets.dart';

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

  test('setiap huruf RIASEC punya ubin dan medali', () {
    for (final l in riasecNames.keys) {
      expect(File('assets/images/riasec/huruf_$l.webp').existsSync(), isTrue,
          reason: l);
      expect(RexiPose.riasec(l), isNotNull, reason: l);
    }
    // Folder di pubspec tidak ikut mencakup subfoldernya.
    expect(File('pubspec.yaml').readAsStringSync(),
        contains('- assets/images/riasec/'));
  });

  test('setiap kategori Kamus Karier punya ikon', () {
    for (final c in [
      'Business', 'Data', 'Design', 'Engineering', 'Finance', //
      'Legal', 'Marketing', 'Operations', 'People', 'Product',
    ]) {
      expect(File(kamusCategoryMark(c)!).existsSync(), isTrue, reason: c);
    }
  });
}
