import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/core/utils/rupiah.dart';
import 'package:rextra_app/features/club/data/checkout_repository.dart';
import 'package:rextra_app/features/club/data/club_repository.dart';
import 'package:rextra_app/features/club/presentation/checkout_page.dart';
import 'package:rextra_app/features/club/presentation/payment_status_page.dart';
import 'package:rextra_app/features/club/presentation/plan_picker_page.dart';

import 'support/fake_adapter.dart';

Map<String, FakeReply> _replies({String catalog = 'club_catalog.json'}) => {
      'GET /membership/plan': FakeReply(200, fixture(catalog)),
      'GET /checkout/channels':
          FakeReply(200, fixture('club_channels_sample.json')),
      'GET /my/membership':
          FakeReply(200, fixture('club_membership_standard.json')),
    };

Future<FakeAdapter> _pump(WidgetTester tester, Map<String, FakeReply> replies,
    {String at = '/club/plans', double width = 393, ThemeData? theme}) async {
  tester.view.physicalSize = Size(width, 2400) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter(replies);
  final dio = fakeDio(adapter);
  final router = GoRouter(initialLocation: at, routes: [
    GoRoute(path: '/club/plans', builder: (_, __) => const PlanPickerPage()),
    GoRoute(
        path: '/club/checkout',
        builder: (_, s) => CheckoutPage(
            planId: s.uri.queryParameters['plan'] ?? '',
            durationId: s.uri.queryParameters['duration'] ?? '')),
    GoRoute(
        path: '/club/payment/:id',
        builder: (_, s) =>
            PaymentStatusPage(transactionId: s.pathParameters['id']!)),
    GoRoute(
        path: '/club/status',
        builder: (_, __) => const Scaffold(body: Text('STATUS'))),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      clubRepositoryProvider.overrideWithValue(ClubRepository(dio: dio)),
      checkoutRepositoryProvider
          .overrideWithValue(CheckoutRepository(dio: dio)),
    ],
    child: MaterialApp.router(theme: theme, routerConfig: router),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

Map<String, dynamic> _catalog(String name) =>
    (fixture(name) as Map)['data'] as Map<String, dynamic>;

String _durationId(String catalog, String plan, int months) {
  final p = (_catalog(catalog)['plans'] as List)
      .firstWhere((p) => p['plan_name'] == plan);
  return (p['durations'] as List)
      .firstWhere((d) => d['duration_months'] == months)['id'] as String;
}

String _planId(String catalog, String plan) =>
    (_catalog(catalog)['plans'] as List)
        .firstWhere((p) => p['plan_name'] == plan)['id'] as String;

void main() {
  test('rupiah memakai titik ribuan', () {
    expect(rupiah(0), 'Rp0');
    expect(rupiah(30000), 'Rp30.000');
    expect(rupiah(1250750), 'Rp1.250.750');
  });

  group('CheckoutRepository', () {
    test('katalog: Basic, Plus, Max dengan harga bulanan dan tahunan',
        () async {
      final repo = CheckoutRepository(dio: fakeDio(FakeAdapter(_replies())));
      final c = (await repo.catalog())!;
      expect(c.plans.map((p) => p.name), ['Basic', 'Plus', 'Max']);
      final plus = c.plans[1];
      expect(plus.monthly!.finalPrice, 45000);
      expect(plus.monthly!.tokens, 5);
      expect(plus.yearly!.finalPrice, 300000);
      expect(plus.yearly!.tokens, 60);
      expect(plus.yearly!.perMonth, 25000);
      expect(plus.yearly!.savingPercent, 44);
      expect(plus.changeType, 'PEMBELIAN_BARU');
    });

    test('initiate yang ditolak karena pending memberi id transaksinya',
        () async {
      final repo = CheckoutRepository(
          dio: fakeDio(FakeAdapter({
        'POST /checkout/initiate':
            FakeReply(409, fixture('club_initiate_blocked.json')),
      })));
      final r = await repo.initiate(
          planId: 'p', durationId: 'd', changeType: 'X', method: 'QRIS');
      expect(r, isA<CheckoutPending>());
      expect(
          (r as CheckoutPending).transactionId,
          (fixture('club_initiate_blocked.json') as Map)['data']
              ['existing_pending_trx_id']);
    });
  });

  group('Pilih paket', () {
    testWidgets('bulanan: harga per bulan dan token per bulan', (tester) async {
      await _pump(tester, _replies());
      for (final t in ['Rp30.000', 'Rp45.000', 'Rp75.000']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(find.text('/bulan'), findsNWidgets(3));
      expect(find.text('3 token AI per bulan'), findsOneWidget);
      expect(find.text('10 token AI per bulan'), findsOneWidget);
      expect(find.text('Pilih Plus Plan'), findsOneWidget);
      expect(find.textContaining('setiap bulan'), findsOneWidget);
    });

    testWidgets('tahunan: harga setahun, setara per bulan, dan hemat',
        (tester) async {
      await _pump(tester, _replies());
      await tester.tap(find.text('Tahunan'));
      await tester.pumpAndSettle();
      for (final t in ['Rp180.000', 'Rp300.000', 'Rp480.000']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(find.text('/tahun'), findsNWidgets(3));
      expect(find.text('Setara Rp15.000/bulan'), findsOneWidget);
      expect(find.text('Hemat 50%'), findsOneWidget);
      expect(find.text('36 token AI untuk 12 bulan'), findsOneWidget);
      expect(find.textContaining('setiap bulan'), findsNothing);
      expect(find.textContaining('sekaligus'), findsOneWidget);
    });

    testWidgets('memilih Plus tahunan membuka checkout paket itu',
        (tester) async {
      await _pump(tester, _replies());
      await tester.tap(find.text('Tahunan'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Pilih Plus Plan'));
      await tester.tap(find.text('Pilih Plus Plan'));
      await tester.pumpAndSettle();
      expect(find.byType(CheckoutPage), findsOneWidget);
      final page = tester.widget<CheckoutPage>(find.byType(CheckoutPage));
      expect(page.planId, _planId('club_catalog.json', 'Plus'));
      expect(page.durationId, _durationId('club_catalog.json', 'Plus', 12));
    });

    testWidgets('pelanggan Plus: paket aktif ditandai, CTA dari server',
        (tester) async {
      await _pump(tester, _replies(catalog: 'club_catalog_plus.json'));
      expect(find.text('Paket kamu saat ini'), findsOneWidget);
      expect(find.text('Tambah Durasi'), findsOneWidget);
      // Pindah paket di tengah masa aktif belum punya aturan sisa masa
      // aktif, jadi belum bisa dipilih.
      expect(find.text('Upgrade ke plan ini'), findsNothing);
      expect(find.text('Downgrade ke plan ini'), findsNothing);
      final locked = find.widgetWithText(
          FilledButton, 'Bisa dipilih setelah paket Plus berakhir');
      expect(locked, findsNWidgets(2));
      for (final b in tester.widgetList<FilledButton>(locked)) {
        expect(b.onPressed, isNull);
      }
    });

    testWidgets('gagal dimuat: pesan dan coba lagi', (tester) async {
      final adapter = await _pump(tester,
          {..._replies(), 'GET /membership/plan': const FakeReply(500, {})});
      expect(find.text('Paket gagal dimuat.'), findsOneWidget);
      adapter.replies['GET /membership/plan'] =
          FakeReply(200, fixture('club_catalog.json'));
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();
      expect(find.text('Pilih Basic Plan'), findsOneWidget);
    });

    testWidgets('lebar 320 tanpa overflow', (tester) async {
      await _pump(tester, _replies(), width: 320);
      await tester.tap(find.text('Tahunan'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('Checkout', () {
    String at(String plan, int months) =>
        '/club/checkout?plan=${_planId('club_catalog.json', plan)}'
        '&duration=${_durationId('club_catalog.json', plan, months)}';

    testWidgets('ringkasan, biaya admin, total, lalu bayar', (tester) async {
      final adapter = await _pump(
          tester,
          {
            ..._replies(),
            'POST /checkout/initiate': const FakeReply(200, {
              'success': true,
              'data': {
                'transaction_id': 'TRX-NEW',
                'payment_url': 'https://tripay.co.id/checkout/T1',
                'pay_code': '',
                'expires_at': '2026-12-27T20:00:00Z',
                'total_amount': 300750,
              },
            }),
            'GET /checkout/transaction/TRX-NEW':
                FakeReply(200, fixture('club_transaction_pending.json')),
          },
          at: at('Plus', 12));
      expect(find.text('Plus Plan · Tahunan'), findsOneWidget);
      expect(find.text('60 token AI'), findsOneWidget);
      final pay = find.widgetWithText(FilledButton, 'Bayar');
      expect(tester.widget<FilledButton>(pay).onPressed, isNull);

      await tester.tap(find.text('QRIS'));
      await tester.pumpAndSettle();
      expect(find.text('Rp750'), findsOneWidget);
      expect(find.text('Rp300.750'), findsOneWidget);
      await tester.tap(pay);
      await tester.pumpAndSettle();

      final sent = adapter.bodies[adapter.requests
          .indexWhere((r) => r.path == '/checkout/initiate')] as Map;
      expect(sent['plan_id'], _planId('club_catalog.json', 'Plus'));
      expect(sent['duration_id'], _durationId('club_catalog.json', 'Plus', 12));
      expect(sent['change_type'], 'PEMBELIAN_BARU');
      expect(sent['payment_method'], 'QRIS');
      expect(find.byType(PaymentStatusPage), findsOneWidget);
    });

    testWidgets('metode pembayaran kosong: tidak bisa bayar', (tester) async {
      await _pump(
          tester,
          {
            ..._replies(),
            'GET /checkout/channels': const FakeReply(200, {'data': null}),
          },
          at: at('Basic', 1));
      expect(find.text('Metode pembayaran belum tersedia.'), findsOneWidget);
      expect(
          tester
              .widget<FilledButton>(find.widgetWithText(FilledButton, 'Bayar'))
              .onPressed,
          isNull);
    });

    testWidgets('masih ada pembayaran pending: diarahkan ke pembayaran itu',
        (tester) async {
      final pending = (fixture('club_initiate_blocked.json') as Map)['data']
          ['existing_pending_trx_id'] as String;
      await _pump(
          tester,
          {
            ..._replies(),
            'POST /checkout/initiate':
                FakeReply(409, fixture('club_initiate_blocked.json')),
            'GET /checkout/transaction/$pending':
                FakeReply(200, fixture('club_transaction_pending.json')),
          },
          at: at('Basic', 1));
      await tester.tap(find.text('QRIS'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Bayar'));
      await tester.pumpAndSettle();
      expect(find.text('Pembayaran sebelumnya belum selesai'), findsOneWidget);
      await tester.tap(find.text('Lihat pembayaran'));
      await tester.pumpAndSettle();
      final page =
          tester.widget<PaymentStatusPage>(find.byType(PaymentStatusPage));
      expect(page.transactionId, pending);
    });
  });

  group('Status pembayaran', () {
    final id = (fixture('club_transaction_pending.json') as Map)['data']
        ['transaction_id'] as String;

    testWidgets('menunggu pembayaran lalu berhasil setelah dicek',
        (tester) async {
      final adapter = await _pump(
          tester,
          {
            'GET /checkout/transaction/$id':
                FakeReply(200, fixture('club_transaction_pending.json')),
          },
          at: '/club/payment/$id');
      expect(find.text('Menunggu pembayaran'), findsOneWidget);
      expect(find.text('Rp300.000'), findsOneWidget);
      expect(find.text('QRIS'), findsOneWidget);

      adapter.replies['GET /checkout/transaction/$id'] =
          FakeReply(200, fixture('club_transaction_paid.json'));
      await tester.tap(find.text('Cek status pembayaran'));
      await tester.pumpAndSettle();
      expect(find.text('Pembayaran berhasil'), findsOneWidget);
      expect(find.text('Rextra Club Plus aktif'), findsOneWidget);
      await tester.tap(find.text('Lihat status membership'));
      await tester.pumpAndSettle();
      expect(find.text('STATUS'), findsOneWidget);
    });

    testWidgets('membatalkan pembayaran', (tester) async {
      final adapter = await _pump(
          tester,
          {
            'GET /checkout/transaction/$id':
                FakeReply(200, fixture('club_transaction_pending.json')),
            'POST /checkout/cancel/$id':
                const FakeReply(200, {'success': true}),
          },
          at: '/club/payment/$id');
      final cancelled = Map<String, dynamic>.from(
          fixture('club_transaction_pending.json') as Map);
      cancelled['data'] = {
        ...(cancelled['data'] as Map),
        'payment_status': 'canceled',
        'is_cancellable': false,
      };
      adapter.replies['GET /checkout/transaction/$id'] =
          FakeReply(200, cancelled);
      await tester.tap(find.text('Batalkan pembayaran'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ya, batalkan'));
      await tester.pumpAndSettle();
      expect(adapter.requests.any((r) => r.path == '/checkout/cancel/$id'),
          isTrue);
      expect(find.text('Pembayaran dibatalkan'), findsOneWidget);
      expect(find.text('Pilih paket lagi'), findsOneWidget);
    });

    testWidgets('gagal dimuat: pesan dan coba lagi', (tester) async {
      await _pump(tester, {}, at: '/club/payment/$id');
      expect(find.text('Status pembayaran gagal dimuat.'), findsOneWidget);
      expect(find.text('Coba lagi'), findsOneWidget);
    });
  });

  testWidgets('tema aplikasi (tombol lebar tak terbatas) tidak membuat crash',
      (tester) async {
    // Sama seperti main.dart: minimumSize Size(double.infinity, 52).
    final theme = ThemeData(
      filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 52))),
      elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 52))),
    );
    final id = (fixture('club_transaction_pending.json') as Map)['data']
        ['transaction_id'] as String;
    final plan = _planId('club_catalog.json', 'Max');
    final dur = _durationId('club_catalog.json', 'Max', 1);
    for (final at in [
      '/club/plans',
      '/club/checkout?plan=$plan&duration=$dur',
      '/club/payment/$id',
    ]) {
      await _pump(
          tester,
          {
            ..._replies(),
            'GET /checkout/transaction/$id':
                FakeReply(200, fixture('club_transaction_pending.json')),
          },
          at: at,
          width: 320,
          theme: theme);
      expect(tester.takeException(), isNull, reason: at);
    }
  });

  testWidgets('tagihan dengan kode bayar dan halaman pembayaran',
      (tester) async {
    final body = Map<String, dynamic>.from(
        fixture('club_transaction_pending.json') as Map);
    body['data'] = {
      ...(body['data'] as Map),
      'payment_method': 'BRIVA',
      'payment_url': 'https://tripay.co.id/checkout/T123',
      'pay_code': '880123456789',
      'admin_fee': 4250,
      'total_amount': 304250,
    };
    final id = body['data']['transaction_id'] as String;
    await _pump(tester, {'GET /checkout/transaction/$id': FakeReply(200, body)},
        at: '/club/payment/$id', width: 320);
    expect(find.text('880123456789'), findsOneWidget);
    expect(find.byTooltip('Salin kode bayar'), findsOneWidget);
    expect(find.text('Rp304.250'), findsOneWidget);
    expect(find.text('Rp4.250'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Bayar sekarang'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Cek status pembayaran'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('checkout pindah paket lewat tautan langsung ditolak',
      (tester) async {
    final c = 'club_catalog_plus.json';
    await _pump(tester, _replies(catalog: c),
        at: '/club/checkout?plan=${_planId(c, 'Max')}'
            '&duration=${_durationId(c, 'Max', 1)}');
    expect(find.text('Pindah paket belum tersedia selama paketmu masih aktif.'),
        findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Bayar'), findsNothing);
  });
}
