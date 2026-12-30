import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/core/storage/secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void loggedInSince(Duration ago) {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'token',
      'auth_login_at': DateTime.now().subtract(ago).toIso8601String(),
    });
  }

  test('masih masuk sampai 7 hari sejak login', () async {
    loggedInSince(const Duration(days: 6, hours: 23));
    expect(await AppSecureStorage.hasValidSession(), isTrue);
    expect(await AppSecureStorage.readToken(), 'token');
  });

  test('lewat 7 hari harus masuk lagi', () async {
    loggedInSince(const Duration(days: 7, minutes: 1));
    expect(await AppSecureStorage.hasValidSession(), isFalse);
    expect(await AppSecureStorage.readToken(), isNull);
  });
}
