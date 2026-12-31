import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';

/// Status membership dari `GET /my/membership`. Backend membuat status
/// Standard untuk user yang belum punya baris membership.
/// Keadaan masa aktif untuk pengingat di halaman Membership (UX Rextra
/// Club 2): [ending] saat sisa ≤ 7 hari, [ended] setelah lewat (termasuk
/// masa tenggang 7 hari sebelum kembali ke Standard).
enum MembershipExpiry { active, ending, ended }

class MembershipStatus {
  final String planName;
  final bool hasClaimedStarter;
  final int paidCycleCount;
  final DateTime? expiredAt;

  /// Durasi paket berbayar dalam bulan; null untuk Standard/Starter.
  final int? durationMonths;

  /// Batas memperpanjang paket yang sudah berakhir (masa tenggang 7 hari).
  final DateTime? graceUntil;
  final DateTime? startedAt;

  /// Lama Free Trial bila diklaim sekarang: 30 hari, atau 7 hari bila akun
  /// dengan email ini baru dihapus (keputusan pengguna, 2026-12-31).
  final int trialDays;

  const MembershipStatus({
    required this.planName,
    required this.hasClaimedStarter,
    required this.paidCycleCount,
    this.expiredAt,
    this.durationMonths,
    this.graceUntil,
    this.startedAt,
    this.trialDays = 30,
  });

  /// Aturan RFS Rextra Club 1.2: Starter hanya sekali per akun, untuk user
  /// Standard yang belum pernah membeli Rextra Club.
  bool get canClaimStarter =>
      planName == 'Standard' && !hasClaimedStarter && paidCycleCount == 0;

  /// Sisa hari menurut tanggal kalender (0 = berakhir hari ini); null bila
  /// tanpa batas waktu.
  int? daysLeft(DateTime now) {
    final until = expiredAt;
    if (until == null) return null;
    final end = until.toLocal();
    final today = now.toLocal();
    final days = DateTime.utc(end.year, end.month, end.day)
        .difference(DateTime.utc(today.year, today.month, today.day))
        .inDays;
    return days < 0 ? 0 : days;
  }

  MembershipExpiry expiryAt(DateTime now) {
    final until = expiredAt;
    if (until == null) return MembershipExpiry.active;
    if (graceUntil != null || !until.isAfter(now)) {
      return MembershipExpiry.ended;
    }
    // Uji coba 7 hari baru diingatkan 3 hari sebelum habis, bukan sejak
    // hari pertama.
    final start = startedAt;
    final short = planName == 'Starter' &&
        start != null &&
        until.difference(start).inDays <= 7;
    return daysLeft(now)! <= (short ? 3 : 7)
        ? MembershipExpiry.ending
        : MembershipExpiry.active;
  }

  factory MembershipStatus.fromJson(Map json) {
    final expired = json['expired_at'];
    final paid = json['paid_cycle_count'];
    final months = json['duration_months'];
    final grace = json['grace_until'];
    final started = json['started_at'];
    final trial = json['starter_trial_days'];
    return MembershipStatus(
      planName: json['plan_name'] as String? ?? 'Standard',
      hasClaimedStarter: json['has_claimed_starter'] == true,
      paidCycleCount: paid is num ? paid.toInt() : 0,
      expiredAt: expired is String ? DateTime.tryParse(expired) : null,
      durationMonths: months is num ? months.toInt() : null,
      graceUntil: grace is String ? DateTime.tryParse(grace) : null,
      startedAt: started is String ? DateTime.tryParse(started) : null,
      trialDays: trial is num && trial > 0 ? trial.toInt() : 30,
    );
  }
}

/// Teks status di bar membership, format komponen "Status Membership".
/// Null = belum diketahui.
String membershipLabel(MembershipStatus? s) => switch (s?.planName) {
      null => '-',
      'Standard' => 'Standard - NON CLUB',
      'Starter' => 'Starter - FREE TRIAL',
      final plan => '$plan - REXTRA CLUB',
    };

/// Satu hak akses dari `GET /my/membership/dashboard` (fitur atau subfitur).
class Benefit {
  final String name;
  final String accessLabel;
  final String accessType;
  final String description;
  final List<Benefit> subFeatures;

  const Benefit({
    required this.name,
    required this.accessLabel,
    required this.accessType,
    this.description = '',
    this.subFeatures = const [],
  });

  factory Benefit.fromJson(Map json) => Benefit(
        name: (json['feature_name'] ?? json['name']) as String? ?? '',
        accessLabel: json['access_label'] as String? ?? '',
        accessType: json['access_type'] as String? ?? '',
        description: json['description'] as String? ?? '',
        subFeatures: [
          for (final s in (json['sub_features'] as List?) ?? const [])
            if (s is Map) Benefit.fromJson(s),
        ],
      );
}

/// Data halaman status membership.
class MembershipOverview {
  final MembershipStatus status;
  final int tokenBalance;
  final List<Benefit> benefits;

  /// Benefit paket aktif dari slide REXTRA Club; kosong untuk non-Club.
  final List<String> planBenefits;
  const MembershipOverview(
      {required this.status,
      required this.tokenBalance,
      required this.benefits,
      this.planBenefits = const []});
}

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

  /// Status, saldo token, dan hak akses. Null bila salah satu gagal dimuat.
  Future<MembershipOverview?> overview() async {
    try {
      final results =
          await Future.wait([fetch(), _dio.get('/my/membership/dashboard')]);
      final status = results[0] as MembershipStatus?;
      final res = results[1] as Response;
      final data = res.data is Map ? res.data['data'] : null;
      if (status == null || res.statusCode != 200 || data is! Map) return null;
      final wallet = data['wallet'];
      final balance = wallet is Map ? wallet['token_balance'] : null;
      final membership = data['membership'];
      final planBenefits =
          membership is Map ? membership['plan_benefits'] : null;
      return MembershipOverview(
        status: status,
        tokenBalance: balance is num ? balance.toInt() : 0,
        benefits: [
          for (final b in (data['benefits'] as List?) ?? const [])
            if (b is Map) Benefit.fromJson(b),
        ],
        planBenefits: [
          for (final b in planBenefits is List ? planBenefits : const [])
            if (b is String && b.isNotEmpty) b,
        ],
      );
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
