import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/storage/secure_storage.dart';
import '../jejakstudi/data/education_repository.dart' show userIdFromToken;

/// Langkah Panduan Rexi yang sudah dilihat, per akun, di HP ini.
class GuideStore {
  GuideStore({this.token = AppSecureStorage.readToken});

  /// Token sesi saat ini; diganti di tes.
  final Future<String?> Function() token;

  String? _user;
  Set<String> _seen = {};

  static String _key(String user) => 'panduan2_$user';

  /// Null bila akunnya tidak diketahui: panduan tidak ditampilkan.
  Future<Set<String>?> load() async {
    try {
      final user = userIdFromToken(await token());
      if (user == null || user.isEmpty) return null;
      if (user != _user) {
        final sp = await SharedPreferences.getInstance();
        _seen = {...?sp.getStringList(_key(user))};
        _user = user;
      }
      return Set.unmodifiable(_seen);
    } catch (_) {
      return null;
    }
  }

  /// Berlaku saat itu juga; penyimpanannya menyusul.
  Future<void> mark(Iterable<String> steps) {
    _seen = {..._seen, ...steps};
    return _save();
  }

  Future<void> forget(Iterable<String> steps) {
    _seen = _seen.difference(steps.toSet());
    return _save();
  }

  Future<void> forgetAll() {
    _seen = {};
    return _save();
  }

  Future<void> _save() async {
    final user = _user;
    if (user == null) return;
    final list = _seen.toList()..sort();
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setStringList(_key(user), list);
    } catch (_) {
      // Tidak tersimpan: panduannya paling-paling muncul sekali lagi.
    }
  }
}

final guideStoreProvider = Provider<GuideStore>((_) => GuideStore());
