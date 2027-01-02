import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';

/// Umur minimal untuk memakai REXTRA, sama dengan Syarat dan aturan di server.
const minAge = 18;

/// Umur minimal untuk fitur yang memakai AI, sama dengan aturan di server.
const aiMinAge = 18;

/// Boleh tidaknya pengguna memakai fitur AI. Server yang memutuskan;
/// [unknown] berarti belum ada jawaban, jadi permintaannya tetap dikirim dan
/// server yang menolak bila perlu.
enum AiAccess {
  allowed,
  birthDateRequired,
  ageRestricted,

  /// Cukup umur, tetapi belum menyetujui pemakaian AI.
  consentRequired,
  unknown;

  /// Server menutup seluruh aplikasi, bukan hanya fitur AI.
  bool get blocked => this == birthDateRequired || this == ageRestricted;

  static AiAccess parse(Object? v) => switch (v) {
        'allowed' => allowed,
        'birth_date_required' => birthDateRequired,
        'age_restricted' => ageRestricted,
        'consent_required' => consentRequired,
        _ => unknown,
      };
}

/// `2005-03-04`, format tanggal di API.
String apiDate(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Umur dalam tahun penuh pada tanggal [on].
int ageOn(DateTime born, DateTime on) {
  final before =
      on.month < born.month || (on.month == born.month && on.day < born.day);
  return on.year - born.year - (before ? 1 : 0);
}

/// Tanggal lahir dan akses AI dari `personal_info` di `/auth/me`.
class AgeInfo {
  const AgeInfo({this.birthDate, this.access = AiAccess.unknown});
  final DateTime? birthDate;
  final AiAccess access;

  factory AgeInfo.fromMe(Object? body) {
    final data = body is Map ? body['data'] : null;
    final info = data is Map ? data['personal_info'] : null;
    if (info is! Map) return const AgeInfo();
    return AgeInfo(
        birthDate: DateTime.tryParse('${info['birth_date'] ?? ''}'),
        access: AiAccess.parse(info['ai_access']));
  }

  /// Hari pertama fitur AI bisa dipakai.
  DateTime? get allowedFrom => birthDate == null
      ? null
      : DateTime(birthDate!.year + aiMinAge, birthDate!.month, birthDate!.day);
}

class AgeRepository {
  AgeRepository({Dio? dio}) : _dio = dio ?? ApiClient.dio;
  final Dio _dio;

  Future<AgeInfo> load() async {
    try {
      return AgeInfo.fromMe((await _dio.get('/auth/me')).data);
    } catch (_) {
      return const AgeInfo();
    }
  }

  /// Menyimpan tanggal lahir; hanya bisa sekali. Mengirim tanggal yang sama
  /// lagi aman. Melempar [BirthDateException] bila tidak tersimpan.
  Future<AgeInfo> save(DateTime born) async {
    final Response res;
    try {
      res = await _dio.put('/auth/me/birth-date',
          data: {'birth_date': apiDate(born)},
          options: Options(validateStatus: (_) => true));
    } on DioException {
      throw const BirthDateException('Tanggal lahir belum tersimpan. Periksa '
          'koneksi internetmu, lalu coba lagi.');
    }
    final status = res.statusCode ?? 0;
    if (status == 409) {
      throw const BirthDateException(
          'Tanggal lahir akunmu sudah pernah disimpan dan tidak bisa diganti di sini.');
    }
    if (status < 200 || status >= 300) {
      throw const BirthDateException(
          'Tanggal lahir belum tersimpan. Coba lagi sebentar.');
    }
    return AgeInfo.fromMe(res.data);
  }

  /// Memberi atau menarik persetujuan pemakaian AI. Melempar
  /// [AiConsentException] bila tidak tersimpan.
  Future<AgeInfo> setConsent(bool agree) async {
    final Response res;
    try {
      res = await _dio.put('/auth/me/ai-consent',
          data: {'agree': agree},
          options: Options(validateStatus: (_) => true));
    } on DioException {
      throw const AiConsentException('Pilihanmu belum tersimpan. Periksa '
          'koneksi internetmu, lalu coba lagi.');
    }
    final status = res.statusCode ?? 0;
    if (status < 200 || status >= 300) {
      throw const AiConsentException(
          'Pilihanmu belum tersimpan. Coba lagi sebentar.');
    }
    return AgeInfo.fromMe(res.data);
  }
}

class AiConsentException implements Exception {
  const AiConsentException(this.message);
  final String message;
}

class BirthDateException implements Exception {
  const BirthDateException(this.message);
  final String message;
}

final ageRepositoryProvider = Provider<AgeRepository>((_) => AgeRepository());
