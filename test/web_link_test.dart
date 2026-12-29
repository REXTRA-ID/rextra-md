import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/core/utils/web_link.dart';

void main() {
  test('tautan tanpa skema dilengkapi https://', () {
    expect(normalizeWebLink(' dicoding.com/certificates/ABC '),
        'https://dicoding.com/certificates/ABC');
    expect(normalizeWebLink('http://contoh.id/a'), 'http://contoh.id/a');
    expect(normalizeWebLink(''), '');
  });

  test('bukan tautan web ditolak (null)', () {
    for (final v in [
      'bukan tautan',
      'ftp://files.example.com/a',
      'https://',
      'javascript:alert(1)',
      'localhost/abc',
    ]) {
      expect(normalizeWebLink(v), isNull, reason: v);
    }
  });

  test('tautan berbagi dokumen dikenali untuk pengingat akses', () {
    expect(isSharedDocLink('https://drive.google.com/file/d/1'), isTrue);
    expect(isSharedDocLink('notion.so/hans/portofolio'), isTrue);
    expect(isSharedDocLink('https://www.canva.com/design/x'), isTrue);
    expect(isSharedDocLink('https://www.figma.com/file/x'), isTrue);
    expect(isSharedDocLink('https://hans.dev'), isFalse);
  });
}
