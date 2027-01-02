import 'package:dio/dio.dart';

/// Memanggil [onBlocked] saat server menutup sebuah permintaan karena umur:
/// tanggal lahir belum diisi (E4033) atau di bawah 18 tahun (E4034).
class AgeBlockedInterceptor extends Interceptor {
  AgeBlockedInterceptor({required this.currentToken, required this.onBlocked});

  final Future<String?> Function() currentToken;
  final void Function() onBlocked;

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
    final data = res?.data;
    if (res?.statusCode != 403 ||
        data is! Map ||
        !const {'E4033', 'E4034'}.contains(data['error_code'])) {
      return;
    }
    try {
      // Jawaban telat untuk akun sebelumnya, atau pendaftaran tanpa login.
      final token = await currentToken();
      if (token != null &&
          res!.requestOptions.headers['Authorization'] == 'Bearer $token') {
        onBlocked();
      }
    } catch (_) {
      // Permintaan berikutnya akan mencoba lagi.
    }
  }
}
