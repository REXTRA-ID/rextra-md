import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';

/// Data kartu profil di Beranda. [poin] null = tidak tersedia (mis. belum
/// punya membership), dan Beranda tidak menampilkan angka apa pun.
class HomeSummary {
  final String? name;
  final int? poin;
  const HomeSummary({this.name, this.poin});
}

class HomeRepository {
  HomeRepository({Dio? dio}) : _dio = dio ?? ApiClient.dio;
  final Dio _dio;

  /// Nama dan poin diambil terpisah: satu gagal tidak menghapus yang lain.
  Future<HomeSummary> load() async {
    final results = await Future.wait([_name(), _poin()]);
    return HomeSummary(name: results[0] as String?, poin: results[1] as int?);
  }

  Future<String?> _name() async {
    try {
      final res = await _dio.get('/auth/me');
      final data = res.data is Map ? res.data['data'] : null;
      final info = data is Map ? data['personal_info'] : null;
      final name = info is Map ? info['username'] : null;
      return name is String && name.trim().isNotEmpty ? name.trim() : null;
    } catch (_) {
      return null;
    }
  }

  Future<int?> _poin() async {
    try {
      final res = await _dio.get('/my/membership');
      if (res.statusCode != 200) return null;
      final data = res.data is Map ? res.data['data'] : null;
      final poin = data is Map ? data['current_poin_balance'] : null;
      return poin is num ? poin.toInt() : null;
    } catch (_) {
      return null;
    }
  }
}

final homeRepositoryProvider =
    Provider<HomeRepository>((_) => HomeRepository());
