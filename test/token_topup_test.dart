import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/panduan/guide_content.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/club/data/checkout_repository.dart';
import 'package:rextra_app/features/club/data/club_repository.dart';
import 'package:rextra_app/features/club/presentation/payment_status_page.dart';
import 'package:rextra_app/features/club/presentation/token_page.dart';

import 'support/fake_adapter.dart';
import 'support/guide.dart';

/// Token REXTRA (RFS Rextra Club G.2): paket token, jumlah kustom dengan
/// harga bertingkat, bayar lewat Xendit, dan riwayat token.

Map<String, FakeReply> _replies() => {
      'GET /checkout/token-options':
          FakeReply(200, fixture('token_options.json')),
      'GET /checkout/channels':
          FakeReply(200, fixture('club_channels_sample.json')),
      'GET /token/wallet/balance': const FakeReply(200, {
        'success': true,
        'data': {'balance': 12}
      }),
      'GET /token/wallet/history':
          FakeReply(200, fixture('token_wallet_history.json')),
      'POST /checkout/token-topup': const FakeReply(200, {
        'success': true,
        'data': {'transaction_id': 'TRX-TOKEN-1'}
      }),
      'GET /checkout/transaction/TRX-TOKEN-1':
          FakeReply(200, _tokenPayment({})),
    };

Map<String, dynamic> _tokenPayment(Map<String, Object?> fields) {
  final body = Map<String, dynamic>.from(
      fixture('club_transaction_pending.json') as Map);
  body['data'] = {
    ...(body['data'] as Map),
    'transaction_id': 'TRX-TOKEN-1',
    'change_type': 'TOKEN_TOPUP',
    'to_plan': 'Token',
    'to_duration_months': 0,
    'token_amount': 30,
    'subtotal_amount': 27000,
    'admin_fee': 3500,
    'total_amount': 30500,
    ...fields,
  };
  return body;
}

Future<FakeAdapter> _pump(WidgetTester tester, Map<String, FakeReply> replies,
    {String at = '/token', double width = 393}) async {
  tester.view.physicalSize = Size(width, 2600) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter(replies);
  final dio = fakeDio(adapter);
  final router = GoRouter(initialLocation: at, routes: [
    GoRoute(path: '/token', builder: (_, __) => const TokenPage()),
    GoRoute(
        path: '/club/payment/:id',
        builder: (_, s) =>
            PaymentStatusPage(transactionId: s.pathParameters['id']!)),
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

Map _sent(FakeAdapter a) =>
    a.bodies[a.requests.indexWhere((r) => r.path == '/checkout/token-topup')]
        as Map;

FilledButton _payButton(WidgetTester tester) =>
    tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Bayar'));

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).first);
  await tester.tap(find.text(text).first);
  await tester.pumpAndSettle();
}

void main() {
  group('Data', () {
    test('harga kustom mengikuti tier untuk seluruh transaksi', () async {
      final repo = CheckoutRepository(dio: fakeDio(FakeAdapter(_replies())));
      final o = (await repo.tokenOptions())!;
      expect(o.bundles.map((b) => b.tokens), [10, 25, 50, 100, 250, 500]);
      expect((o.minTokens, o.maxTokens, o.adminFee), (1, 5000, 3500));
      expect(o.priceFor(9), 9000);
      expect(o.priceFor(30), 27000);
      expect(o.pricePerToken(30), 900);
      expect(o.priceFor(1001), 750750);
    });

    test('pembayaran token dikenali dari change_type', () {
      final p = ClubPayment.fromJson(_tokenPayment({})['data'] as Map);
      expect(p.isTokenTopup, isTrue);
      expect(p.tokenAmount, 30);
    });

    test('riwayat token: masuk dan keluar dengan keterangannya', () async {
      final repo = CheckoutRepository(dio: fakeDio(FakeAdapter(_replies())));
      final h = (await repo.tokenHistory())!;
      expect(h.map((e) => (e.amount, e.incoming, e.description)),
          [(30, true, 'Beli 30 token'), (3, false, 'Buka Ikigai')]);
    });
  });

  group('Halaman Token', () {
    testWidgets('saldo, enam paket, dan riwayat', (tester) async {
      await _pump(tester, _replies(), width: 320);
      expect(find.text('12'), findsOneWidget);
      for (final t in ['10 token', '25 token', '50 token', '100 token']) {
        expect(find.text(t), findsWidgets);
      }
      expect(find.text('Rp45.000'), findsOneWidget);
      expect(find.text('Rp900 per token'), findsWidgets);
      expect(find.text('Beli 30 token'), findsOneWidget);
      expect(find.text('+30'), findsOneWidget);
      expect(find.text('−3'), findsOneWidget);
      // Belum memilih apa pun: belum bisa bayar.
      expect(_payButton(tester).onPressed, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('pilih paket lalu bayar: tagihan paket itu', (tester) async {
      final adapter = await _pump(tester, _replies());
      await _tapText(tester, '50 token');
      await _tapText(tester, 'QRIS');
      expect(find.text('Rp48.500'), findsOneWidget); // 45.000 + admin 3.500
      await tester.tap(find.widgetWithText(FilledButton, 'Bayar'));
      await tester.pumpAndSettle();
      expect(_sent(adapter), {
        'bundle_id': '00000000-0000-0000-0000-000000000003',
        'payment_method': 'QRIS',
      });
      expect(find.text('Pembayaran'), findsOneWidget);
    });

    testWidgets('jumlah lain: harga per token mengikuti tier', (tester) async {
      final adapter = await _pump(tester, _replies());
      await tester.enterText(find.byKey(const Key('custom-tokens')), '30');
      await tester.pumpAndSettle();
      expect(find.text('30 token × Rp900'), findsOneWidget);
      await _tapText(tester, 'QRIS');
      expect(find.text('Rp30.500'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Bayar'));
      await tester.pumpAndSettle();
      expect(_sent(adapter), {'token_amount': 30, 'payment_method': 'QRIS'});
    });

    testWidgets('jumlah di luar batas: pesan di isian, tidak bisa bayar',
        (tester) async {
      await _pump(tester, _replies());
      await _tapText(tester, 'QRIS');
      await tester.enterText(find.byKey(const Key('custom-tokens')), '5001');
      await tester.pumpAndSettle();
      expect(find.text('Maksimal 5.000 token sekali beli'), findsOneWidget);
      expect(_payButton(tester).onPressed, isNull);
      await tester.enterText(find.byKey(const Key('custom-tokens')), '0');
      await tester.pumpAndSettle();
      expect(find.text('Minimal 1 token'), findsOneWidget);
      expect(_payButton(tester).onPressed, isNull);
    });

    testWidgets('paket dan jumlah lain saling menggantikan', (tester) async {
      final adapter = await _pump(tester, _replies());
      await tester.enterText(find.byKey(const Key('custom-tokens')), '30');
      await tester.pumpAndSettle();
      await _tapText(tester, '25 token');
      expect(
          tester
              .widget<TextField>(find.byKey(const Key('custom-tokens')))
              .controller!
              .text,
          isEmpty);
      await _tapText(tester, 'QRIS');
      await tester.tap(find.widgetWithText(FilledButton, 'Bayar'));
      await tester.pumpAndSettle();
      expect(_sent(adapter)['bundle_id'], isNotNull);
      expect(_sent(adapter).containsKey('token_amount'), isFalse);
    });

    testWidgets('pilihan token gagal dimuat: coba lagi', (tester) async {
      await _pump(tester, {
        ..._replies(),
        'GET /checkout/token-options': const FakeReply(500, {}),
      });
      expect(find.text('Pilihan token gagal dimuat.'), findsOneWidget);
      expect(find.text('Coba lagi'), findsOneWidget);
    });
  });

  group('Skema harga', () {
    Map<String, FakeReply> labelled() {
      final body =
          Map<String, dynamic>.from(fixture('token_options.json') as Map);
      final data = Map<String, dynamic>.from(body['data'] as Map);
      final bundles = [
        for (final b in data['bundles'] as List) Map<String, dynamic>.from(b)
      ];
      bundles[1]['label'] = 'Popular';
      data['bundles'] = bundles;
      body['data'] = data;
      return {
        ..._replies(),
        'GET /checkout/token-options': FakeReply(200, body)
      };
    }

    testWidgets('kartu paket: nama paket dan badge dari label admin',
        (tester) async {
      await _pump(tester, labelled(), width: 320);
      expect(find.text('Basic Pack'), findsOneWidget);
      expect(find.text('Starter Pack'), findsOneWidget);
      expect(find.byKey(const Key('bundle-badge')), findsOneWidget);
      expect(find.text('Popular'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tanpa label: tidak ada badge', (tester) async {
      await _pump(tester, _replies());
      expect(find.byKey(const Key('bundle-badge')), findsNothing);
    });

    testWidgets('daftar tier: rentang, hemat, dan harga per token',
        (tester) async {
      await _pump(tester, _replies(), width: 320);
      expect(find.text('Skema Harga Token'), findsOneWidget);
      for (final (range, note, price) in [
        ('1–9 token', 'Harga dasar', 'Rp1.000/token'),
        ('10–24 token', 'Hemat 5%', 'Rp950/token'),
        ('25–100 token', 'Hemat 10%', 'Rp900/token'),
        ('101–250 token', 'Hemat 15%', 'Rp850/token'),
        ('251–1.000 token', 'Hemat 20%', 'Rp800/token'),
        ('1.001+ token', 'Hemat 25%', 'Rp750/token'),
      ]) {
        expect(find.text(range), findsOneWidget, reason: range);
        expect(find.text(note), findsOneWidget, reason: note);
        expect(find.text(price), findsOneWidget, reason: price);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('jumlah lain: tier yang berlaku ditandai', (tester) async {
      await _pump(tester, _replies());
      expect(find.byKey(const Key('tier-active')), findsNothing);
      await tester.enterText(find.byKey(const Key('custom-tokens')), '30');
      await tester.pumpAndSettle();
      final active = find.byKey(const Key('tier-active'));
      expect(active, findsOneWidget);
      expect(find.descendant(of: active, matching: find.text('25–100 token')),
          findsOneWidget);
      // Memilih paket: penanda tier hilang, karena harga paket yang berlaku.
      await _tapText(tester, '10 token');
      expect(find.byKey(const Key('tier-active')), findsNothing);
    });
  });

  group('Halaman pembayaran', () {
    testWidgets('pembelian token: jumlah token, bukan paket', (tester) async {
      await _pump(tester, _replies(), at: '/club/payment/TRX-TOKEN-1');
      expect(find.text('Token REXTRA'), findsOneWidget);
      expect(find.text('30 token'), findsOneWidget);
      expect(find.textContaining('Plan'), findsNothing);
    });

    testWidgets('token lunas: kembali ke halaman token', (tester) async {
      await _pump(
          tester,
          {
            ..._replies(),
            'GET /checkout/transaction/TRX-TOKEN-1': FakeReply(200,
                _tokenPayment({'payment_status': 'paid', 'qr_string': null}))
          },
          at: '/club/payment/TRX-TOKEN-1');
      expect(find.widgetWithText(FilledButton, 'Lihat saldo token'),
          findsOneWidget);
      expect(find.text('Lihat status membership'), findsNothing);
    });
  });

  for (final size in const [Size(393, 852), Size(320, 640)]) {
    testWidgets('Panduan Rexi di layar ${size.width.toInt()}', (tester) async {
      signInForGuide();
      await _pump(tester, _replies());
      expect(await walkGuide(tester, GuideId.token, size: size),
          ['token.saldo', 'token.paket', 'token.riwayat']);
    });
  }
}
