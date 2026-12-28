import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/club/data/checkout_repository.dart';

import 'support/fake_adapter.dart';

/// Kode promo, top up token di checkout Club, dan alasan batal: data dari
/// respons asli backend (test/fixtures).
void main() {
  CheckoutRepository repo(FakeAdapter a) => CheckoutRepository(dio: fakeDio(a));

  test('daftar promo dibaca lengkap dan dikirim untuk pembelian ini', () async {
    final a = FakeAdapter({
      'GET /checkout/promos': FakeReply(200, fixture('checkout_promos.json')),
    });
    final list = (await repo(a)
        .promos(const PromoQuery(planId: 'p1', durationId: 'd1')))!;
    expect(a.requests.single.queryParameters,
        {'plan_id': 'p1', 'duration_id': 'd1'});

    final club = list.firstWhere((p) => p.code.startsWith('QAE2ECLUB'));
    expect(club.scope, PromoScope.club);
    expect(club.typeLabel, 'Diskon');
    expect(club.valueLabel, '10%');
    expect(club.remaining, 50);
    expect(club.endsAt, isNotNull);
    expect(club.eligible, isTrue);
    expect(club.discount, 3000);

    final token = list.firstWhere((p) => p.code.startsWith('QAE2ETOK'));
    expect(token.scope, PromoScope.token);
    expect(token.typeLabel, 'Potongan');
    expect(token.valueLabel, '5rb');
    expect(token.eligible, isFalse);
    expect(token.reason, 'Kode ini hanya berlaku untuk top up token.');
    expect(token.terms, contains('Minimal pembelian Rp20.000'));
    expect(token.remaining, isNull);

    final global = list.firstWhere((p) => p.code == 'HEMAT10');
    expect(global.scope, PromoScope.all);
    expect(global.valueLabel, '10rb');
    expect(list.firstWhere((p) => p.code == 'REXTRACLUB').terms,
        contains('Potongan maksimal Rp50.000'));

    // Filter Club dan Token di halaman Promo REXTRA.
    expect(club.shownIn(PromoScope.club), isTrue);
    expect(club.shownIn(PromoScope.token), isFalse);
    expect(global.shownIn(PromoScope.token), isTrue);
    expect(token.shownIn(PromoScope.all), isTrue);
  });

  test('nilai potongan ditulis singkat', () {
    expect(shortRupiah(10000), '10rb');
    expect(shortRupiah(2500), '2,5rb');
    expect(shortRupiah(1500000), '1,5jt');
    expect(shortRupiah(750), 'Rp750');
  });

  test('checkout menghitung paket, top up token, dan kode promo', () async {
    final a = FakeAdapter({
      'POST /checkout/calculate':
          FakeReply(200, fixture('checkout_calculate_promo.json')),
    });
    final q = await repo(a).calculate(
        planId: 'p1', durationId: 'd1', bundleId: 'b10', promoCode: 'kode');
    expect(a.bodies.single, {
      'plan_id': 'p1',
      'duration_id': 'd1',
      'token_bundle_package_id': 'b10',
      'promo_code': 'kode',
    });
    q as CheckoutQuoted;
    expect(q.price, 30000);
    expect(q.tokenPrice, 9500);
    expect(q.discount, 3000);
    expect(q.total, 36500);
    expect(q.promoCode, startsWith('QAE2ECLUB'));
    expect(q.promoError, isEmpty);
  });

  test('kode yang tidak berlaku dijelaskan tanpa potongan', () async {
    final a = FakeAdapter({
      'POST /checkout/calculate':
          FakeReply(200, fixture('checkout_calculate_promo_invalid.json')),
    });
    final q =
        await repo(a).calculate(planId: 'p1', durationId: 'd1', promoCode: 'X')
            as CheckoutQuoted;
    expect(q.discount, 0);
    expect(q.promoCode, isEmpty);
    expect(q.promoError, 'Minimal pembelian Rp20.000.');
  });

  test('harga token dengan promo dihitung server', () async {
    final a = FakeAdapter({
      'POST /checkout/token-calculate':
          FakeReply(200, fixture('token_calculate_promo.json')),
    });
    final q = (await repo(a).tokenQuote(tokens: 30, promoCode: 'kode'))!;
    expect(a.bodies.single, {'token_amount': 30, 'promo_code': 'kode'});
    expect(q.price, 27000);
    expect(q.discount, 5000);
    expect(q.fee, 3500);
    expect(q.total, 25500);
    expect(q.promoCode, startsWith('QAE2ETOK'));
  });

  test('beli paket dan token mengirim paket token dan kode promo', () async {
    final a = FakeAdapter({
      'POST /checkout/initiate': const FakeReply(200, {
        'data': {'transaction_id': 'TRX1'}
      }),
      'POST /checkout/token-topup': const FakeReply(200, {
        'data': {'transaction_id': 'TRX2'}
      }),
    });
    await repo(a).initiate(
        planId: 'p1',
        durationId: 'd1',
        changeType: 'PEMBELIAN_BARU',
        method: 'QRIS',
        bundleId: 'b10',
        promoCode: 'HEMAT10');
    expect(a.bodies.first, containsPair('token_bundle_package_id', 'b10'));
    expect(a.bodies.first, containsPair('promo_code', 'HEMAT10'));
    await repo(a).topup(tokens: 30, method: 'QRIS', promoCode: 'TOK');
    expect(a.bodies.last, containsPair('promo_code', 'TOK'));
  });

  test('batal mengirim alasan, dan alasannya terbaca di transaksi', () async {
    final a = FakeAdapter({
      'POST /checkout/cancel/TRX1': const FakeReply(200, {'data': null}),
      'GET /checkout/transaction/TRX1':
          FakeReply(200, fixture('checkout_transaction_cancelled.json')),
    });
    expect(
        await repo(a).cancel('TRX1',
            reason: CancelReason.other, note: 'Saya akan membayar nanti.'),
        isTrue);
    expect(a.bodies.single,
        {'cancel_reason': 'OTHER', 'cancel_note': 'Saya akan membayar nanti.'});
    final p = (await repo(a).payment('TRX1'))!;
    expect(p.state, PaymentState.canceled);
    expect(p.cancelReason, CancelReason.other);
    expect(p.cancelReasonText, 'Alasan lain — Saya akan membayar nanti.');
    expect(CancelReason.budget.label, 'Budget tidak mencukupi');
  });
}
