import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';

/// Status membership dari `GET /my/membership`. Backend membuat status
/// Standard untuk user yang belum punya baris membership.
class MembershipStatus {
  final String planName;
  final bool hasClaimedStarter;
  final int paidCycleCount;
  final DateTime? expiredAt;

  const MembershipStatus({
    required this.planName,
    required this.hasClaimedStarter,
    required this.paidCycleCount,
    this.expiredAt,
  });

  /// Aturan RFS Rextra Club 1.2: Starter hanya sekali per akun, untuk user
  /// Standard yang belum pernah membeli Rextra Club.
  bool get canClaimStarter =>
      planName == 'Standard' && !hasClaimedStarter && paidCycleCount == 0;

  factory MembershipStatus.fromJson(Map json) {
    final expired = json['expired_at'];
    final paid = json['paid_cycle_count'];
    return MembershipStatus(
      planName: json['plan_name'] as String? ?? 'Standard',
      hasClaimedStarter: json['has_claimed_starter'] == true,
      paidCycleCount: paid is num ? paid.toInt() : 0,
      expiredAt: expired is String ? DateTime.tryParse(expired) : null,
    );
  }
}

/// Teks status di kartu membership. Null = belum diketahui.
String membershipLabel(MembershipStatus? s) => switch (s?.planName) {
      null => '-',
      'Standard' => 'Standard',
      'Starter' => 'Starter · Free Trial',
      final plan => '$plan · Rextra Club',
    };

class ClubRepository {
  ClubRepository({Dio? dio}) : _dio = dio ?? ApiClient.dio;
  final Dio _dio;

  /// Null bila gagal dimuat.
  Future<MembershipStatus?> fetch() async {
    try {
      final res = await _dio.get('/my/membership');
      final data = res.data is Map ? res.data['data'] : null;
      if (res.statusCode != 200 || data is! Map) return null;
      return MembershipStatus.fromJson(data);
    } catch (_) {
      return null;
    }
  }

  /// True bila Starter berhasil diklaim.
  Future<bool> claimStarter() async {
    try {
      final res = await _dio.post('/my/claim-starter');
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}

final clubRepositoryProvider =
    Provider<ClubRepository>((_) => ClubRepository());

/// Status membership user saat ini; null bila gagal dimuat.
final membershipStatusProvider = FutureProvider.autoDispose<MembershipStatus?>(
    (ref) => ref.watch(clubRepositoryProvider).fetch());
