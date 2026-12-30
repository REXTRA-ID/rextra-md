/// Riwayat Transaksi Rextra Club dan token (UX Rextra Club 23–24).
library;

int _int(Object? v) => v is num ? v.toInt() : 0;
String _str(Object? v) => v is String ? v : '';
DateTime? _time(Object? v) => DateTime.tryParse(_str(v));

/// Status yang dilihat pengguna. "Gagal" mencakup tagihan yang kedaluwarsa;
/// "Dibatalkan" hanya untuk pembatalan oleh pengguna.
enum TransactionStatus {
  success('Berhasil', 'success'),
  pending('Menunggu Pembayaran', 'pending'),
  failed('Gagal', 'failed'),
  cancelled('Dibatalkan', 'cancelled');

  const TransactionStatus(this.label, this.code);
  final String label;

  /// Nilai `state` untuk filter di `GET /checkout/transactions`.
  final String code;

  /// Status dari `payment_status`; tagihan yang lewat batas bayar tidak bisa
  /// dibayar lagi walau server belum menandainya kedaluwarsa.
  static TransactionStatus from(
          String paymentStatus, DateTime? expiresAt, DateTime now) =>
      switch (paymentStatus.toLowerCase()) {
        'paid' => success,
        'failed' || 'expired' => failed,
        'cancelled' || 'canceled' => cancelled,
        _ when expiresAt != null && !expiresAt.isAfter(now) => failed,
        _ => pending,
      };
}

/// Kategori di Riwayat Transaksi. Paket yang dibeli bersama token muncul di
/// Club dan Token.
enum TransactionCategory {
  all(null, 'Semua'),
  club('club', 'Club'),
  token('token', 'Token');

  const TransactionCategory(this.code, this.label);
  final String? code;
  final String label;
}

enum TransactionItemKind { membership, token }

/// Satu item transaksi: paket Rextra Club atau token.
class TransactionItem {
  final TransactionItemKind kind;
  final String name;

  /// Mis. "Durasi 1 bulan" atau "25 token".
  final String description;
  final int price;

  const TransactionItem({
    required this.kind,
    required this.name,
    required this.description,
    this.price = 0,
  });

  factory TransactionItem.fromJson(Map json) => TransactionItem(
        kind: _str(json['type']) == 'membership'
            ? TransactionItemKind.membership
            : TransactionItemKind.token,
        name: _str(json['name']),
        description: _str(json['description']),
        price: _int(json['price']),
      );

  String get title => name;
  String get subtitle => description;

  /// Nama di Detail Transaksi: pembelian pertama ditandai "Membership Baru";
  /// upgrade, downgrade, dan perpanjangan sudah bernama lengkap dari server.
  String titleFor(String changeType) =>
      kind == TransactionItemKind.membership &&
              changeType == 'PEMBELIAN_BARU' &&
              !name.contains('—')
          ? 'Membership Baru — $name'
          : name;

  String get detailSubtitle =>
      kind == TransactionItemKind.token ? 'Total $description' : description;
}

/// Satu baris di Riwayat Transaksi (`GET /checkout/transactions`).
class TransactionSummary {
  final String id;
  final String changeType;
  final String paymentStatus;
  final int total;

  /// Paling banyak dua item.
  final List<TransactionItem> items;
  final DateTime? createdAt;
  final DateTime? paidAt;
  final DateTime? expiresAt;

  const TransactionSummary({
    required this.id,
    this.changeType = '',
    required this.paymentStatus,
    this.total = 0,
    this.items = const [],
    this.createdAt,
    this.paidAt,
    this.expiresAt,
  });

  factory TransactionSummary.fromJson(Map json) => TransactionSummary(
        id: _str(json['transaction_id']),
        changeType: _str(json['change_type']),
        paymentStatus: _str(json['payment_status']),
        total: _int(json['total_amount']),
        items: [
          for (final i in (json['items'] is List ? json['items'] as List : []))
            if (i is Map) TransactionItem.fromJson(i),
        ],
        createdAt: _time(json['created_at']),
        paidAt: _time(json['paid_at']),
        expiresAt: _time(json['expires_at']),
      );

  TransactionStatus statusAt(DateTime now) =>
      TransactionStatus.from(paymentStatus, expiresAt, now);

  TransactionStatus get status => statusAt(DateTime.now());

  /// Waktu bayar untuk transaksi berhasil, selain itu waktu dibuat.
  DateTime? get shownAt => paidAt ?? createdAt;
}

/// Satu halaman Riwayat Transaksi.
class TransactionPage {
  final List<TransactionSummary> items;
  final int total;
  const TransactionPage({required this.items, required this.total});
}

/// Isi transaksi yang diulang (`POST /checkout/repeat/:id`).
class RepeatOrder {
  final String changeType;
  final String? planId;
  final String? durationId;
  final String? bundleId;
  final String? promoCode;

  /// Kode promo transaksi lama sudah tidak berlaku.
  final bool promoExpired;

  /// Token yang dibeli, juga bila jumlahnya bebas.
  final int tokenAmount;

  /// Paket dan durasinya masih dijual.
  final bool planAvailable;

  /// False bila paket token lama sudah tidak dijual (lalu tidak dibawa).
  final bool bundleAvailable;

  /// Tagihan yang masih menunggu dibayar; tagihan baru belum bisa dibuat.
  final String? pendingId;

  const RepeatOrder({
    required this.changeType,
    this.planId,
    this.durationId,
    this.bundleId,
    this.promoCode,
    this.promoExpired = false,
    this.tokenAmount = 0,
    this.planAvailable = false,
    this.bundleAvailable = true,
    this.pendingId,
  });

  factory RepeatOrder.fromJson(Map json) {
    String? opt(String k) => _str(json[k]).isEmpty ? null : _str(json[k]);
    return RepeatOrder(
      changeType: _str(json['change_type']),
      planId: opt('plan_id'),
      durationId: opt('duration_id'),
      bundleId: opt('token_bundle_package_id'),
      promoCode: opt('promo_code'),
      promoExpired: json['promo_expired'] == true,
      tokenAmount: _int(json['token_amount']),
      planAvailable: json['plan_available'] == true,
      bundleAvailable: json['bundle_available'] != false,
      pendingId: opt('pending_transaction_id'),
    );
  }

  bool get isTokenTopup => changeType == 'TOKEN_TOPUP' || planId == null;
}

/// Nomor bantuan REXTRA (keputusan pengguna, 2026-12-28).
const supportPhone = '08133887458';

/// Chat WhatsApp ke bantuan REXTRA, dengan ID transaksi atau [message] bila ada.
Uri supportWhatsApp({String? transactionId, String? message}) => Uri.https(
      'wa.me',
      '/62${supportPhone.substring(1)}',
      {
        'text': message ??
            (transactionId == null
                ? 'Halo REXTRA, saya butuh bantuan.'
                : 'Halo REXTRA, saya butuh bantuan untuk transaksi $transactionId.'),
      },
    );
