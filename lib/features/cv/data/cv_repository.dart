import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/cv_job.dart';
import '../domain/cv_models.dart';
import '../domain/cv_quality.dart';

/// Kesalahan dari API CV, dengan pesan yang bisa langsung ditampilkan.
class CvException implements Exception {
  /// 0 = tidak ada jawaban (offline atau waktu habis).
  final int status;
  final String code;
  final String message;
  final int balance;
  const CvException(this.status, this.code, this.message, {this.balance = 0});

  bool get insufficientTokens => code == 'insufficient_tokens';

  bool get photoRequired => code == 'photo_required';

  /// Permintaan mungkin sudah sampai ke server: coba lagi dengan
  /// request_id yang sama supaya token tidak terpotong dua kali.
  bool get uncertain => status == 0;

  @override
  String toString() => message;
}

const cvConnectionMessage =
    'Koneksi terputus. Coba lagi; token hanya terpotong sekali untuk draf yang sama.';

class CvRepository {
  CvRepository({Dio? dio}) : _dio = dio ?? ApiClient.dio;
  final Dio _dio;

  static const _base = '/cv-documents';

  /// REXTRA-AI berhenti setelah 100 detik dan backend setelah 120 detik.
  static const draftTimeout = Duration(seconds: 150);

  Future<Map> _send(Future<Response> Function() request,
      {String fallback = 'Terjadi kesalahan. Coba lagi sebentar.',
      String offline = 'Koneksi terputus. Coba lagi.'}) async {
    final Response res;
    try {
      res = await request();
    } on DioException {
      throw CvException(0, 'connection', offline);
    }
    final body = res.data is Map ? res.data as Map : const {};
    final status = res.statusCode ?? 0;
    if (status >= 400 || body['success'] == false) {
      final data = body['data'] is Map ? body['data'] as Map : const {};
      final message = '${body['message'] ?? ''}';
      throw CvException(
        status,
        '${body['error'] ?? ''}',
        message.isEmpty || message.startsWith('failed') ? fallback : message,
        balance: (data['balance'] as num?)?.toInt() ?? 0,
      );
    }
    return body;
  }

  Future<List<CvSummary>> list() async {
    final body = await _send(() => _dio.get(_base),
        fallback: 'Riwayat CV belum bisa dimuat.');
    final data = body['data'];
    return data is List
        ? data.whereType<Map>().map(CvSummary.fromJson).toList()
        : const [];
  }

  Future<CvDocument> create(CvCreateInput input) async {
    final body = await _send(
        () => _dio.post(_base,
            data: input.toJson(),
            options: Options(
                receiveTimeout: draftTimeout, sendTimeout: draftTimeout)),
        offline: cvConnectionMessage);
    return CvDocument.fromJson(body['data'] as Map);
  }

  /// Kualitas CV saat ini. Gratis; dihitung ulang setiap kali dibaca.
  Future<CvQuality> quality(String id) => _quality('$_base/$id/score');

  /// Kualitas satu kegiatan Portofolio, juga untuk yang belum Achiever.
  Future<CvQuality> activityQuality(String id) =>
      _quality('/portfolio/activities/$id/quality');

  Future<CvQuality> _quality(String path) async {
    final body = await _send(() => _dio.get(path),
        fallback: 'Kualitas belum bisa dimuat.');
    return CvQuality.fromJson(body['data'] as Map);
  }

  /// Meminta AI menilai tulisan. Memakai satu jatah draf ini.
  Future<CvQuality> review(String id) => _review('$_base/$id/score');

  /// Meminta AI menilai satu kegiatan. Gratis, memakai satu jatah kegiatan.
  Future<CvQuality> reviewActivity(String id) =>
      _review('/portfolio/activities/$id/quality');

  Future<CvQuality> _review(String path) async {
    final body = await _send(
        () => _dio.post(path,
            options: Options(
                receiveTimeout: draftTimeout, sendTimeout: draftTimeout)),
        fallback: 'Belum bisa dinilai. Coba lagi sebentar.',
        offline: 'Koneksi terputus. Penilaian mungkin tetap berjalan. '
            'Buka lagi halaman ini sebentar lagi untuk melihat hasilnya.');
    return CvQuality.fromJson(body['data'] as Map);
  }

  /// Lowongan yang sudah dicocokkan dengan draf ini dan sisa jatahnya.
  Future<CvJobChecks> jobChecks(String id) async {
    final body = await _send(() => _dio.get('$_base/$id/job-checks'),
        fallback: 'Cek lowongan belum bisa dimuat.');
    return CvJobChecks.fromJson(body['data'] as Map);
  }

  /// Membaca teks lowongan dengan AI. Gratis, memakai satu jatah draf ini;
  /// [requestId] yang sama tidak memakai jatah dua kali.
  Future<CvJobFit> checkJob(String id, String requestId, String text) async {
    final body = await _send(
        () => _dio.post('$_base/$id/job-checks',
            data: {'request_id': requestId, 'text': text},
            options: Options(
                receiveTimeout: draftTimeout, sendTimeout: draftTimeout)),
        fallback: 'Lowongan belum bisa dibaca. Coba lagi sebentar.',
        offline:
            'Koneksi terputus. Coba lagi; jatah hanya terpakai sekali untuk teks yang sama.');
    return CvJobFit.fromJson(body['data'] as Map);
  }

  /// Hasil terhadap isi CV saat ini. Gratis.
  Future<CvJobFit> jobFit(String id, String checkId, {int position = 0}) async {
    final body = await _send(
        () => _dio.get('$_base/$id/job-checks/$checkId',
            queryParameters: {'position': position}),
        fallback: 'Hasil cek lowongan belum bisa dimuat.');
    return CvJobFit.fromJson(body['data'] as Map);
  }

  /// Membuat CV baru yang disesuaikan dengan satu lowongan. [requestId] yang
  /// sama tidak memotong token dua kali.
  Future<CvDocument> tailorJob(String id, String checkId,
      {required String requestId,
      required int position,
      required String targetPosition}) async {
    final body = await _send(
        () => _dio.post('$_base/$id/job-checks/$checkId/tailor',
            data: {
              'request_id': requestId,
              'position': position,
              'target_position': targetPosition,
            },
            options: Options(
                receiveTimeout: draftTimeout, sendTimeout: draftTimeout)),
        fallback: 'Versi CV belum bisa dibuat. Coba lagi sebentar.',
        offline: 'Koneksi terputus. Coba lagi; token hanya terpotong sekali '
            'untuk versi yang sama.');
    return CvDocument.fromJson(body['data'] as Map);
  }

  Future<CvDocument> get(String id) async {
    final body = await _send(() => _dio.get('$_base/$id'),
        fallback: 'CV belum bisa dimuat.');
    return CvDocument.fromJson(body['data'] as Map);
  }

  Future<CvDocument> update(String id, String title, CvContent content) async {
    final body = await _send(
        () => _dio.put('$_base/$id',
            data: {'title': title, 'content': content.toJson()}),
        fallback: 'CV belum bisa disimpan.');
    return CvDocument.fromJson(body['data'] as Map);
  }

  Future<void> delete(String id) async {
    await _send(() => _dio.delete('$_base/$id'),
        fallback: 'CV belum bisa dihapus.');
  }

  /// Tautan unduh PDF yang berlaku sebentar, untuk satu varian.
  Future<String> pdfLink(String id, {String variant = cvVariantAts}) async {
    final body = await _send(
        () => _dio.post('$_base/$id/pdf-link', data: {'variant': variant}),
        fallback: 'PDF belum bisa dibuat. Coba lagi.');
    return '${(body['data'] as Map)['url']}';
  }

  static const _photo = '/cv-photo';

  Future<CvPhotoInfo> photoInfo() async {
    final body = await _send(() => _dio.get(_photo),
        fallback: 'Foto belum bisa dimuat.');
    return CvPhotoInfo.fromJson(body['data'] is Map ? body['data'] : {});
  }

  /// JPEG foto yang tersimpan, atau null bila belum ada.
  Future<Uint8List?> photoBytes() async {
    final Response res;
    try {
      res = await _dio.get('$_photo/image',
          options: Options(responseType: ResponseType.bytes));
    } on DioException {
      throw const CvException(0, 'connection', 'Koneksi terputus. Coba lagi.');
    }
    if (res.statusCode == 404) return null;
    if ((res.statusCode ?? 0) >= 400 || res.data is! List<int>) {
      throw const CvException(500, 'server_error', 'Foto belum bisa dimuat.');
    }
    return Uint8List.fromList(res.data as List<int>);
  }

  /// Mengunggah foto yang sudah dipotong (PNG 600×800) dan daftar centangnya.
  Future<CvPhotoInfo> uploadPhoto(Uint8List png, CvPhotoChecks checks) async {
    final form = FormData.fromMap({
      ...checks.toFields(),
      'photo': MultipartFile.fromBytes(png,
          filename: 'foto.png', contentType: DioMediaType('image', 'png')),
    });
    final body = await _send(() => _dio.put(_photo, data: form),
        fallback: 'Foto belum bisa disimpan. Coba lagi.');
    return CvPhotoInfo.fromJson(body['data'] is Map ? body['data'] : {});
  }

  Future<void> deletePhoto() async {
    await _send(() => _dio.delete(_photo),
        fallback: 'Foto belum bisa dihapus.');
  }
}

final cvRepositoryProvider = Provider<CvRepository>((_) => CvRepository());
