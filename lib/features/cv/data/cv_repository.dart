import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/cv_models.dart';

/// Kesalahan dari API CV, dengan pesan yang bisa langsung ditampilkan.
class CvException implements Exception {
  /// 0 = tidak ada jawaban (offline atau waktu habis).
  final int status;
  final String code;
  final String message;
  final int balance;
  const CvException(this.status, this.code, this.message, {this.balance = 0});

  bool get insufficientTokens => code == 'insufficient_tokens';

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
      {String fallback = 'Terjadi kesalahan. Coba lagi sebentar.'}) async {
    final Response res;
    try {
      res = await request();
    } on DioException {
      throw const CvException(0, 'connection', cvConnectionMessage);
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
    final body = await _send(() => _dio.post(_base,
        data: input.toJson(),
        options:
            Options(receiveTimeout: draftTimeout, sendTimeout: draftTimeout)));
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

  /// Tautan unduh PDF yang berlaku sebentar.
  Future<String> pdfLink(String id) async {
    final body = await _send(() => _dio.post('$_base/$id/pdf-link'),
        fallback: 'PDF belum bisa dibuat. Coba lagi.');
    return '${(body['data'] as Map)['url']}';
  }
}

final cvRepositoryProvider = Provider<CvRepository>((_) => CvRepository());
