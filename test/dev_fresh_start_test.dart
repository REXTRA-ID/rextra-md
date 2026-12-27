import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/core/storage/secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('clearAllLocal menghapus sesi dan cache persona dari run sebelumnya',
      () async {
    SharedPreferences.setMockInitialValues({
      'auth_token': 'token-lama',
      'auth_login_at': '2026-12-27T08:00:00.000',
      'last_persona': 'builder',
    });

    await AppSecureStorage.clearAllLocal();

    final sp = await SharedPreferences.getInstance();
    expect(sp.getKeys(), isEmpty);
  });
}
