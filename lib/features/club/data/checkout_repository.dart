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

  /// Benefit paket dari server (slide REXTRA Club); kosong bila belum ada.
  final List<String> benefits;

  const ClubPlan({
    required this.id,
    required this.name,
    required this.label,
    required this.ctaLabel,
    required this.changeType,
    required this.isCurrent,
    required this.prices,
    this.benefits = const [],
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
      benefits: [
        for (final b in (json['plan_benefits'] as List?) ?? const [])
          if (b is String && b.isNotEmpty) b,
      ],
    );
  }

  /// Pindah paket di tengah masa aktif: sisa hari paket lama menjadi kredit
  /// yang dihitung server (`POST /checkout/calculate`).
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

  /// Batas nominal dari server; 0 = tanpa batas.
  final int minAmount;
  final int maxAmount;

  /// Tagihan disetujui di aplikasi e-wallet milik nomor HP ini (OVO), jadi
  /// nomornya wajib diisi dan tidak ada halaman bayar.
  final bool needsPhone;
  const PaymentChannel(
      {required this.code,
      required this.name,
      required this.group,
      required this.adminFee,
      this.minAmount = 0,
      this.maxAmount = 0,
      this.needsPhone = false});

  factory PaymentChannel.fromJson(Map json) => PaymentChannel(
        code: _str(json['code']),
        name: _str(json['name']),
        group: _str(json['group']),
        adminFee: _int(json['admin_fee']),
        minAmount: _int(json['min_amount']),
        maxAmount: _int(json['max_amount']),
        needsPhone: json['needs_phone'] == true,
      );

  bool allows(int amount) =>
      (minAmount <= 0 || amount >= minAmount) &&
      (maxAmount <= 0 || amount <= maxAmount);
}

/// Nama metode untuk kode Xendit, mis. `BRI_VIRTUAL_ACCOUNT`.
String methodName(String code) {
  const names = {
    'SHOPEEPAY': 'ShopeePay',
    'LINKAJA': 'LinkAja',
    'GOPAY': 'GoPay',
  };
  final known = names[code];
  if (known != null) return known;
  const va = '_VIRTUAL_ACCOUNT';
  if (code.endsWith(va)) {
    return '${code.substring(0, code.length - va.length)} Virtual Account';
  }
  return code;
}

/// Hasil `POST /checkout/calculate` untuk pindah paket.
sealed class SwitchQuote {
  const SwitchQuote();
}

class SwitchQuoted extends SwitchQuote {
  /// Harga paket tujuan.
  final int price;

  /// Nilai sisa hari paket yang sedang aktif.
  final int credit;
  final int remainingDays;
  final int total;
  const SwitchQuoted(
      {required this.price,
      required this.credit,
      required this.remainingDays,
      required this.total});
}

/// Server menolak pindah paket ini, mis. kredit sudah melebihi harganya.
class SwitchRefused extends SwitchQuote {
  final String message;
  const SwitchRefused(this.message);
}

class SwitchUnavailable extends SwitchQuote {
  const SwitchUnavailable();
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

  /// Isi kode QR untuk QRIS; kosong untuk metode lain.
  final String qrString;
  final int adminFee;
  final int total;
  final DateTime? expiresAt;
  final bool cancellable;

  /// PEMBELIAN_BARU, RENEWAL, UPGRADE, DOWNGRADE, atau TOKEN_TOPUP.
  final String changeType;

  /// Token yang dibeli (TOKEN_TOPUP).
  final int tokenAmount;

  bool get isTokenTopup => changeType == 'TOKEN_TOPUP';

  const ClubPayment({
    required this.id,
    required this.plan,
    required this.months,
    required this.state,
    required this.method,
    required this.payCode,
    required this.paymentUrl,
    this.qrString = '',
    required this.adminFee,
    required this.total,
    required this.expiresAt,
    required this.cancellable,
    this.changeType = '',
    this.tokenAmount = 0,
  });

  factory ClubPayment.fromJson(Map json) => ClubPayment(
        id: _str(json['transaction_id']),
        plan: _str(json['to_plan']),
        months: _int(json['to_duration_months']),
        state: _state(_str(json['payment_status'])),
        method: _str(json['payment_method']),
        payCode: _str(json['pay_code']),
        paymentUrl: _str(json['payment_url']),
        qrString: _str(json['qr_string']),
        adminFee: _int(json['admin_fee']),
        total: _int(json['total_amount']),
        expiresAt: DateTime.tryParse(_str(json['expires_at'])),
        cancellable: json['is_cancellable'] == true,
        changeType: _str(json['change_type']),
        tokenAmount: _int(json['token_amount']),
      );
}

/// Paket token dengan jumlah dan harga tetap.
class TokenBundle {
  final String id;
  final String name;
  final int tokens;
  final int price;

  /// Label dari admin, mis. "Hemat"; kosong bila tidak ada.
  final String label;
  const TokenBundle(
      {required this.id,
      required this.name,
      required this.tokens,
      required this.price,
      this.label = ''});

  factory TokenBundle.fromJson(Map json) => TokenBundle(
        id: _str(json['id']),
        name: _str(json['name']),
        tokens: _int(json['token_amount']),
        price: _int(json['price_rp']),
        label: _str(json['label']),
      );

  int get pricePerToken => tokens > 0 ? (price / tokens).round() : 0;
}

/// Beli [from]..[to] token sekaligus (to 0 = tanpa batas atas): harga per
/// token [price].
class TokenTier {
  final int from;
  final int to;
  final int price;
  const TokenTier(this.from, this.to, this.price);
}

/// Pilihan di halaman Token: paket, harga bertingkat untuk jumlah lain,
/// batas jumlah, dan biaya admin. Harga di sini hanya untuk ditampilkan;
/// server yang menentukan tagihan.
class TokenOptions {
  final List<TokenBundle> bundles;
  final List<TokenTier> tiers;
  final int minTokens;
  final int maxTokens;
  final int adminFee;
  const TokenOptions(
      {required this.bundles,
      required this.tiers,
      required this.minTokens,
      required this.maxTokens,
      required this.adminFee});

  factory TokenOptions.fromJson(Map json) => TokenOptions(
        bundles: [
          for (final b in (json['bundles'] as List? ?? const []))
            if (b is Map) TokenBundle.fromJson(b),
        ],
        tiers: [
          for (final t in (json['tiers'] as List? ?? const []))
            if (t is Map)
              TokenTier(_int(t['from_tokens']), _int(t['to_tokens']),
                  _int(t['price_per_token'])),
        ],
        minTokens: _int(json['min_tokens']),
        maxTokens: _int(json['max_tokens']),
        adminFee: _int(json['admin_fee']),
      );

  /// Harga per token untuk [n] token sekali beli; 0 bila di luar tier.
  int pricePerToken(int n) {
    for (final t in tiers) {
      if (n >= t.from && (t.to == 0 || n <= t.to)) return t.price;
    }
    return 0;
  }

  int priceFor(int n) => n * pricePerToken(n);
}

/// Satu baris riwayat token.
class TokenHistoryEntry {
  final int amount;
  final bool incoming;
  final String description;
  final DateTime? at;
  const TokenHistoryEntry(
      {required this.amount,
      required this.incoming,
      required this.description,
      this.at});

  factory TokenHistoryEntry.fromJson(Map json) => TokenHistoryEntry(
        amount: _int(json['amount']),
        incoming: _str(json['direction']) == 'IN',
        description: _str(json['description']),
        at: DateTime.tryParse(_str(json['occurred_at']))?.toLocal(),
      );
}

/// Nomor HP Indonesia seperti yang biasa diketik (0812..., 62812...,
/// +62 812-...) menjadi +62812...; null bila bukan nomor HP.
String? normalizePhone(String input) {
  var d = input.trim().replaceAll(RegExp(r'[\s.-]'), '');
  if (d.startsWith('+')) d = d.substring(1);
  if (d.startsWith('62')) {
    d = d.substring(2);
  } else if (d.startsWith('0')) {
    d = d.substring(1);
  }
  return RegExp(r'^8\d{8,11}$').hasMatch(d) ? '+62$d' : null;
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

  /// Nomor HP di profil (`/auth/me`), untuk mengisi awal nomor OVO.
  Future<String?> profilePhone() async {
    try {
      final data = _data(await _dio.get('/auth/me'));
      final info = data is Map ? data['personal_info'] : null;
      final phone = info is Map ? _str(info['phone_number']).trim() : '';
      return phone.isEmpty ? null : phone;
    } catch (_) {
      return null;
    }
  }

  /// Null bila gagal dimuat.
  Future<TokenOptions?> tokenOptions() async {
    try {
      final res = await _dio.get('/checkout/token-options');
      final data = _data(res);
      if (res.statusCode != 200 || data is! Map) return null;
      return TokenOptions.fromJson(data);
    } catch (_) {
      return null;
    }
  }

  /// Null bila gagal dimuat.
  Future<int?> tokenBalance() async {
    try {
      final res = await _dio.get('/token/wallet/balance');
      final data = _data(res);
      if (res.statusCode != 200 || data is! Map) return null;
      return _int(data['balance']);
    } catch (_) {
      return null;
    }
  }

  /// Terbaru dulu; null bila gagal dimuat.
  Future<List<TokenHistoryEntry>?> tokenHistory({int limit = 10}) async {
    try {
      final res = await _dio.get('/token/wallet/history',
          queryParameters: {'page': 1, 'limit': limit});
      final data = _data(res);
      if (res.statusCode != 200 || data is! List) return null;
      return [
        for (final e in data)
          if (e is Map) TokenHistoryEntry.fromJson(e)
      ];
    } catch (_) {
      return null;
    }
  }

  /// Beli paket [bundleId] atau [tokens] token (bukan keduanya).
  Future<CheckoutResult> topup({
    String? bundleId,
    int? tokens,
    required String method,
    String? phone,
  }) async {
    try {
      return _started(await _dio.post('/checkout/token-topup', data: {
        if (bundleId != null) 'bundle_id': bundleId,
        if (tokens != null) 'token_amount': tokens,
        'payment_method': method,
        if (phone != null) 'phone_number': phone,
      }));
    } catch (_) {
      return const CheckoutFailed();
    }
  }

  static CheckoutResult _started(Response res) {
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
  }

  Future<CheckoutResult> initiate({
    required String planId,
    required String durationId,
    required String changeType,
    required String method,
    String? phone,
  }) async {
    try {
      return _started(await _dio.post('/checkout/initiate', data: {
        'plan_id': planId,
        'duration_id': durationId,
        'change_type': changeType,
        'payment_method': method,
        if (phone != null) 'phone_number': phone,
      }));
    } catch (_) {
      return const CheckoutFailed();
    }
  }

  /// Kredit sisa hari dan total untuk pindah ke paket dan durasi ini.
  Future<SwitchQuote> calculate(
      {required String planId, required String durationId}) async {
    try {
      final res = await _dio.post('/checkout/calculate',
          data: {'plan_id': planId, 'duration_id': durationId});
      final data = _data(res);
      if (res.statusCode == 200 && data is Map) {
        return SwitchQuoted(
          price: _int(data['membership_price']),
          credit: _int(data['duration_credit']),
          remainingDays: _int(data['remaining_days']),
          total: _int(data['total_amount']),
        );
      }
      final body = res.data;
      final message = body is Map ? _str(body['error']) : '';
      if (res.statusCode == 400 && message.isNotEmpty) {
        return SwitchRefused(message);
      }
      return const SwitchUnavailable();
    } catch (_) {
      return const SwitchUnavailable();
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

/// Kredit dan total pindah paket untuk (planId, durationId).
final switchQuoteProvider = FutureProvider.autoDispose
    .family<SwitchQuote, (String, String)>((ref, key) => ref
        .watch(checkoutRepositoryProvider)
        .calculate(planId: key.$1, durationId: key.$2));

final tokenOptionsProvider = FutureProvider.autoDispose<TokenOptions?>(
    (ref) => ref.watch(checkoutRepositoryProvider).tokenOptions());

final tokenBalanceProvider = FutureProvider.autoDispose<int?>(
    (ref) => ref.watch(checkoutRepositoryProvider).tokenBalance());

final tokenHistoryProvider =
    FutureProvider.autoDispose<List<TokenHistoryEntry>?>(
        (ref) => ref.watch(checkoutRepositoryProvider).tokenHistory());
