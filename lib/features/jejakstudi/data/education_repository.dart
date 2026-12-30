import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/secure_storage.dart';
import '../domain/education_models.dart';

/// Pesan yang aman ditampilkan ke pengguna.
class EducationException implements Exception {
  final String message;
  const EducationException(this.message);
  @override
  String toString() => message;
}

/// Data Jejak Studi di server.
///
/// Versi lama aplikasi menyimpannya hanya di HP. [load] memindahkan data itu
/// ke akun setelah server menjawab, dan baru menghapusnya dari HP untuk rekam
/// yang sudah diterima server.
class EducationRepository {
  EducationRepository({Dio? dio, Future<String?> Function()? userId})
      : _dio = dio ?? ApiClient.dio,
        _userId = userId ?? _currentUser;

  final Dio _dio;
  final Future<String?> Function() _userId;

  static const _base = '/jejak-studi';
  static const _oldKeyPrefix = 'jejak_studi_v1_';

  static Future<String?> _currentUser() async =>
      userIdFromToken(await AppSecureStorage.readToken());

  Future<EducationData> load() async {
    final data = await _fetch();
    // Data tanpa akun tidak dipindahkan: pemiliknya tidak diketahui.
    final user = await _userId();
    if (user == null) return data;
    final prefs = await SharedPreferences.getInstance();
    final key = '$_oldKeyPrefix$user';
    final old = _oldRecords(prefs.getString(key));
    if (old.isEmpty) return data;

    final Map<String, (String, String?)> results;
    try {
      results = await _import(old);
    } on EducationException {
      return data.withLocal([for (final r in old) LocalEducation(r.title)]);
    }
    final kept = [
      for (final r in old)
        if (!_accepted.contains(results[r.id]?.$1)) r
    ];
    if (kept.isEmpty) {
      await prefs.remove(key);
    } else if (kept.length < old.length) {
      await prefs.setString(key, _encodeOld(kept));
    }
    final moved = results.values.any((r) => r.$1 == 'imported');
    return (moved ? await _fetch() : data).withLocal([
      for (final r in kept) LocalEducation(r.title, results[r.id]?.$2),
    ]);
  }

  /// Hasil impor yang berarti HP tidak perlu lagi menyimpan rekamnya.
  static const _accepted = {'imported', 'exists', 'deleted'};

  /// Menghapus sisa data versi lama dari HP, atas permintaan pengguna.
  Future<void> discardLocal() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_oldKeyPrefix${await _userId()}');
  }

  /// [planId] diisi saat studi ini berawal dari Rencana Pendidikan.
  Future<void> saveOngoing(OngoingEducation e, {String? planId}) =>
      planId != null
          ? _send(() => _dio.post('$_base/$planId/start', data: e.toJson()))
          : _save(e.id, e.toJson());

  /// [ongoingId] diisi saat menyelesaikan studi yang sedang ditempuh.
  Future<void> saveCompleted(CompletedEducation e, {String? ongoingId}) =>
      ongoingId != null
          ? _send(
              () => _dio.post('$_base/$ongoingId/complete', data: e.toJson()))
          : _save(e.id, e.toJson());

  Future<void> savePlanned(PlannedEducation e) => _save(e.id, e.toJson());

  Future<void> delete(String id) => _send(() => _dio.delete('$_base/$id'));

  Future<void> _save(String id, Map<String, dynamic> body) =>
      _send(() => id.isEmpty
          ? _dio.post(_base, data: body)
          : _dio.put('$_base/$id', data: body));

  Future<EducationData> _fetch() async {
    final data = await _send(() => _dio.get(_base));
    if (data is! Map) throw const EducationException(_failed);
    return EducationData.fromJson(data);
  }

  static const _failed =
      'Data pendidikan belum bisa diproses. Coba lagi beberapa saat lagi.';

  Future<Object?> _send(Future<Response> Function() call) async {
    final Response res;
    try {
      res = await call();
    } on DioException {
      throw const EducationException(
          'Tidak terhubung ke server. Periksa koneksi internetmu, lalu coba lagi.');
    }
    final body = res.data;
    final code = res.statusCode ?? 0;
    if (code < 400 && body is Map && body['success'] != false) {
      return body['data'];
    }
    final detail = body is Map ? body['error'] : null;
    // Alasan penolakan data ditulis server dalam bahasa Indonesia; pesan
    // error lain bersifat teknis.
    throw EducationException(
        (code == 400 || code == 409) && detail is String && detail.isNotEmpty
            ? '${detail[0].toUpperCase()}${detail.substring(1)}.'
            : _failed);
  }

  /// Hasil per id lama: (hasil, alasan).
  Future<Map<String, (String, String?)>> _import(List<_OldRecord> old) async {
    final data = await _send(() => _dio.post('$_base/import', data: {
          'records': [for (final r in old) r.request]
        }));
    if (data is! List) throw const EducationException(_failed);
    return {
      for (final r in data.whereType<Map>())
        '${r['client_id']}': ('${r['result']}', r['message'] as String?),
    };
  }
}

typedef _OldRecord = ({
  String id,
  String title,
  bool ongoing,
  Map raw,
  Map<String, dynamic> request,
});

List<_OldRecord> _oldRecords(String? text) {
  Object? json;
  try {
    json = text == null ? null : jsonDecode(text);
  } on FormatException {
    return const [];
  }
  if (json is! Map) return const [];
  final ongoing = json['ongoing'];
  final completed = json['completed'];
  final o = OngoingEducation.fromJson(ongoing);
  return [
    if (o != null)
      (
        id: o.id,
        title: o.title,
        ongoing: true,
        raw: ongoing as Map,
        request: {...o.toJson(), 'client_id': o.id},
      ),
    if (completed is List)
      for (final raw in completed)
        if (CompletedEducation.fromJson(raw) case final c?)
          (
            id: c.id,
            title: c.title,
            ongoing: false,
            raw: raw as Map,
            request: {...c.toJson(), 'client_id': c.id},
          ),
  ];
}

String _encodeOld(List<_OldRecord> list) => jsonEncode({
      'ongoing': [
        for (final r in list)
          if (r.ongoing) r.raw
      ].firstOrNull,
      'completed': [
        for (final r in list)
          if (!r.ongoing) r.raw
      ],
    });

/// Ambil claim `user_id` dari payload JWT backend (tanpa verifikasi,
/// cuma dipakai sebagai kunci penyimpanan lokal).
String? userIdFromToken(String? token) {
  if (token == null) return null;
  final parts = token.split('.');
  if (parts.length != 3) return null;
  try {
    final payload =
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
    final map = jsonDecode(payload);
    return map is Map ? map['user_id'] as String? : null;
  } catch (_) {
    return null;
  }
}
