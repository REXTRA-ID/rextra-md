import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:rextra_app/features/club/data/checkout_repository.dart';
import 'package:rextra_app/features/club/data/club_repository.dart';
import 'package:rextra_app/features/club/presentation/checkout_page.dart';
import 'package:rextra_app/features/club/presentation/membership_status_page.dart';
import 'package:rextra_app/features/club/presentation/payment_status_page.dart';
import 'package:rextra_app/features/club/presentation/plan_picker_page.dart';

import 'support/fake_adapter.dart';

/// Pindah paket dengan kredit sisa hari, metode pembayaran Xendit, dan
/// tampilan benefit paket dari slide REXTRA Club.

const _plusCatalog = 'club_catalog_plus.json';

Map<String, dynamic> _catalog(String name) =>
    (fixture(name) as Map)['data'] as Map<String, dynamic>;

Map _plan(String catalog, String plan) => (_catalog(catalog)['plans'] as List)
    .firstWhere((p) => p['plan_name'] == plan) as Map;

String _planId(String catalog, String plan) =>
    _plan(catalog, plan)['id'] as String;

String _durationId(String catalog, String plan, int months) =>
    ((_plan(catalog, plan)['durations'] as List)
            .firstWhere((d) => d['duration_months'] == months) as Map)['id']
        as String;

Map<String, FakeReply> _replies() => {
      'GET /membership/plan': FakeReply(200, fixture(_plusCatalog)),
      'GET /checkout/channels':
          FakeReply(200, fixture('club_channels_sample.json')),
      'POST /checkout/calculate':
          FakeReply(200, fixture('club_calculate_upgrade.json')),
    };

Future<FakeAdapter> _pump(WidgetTester tester, Map<String, FakeReply> replies,
    {required String at, double width = 393}) async {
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
        path: '/club/status', builder: (_, __) => const MembershipStatusPage()),
    GoRoute(
        path: '/token',
        builder: (_, __) => const Scaffold(body: Text('TOKEN PAGE'))),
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

String _maxYearly() => '/club/checkout?plan=${_planId(_plusCatalog, 'Max')}'
    '&duration=${_durationId(_plusCatalog, 'Max', 12)}';

Map<String, dynamic> _pendingWith(Map<String, Object?> fields) {
  final body = Map<String, dynamic>.from(
      fixture('club_transaction_pending.json') as Map);
  body['data'] = {...(body['data'] as Map), ...fields};
  return body;
}

void main() {
  group('Data', () {
    test('katalog membawa benefit paket dari server', () async {
      final repo = CheckoutRepository(dio: fakeDio(FakeAdapter(_replies())));
      final plus = (await repo.catalog())!.plans[1];
      expect(plus.benefits, _plan(_plusCatalog, 'Plus')['plan_benefits']);
      expect(plus.benefits, contains('Akses penuh ke semua fitur aplikasi'));
    });

    test('metode pembayaran tahu batas nominalnya', () async {
      final repo = CheckoutRepository(dio: fakeDio(FakeAdapter(_replies())));
      final bca = (await repo.channels())!
          .firstWhere((c) => c.code == 'BCA_VIRTUAL_ACCOUNT');
      expect(bca.allows(10000), isTrue);
      expect(bca.allows(9999), isFalse);
      expect(bca.allows(50000001), isFalse);
    });

    test('hitung pindah paket: kredit sisa hari dan total dari server',
        () async {
      final adapter = FakeAdapter(_replies());
      final repo = CheckoutRepository(dio: fakeDio(adapter));
      final q = await repo.calculate(planId: 'p', durationId: 'd');
      expect(q, isA<CheckoutQuoted>());
      final quote = (q as CheckoutQuoted);
      expect(quote.credit, 299999);
      expect(quote.remainingDays, 364);
      expect(quote.price, 480000);
      expect(quote.total, 180001);
      expect(adapter.bodies.single, {'plan_id': 'p', 'duration_id': 'd'});
    });

    test('hitung pindah paket ditolak: pesan dari server', () async {
      final repo = CheckoutRepository(
          dio: fakeDio(FakeAdapter({
        'POST /checkout/calculate':
            FakeReply(400, fixture('club_calculate_refused.json')),
      })));
      final q = await repo.calculate(planId: 'p', durationId: 'd');
      expect(q, isA<CheckoutRefused>());
      expect((q as CheckoutRefused).message,
          startsWith('sisa nilai paketmu sudah melebihi harga paket ini'));
    });

    test('hitung pindah paket gagal dimuat', () async {
      final repo = CheckoutRepository(dio: fakeDio(FakeAdapter({})));
      expect(await repo.calculate(planId: 'p', durationId: 'd'),
          isA<CheckoutQuoteUnavailable>());
    });

    test('tagihan QRIS membawa isi kode QR', () async {
      final body = fixture('club_transaction_pending.json') as Map;
      final p = ClubPayment.fromJson(body['data'] as Map);
      expect(p.qrString, body['data']['qr_string']);
      expect(p.qrString, isNotEmpty);
    });

    test('nama metode dari kode Xendit', () {
      expect(methodName('BRI_VIRTUAL_ACCOUNT'), 'BRI Virtual Account');
      expect(methodName('CIMB_VIRTUAL_ACCOUNT'), 'CIMB Virtual Account');
      expect(methodName('SHOPEEPAY'), 'ShopeePay');
      expect(methodName('QRIS'), 'QRIS');
      expect(methodName('DANA'), 'DANA');
    });

    test('dashboard membawa benefit paket aktif', () async {
      final repo = ClubRepository(
          dio: fakeDio(FakeAdapter({
        'GET /my/membership':
            FakeReply(200, fixture('club_membership_plus.json')),
        'GET /my/membership/dashboard':
            FakeReply(200, fixture('club_dashboard_plus.json')),
      })));
      final o = (await repo.overview())!;
      expect(o.planBenefits, contains('Akses penuh ke semua fitur aplikasi'));
    });
  });

  group('Pilih paket', () {
    testWidgets('pelanggan Plus bisa upgrade dan downgrade dari aplikasi',
        (tester) async {
      await _pump(tester, _replies(), at: '/club/plans');
      final up = find.widgetWithText(FilledButton, 'Upgrade ke plan ini');
      final down = find.widgetWithText(FilledButton, 'Downgrade ke plan ini');
      expect(up, findsOneWidget);
      expect(down, findsOneWidget);
      expect(tester.widget<FilledButton>(down).onPressed, isNotNull);
      await tester.tap(find.text('Tahunan'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -1500));
      await tester.pumpAndSettle();
      await tester.tap(up);
      await tester.pumpAndSettle();
      final page = tester.widget<CheckoutPage>(find.byType(CheckoutPage));
      expect(page.planId, _planId(_plusCatalog, 'Max'));
      expect(page.durationId, _durationId(_plusCatalog, 'Max', 12));
    });

    testWidgets('benefit tiap paket dari server; nama tokennya Token Rextra',
        (tester) async {
      await _pump(tester, _replies(), at: '/club/plans');
      for (final plan in ['Basic', 'Plus', 'Max']) {
        for (final b in _plan(_plusCatalog, plan)['plan_benefits'] as List) {
          final shown = (b as String).replaceFirst('token AI', 'Token Rextra');
          expect(find.text(shown), findsOneWidget, reason: shown);
        }
      }
    });

    testWidgets('token tanpa batas waktu; tahunan diberikan di awal',
        (tester) async {
      await _pump(tester, _replies(), at: '/club/plans');
      expect(find.text('5 Token Rextra'), findsOneWidget);
      expect(find.textContaining('tidak punya batas waktu'), findsOneWidget);
      expect(find.textContaining('berlaku'), findsNothing);
      expect(
          find.text('Dapat 5 Token Rextra per bulan untuk menggunakan fitur '
              'berbasis AI'),
          findsOneWidget);
      await tester.tap(find.text('Tahunan'));
      await tester.pumpAndSettle();
      expect(find.text('60 Token Rextra sekaligus di awal'), findsOneWidget);
      expect(find.textContaining('tidak punya batas waktu'), findsOneWidget);
      expect(find.textContaining('berlaku'), findsNothing);
      // Baris token dari slide mengikuti paket tahunan.
      expect(
          find.text('Dapat 60 Token Rextra sekaligus di awal untuk menggunakan '
              'fitur berbasis AI'),
          findsOneWidget);
      expect(find.textContaining('Token Rextra per bulan'), findsNothing);
    });
  });

  group('Checkout pindah paket', () {
    testWidgets('kredit sisa hari mengurangi total dari server',
        (tester) async {
      final adapter = await _pump(
          tester,
          {
            ..._replies(),
            'POST /checkout/initiate': const FakeReply(200, {
              'success': true,
              'data': {'transaction_id': 'TRX-UP'}
            }),
            'GET /checkout/transaction/TRX-UP':
                FakeReply(200, fixture('club_transaction_pending.json')),
          },
          at: _maxYearly());
      expect(find.text('Max Plan · Tahunan'), findsOneWidget);
      expect(find.text('Kredit sisa paket (364 hari)'), findsOneWidget);
      expect(find.text('−Rp299.999'), findsOneWidget);
      expect(find.text('Rp480.000'), findsOneWidget);
      expect(find.text('Biaya layanan'), findsOneWidget);
      expect(find.text('Rp3.500'), findsOneWidget);
      expect(find.text('Rp183.501'), findsOneWidget);
      expect(
          find.textContaining('Sisa tokenmu tetap tersimpan'), findsOneWidget);

      await tester.tap(find.text('BRI Virtual Account'));
      await tester.pumpAndSettle();
      expect(find.text('Rp183.501'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Bayar'));
      await tester.pumpAndSettle();
      final sent = adapter.bodies[adapter.requests
          .indexWhere((r) => r.path == '/checkout/initiate')] as Map;
      expect(sent['change_type'], 'UPGRADE');
      expect(sent['payment_method'], 'BRI_VIRTUAL_ACCOUNT');
      expect(find.byType(PaymentStatusPage), findsOneWidget);
    });

    testWidgets('kredit melebihi harga: pesan server, tidak bisa bayar',
        (tester) async {
      await _pump(
          tester,
          {
            ..._replies(),
            'POST /checkout/calculate':
                FakeReply(400, fixture('club_calculate_refused.json')),
          },
          at: _maxYearly());
      expect(
          find.textContaining(
              'Sisa nilai paketmu sudah melebihi harga paket ini'),
          findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Bayar'), findsNothing);
    });

    testWidgets('perhitungan gagal dimuat: coba lagi', (tester) async {
      final adapter = await _pump(tester,
          {..._replies(), 'POST /checkout/calculate': const FakeReply(500, {})},
          at: _maxYearly());
      expect(find.text('Rincian harga gagal dimuat.'), findsOneWidget);
      adapter.replies['POST /checkout/calculate'] =
          FakeReply(200, fixture('club_calculate_upgrade.json'));
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();
      expect(find.text('Rp183.501'), findsOneWidget);
    });

    testWidgets('metode di luar batas nominal tidak bisa dipilih',
        (tester) async {
      final channels = Map<String, dynamic>.from(
          fixture('club_channels_sample.json') as Map);
      channels['data'] = [
        for (final c in channels['data'] as List)
          c['code'] == 'DANA' ? {...c as Map, 'max_amount': 100000} : c,
      ];
      await _pump(tester,
          {..._replies(), 'GET /checkout/channels': FakeReply(200, channels)},
          at: _maxYearly());
      expect(find.text('Hanya untuk Rp100 sampai Rp100.000'), findsOneWidget);
      await tester.tap(find.text('DANA'));
      await tester.pumpAndSettle();
      expect(
          tester
              .widget<FilledButton>(find.widgetWithText(FilledButton, 'Bayar'))
              .onPressed,
          isNull);
    });
  });

  group('OVO', () {
    test('hanya OVO yang meminta nomor HP', () async {
      final repo = CheckoutRepository(dio: fakeDio(FakeAdapter(_replies())));
      final list = (await repo.channels())!;
      expect(list.firstWhere((c) => c.code == 'OVO').needsPhone, isTrue);
      expect(list.firstWhere((c) => c.code == 'DANA').needsPhone, isFalse);
    });

    test('nomor HP diterima dalam format yang biasa diketik', () {
      for (final s in [
        '081234567890',
        '0812-3456-7890',
        '0812 3456 7890',
        '6281234567890',
        '+62 812 3456 7890',
      ]) {
        expect(normalizePhone(s), '+6281234567890', reason: s);
      }
      for (final s in ['', '0812', '021555666777', '08123abc4567']) {
        expect(normalizePhone(s), isNull, reason: s);
      }
    });

    Map<String, FakeReply> withMe(String? phone) => {
          ..._replies(),
          'GET /auth/me': FakeReply(200, {
            'success': true,
            'data': {
              'personal_info': {'phone_number': phone}
            }
          }),
          'POST /checkout/initiate': const FakeReply(200, {
            'success': true,
            'data': {'transaction_id': 'TRX-OVO-1'}
          }),
        };

    Future<void> chooseOvo(WidgetTester tester) async {
      await tester.tap(find.text('OVO'));
      await tester.pumpAndSettle();
    }

    Future<void> pay(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(FilledButton, 'Bayar'));
      await tester.pumpAndSettle();
    }

    testWidgets('nomor HP profil terisi; tagihan dikirim ke nomor itu',
        (tester) async {
      final adapter =
          await _pump(tester, withMe('0812-3456-7890'), at: _maxYearly());
      expect(find.text('Nomor HP OVO'), findsNothing);
      await chooseOvo(tester);
      expect(find.text('Nomor HP OVO'), findsOneWidget);
      expect(find.widgetWithText(TextField, '0812-3456-7890'), findsOneWidget);
      await pay(tester);
      final body = adapter.bodies[adapter.requests
          .indexWhere((r) => r.path == '/checkout/initiate')] as Map;
      expect(body['payment_method'], 'OVO');
      expect(body['phone_number'], '+6281234567890');
    });

    testWidgets('nomor tidak valid: pesan di isian, tagihan tidak dibuat',
        (tester) async {
      final adapter = await _pump(tester, withMe(null), at: _maxYearly());
      await chooseOvo(tester);
      await pay(tester);
      expect(
          find.text('Masukkan nomor HP, contoh 081234567890'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '0812');
      await pay(tester);
      expect(find.text('Nomor HP tidak valid, contoh 081234567890'),
          findsOneWidget);
      expect(adapter.requests.where((r) => r.path == '/checkout/initiate'),
          isEmpty);
      await tester.enterText(find.byType(TextField), '081234567890');
      await tester.pumpAndSettle();
      expect(
          find.text('Nomor HP tidak valid, contoh 081234567890'), findsNothing);
    });

    testWidgets('halaman pembayaran: setujui di aplikasi OVO, tanpa tombol',
        (tester) async {
      final body = _pendingWith({
        'payment_method': 'OVO',
        'qr_string': null,
        'pay_code': null,
        'payment_url': '',
      });
      final id = body['data']['transaction_id'] as String;
      await _pump(
          tester, {'GET /checkout/transaction/$id': FakeReply(200, body)},
          at: '/club/payment/$id', width: 320);
      expect(
          find.text(
              'Buka aplikasi OVO dan setujui tagihan REXTRA dari notifikasinya.'),
          findsOneWidget);
      expect(
          find.widgetWithText(FilledButton, 'Bayar dengan OVO'), findsNothing);
      expect(find.text('Cek status pembayaran'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Halaman pembayaran', () {
    testWidgets('GoPay: lanjut bayar di aplikasi GoPay', (tester) async {
      final body = _pendingWith({
        'payment_method': 'GOPAY',
        'qr_string': null,
        'payment_url': 'https://example.test/gopay/redirect',
      });
      final id = body['data']['transaction_id'] as String;
      await _pump(
          tester, {'GET /checkout/transaction/$id': FakeReply(200, body)},
          at: '/club/payment/$id', width: 320);
      expect(find.text('GoPay'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Bayar dengan GoPay'),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('QRIS: kode QR untuk dipindai', (tester) async {
      final body = fixture('club_transaction_pending.json') as Map;
      final id = body['data']['transaction_id'] as String;
      await _pump(
          tester, {'GET /checkout/transaction/$id': FakeReply(200, body)},
          at: '/club/payment/$id', width: 320);
      final qr = tester.widget<QrImageView>(find.byType(QrImageView));
      expect(find.bySemanticsLabel('Kode QR pembayaran'), findsOneWidget);
      expect(qr, isNotNull);
      expect(find.text('Pindai dengan aplikasi bank atau e-wallet'),
          findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Bayar sekarang'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Virtual Account: nomor VA bisa disalin', (tester) async {
      final body = _pendingWith({
        'payment_method': 'BRI_VIRTUAL_ACCOUNT',
        'qr_string': null,
        'pay_code': '920012345678',
      });
      final id = body['data']['transaction_id'] as String;
      await _pump(
          tester, {'GET /checkout/transaction/$id': FakeReply(200, body)},
          at: '/club/payment/$id', width: 320);
      expect(find.text('BRI Virtual Account'), findsOneWidget);
      expect(find.text('Nomor Virtual Account'), findsOneWidget);
      expect(find.text('920012345678'), findsOneWidget);
      expect(find.byTooltip('Salin nomor Virtual Account'), findsOneWidget);
      expect(find.byType(QrImageView), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('E-wallet: lanjut bayar di aplikasi e-wallet', (tester) async {
      final body = _pendingWith({
        'payment_method': 'SHOPEEPAY',
        'qr_string': 'test-qr-string',
        'payment_url': 'https://example.test/ewallet/checkout',
      });
      final id = body['data']['transaction_id'] as String;
      await _pump(
          tester, {'GET /checkout/transaction/$id': FakeReply(200, body)},
          at: '/club/payment/$id');
      expect(find.text('ShopeePay'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Bayar dengan ShopeePay'),
          findsOneWidget);
      // Xendit juga mengirim QR untuk ShopeePay, tetapi di ponsel yang sama
      // QR itu tidak bisa dipindai: hanya QRIS yang menampilkan kode QR.
      expect(find.byType(QrImageView), findsNothing);
    });
  });

  group('Status membership', () {
    testWidgets('Beli token dari halaman status membership', (tester) async {
      await _pump(
          tester,
          {
            'GET /my/membership':
                FakeReply(200, fixture('club_membership_plus.json')),
            'GET /my/membership/dashboard':
                FakeReply(200, fixture('club_dashboard_plus.json')),
          },
          at: '/club/status',
          width: 320);
      await tester.tap(find.text('Top Up Token'));
      await tester.pumpAndSettle();
      expect(find.text('TOKEN PAGE'), findsOneWidget);
    });

    testWidgets('hak akses pelanggan Plus mengikuti benefit paket di slide',
        (tester) async {
      await _pump(
          tester,
          {
            'GET /my/membership':
                FakeReply(200, fixture('club_membership_plus.json')),
            'GET /my/membership/dashboard':
                FakeReply(200, fixture('club_dashboard_plus.json')),
          },
          at: '/club/status',
          width: 320);
      // Pelanggan Plus tahunan: baris token mengikuti paket tahunan.
      for (final b in [
        'Akses penuh ke semua fitur aplikasi',
        'Dapat 60 Token Rextra sekaligus di awal untuk menggunakan fitur '
            'berbasis AI',
        'Prioritas dalam penggunaan fitur AI dan akses modul karier digital',
        'Ideal bagi pengguna yang ingin bimbingan lebih intensif',
      ]) {
        expect(find.text(b), findsOneWidget, reason: b);
      }
      expect(find.text('Upgrade Paket'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('masa tenggang: paket berakhir, perpanjang sebelum batasnya',
        (tester) async {
      final my = Map<String, dynamic>.from(
          fixture('club_membership_plus.json') as Map);
      my['data'] = {
        ...(my['data'] as Map),
        'expired_at': '2026-12-25T03:00:00Z',
        'grace_until': '2027-01-01T03:00:00Z',
        'remaining_days': 0,
      };
      await _pump(
          tester,
          {
            'GET /my/membership': FakeReply(200, my),
            'GET /my/membership/dashboard':
                FakeReply(200, fixture('club_dashboard_plus.json')),
          },
          at: '/club/status',
          width: 320);
      expect(
          find.text('Paket Plus berakhir 25 Desember 2026. Perpanjang '
              'sebelum 1 Januari 2027 agar tidak kembali ke Standard.'),
          findsOneWidget);
      expect(find.textContaining('Berlaku sampai'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
