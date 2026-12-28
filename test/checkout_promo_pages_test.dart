import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/club/data/checkout_repository.dart';
import 'package:rextra_app/features/club/data/club_repository.dart';
import 'package:rextra_app/features/club/presentation/checkout_page.dart';
import 'package:rextra_app/features/club/presentation/payment_status_page.dart';
import 'package:rextra_app/features/club/presentation/token_page.dart';

import 'support/fake_adapter.dart';

/// Checkout lengkap (UX Rextra Club): top up token di checkout, kode promo
/// lewat halaman Promo REXTRA, dan batal dengan alasan.

const _basic = '4fdddcd0-3ba0-45bd-89d6-eca702b5596f';
const _basicMonthly = 'd7255c05-3096-4fc7-a8d8-92e79357b3ce';
const _checkout = '/club/checkout?plan=$_basic&duration=$_basicMonthly';

Map<String, FakeReply> _replies() => {
      'GET /membership/plan': FakeReply(200, fixture('club_catalog.json')),
      'GET /checkout/channels':
          FakeReply(200, fixture('club_channels_sample.json')),
      'GET /checkout/token-options':
          FakeReply(200, fixture('token_options.json')),
      'GET /checkout/promos': FakeReply(200, fixture('checkout_promos.json')),
      'POST /checkout/calculate':
          FakeReply(200, fixture('checkout_calculate_promo.json')),
      'POST /checkout/initiate': const FakeReply(200, {
        'data': {'transaction_id': 'TRX-CLUB-1'}
      }),
      'GET /checkout/transaction/TRX-CLUB-1':
          FakeReply(200, fixture('club_transaction_pending.json')),
      'GET /token/wallet/balance': const FakeReply(200, {
        'data': {'balance': 12}
      }),
      'GET /token/wallet/history':
          FakeReply(200, fixture('token_wallet_history.json')),
      'POST /checkout/token-calculate':
          FakeReply(200, fixture('token_calculate_promo.json')),
      'POST /checkout/token-topup': const FakeReply(200, {
        'data': {'transaction_id': 'TRX-CLUB-1'}
      }),
    };

Future<FakeAdapter> _pump(WidgetTester tester, Map<String, FakeReply> replies,
    {String at = _checkout, double width = 393}) async {
  tester.view.physicalSize = Size(width, 2600) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter(replies);
  final dio = fakeDio(adapter);
  final router = GoRouter(initialLocation: at, routes: [
    GoRoute(
        path: '/club/checkout',
        builder: (_, s) => CheckoutPage(
            planId: s.uri.queryParameters['plan'] ?? '',
            durationId: s.uri.queryParameters['duration'] ?? '')),
    GoRoute(path: '/token', builder: (_, __) => const TokenPage()),
    GoRoute(
        path: '/club/payment/:id',
        builder: (_, s) =>
            PaymentStatusPage(transactionId: s.pathParameters['id']!)),
    GoRoute(
        path: '/club/plans',
        builder: (_, __) => const Scaffold(body: Text('PLANS'))),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      clubRepositoryProvider.overrideWithValue(ClubRepository(dio: dio)),
      checkoutRepositoryProvider
          .overrideWithValue(CheckoutRepository(dio: dio)),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.first);
  await tester.pumpAndSettle();
  await tester.tap(f.first);
  await tester.pumpAndSettle();
}

Map _sent(FakeAdapter a, String path) =>
    a.bodies[a.requests.lastIndexWhere((r) => r.path == path)] as Map;

String _clubCode() =>
    ((fixture('checkout_promos.json') as Map)['data'] as List).firstWhere(
        (p) => (p['code'] as String).startsWith('QAE2ECLUB'))['code'] as String;

void main() {
  group('Checkout Club', () {
    testWidgets('top up token ikut dibeli bersama paket', (tester) async {
      final a = await _pump(tester, _replies());
      expect(find.text('Tanpa top up token'), findsOneWidget);
      await _tap(tester, find.text('Tanpa top up token'));
      expect(find.text('Pilih Paket Top up Token'), findsOneWidget);
      await _tap(tester, find.textContaining('— 10 token'));

      expect(_sent(a, '/checkout/calculate'),
          containsPair('token_bundle_package_id', isNotEmpty));
      expect(find.text('Top up 10 token'), findsOneWidget);
      await _tap(tester, find.text('QRIS'));
      await _tap(tester, find.widgetWithText(FilledButton, 'Bayar'));
      expect(_sent(a, '/checkout/initiate'),
          containsPair('token_bundle_package_id', isNotEmpty));
    });

    testWidgets('top up token bisa dibatalkan lagi', (tester) async {
      await _pump(tester, _replies());
      await _tap(tester, find.text('Tanpa top up token'));
      await _tap(tester, find.textContaining('— 10 token'));
      expect(find.text('Top up 10 token'), findsOneWidget);
      await _tap(tester, find.textContaining('— 10 token'));
      await _tap(tester, find.text('Tanpa top up token').last);
      expect(find.text('Top up 10 token'), findsNothing);
      expect(find.text('Tanpa top up token'), findsOneWidget);
    });

    testWidgets('pilih promo dari Promo REXTRA lalu bayar dengan kodenya',
        (tester) async {
      final a = await _pump(tester, _replies());
      expect(find.text('Ada 4 voucher tersedia'), findsOneWidget);
      expect(a.requests.last.path, isNot('/checkout/calculate'));

      await _tap(tester, find.text('Ada 4 voucher tersedia'));
      expect(find.text('Promo REXTRA'), findsOneWidget);
      // Promo token tidak bisa dipakai untuk paket: alasannya tertulis.
      expect(find.text('Kode ini hanya berlaku untuk top up token.'),
          findsOneWidget);

      // Filter Token: promo Club disembunyikan.
      await _tap(tester, find.widgetWithText(ChoiceChip, 'Token'));
      expect(find.text('Diskon Club QA'), findsNothing);
      expect(find.text('Hemat Token QA'), findsOneWidget);
      await _tap(tester, find.widgetWithText(ChoiceChip, 'Club'));
      expect(find.text('Hemat Token QA'), findsNothing);

      // Buka syarat lalu pakai.
      await _tap(tester, find.text('Diskon Club QA'));
      expect(find.text('Syarat dan ketentuan voucher:'), findsOneWidget);
      final card = find.ancestor(
          of: find.text('Diskon Club QA'), matching: find.byType(Material));
      await _tap(tester,
          find.descendant(of: card.first, matching: find.text('Pakai')));

      final code = _clubCode();
      expect(find.text('Promo REXTRA'), findsNothing);
      expect(_sent(a, '/checkout/calculate'), containsPair('promo_code', code));
      expect(find.text('$code • Hemat Rp3.000'), findsOneWidget);
      expect(find.text('Diskon ($code)'), findsOneWidget);
      expect(find.text('−Rp3.000'), findsOneWidget);
      expect(find.text('Kamu hemat Rp3.000 di transaksi ini'), findsOneWidget);

      await _tap(tester, find.text('QRIS'));
      await _tap(tester, find.widgetWithText(FilledButton, 'Bayar'));
      expect(_sent(a, '/checkout/initiate'), containsPair('promo_code', code));
    });

    testWidgets('kode yang tidak berlaku: alasan merah, tidak ikut dibayar',
        (tester) async {
      final r = _replies();
      r['POST /checkout/calculate'] =
          FakeReply(200, fixture('checkout_calculate_promo_invalid.json'));
      final a = await _pump(tester, r);
      await _tap(tester, find.text('Ada 4 voucher tersedia'));
      await _tap(tester, find.text('Masukkan kode promo'));
      await tester.enterText(find.byKey(const Key('promo-code')), 'murah');
      await _tap(tester, find.text('Terapkan'));
      // Server menolak: sheet tetap terbuka dengan alasannya.
      expect(find.text('Minimal pembelian Rp20.000.'), findsOneWidget);
      expect(find.text('Redeem Voucher'), findsOneWidget);

      // Kode yang berlaku menutup sheet dan halaman promo.
      a.replies['POST /checkout/calculate'] =
          FakeReply(200, fixture('checkout_calculate_promo.json'));
      await _tap(tester, find.text('Terapkan'));
      expect(find.text('Promo REXTRA'), findsNothing);
      expect(find.text('${_clubCode()} • Hemat Rp3.000'), findsOneWidget);

      // Hapus kode: kembali ke daftar voucher.
      await _tap(tester, find.byTooltip('Hapus kode promo'));
      expect(find.text('Ada 4 voucher tersedia'), findsOneWidget);
      expect(find.text('Kamu hemat Rp3.000 di transaksi ini'), findsNothing);

      // Kode yang ditolak di checkout tidak ikut dikirim saat bayar.
      a.replies['POST /checkout/calculate'] =
          FakeReply(200, fixture('checkout_calculate_promo_invalid.json'));
      await _tap(tester, find.text('Ada 4 voucher tersedia'));
      await _tap(tester, find.text('Masukkan kode promo'));
      a.replies['POST /checkout/calculate'] =
          FakeReply(200, fixture('checkout_calculate_promo.json'));
      await tester.enterText(find.byKey(const Key('promo-code')), 'murah');
      await _tap(tester, find.text('Terapkan'));
      a.replies['POST /checkout/calculate'] =
          FakeReply(200, fixture('checkout_calculate_promo_invalid.json'));
      await _tap(tester, find.text('Tanpa top up token'));
      await _tap(tester, find.textContaining('— 10 token'));
      expect(find.text('Minimal pembelian Rp20.000.'), findsOneWidget);
      expect(find.textContaining('Diskon ('), findsNothing);
      await _tap(tester, find.text('QRIS'));
      await _tap(tester, find.widgetWithText(FilledButton, 'Bayar'));
      expect(_sent(a, '/checkout/initiate').containsKey('promo_code'), isFalse);
    });

    testWidgets('promo kosong dan gagal dimuat', (tester) async {
      final r = _replies();
      r['GET /checkout/promos'] = const FakeReply(200, {'data': []});
      await _pump(tester, r);
      expect(find.text('Pilih atau masukkan kode'), findsOneWidget);
      await _tap(tester, find.text('Pilih atau masukkan kode'));
      expect(find.text('Tidak ada voucher tersedia'), findsOneWidget);
      await _tap(tester, find.widgetWithText(ChoiceChip, 'Club'));
      expect(find.text('Tidak ada voucher membership'), findsOneWidget);
      await _tap(tester, find.widgetWithText(ChoiceChip, 'Token'));
      expect(find.text('Tidak ada voucher top up token'), findsOneWidget);
    });

    testWidgets('promo gagal dimuat: coba lagi', (tester) async {
      final r = _replies();
      r['GET /checkout/promos'] = const FakeReply(500, {});
      final a = await _pump(tester, r);
      await _tap(tester, find.text('Pilih atau masukkan kode'));
      expect(find.text('Promo gagal dimuat.'), findsOneWidget);
      // Kode tetap bisa dimasukkan walau daftar gagal dimuat.
      expect(find.text('Masukkan kode promo'), findsOneWidget);
      a.replies['GET /checkout/promos'] =
          FakeReply(200, fixture('checkout_promos.json'));
      await _tap(tester, find.text('Coba lagi'));
      expect(find.text('Diskon Club QA'), findsOneWidget);
    });

    testWidgets('320 px: checkout dan promo tanpa overflow', (tester) async {
      await _pump(tester, _replies(), width: 320);
      await _tap(tester, find.text('Tanpa top up token'));
      await _tap(tester, find.textContaining('— 500 token'));
      await _tap(tester, find.text('Ada 4 voucher tersedia'));
      await _tap(tester, find.text('Diskon Club QA'));
      await _tap(
          tester,
          find.descendant(
              of: find
                  .ancestor(
                      of: find.text('Diskon Club QA'),
                      matching: find.byType(Material))
                  .first,
              matching: find.text('Pakai')));
      expect(tester.takeException(), isNull);
    });
  });

  group('Token', () {
    testWidgets('kode promo token dihitung server lalu ikut dibayar',
        (tester) async {
      final r = _replies();
      r['GET /checkout/promos'] =
          FakeReply(200, fixture('checkout_promos_token.json'));
      final a = await _pump(tester, r, at: '/token');
      expect(find.text('Kode Promo'), findsNothing); // belum ada pilihan
      await tester.enterText(find.byKey(const Key('custom-tokens')), '30');
      await tester.pumpAndSettle();
      await _tap(tester, find.textContaining('voucher tersedia'));
      expect(a.requests.last.queryParameters, {'token_amount': 30});
      final card = find.ancestor(
          of: find.text('Hemat Token QA'), matching: find.byType(Material));
      await _tap(tester,
          find.descendant(of: card.first, matching: find.text('Pakai')));

      final tok = _sent(a, '/checkout/token-calculate');
      expect(tok['token_amount'], 30);
      expect(find.textContaining('Hemat Rp5.000'), findsOneWidget);
      expect(find.text('−Rp5.000'), findsOneWidget);
      await _tap(tester, find.text('QRIS'));
      expect(find.text('Rp25.500'), findsOneWidget); // 27.000 − 5.000 + 3.500
      await _tap(tester, find.widgetWithText(FilledButton, 'Bayar'));
      expect(_sent(a, '/checkout/token-topup'),
          containsPair('promo_code', startsWith('QAE2ETOK')));
    });
  });

  group('Batal', () {
    testWidgets('alasan lain wajib ditulis, lalu dikirim bersama catatannya',
        (tester) async {
      final r = _replies();
      r['POST /checkout/cancel/TRX-CLUB-1'] = const FakeReply(500, {});
      final a = await _pump(tester, r, at: '/club/payment/TRX-CLUB-1');
      await _tap(tester, find.text('Batalkan pembayaran'));
      // "Lanjutkan pembayaran" menutup tanpa membatalkan.
      await _tap(tester, find.text('Lanjutkan pembayaran'));
      expect(a.requests.any((q) => q.path.contains('/cancel/')), isFalse);

      await _tap(tester, find.text('Batalkan pembayaran'));
      await _tap(tester, find.text('Pilih alasan pembatalan'));
      await _tap(tester, find.text('Alasan lain'));
      final confirm =
          find.widgetWithText(FilledButton, 'Konfirmasi pembatalan');
      await tester.enterText(find.byKey(const Key('cancel-note')), 'abc');
      await tester.pump();
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tester.enterText(
          find.byKey(const Key('cancel-note')), 'Saya akan membayar nanti.');
      await tester.pump();

      // Gagal: sheet tetap terbuka di tahap 2.
      await _tap(tester, confirm);
      expect(
          find.text('Gagal membatalkan transaksi. Coba lagi.'), findsOneWidget);
      expect(find.text('Pilih alasan pembatalan'), findsOneWidget);

      a.replies['POST /checkout/cancel/TRX-CLUB-1'] =
          const FakeReply(200, {'data': null});
      a.replies['GET /checkout/transaction/TRX-CLUB-1'] =
          FakeReply(200, fixture('checkout_transaction_cancelled.json'));
      await _tap(tester, confirm);
      expect(_sent(a, '/checkout/cancel/TRX-CLUB-1'), {
        'cancel_reason': 'OTHER',
        'cancel_note': 'Saya akan membayar nanti.',
      });
      expect(find.text('Pembayaran dibatalkan'), findsOneWidget);
      expect(
          find.textContaining(
              'Alasan pembatalan: Alasan lain — Saya akan membayar nanti.'),
          findsOneWidget);
    });
  });
}
