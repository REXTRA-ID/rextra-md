import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSecureStorage {
  static const _tokenKey = 'auth_token';
  static const _loginAtKey = 'auth_login_at';

  /// Persona terakhir akun yang sedang masuk (SharedPreferences).
  static const personaKey = 'last_persona';

  /// Sesi dianggap habis kalau sudah lebih dari durasi ini sejak login. Harus
  /// sama dengan `SessionDuration` di backend (masa berlaku tokennya).
  static const sessionDuration = Duration(days: 7);

  /// Tidak dipakai selama ini: harus masuk lagi, walau belum 7 hari.
  static const idleLimit = Duration(hours: 1, minutes: 30);
  static const _lastUsedKey = 'auth_last_used';

  /// Sesi terakhir di HP ini berakhir karena [idleLimit]; dibaca splash.
  static bool idleEnded = false;

  /// Jam yang dipakai untuk menghitung umur sesi; diganti di tes.
  static DateTime Function() now = DateTime.now;

  static const _secure = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true, // pake EncryptedSharedPreferences
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock,
    ),
  );

  static Future<void> saveToken(String token) async {
    final loginAt = now().toIso8601String();
    idleEnded = false;
    await markUsed();
    if (kIsWeb) {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(_tokenKey, token);
      await sp.setString(_loginAtKey, loginAt);
      return;
    }
    // mobile/desktop
    await _secure.write(key: _tokenKey, value: token);
    await _secure.write(key: _loginAtKey, value: loginAt);
  }

  static Future<String?> readToken() async {
    if (kIsWeb) {
      final sp = await SharedPreferences.getInstance();
      return sp.getString(_tokenKey);
    }
    return _secure.read(key: _tokenKey);
  }

  /// Mengakhiri sesi di HP ini. Persona ikut dihapus supaya tidak terbawa ke
  /// akun berikutnya; pilihan milik HP (mis. notifikasi) tetap.
  static Future<void> deleteToken() async {
    if (!kIsWeb) {
      await _secure.delete(key: _tokenKey);
      await _secure.delete(key: _loginAtKey);
    }
    final sp = await SharedPreferences.getInstance();
    if (kIsWeb) {
      await sp.remove(_tokenKey);
      await sp.remove(_loginAtKey);
    }
    await sp.remove(personaKey);
    await sp.remove(_lastUsedKey);
  }

  /// Mencatat bahwa aplikasi sedang dipakai.
  static Future<void> markUsed() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_lastUsedKey, now().toIso8601String());
  }

  /// True kalau masih ada token tetapi aplikasi sudah tidak dipakai selama
  /// [idleLimit]. Tokennya dibiarkan, supaya sesi di server bisa diakhiri juga.
  static Future<bool> isIdle() async {
    final token = await readToken();
    if (token == null || token.isEmpty) return false;
    final sp = await SharedPreferences.getInstance();
    await sp.reload(); // tab browser lain mungkin sedang dipakai
    final last = DateTime.tryParse(sp.getString(_lastUsedKey) ?? '');
    if (last == null) {
      // Login dari versi sebelum batas ini ada: hitung mulai sekarang.
      await markUsed();
      return false;
    }
    return now().difference(last) > idleLimit;
  }

  /// True kalau ada token, belum lebih dari [sessionDuration] sejak login, dan
  /// belum ditinggal selama [idleLimit].
  /// Kalau sudah lewat, token otomatis dihapus supaya status "logged out"
  /// konsisten di seluruh app pada pengecekan berikutnya.
  static Future<bool> hasValidSession() async {
    final token = await readToken();
    if (token == null || token.isEmpty) return false;

    final loginAtRaw = kIsWeb
        ? (await SharedPreferences.getInstance()).getString(_loginAtKey)
        : await _secure.read(key: _loginAtKey);

    final loginAt = loginAtRaw != null ? DateTime.tryParse(loginAtRaw) : null;
    if (loginAt == null) {
      // Token lama dari sebelum fitur timeout ini ada -> anggap masih
      // valid sekali ini, supaya tidak langsung ke-logout paksa tanpa
      // pernah login ulang. Timestamp-nya diisi sekarang untuk ke depannya.
      final sp = kIsWeb ? await SharedPreferences.getInstance() : null;
      final since = now().toIso8601String();
      if (kIsWeb) {
        await sp!.setString(_loginAtKey, since);
      } else {
        await _secure.write(key: _loginAtKey, value: since);
      }
      return !await isIdle();
    }

    if (now().difference(loginAt) > sessionDuration) {
      await deleteToken();
      return false;
    }
    return !await isIdle();
  }
}
