import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/club/data/checkout_repository.dart';

import 'support/fake_adapter.dart';

/// Riwayat Transaksi (UX Rextra Club 23–24): data dari respons asli backend
/// (test/fixtures).
void main() {
  CheckoutRepository repo(FakeAdapter a) => CheckoutRepository(dio: fakeDio(a));

  test('daftar transaksi dibaca lengkap, terbaru dulu', () async {
    final a = FakeAdapter({
      'GET /checkout/transactions':
          FakeReply(200, fixture('checkout_transactions.json')),
    });
    final page = (await repo(a).transactions())!;
    expect(a.requests.single.queryParameters, {'page': 0, 'page_size': 20});
    expect(page.total, 3);
    expect(page.items.map((t) => t.id),
        ['TRX-20261228-Q183', 'TRX-20261228-Z8BB', 'TRX-20261228-CL4E']);

    final plan = page.items[0];
    expect(plan.status, TransactionStatus.success);
    expect(plan.total, 33500);
    expect(plan.paidAt, DateTime.utc(2026, 12, 28, 15, 48, 2));
    expect(plan.shownAt, plan.paidAt);
    expect(plan.items.single.title, 'REXTRA Club Basic');
    expect(plan.items.single.subtitle, 'Durasi 1 bulan');

    final combined = page.items[2];
    expect(combined.status, TransactionStatus.cancelled);
    expect(combined.shownAt, DateTime.utc(2026, 12, 28, 15, 47, 50));
    expect(combined.items.map((i) => i.kind),
        [TransactionItemKind.membership, TransactionItemKind.token]);
  });

  test('kategori dan kata kunci dikirim ke server', () async {
    final a = FakeAdapter({
      'GET /checkout/transactions':
          FakeReply(200, fixture('checkout_transactions_token.json')),
    });
    await repo(a).transactions(
        category: TransactionCategory.token, search: '  Z8BB ', page: 1);
    expect(a.requests.single.queryParameters,
        {'page': 1, 'page_size': 20, 'category': 'token', 'search': 'Z8BB'});
  });

  test('belum ada transaksi: data null dibaca sebagai daftar kosong', () async {
    final a = FakeAdapter({
      'GET /checkout/transactions':
          FakeReply(200, fixture('checkout_transactions_empty.json')),
    });
    final page = (await repo(a).transactions())!;
    expect(page.items, isEmpty);
    expect(page.total, 0);
  });

  test('gagal dimuat: null', () async {
    final a = FakeAdapter({
      'GET /checkout/transactions': const FakeReply(500, {'success': false}),
    });
    expect(await repo(a).transactions(), isNull);
  });

  test('status: kedaluwarsa dan tagihan lewat batas waktu jadi Gagal', () {
    final now = DateTime.utc(2026, 12, 28, 12);
    TransactionSummary row(String status, DateTime? expires) =>
        TransactionSummary.fromJson({
          'transaction_id': 'TRX-1',
          'payment_status': status,
          if (expires != null) 'expires_at': expires.toIso8601String(),
        });
    expect(row('pending', now.add(const Duration(hours: 1))).statusAt(now),
        TransactionStatus.pending);
    expect(
        row('pending', now.subtract(const Duration(minutes: 1))).statusAt(now),
        TransactionStatus.failed);
    expect(row('expired', null).statusAt(now), TransactionStatus.failed);
    expect(row('failed', null).statusAt(now), TransactionStatus.failed);
    expect(row('cancelled', null).statusAt(now), TransactionStatus.cancelled);
    expect(TransactionStatus.success.label, 'Berhasil');
    expect(TransactionStatus.pending.label, 'Menunggu Pembayaran');
    expect(TransactionStatus.failed.label, 'Gagal');
    expect(TransactionStatus.cancelled.label, 'Dibatalkan');
  });

  test('nama item mengikuti konteks pembelian (UX 24 opsi 1)', () {
    TransactionItem item(String type, String name, String desc) =>
        TransactionItem.fromJson(
            {'type': type, 'name': name, 'description': desc, 'price': 1});
    expect(
        item('membership', 'REXTRA Club Basic', 'Durasi 1 bulan')
            .titleFor('PEMBELIAN_BARU'),
        'Membership Baru — REXTRA Club Basic');
    expect(
        item('membership', 'Upgrade Membership — Basic → Max',
                'Durasi 12 bulan')
            .titleFor('UPGRADE'),
        'Upgrade Membership — Basic → Max');
    final token = item('token_topup', 'Top up REXTRA Token', '25 token');
    expect(token.titleFor('TOKEN_TOPUP'), 'Top up REXTRA Token');
    expect(token.detailSubtitle, 'Total 25 token');
    expect(
        item('membership', 'REXTRA Club Basic', 'Durasi 1 bulan')
            .detailSubtitle,
        'Durasi 1 bulan');
  });

  test('detail transaksi: item, rincian biaya, dan waktu', () async {
    final a = FakeAdapter({
      'GET /checkout/transaction/TRX-20261228-CL4E': FakeReply(
          200, fixture('checkout_transaction_cancelled_combined.json')),
      'GET /checkout/transaction/TRX-20261228-Q183':
          FakeReply(200, fixture('checkout_transaction_paid_plan.json')),
    });
    final c = (await repo(a).payment('TRX-20261228-CL4E'))!;
    expect(c.items.map((i) => i.price), [30000, 9500]);
    expect(c.subtotal, 39500);
    expect(c.discount, 0);
    expect(c.repeatable, isTrue);
    expect(c.createdAt, DateTime.utc(2026, 12, 28, 15, 47, 50));
    expect(c.paidAt, isNull);
    expect(c.cancelReasonText, 'Budget tidak mencukupi');

    final p = (await repo(a).payment('TRX-20261228-Q183'))!;
    expect(p.paidAt, DateTime.utc(2026, 12, 28, 15, 48, 2));
    expect(p.repeatable, isFalse);
    expect(p.items.single.titleFor(p.changeType),
        'Membership Baru — REXTRA Club Basic');
  });

  test('ulangi transaksi: paket, durasi, dan token yang sama', () async {
    final a = FakeAdapter({
      'POST /checkout/repeat/TRX-20261228-CL4E':
          FakeReply(200, fixture('checkout_repeat.json')),
      'POST /checkout/repeat/TRX-20261228-Q183':
          FakeReply(400, fixture('checkout_repeat_refused.json')),
    });
    final r = (await repo(a).repeat('TRX-20261228-CL4E'))!;
    expect(r.planId, '4fdddcd0-3ba0-45bd-89d6-eca702b5596f');
    expect(r.durationId, 'd7255c05-3096-4fc7-a8d8-92e79357b3ce');
    expect(r.bundleId, 'dddebcb6-7cfa-4dc1-b0c8-0be4af9bed6e');
    expect(r.promoCode, isNull);
    expect(r.promoExpired, isFalse);
    expect(r.isTokenTopup, isFalse);
    expect(await repo(a).repeat('TRX-20261228-Q183'), isNull);
  });

  test('filter status dikirim sebagai state', () async {
    final a = FakeAdapter({
      'GET /checkout/transactions':
          FakeReply(200, fixture('checkout_transactions.json')),
    });
    await repo(a).transactions(status: TransactionStatus.failed);
    expect(a.requests.single.queryParameters['state'], 'failed');
    await repo(a).transactions(status: TransactionStatus.success);
    expect(a.requests.last.queryParameters['state'], 'success');
    await repo(a).transactions();
    expect(a.requests.last.queryParameters.containsKey('state'), isFalse);
  });

  test('ulangi top up: jumlah token dan tagihan yang masih menunggu', () async {
    final a = FakeAdapter({
      'POST /checkout/repeat/T1':
          FakeReply(200, fixture('checkout_repeat_token.json')),
      'POST /checkout/repeat/T2':
          FakeReply(200, fixture('checkout_repeat_pending.json')),
      'POST /checkout/repeat/T3':
          FakeReply(200, fixture('checkout_repeat.json')),
    });
    final t = (await repo(a).repeat('T1'))!;
    expect(t.isTokenTopup, isTrue);
    expect(t.tokenAmount, 37);
    expect(t.bundleId, isNull);
    expect(t.bundleAvailable, isTrue);
    expect(t.pendingId, isNull);
    expect((await repo(a).repeat('T2'))!.pendingId, 'TRX-20261228-ECKH');
    final plan = (await repo(a).repeat('T3'))!;
    expect(plan.isTokenTopup, isFalse);
  });

  test('faktur: tautan unduh dan kirim ke email', () async {
    final a = FakeAdapter({
      'POST /checkout/transaction/T1/invoice-link':
          FakeReply(200, fixture('checkout_invoice_link.json')),
      'POST /checkout/transaction/T2/invoice-link':
          FakeReply(400, fixture('checkout_invoice_link_refused.json')),
      'POST /checkout/transaction/T1/invoice-email':
          FakeReply(200, fixture('checkout_invoice_email.json')),
      'POST /checkout/transaction/T2/invoice-email':
          const FakeReply(500, {'success': false}),
    });
    final link = await repo(a).invoiceLink('T1');
    expect(
        link,
        startsWith(
            'http://localhost:8090/api/v1/checkout/invoice/download?token='));
    expect(await repo(a).invoiceLink('T2'), isNull);
    expect(await repo(a).emailInvoice('T1'), startsWith('qa-e2e-invoice-'));
    expect(await repo(a).emailInvoice('T2'), isNull);
  });

  test('Hubungi Bantuan: WhatsApp REXTRA dengan ID transaksi', () {
    final uri = supportWhatsApp(transactionId: 'TRX-1');
    expect(uri.host, 'wa.me');
    expect(uri.path, '/628133887458');
    expect(uri.queryParameters['text'], contains('TRX-1'));
  });
}
