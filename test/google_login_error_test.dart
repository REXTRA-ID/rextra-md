import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/auth/presentation/login_page.dart';

void main() {
  test('pesan gagal masuk dengan Google tidak menampilkan kode mentah', () {
    expect(googleLoginError(PlatformException(code: 'network_error')),
        contains('internet'));
    for (final e in [
      PlatformException(code: 'sign_in_failed', message: 'ApiException: 10'),
      StateError('x'),
    ]) {
      final text = googleLoginError(e);
      expect(text, contains('email'));
      expect(text, isNot(contains('Exception')));
    }
    expect(googleLoginError(Exception('Akun dinonaktifkan')),
        'Akun dinonaktifkan');
  });
}
