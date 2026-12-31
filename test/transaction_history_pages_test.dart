import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/core/utils/external_link.dart';
import 'package:rextra_app/core/widgets/date_input_field.dart';
import 'package:rextra_app/features/club/data/checkout_repository.dart';
import 'package:rextra_app/features/club/data/club_repository.dart';
import 'package:rextra_app/features/club/presentation/checkout_page.dart';
import 'package:rextra_app/features/club/presentation/membership_status_page.dart';
import 'package:rextra_app/features/club/presentation/token_page.dart';
import 'package:rextra_app/features/club/presentation/transaction_detail_page.dart';
import 'package:rextra_app/features/club/presentation/transaction_history_page.dart';

import 'support/fake_adapter.dart';

/// Tautan yang dibuka ke luar aplikasi (browser, WhatsApp).
final _opened = <Uri>[];

/// Riwayat Transaksi dan Detail Transaksi (UX Rextra Club 23–24).

const _paidPlan = 'TRX-20261228-Q183';
const _paidToken = 'TRX-20261228-Z8BB';
const _cancelled = 'TRX-20261228-CL4E';

Map<String, FakeReply> _replies() => {
      'GET /checkout/transactions':
          FakeReply(200, fixture('checkout_transactions.json')),
      'GET /checkout/transaction/$_paidPlan':
          FakeReply(200, fixture('checkout_transaction_paid_plan.json')),
      'GET /checkout/transaction/$_paidToken':
          FakeReply(200, fixture('checkout_transaction_paid_token.json')),
      'GET /checkout/transaction/$_cancelled': FakeReply(
          200, fixture('checkout_transaction_cancelled_combined.json')),
      'POST /checkout/repeat/$_cancelled':
          FakeReply(200, fixture('checkout_repeat.json')),
      'GET /membership/plan': FakeReply(200, fixture('club_catalog.json')),
      'GET /checkout/channels':
          FakeReply(200, fixture('club_channels_sample.json')),
      'GET /checkout/token-options':
          FakeReply(200, fixture('token_options.json')),
      'POST /checkout/calculate':
          FakeReply(200, fixture('checkout_calculate_promo.json')),
      'GET /token/wallet/balance': const FakeReply(200, {
        'data': {'balance': 12}
      }),
      'GET /token/wallet/history':
          FakeReply(200, fixture('token_wallet_history.json')),
      'GET /my/membership':
          FakeReply(200, fixture('club_membership_starter.json')),
      'GET /my/membership/dashboard':
          FakeReply(200, fixture('club_dashboard_starter.json')),
    };

Future<FakeAdapter> _pump(WidgetTester tester, Map<String, FakeReply> replies,
    {String at = '/club/transactions', double width = 393}) async {
  tester.view.physicalSize = Size(width, 2400) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  _opened.clear();
  final adapter = FakeAdapter(replies);
  final dio = fakeDio(adapter);
  final router = GoRouter(initialLocation: at, routes: [
    GoRoute(
        path: '/club/transactions',
        builder: (_, s) => TransactionHistoryPage(
            initial: TransactionCategory.values.firstWhere(
                (c) => c.code == s.uri.queryParameters['category'],
                orElse: () => TransactionCategory.all))),
    GoRoute(
        path: '/club/transactions/:id',
        builder: (_, s) =>
            TransactionDetailPage(transactionId: s.pathParameters['id']!)),
    GoRoute(
        path: '/club/payment/:id',
        builder: (_, s) =>
            Scaffold(body: Text('PAYMENT ${s.pathParameters['id']}'))),
    GoRoute(
        path: '/club/checkout',
        builder: (_, s) => s.uri.queryParameters['probe'] == '1'
            ? CheckoutPage(
                planId: s.uri.queryParameters['plan'] ?? '',
                durationId: s.uri.queryParameters['duration'] ?? '',
                bundleId: s.uri.queryParameters['bundle'],
                promoCode: s.uri.queryParameters['promo'])
            : Scaffold(body: Text('CHECKOUT ${s.uri.query}'))),
    GoRoute(
        path: '/club/plans',
        builder: (_, __) => const Scaffold(body: Text('PLANS'))),
    GoRoute(
        path: '/token',
        builder: (_, s) => s.uri.queryParameters['probe'] == '1'
            ? TokenPage(
                bundleId: s.uri.queryParameters['bundle'],
                tokens: int.tryParse(s.uri.queryParameters['amount'] ?? ''),
                promoCode: s.uri.queryParameters['promo'])
            : Scaffold(body: Text('TOKEN ${s.uri.query}'))),
    GoRoute(path: '/token-page', builder: (_, __) => const TokenPage()),
    GoRoute(
        path: '/club/status', builder: (_, __) => const MembershipStatusPage()),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      clubRepositoryProvider.overrideWithValue(ClubRepository(dio: dio)),
      checkoutRepositoryProvider
          .overrideWithValue(CheckoutRepository(dio: dio)),
      openExternalProvider.overrideWithValue((uri) async {
        _opened.add(uri);
        return true;
      }),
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

Map<String, dynamic> _lastQuery(FakeAdapter a) => a.requests
    .lastWhere((r) => r.path == '/checkout/transactions')
    .queryParameters;

void main() {
  testWidgets('daftar: ID, status, item, dan total tiap transaksi',
      (tester) async {
    await _pump(tester, _replies());
    expect(find.text('Riwayat Transaksi'), findsOneWidget);
    for (final id in [_paidPlan, _paidToken, _cancelled]) {
      expect(find.text(id), findsOneWidget);
    }
    expect(find.text('Berhasil'), findsNWidgets(2));
    expect(find.text('Dibatalkan'), findsOneWidget);
    expect(find.text('REXTRA Club Basic'), findsNWidgets(2));
    expect(find.text('Top up REXTRA Token'), findsNWidgets(2));
    expect(find.text('25 token'), findsOneWidget);
    expect(find.text('Rp33.500'), findsOneWidget);
    expect(find.text('Detail'), findsNWidgets(3));
  });

  testWidgets('kategori Token meminta transaksi token', (tester) async {
    final a = await _pump(tester, _replies());
    a.replies['GET /checkout/transactions'] =
        FakeReply(200, fixture('checkout_transactions_token.json'));
    await _tap(tester, find.text('Token'));
    expect(_lastQuery(a)['category'], 'token');
    expect(find.text(_paidPlan), findsNothing);
    expect(find.text(_paidToken), findsOneWidget);
  });

  testWidgets('pencarian dikirim ke server; tanpa hasil ada pesannya',
      (tester) async {
    final a = await _pump(tester, _replies());
    a.replies['GET /checkout/transactions'] =
        FakeReply(200, fixture('checkout_transactions_empty.json'));
    await tester.enterText(find.byType(TextField), 'ZZZ');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(_lastQuery(a)['search'], 'ZZZ');
    expect(find.text('Transaksi tidak ditemukan'), findsOneWidget);
    expect(
        find.text(
            'Coba ubah tanggal, kata kunci lain, atau periksa ID transaksi.'),
        findsOneWidget);
  });

  testWidgets('belum ada transaksi, juga per kategori', (tester) async {
    await _pump(tester, {
      ..._replies(),
      'GET /checkout/transactions':
          FakeReply(200, fixture('checkout_transactions_empty.json')),
    });
    expect(find.text('Tidak ada transaksi'), findsOneWidget);
    expect(
        find.textContaining('Pilih tanggal lain untuk melihat transaksi '
            'sebelumnya.'),
        findsOneWidget);
    await _tap(tester, find.text('Club'));
    expect(find.text('Tidak ada transaksi membership'), findsOneWidget);
    await _tap(tester, find.text('Token'));
    expect(find.text('Tidak ada transaksi token'), findsOneWidget);
  });

  testWidgets('gagal dimuat lalu Coba Lagi', (tester) async {
    final a = await _pump(tester, {
      ..._replies(),
      'GET /checkout/transactions': const FakeReply(500, {'success': false}),
    });
    expect(find.text('Gagal memuat transaksi'), findsOneWidget);
    expect(find.text('Terjadi kesalahan. Silakan coba lagi.'), findsOneWidget);
    a.replies['GET /checkout/transactions'] =
        FakeReply(200, fixture('checkout_transactions.json'));
    await _tap(tester, find.text('Coba Lagi'));
    expect(find.text(_paidPlan), findsOneWidget);
  });

  testWidgets('tagihan menunggu dan yang lewat batas waktu', (tester) async {
    await _pump(tester, {
      ..._replies(),
      'GET /checkout/transactions': const FakeReply(200, {
        'data': [
          {
            'transaction_id': 'TRX-WAIT',
            'payment_status': 'pending',
            'total_amount': 33500,
            'created_at': '2026-12-28T10:00:00Z',
            'expires_at': '2099-01-01T00:00:00Z',
            'items': [
              {'type': 'membership', 'name': 'REXTRA Club Basic'}
            ],
          },
          {
            'transaction_id': 'TRX-LATE',
            'payment_status': 'pending',
            'total_amount': 33500,
            'created_at': '2026-12-27T10:00:00Z',
            'expires_at': '2026-12-27T16:00:00Z',
            'items': [
              {'type': 'membership', 'name': 'REXTRA Club Basic'}
            ],
          },
        ],
        'meta': {'total': 2},
      }),
    });
    expect(find.text('Menunggu Pembayaran'), findsOneWidget);
    expect(find.text('Selesaikan pembayaran sebelum kedaluwarsa.'),
        findsOneWidget);
    expect(find.text('Gagal'), findsOneWidget);
    expect(find.text('Batas waktu pembayaran telah berakhir.'), findsOneWidget);
    // Yang menunggu dibuka di halaman pembayaran (bayar atau batalkan).
    await _tap(tester, find.text('Detail'));
    expect(find.text('PAYMENT TRX-WAIT'), findsOneWidget);
  });

  testWidgets('detail berhasil: informasi, item, dan rincian biaya',
      (tester) async {
    await _pump(tester, _replies());
    await _tap(
        tester,
        find.descendant(
            of: find.ancestor(
                of: find.text(_paidPlan), matching: find.byType(Card)),
            matching: find.text('Detail')));
    expect(find.text('Detail Transaksi'), findsOneWidget);
    expect(find.text('Informasi Transaksi'), findsOneWidget);
    expect(find.text('Mulai Transaksi'), findsOneWidget);
    expect(find.text('BCA Virtual Account'), findsOneWidget);
    expect(find.text('Penyelesaian'), findsOneWidget);
    expect(find.text('Item Transaksi'), findsOneWidget);
    expect(find.text('Membership Baru — REXTRA Club Basic'), findsOneWidget);
    expect(find.text('Subtotal (1 item)'), findsOneWidget);
    expect(find.text('Biaya layanan'), findsOneWidget);
    expect(find.text('Total Transaksi'), findsOneWidget);
    expect(find.text('Rp33.500'), findsOneWidget);
    expect(find.text('Ulangi Transaksi'), findsNothing);
    expect(find.text('Alasan Pembatalan'), findsNothing);
  });

  testWidgets('detail dibatalkan: alasan, lalu Ulangi Transaksi ke checkout',
      (tester) async {
    final a =
        await _pump(tester, _replies(), at: '/club/transactions/$_cancelled');
    expect(find.text('Dibatalkan'), findsOneWidget);
    expect(find.text('Alasan Pembatalan'), findsOneWidget);
    expect(find.text('Budget tidak mencukupi'), findsOneWidget);
    expect(find.text('Penyelesaian'), findsNothing);
    expect(find.text('Total 10 token'), findsOneWidget);
    expect(find.text('Subtotal (2 item)'), findsOneWidget);
    await _tap(tester, find.text('Ulangi Transaksi'));
    expect(a.requests.any((r) => r.path == '/checkout/repeat/$_cancelled'),
        isTrue);
    expect(
        find.text('CHECKOUT plan=4fdddcd0-3ba0-45bd-89d6-eca702b5596f'
            '&duration=d7255c05-3096-4fc7-a8d8-92e79357b3ce'
            '&bundle=dddebcb6-7cfa-4dc1-b0c8-0be4af9bed6e'),
        findsOneWidget);
  });

  testWidgets('ulangi gagal: pesan, tetap di detail', (tester) async {
    await _pump(
        tester,
        {
          ..._replies(),
          'POST /checkout/repeat/$_cancelled':
              FakeReply(400, fixture('checkout_repeat_refused.json')),
        },
        at: '/club/transactions/$_cancelled');
    await _tap(tester, find.text('Ulangi Transaksi'));
    expect(find.text('Transaksi ini belum bisa diulang. Coba lagi nanti.'),
        findsOneWidget);
    expect(find.text('Detail Transaksi'), findsOneWidget);
  });

  testWidgets('checkout dari Ulangi Transaksi membawa paket token yang sama',
      (tester) async {
    final a = await _pump(tester, _replies(),
        at: '/club/checkout?probe=1&plan=4fdddcd0-3ba0-45bd-89d6-eca702b5596f'
            '&duration=d7255c05-3096-4fc7-a8d8-92e79357b3ce'
            '&bundle=00000000-0000-0000-0000-000000000001');
    final sent = a.bodies[a.requests
        .lastIndexWhere((r) => r.path == '/checkout/calculate')] as Map;
    expect(sent['token_bundle_package_id'],
        '00000000-0000-0000-0000-000000000001');
  });

  testWidgets('dari status membership ke Riwayat Transaksi', (tester) async {
    final a = await _pump(tester, _replies(), at: '/club/status');
    await _tap(tester, find.text('Riwayat Transaksi'));
    expect(find.text(_paidPlan), findsOneWidget);
    expect(_lastQuery(a).containsKey('category'), isFalse);
  });

  testWidgets('dari halaman token ke riwayat kategori Token', (tester) async {
    final a = await _pump(
        tester,
        {
          ..._replies(),
          'GET /checkout/transactions':
              FakeReply(200, fixture('checkout_transactions_token.json')),
        },
        at: '/token-page');
    await _tap(tester, find.text('Lihat riwayat transaksi'));
    expect(find.text('Riwayat Transaksi'), findsOneWidget);
    expect(_lastQuery(a)['category'], 'token');
  });

  testWidgets('filter status: Gagal dikirim sebagai state=failed',
      (tester) async {
    final a = await _pump(tester, _replies());
    a.replies['GET /checkout/transactions'] =
        FakeReply(200, fixture('checkout_transactions_empty.json'));
    await _tap(tester, find.text('Status: Semua'));
    await _tap(tester, find.text('Gagal'));
    expect(_lastQuery(a)['state'], 'failed');
    expect(find.text('Status: Gagal'), findsOneWidget);
    expect(find.text('Transaksi tidak ditemukan'), findsOneWidget);
    expect(find.text('Coba ubah tanggal, filter status, atau kata kunci.'),
        findsOneWidget);
    await _tap(tester, find.text('Status: Gagal'));
    await _tap(tester, find.text('Semua status'));
    expect(_lastQuery(a).containsKey('state'), isFalse);
  });

  testWidgets('selalu satu rentang tanggal, paling lama 31 hari',
      (tester) async {
    final a = await _pump(tester, _replies());
    final now = DateTime.now();
    DateTime sent(String k) => DateTime.parse(_lastQuery(a)[k]).toLocal();
    expect(sent('from'), DateTime(now.year, now.month, now.day - 30));
    expect(sent('to'), DateTime(now.year, now.month, now.day + 1));

    // Tanggal awal jauh ke belakang: tanggal akhir ikut, tetap 31 hari.
    await _tap(tester, find.byIcon(Icons.calendar_month_rounded));
    tester
        .widget<DateInputField>(find.byType(DateInputField).first)
        .onChanged(DateTime(2026, 1, 1));
    await tester.pump();
    expect(find.text('31-01-2026'), findsOneWidget);
    await _tap(tester, find.text('Tampilkan'));
    expect(find.text('1 Jan 2026 – 31 Jan 2026'), findsOneWidget);
    expect(sent('from'), DateTime(2026, 1, 1));
    expect(sent('to'), DateTime(2026, 2, 1));

    // Tanggal akhir sebelum tanggal awal: tanggal awal ikut mundur.
    await _tap(tester, find.byIcon(Icons.calendar_month_rounded));
    tester
        .widget<DateInputField>(find.byType(DateInputField).last)
        .onChanged(DateTime(2025, 12, 31));
    await tester.pump();
    expect(find.text('01-12-2025'), findsOneWidget);
    await _tap(tester, find.text('Tampilkan'));

    // Pencarian dan kategori tetap memakai rentang itu.
    await _tap(tester, find.text('Token'));
    expect(sent('from'), DateTime(2025, 12, 1));
    expect(_lastQuery(a)['category'], 'token');
  });

  testWidgets('memilih tanggal muat di lebar 320', (tester) async {
    await _pump(tester, _replies(), width: 320);
    await _tap(tester, find.byIcon(Icons.calendar_month_rounded));
    expect(find.text('Rentang tanggal'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('berhasil: unduh faktur PDF lewat tautan', (tester) async {
    await _pump(
        tester,
        {
          ..._replies(),
          'POST /checkout/transaction/$_paidPlan/invoice-link':
              FakeReply(200, fixture('checkout_invoice_link.json')),
        },
        at: '/club/transactions/$_paidPlan');
    await _tap(tester, find.text('Unduh Faktur Transaksi'));
    await _tap(tester, find.text('Unduh PDF'));
    expect(_opened.single.path, '/api/v1/checkout/invoice/download');
  });

  testWidgets('berhasil: kirim faktur ke email, juga bila gagal',
      (tester) async {
    final a = await _pump(
        tester,
        {
          ..._replies(),
          'POST /checkout/transaction/$_paidPlan/invoice-email':
              FakeReply(200, fixture('checkout_invoice_email.json')),
        },
        at: '/club/transactions/$_paidPlan');
    await _tap(tester, find.text('Unduh Faktur Transaksi'));
    await _tap(tester, find.text('Kirim ke email'));
    expect(find.textContaining('Faktur dikirim ke qa-e2e-invoice-'),
        findsOneWidget);
    a.replies['POST /checkout/transaction/$_paidPlan/invoice-email'] =
        const FakeReply(500, {'success': false});
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Unduh Faktur Transaksi'));
    await _tap(tester, find.text('Kirim ke email'));
    expect(find.text('Email faktur gagal dikirim. Coba lagi nanti.'),
        findsOneWidget);
  });

  testWidgets('unduh faktur gagal: pesan', (tester) async {
    await _pump(
        tester,
        {
          ..._replies(),
          'POST /checkout/transaction/$_paidPlan/invoice-link':
              FakeReply(400, fixture('checkout_invoice_link_refused.json')),
        },
        at: '/club/transactions/$_paidPlan');
    await _tap(tester, find.text('Unduh Faktur Transaksi'));
    await _tap(tester, find.text('Unduh PDF'));
    expect(_opened, isEmpty);
    expect(find.text('Faktur gagal dibuat. Coba lagi.'), findsOneWidget);
  });

  testWidgets('Hubungi Bantuan membuka WhatsApp REXTRA', (tester) async {
    await _pump(tester, _replies(), at: '/club/transactions/$_cancelled');
    await _tap(tester, find.text('Hubungi Bantuan'));
    expect(_opened.single.host, 'wa.me');
    expect(_opened.single.path, '/628133887458');
    expect(_opened.single.queryParameters['text'], contains(_cancelled));
  });

  testWidgets('ulangi top up: jumlah token yang sama di halaman token',
      (tester) async {
    await _pump(
        tester,
        {
          ..._replies(),
          'POST /checkout/repeat/$_cancelled':
              FakeReply(200, fixture('checkout_repeat_token.json')),
        },
        at: '/club/transactions/$_cancelled');
    await _tap(tester, find.text('Ulangi Transaksi'));
    expect(find.text('TOKEN amount=37'), findsOneWidget);
  });

  testWidgets('ulangi saat ada tagihan menunggu: buka tagihan itu',
      (tester) async {
    await _pump(
        tester,
        {
          ..._replies(),
          'POST /checkout/repeat/$_cancelled':
              FakeReply(200, fixture('checkout_repeat_pending.json')),
        },
        at: '/club/transactions/$_cancelled');
    await _tap(tester, find.text('Ulangi Transaksi'));
    expect(find.text('PAYMENT TRX-20261228-ECKH'), findsOneWidget);
    expect(
        find.text('Kamu masih punya tagihan yang menunggu pembayaran. '
            'Selesaikan atau batalkan dulu.'),
        findsOneWidget);
  });

  testWidgets('ulangi paket yang tidak dijual lagi: ke daftar paket',
      (tester) async {
    await _pump(
        tester,
        {
          ..._replies(),
          'POST /checkout/repeat/$_cancelled': const FakeReply(200, {
            'data': {
              'change_type': 'PEMBELIAN_BARU',
              'plan_id': 'p1',
              'duration_id': 'd1',
              'plan_available': false,
              'bundle_available': true,
            }
          }),
        },
        at: '/club/transactions/$_cancelled');
    await _tap(tester, find.text('Ulangi Transaksi'));
    expect(find.text('PLANS'), findsOneWidget);
    expect(
        find.text('Paket sebelumnya sudah tidak tersedia. Pilih paket lain.'),
        findsOneWidget);
  });

  testWidgets('ulangi saat paket token tidak dijual lagi: tanpa token',
      (tester) async {
    await _pump(
        tester,
        {
          ..._replies(),
          'POST /checkout/repeat/$_cancelled': const FakeReply(200, {
            'data': {
              'change_type': 'PEMBELIAN_BARU',
              'plan_id': 'p1',
              'duration_id': 'd1',
              'token_amount': 10,
              'plan_available': true,
              'bundle_available': false,
            }
          }),
        },
        at: '/club/transactions/$_cancelled');
    await _tap(tester, find.text('Ulangi Transaksi'));
    expect(find.text('CHECKOUT plan=p1&duration=d1'), findsOneWidget);
    expect(
        find.text('Paket token sebelumnya sudah tidak dijual, jadi tidak '
            'ikut dibeli.'),
        findsOneWidget);
  });

  testWidgets('halaman token dari Ulangi Transaksi: jumlah terisi',
      (tester) async {
    await _pump(
        tester,
        {
          ..._replies(),
          'POST /checkout/token-calculate':
              FakeReply(200, fixture('token_calculate_promo.json')),
        },
        at: '/token?probe=1&amount=37');
    expect(
        find.descendant(of: find.byType(TextField), matching: find.text('37')),
        findsOneWidget);
  });

  testWidgets('halaman token dari Ulangi Transaksi: paket terpilih',
      (tester) async {
    final a = await _pump(
        tester,
        {
          ..._replies(),
          'POST /checkout/token-calculate':
              FakeReply(200, fixture('token_calculate_promo.json')),
        },
        at: '/token?probe=1&bundle=00000000-0000-0000-0000-000000000002&promo=HEMAT10');
    final sent = a.bodies[a.requests
        .lastIndexWhere((r) => r.path == '/checkout/token-calculate')] as Map;
    expect(sent['bundle_id'], '00000000-0000-0000-0000-000000000002');
    expect(sent['promo_code'], 'HEMAT10');
  });
}
