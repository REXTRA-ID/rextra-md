import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/club/data/club_repository.dart';
import 'package:rextra_app/features/club/presentation/membership_status_page.dart';
import 'package:rextra_app/features/club/presentation/membership_widgets.dart';

import 'support/fake_adapter.dart';

MembershipStatus _s(String plan) => MembershipStatus(
    planName: plan, hasClaimedStarter: false, paidCycleCount: 0);

Future<FakeAdapter> _page(WidgetTester tester, Map<String, FakeReply> replies,
    {double width = 393}) async {
  tester.view.physicalSize = Size(width, 1200) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter(replies);
  final router = GoRouter(initialLocation: '/start', routes: [
    GoRoute(
        path: '/start',
        builder: (c, __) => Scaffold(
            body: TextButton(
                onPressed: () => c.push('/club/status'),
                child: const Text('BUKA')))),
    GoRoute(
        path: '/club/status', builder: (_, __) => const MembershipStatusPage()),
    GoRoute(
        path: '/club/plans',
        builder: (_, __) => const Scaffold(body: Text('PLANS'))),
  ]);
  await tester.pumpWidget(ProviderScope(overrides: [
    clubRepositoryProvider
        .overrideWithValue(ClubRepository(dio: fakeDio(adapter))),
  ], child: MaterialApp.router(routerConfig: router)));
  await tester.pumpAndSettle();
  await tester.tap(find.text('BUKA'));
  await tester.pumpAndSettle();
  return adapter;
}

void main() {
  test('label status mengikuti format komponen', () {
    expect(membershipLabel(null), '-');
    expect(membershipLabel(_s('Standard')), 'Standard - NON CLUB');
    expect(membershipLabel(_s('Starter')), 'Starter - FREE TRIAL');
    expect(membershipLabel(_s('Basic')), 'Basic - REXTRA CLUB');
    expect(membershipLabel(_s('Plus')), 'Plus - REXTRA CLUB');
  });

  test(
      'gaya per paket: Standard memakai emblem Starter, Club punya emblem sendiri',
      () {
    expect(planStyle('Standard').emblem, planStyle('Starter').emblem);
    expect(planStyle('Max').emblem, contains('max'));
    expect(planStyle('Plus').eyebrow, 'REXTRA CLUB');
    expect(planStyle('Standard').eyebrow, 'NON CLUB');
    expect(planStyle(null).emblem, planStyle('Standard').emblem);
  });

  testWidgets('bar status: label, token, dan bisa diketuk', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MembershipBar(
            status: _s('Max'), tokens: 600, onTap: () => tapped++),
      ),
    ));
    expect(find.text('Max - REXTRA CLUB'), findsOneWidget);
    expect(find.text('Token Dimiliki'), findsOneWidget);
    expect(find.bySemanticsLabel('Token: 600'), findsOneWidget);
    await tester.tap(find.text('Max - REXTRA CLUB'));
    expect(tapped, 1);
  });

  testWidgets('halaman status: paket, masa berlaku, hak akses kosong',
      (tester) async {
    await _page(tester, {
      'GET /my/membership':
          FakeReply(200, fixture('club_membership_starter.json')),
      'GET /my/membership/dashboard':
          FakeReply(200, fixture('club_dashboard_starter.json')),
    });
    expect(find.text('STARTER'), findsOneWidget);
    expect(find.text('FREE TRIAL'), findsOneWidget);
    expect(find.text('Berlaku sampai 26 Januari 2027'), findsOneWidget);
    expect(find.text('Hak akses paketmu belum tersedia.'), findsOneWidget);
    expect(find.bySemanticsLabel('Token: 0'), findsOneWidget);
  });

  testWidgets(
      'halaman status Plus tanpa data hak akses dari server: '
      'benefit paket dari slide', (tester) async {
    await _page(tester, {
      'GET /my/membership':
          FakeReply(200, fixture('club_membership_plus.json')),
      'GET /my/membership/dashboard':
          FakeReply(200, fixture('club_dashboard_plus.json')),
    });
    expect(find.text('PLUS'), findsOneWidget);
    expect(find.text('Hak akses paketmu belum tersedia.'), findsNothing);
    expect(find.text('Akses penuh ke semua fitur aplikasi'), findsOneWidget);
    expect(
        find.text(
            'Prioritas dalam penggunaan fitur AI dan akses modul karier digital'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('halaman status Standard: ajakan memilih paket, bukan kosong',
      (tester) async {
    await _page(
        tester,
        {
          'GET /my/membership':
              FakeReply(200, fixture('club_membership_standard.json')),
          'GET /my/membership/dashboard':
              FakeReply(200, fixture('club_dashboard_starter.json')),
        },
        width: 320);
    expect(find.text('Hak akses paketmu belum tersedia.'), findsNothing);
    expect(
        find.text('Kamu belum berlangganan Rextra Club. Pilih paket untuk '
            'mendapatkan token AI dan akses fitur unggulan REXTRA.'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('halaman status: daftar hak akses dan subfitur bisa dibuka',
      (tester) async {
    await _page(tester, {
      'GET /my/membership':
          FakeReply(200, fixture('club_membership_standard.json')),
      'GET /my/membership/dashboard':
          FakeReply(200, fixture('club_dashboard_benefits.json')),
    });
    expect(find.text('Jelajah Profesi'), findsOneWidget);
    expect(find.text('Tanpa Batas'), findsOneWidget);
    expect(find.text('Tes RIASEC'), findsNothing);
    await tester.tap(find.text('Kenali Diri'));
    await tester.pumpAndSettle();
    expect(find.text('Tes RIASEC'), findsOneWidget);
    expect(find.text('2 Sisa Kuota'), findsOneWidget);
    expect(find.bySemanticsLabel('Token: 600'), findsOneWidget);
  });

  testWidgets('halaman status: gagal dimuat bisa dicoba lagi', (tester) async {
    final replies = {
      'GET /my/membership': const FakeReply(500, {'success': false}),
      'GET /my/membership/dashboard': const FakeReply(500, {'success': false}),
    };
    await _page(tester, replies);
    expect(find.text('Status membership gagal dimuat.'), findsOneWidget);
    replies['GET /my/membership'] =
        FakeReply(200, fixture('club_membership_standard.json'));
    replies['GET /my/membership/dashboard'] =
        FakeReply(200, fixture('club_dashboard_starter.json'));
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('STANDARD'), findsOneWidget);
  });

  testWidgets('halaman status: kembali ke halaman sebelumnya', (tester) async {
    await _page(
        tester,
        {
          'GET /my/membership':
              FakeReply(200, fixture('club_membership_standard.json')),
          'GET /my/membership/dashboard':
              FakeReply(200, fixture('club_dashboard_starter.json')),
        },
        width: 320);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(find.text('BUKA'), findsOneWidget);
  });

  testWidgets('halaman status non-Club: tombol pilih paket', (tester) async {
    await _page(tester, {
      'GET /my/membership':
          FakeReply(200, fixture('club_membership_starter.json')),
      'GET /my/membership/dashboard':
          FakeReply(200, fixture('club_dashboard_starter.json')),
    });
    await tester.ensureVisible(find.text('Pilih Paket Rextra Club'));
    await tester.tap(find.text('Pilih Paket Rextra Club'));
    await tester.pumpAndSettle();
    expect(find.text('PLANS'), findsOneWidget);
  });

  testWidgets('halaman status pelanggan Plus: perpanjang atau ubah paket',
      (tester) async {
    await _page(tester, {
      'GET /my/membership':
          FakeReply(200, fixture('club_membership_plus.json')),
      'GET /my/membership/dashboard':
          FakeReply(200, fixture('club_dashboard_plus.json')),
    });
    expect(find.text('PLUS'), findsOneWidget);
    expect(find.text('Berlaku sampai 27 Desember 2027'), findsOneWidget);
    expect(find.text('Pilih Paket Rextra Club'), findsNothing);
    await tester.ensureVisible(find.text('Perpanjang atau ubah paket'));
    await tester.tap(find.text('Perpanjang atau ubah paket'));
    await tester.pumpAndSettle();
    expect(find.text('PLANS'), findsOneWidget);
  });
}
