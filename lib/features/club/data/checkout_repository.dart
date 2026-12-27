import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';

int _int(Object? v) => v is num ? v.toInt() : 0;
String _str(Object? v) => v is String ? v : '';

/// Satu pilihan durasi paket dari katalog `/membership/plan`.
class PlanPrice {
  final String id;
  final int months;
  final int normalPrice;
  final int finalPrice;
  final int perMonth;

  /// Total token untuk seluruh durasi.
  final int tokens;

  const PlanPrice({
    required this.id,
    required this.months,
    required this.normalPrice,
    required this.finalPrice,
    required this.perMonth,
    required this.tokens,
  });

  factory PlanPrice.fromJson(Map json) => PlanPrice(
        id: _str(json['id']),
        months: _int(json['duration_months']),
        normalPrice: _int(json['price']),
        finalPrice: _int(json['final_price']),
        perMonth: _int(json['price_per_month']),
        tokens: _int(json['token_amount']),
      );

  int get tokensPerMonth => months == 0 ? 0 : tokens ~/ months;

  /// Persen lebih murah dari harga normal (bulanan x durasi); 0 bila tidak.
  int get savingPercent => normalPrice <= 0 || finalPrice >= normalPrice
      ? 0
      : ((1 - finalPrice / normalPrice) * 100).round();
}

/// Satu paket Rextra Club di katalog, dengan CTA yang ditentukan server
/// (pembelian baru, perpanjang, upgrade, downgrade).
class ClubPlan {
  final String id;
  final String name;
  final String label;
  final String ctaLabel;
  final String changeType;
  final bool isCurrent;
  final List<PlanPrice> prices;

  const ClubPlan({
    required this.id,
    required this.name,
    required this.label,
    required this.ctaLabel,
    required this.changeType,
    required this.isCurrent,
    required this.prices,
  });

  factory ClubPlan.fromJson(Map json) {
    final cta = json['cta'] is Map ? json['cta'] as Map : const {};
    return ClubPlan(
      id: _str(json['id']),
      name: _str(json['plan_name']),
      label: _str(json['label']),
      ctaLabel: _str(cta['label']),
      changeType: _str(cta['change_type']),
      isCurrent: cta['is_current'] == true,
      prices: [
        for (final d in (json['durations'] as List?) ?? const [])
          if (d is Map) PlanPrice.fromJson(d),
      ],
    );
  }

  /// Pindah paket di tengah masa aktif. Aturan sisa masa aktifnya belum
  /// ditetapkan, jadi untuk sementara tidak bisa dibeli dari aplikasi.
  bool get isSwitch => changeType == 'UPGRADE' || changeType == 'DOWNGRADE';

  PlanPrice? price(int months) {
    for (final p in prices) {
      if (p.months == months) return p;
    }
    return null;
  }

  PlanPrice? get monthly => price(1);
  PlanPrice? get yearly => price(12);

  PlanPrice? priceById(String id) {
    for (final p in prices) {
      if (p.id == id) return p;
    }
    return null;
  }
}

class PlanCatalog {
  /// Mis. "Kamu sedang berlangganan Plus — 12 bulan."; kosong bila belum.
  final String currentMessage;
  final List<ClubPlan> plans;
  const PlanCatalog({required this.currentMessage, required this.plans});

  ClubPlan? plan(String id) {
    for (final p in plans) {
      if (p.id == id) return p;
    }
    return null;
  }
}

class PaymentChannel {
  final String code;
  final String name;
  final String group;
  final int adminFee;
  const PaymentChannel(
      {required this.code,
      required this.name,
      required this.group,
      required this.adminFee});

  factory PaymentChannel.fromJson(Map json) => PaymentChannel(
        code: _str(json['code']),
        name: _str(json['name']),
        group: _str(json['group']),
        adminFee: _int(json['admin_fee']),
      );
}

/// Hasil `POST /checkout/initiate`.
sealed class CheckoutResult {
  const CheckoutResult();
}

class CheckoutStarted extends CheckoutResult {
  final String transactionId;
  const CheckoutStarted(this.transactionId);
}

/// Masih ada tagihan lain yang belum dibayar; satu pengguna hanya boleh
/// punya satu.
class CheckoutPending extends CheckoutResult {
  final String transactionId;
  const CheckoutPending(this.transactionId);
}

class CheckoutFailed extends CheckoutResult {
  const CheckoutFailed();
}

enum PaymentState { pending, paid, failed, expired, canceled }

PaymentState _state(String s) => switch (s.toLowerCase()) {
      'paid' => PaymentState.paid,
      'failed' => PaymentState.failed,
      'expired' => PaymentState.expired,
      'canceled' || 'cancelled' => PaymentState.canceled,
      _ => PaymentState.pending,
    };

/// Detail transaksi dari `GET /checkout/transaction/:id`.
class ClubPayment {
  final String id;
  final String plan;
  final int months;
  final PaymentState state;
  final String method;
  final String payCode;
  final String paymentUrl;
  final int adminFee;
  final int total;
  final DateTime? expiresAt;
  final bool cancellable;

  const ClubPayment({
    required this.id,
    required this.plan,
    required this.months,
    required this.state,
    required this.method,
    required this.payCode,
    required this.paymentUrl,
    required this.adminFee,
    required this.total,
    required this.expiresAt,
    required this.cancellable,
  });

  factory ClubPayment.fromJson(Map json) => ClubPayment(
        id: _str(json['transaction_id']),
        plan: _str(json['to_plan']),
        months: _int(json['to_duration_months']),
        state: _state(_str(json['payment_status'])),
        method: _str(json['payment_method']),
        payCode: _str(json['pay_code']),
        paymentUrl: _str(json['payment_url']),
        adminFee: _int(json['admin_fee']),
        total: _int(json['total_amount']),
        expiresAt: DateTime.tryParse(_str(json['expires_at'])),
        cancellable: json['is_cancellable'] == true,
      );
}

/// Label durasi di aplikasi: 1 bulan = Bulanan, 12 bulan = Tahunan.
String periodLabel(int months) => switch (months) {
      1 => 'Bulanan',
      12 => 'Tahunan',
      _ => '$months bulan',
    };

class CheckoutRepository {
  CheckoutRepository({Dio? dio}) : _dio = dio ?? ApiClient.dio;
  final Dio _dio;

  static Object? _data(Response res) =>
      res.data is Map ? (res.data as Map)['data'] : null;

  /// Null bila gagal dimuat.
  Future<PlanCatalog?> catalog() async {
    try {
      final res = await _dio.get('/membership/plan');
      final data = _data(res);
      if (res.statusCode != 200 || data is! Map) return null;
      final ctx = data['current_context'];
      return PlanCatalog(
        currentMessage: ctx is Map ? _str(ctx['message']) : '',
        plans: [
          for (final p in (data['plans'] as List?) ?? const [])
            if (p is Map) ClubPlan.fromJson(p),
        ],
      );
    } catch (_) {
      return null;
    }
  }

  /// Null bila gagal dimuat; kosong bila belum ada metode yang aktif.
  Future<List<PaymentChannel>?> channels() async {
    try {
      final res = await _dio.get('/checkout/channels');
      if (res.statusCode != 200) return null;
      final data = _data(res);
      return [
        for (final c in data is List ? data : const [])
          if (c is Map) PaymentChannel.fromJson(c),
      ];
    } catch (_) {
      return null;
    }
  }

  Future<CheckoutResult> initiate({
    required String planId,
    required String durationId,
    required String changeType,
    required String method,
  }) async {
    try {
      final res = await _dio.post('/checkout/initiate', data: {
        'plan_id': planId,
        'duration_id': durationId,
        'change_type': changeType,
        'payment_method': method,
        'use_credit': false,
      });
      final data = _data(res);
      if (res.statusCode == 409 && data is Map) {
        final id = _str(data['existing_pending_trx_id']);
        if (id.isNotEmpty) return CheckoutPending(id);
      }
      if (res.statusCode == 200 && data is Map) {
        final id = _str(data['transaction_id']);
        if (id.isNotEmpty) return CheckoutStarted(id);
      }
      return const CheckoutFailed();
    } catch (_) {
      return const CheckoutFailed();
    }
  }

  /// Null bila gagal dimuat.
  Future<ClubPayment?> payment(String id) async {
    try {
      final res = await _dio.get('/checkout/transaction/$id');
      final data = _data(res);
      if (res.statusCode != 200 || data is! Map) return null;
      return ClubPayment.fromJson(data);
    } catch (_) {
      return null;
    }
  }

  /// True bila tagihan berhasil dibatalkan.
  Future<bool> cancel(String id) async {
    try {
      final res = await _dio
          .post('/checkout/cancel/$id', data: {'cancel_reason': 'NOT_NOW'});
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}

final checkoutRepositoryProvider =
    Provider<CheckoutRepository>((_) => CheckoutRepository());

final planCatalogProvider = FutureProvider.autoDispose<PlanCatalog?>(
    (ref) => ref.watch(checkoutRepositoryProvider).catalog());

final paymentChannelsProvider =
    FutureProvider.autoDispose<List<PaymentChannel>?>(
        (ref) => ref.watch(checkoutRepositoryProvider).channels());

final clubPaymentProvider = FutureProvider.autoDispose
    .family<ClubPayment?, String>(
        (ref, id) => ref.watch(checkoutRepositoryProvider).payment(id));
