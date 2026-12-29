import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';

class ProfileLink {
  final String platform;
  final String url;
  const ProfileLink(this.platform, this.url);

  factory ProfileLink.fromJson(Map j) =>
      ProfileLink('${j['platform'] ?? ''}', '${j['url'] ?? ''}');

  Map<String, dynamic> toJson() => {'platform': platform, 'url': url};
}

class ProfileLinkException implements Exception {
  final String message;

  /// Platform yang ditolak server ("github: ..."), bila ada.
  final String? platform;
  const ProfileLinkException(this.message, {this.platform});
  @override
  String toString() => message;
}

/// Tautan profesional di profil (GitHub, LinkedIn, portofolio, ...),
/// dipakai ulang oleh setiap CV.
class ProfileLinkRepository {
  ProfileLinkRepository({Dio? dio}) : _dio = dio ?? ApiClient.dio;
  final Dio _dio;

  static const _base = '/profile/links';

  List<ProfileLink> _links(Response res, String fallback) {
    final body = res.data;
    final ok =
        (res.statusCode ?? 0) < 400 && body is Map && body['success'] != false;
    if (!ok) {
      final detail = body is Map ? body['error'] : null;
      final text = detail is String ? detail : '';
      final m = RegExp(r'^([a-z]+):').firstMatch(text);
      throw ProfileLinkException(fallback, platform: m?.group(1));
    }
    final data = body['data'];
    return data is List
        ? data.whereType<Map>().map(ProfileLink.fromJson).toList()
        : const [];
  }

  Future<List<ProfileLink>> list() async =>
      _links(await _dio.get(_base), 'Tautan belum bisa dimuat');

  /// Mengganti semua tautan; urutan daftar = urutan tampil di CV.
  Future<List<ProfileLink>> save(List<ProfileLink> links) async => _links(
      await _dio
          .put(_base, data: {'links': links.map((l) => l.toJson()).toList()}),
      'Gagal menyimpan tautan');
}

final profileLinkRepositoryProvider =
    Provider<ProfileLinkRepository>((_) => ProfileLinkRepository());
