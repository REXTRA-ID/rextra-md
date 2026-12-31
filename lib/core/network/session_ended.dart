import 'package:dio/dio.dart';

/// Memanggil [onEnded] sekali saat server menolak token yang sedang dipakai:
/// kedaluwarsa, atau dimatikan karena kata sandi akunnya diganti.
class SessionEndedInterceptor extends Interceptor {
  SessionEndedInterceptor({required this.currentToken, required this.onEnded});

  final Future<String?> Function() currentToken;
  final Future<void> Function() onEnded;
  bool _ending = false;

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    _check(response);
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    _check(err.response);
    handler.next(err);
  }

  Future<void> _check(Response? res) async {
    if (res == null || !_rejected(res)) return;
    try {
      // Jawaban yang telat untuk token lama tidak boleh mengakhiri login baru.
      final token = await currentToken();
      if (token == null ||
          res.requestOptions.headers['Authorization'] != 'Bearer $token' ||
          _ending) {
        return;
      }
      // Hanya yang mengunci di sini yang boleh membukanya lagi.
      _ending = true;
      try {
        await onEnded();
      } finally {
        _ending = false;
      }
    } catch (_) {
      // Permintaan berikutnya akan mencoba lagi.
    }
  }

  /// Hanya jawaban pemeriksa login di backend. Tautan email yang kedaluwarsa
  /// juga dijawab 401 dengan kode yang sama, tetapi pesannya lain.
  static bool _rejected(Response res) {
    final data = res.data;
    final req = res.requestOptions;
    return res.statusCode == 401 &&
        data is Map &&
        data['message'] == 'failed to verify token' &&
        // Keduanya mengakhiri sesi dan memberi kabar sendiri.
        !(req.method == 'DELETE' &&
            (req.path == '/auth/logout' || req.path == '/auth/me'));
  }
}
