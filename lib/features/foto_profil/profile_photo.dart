import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';

/// Foto profil gagal dimuat atau disimpan, dengan pesan untuk pengguna.
class ProfilePhotoException implements Exception {
  const ProfilePhotoException(this.message);
  final String message;
}

/// Foto profil di server. Hanya pemiliknya yang bisa mengambilnya, dan
/// terpisah dari foto CV Profesional.
class ProfilePhotoRepository {
  ProfilePhotoRepository({Dio? dio}) : _dio = dio ?? ApiClient.dio;
  final Dio _dio;

  static const _path = '/profile-photo';

  /// JPEG foto profil, atau null bila belum ada.
  Future<Uint8List?> load() async {
    final res = await _send(() => _dio.get('$_path/image',
        options: Options(responseType: ResponseType.bytes)));
    final data = res.data;
    if (res.statusCode == 200 && data is List<int>) {
      return Uint8List.fromList(data);
    }
    Object? body;
    try {
      body = jsonDecode(utf8.decode(data as List<int>));
    } catch (_) {
      // bukan jawaban REXTRA; ditangani di bawah
    }
    // 404 lain berarti server belum mengenal foto profil.
    if (body is Map && body['error'] == 'photo_not_found') return null;
    throw _failure(body, 'Foto profil belum bisa dimuat.');
  }

  /// Mengunggah foto yang sudah dipotong persegi.
  Future<void> save(Uint8List png) => _change(
      () => _dio.put(_path,
          data: FormData.fromMap({
            'photo': MultipartFile.fromBytes(png,
                filename: 'foto.png', contentType: DioMediaType('image', 'png'))
          })),
      'Foto belum bisa disimpan. Coba lagi.');

  Future<void> delete() =>
      _change(() => _dio.delete(_path), 'Foto belum bisa dihapus. Coba lagi.');

  Future<void> _change(
      Future<Response> Function() request, String fallback) async {
    final res = await _send(request);
    if ((res.statusCode ?? 0) >= 400) throw _failure(res.data, fallback);
  }

  Future<Response> _send(Future<Response> Function() request) async {
    try {
      return await request();
    } on DioException {
      throw const ProfilePhotoException('Koneksi terputus. Coba lagi.');
    }
  }

  /// Pesan server hanya dipakai bila memang ditulis untuk foto.
  static ProfilePhotoException _failure(Object? body, String fallback) =>
      ProfilePhotoException(
          body is Map && '${body['error']}'.startsWith('photo_')
              ? '${body['message']}'
              : fallback);
}

final profilePhotoRepositoryProvider =
    Provider<ProfilePhotoRepository>((_) => ProfilePhotoRepository());

/// Foto profil akun yang sedang masuk. autoDispose: terbuang begitu Beranda
/// ditutup saat keluar, jadi tidak terbawa ke akun berikutnya.
final profilePhotoProvider = FutureProvider.autoDispose<Uint8List?>(
    (ref) => ref.watch(profilePhotoRepositoryProvider).load());

extension ProfilePhotoValue on AsyncValue<Uint8List?> {
  /// Foto yang boleh ditampilkan. Riverpod menyimpan nilai lama saat gagal
  /// memuat ulang, padahal foto itu mungkin baru saja diganti atau dihapus.
  Uint8List? get photo => hasError ? null : valueOrNull;
}
