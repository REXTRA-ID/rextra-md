import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/club/data/club_repository.dart';
import 'package:rextra_app/features/club/presentation/membership_status_page.dart';

import 'support/fake_adapter.dart';

/// Pengingat masa aktif dan tombol cepat di halaman Membership (UX Rextra
/// Club 1–2): muncul saat sisa ≤ 7 hari, merah lembut setelah berakhir.

MembershipStatus _status(String plan, DateTime? until, {DateTime? grace}) =>
    MembershipStatus(
        planName: plan,
        hasClaimedStarter: plan == 'Starter',
        paidCycleCount: 1,
        expiredAt: until,
        graceUntil: grace);

Map _membership(String plan, Duration left, {Duration? grace}) {
  final now = DateTime.now();
  final json = Map<String, dynamic>.from(
      (fixture('club_membership_plus.json') as Map)['data'] as Map);
  json['plan_name'] = plan;
  json['expired_at'] = now.add(left).toUtc().toIso8601String();
  if (grace != null) {
    json['grace_until'] = now.add(grace).toUtc().toIso8601String();
  }
  return {'data': json};
}

Future<void> _page(WidgetTester tester, Map membership,
    {double width = 393}) async {
  tester.view.physicalSize = Size(width, 1600) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({
    'GET /my/membership': FakeReply(200, membership),
    'GET /my/membership/dashboard':
        FakeReply(200, fixture('club_dashboard_plus.json')),
  });
  final router = GoRouter(initialLocation: '/club/status', routes: [
    GoRoute(
        path: '/club/status', builder: (_, __) => const MembershipStatusPage()),
    for (final p in ['/club/plans', '/token', '/club/transactions'])
      GoRoute(path: p, builder: (_, __) => Scaffold(body: Text('AT $p'))),
  ]);
  await tester.pumpWidget(ProviderScope(overrides: [
    clubRepositoryProvider
        .overrideWithValue(ClubRepository(dio: fakeDio(adapter))),
  ], child: MaterialApp.router(routerConfig: router)));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.first);
  await tester.pumpAndSettle();
  await tester.tap(f.first);
  await tester.pumpAndSettle();
}

void main() {
  group('sisa hari dan keadaan masa aktif', () {
    final now = DateTime(2026, 12, 28, 21, 0);

    test('dihitung per tanggal kalender', () {
      expect(_status('Plus', DateTime(2027, 1, 4, 8)).daysLeft(now), 7);
      expect(_status('Plus', DateTime(2026, 12, 28, 23, 30)).daysLeft(now), 0);
      expect(_status('Plus', DateTime(2026, 12, 29, 1)).daysLeft(now), 1);
      expect(_status('Standard', null).daysLeft(now), isNull);
    });

    test('pengingat muncul saat sisa ≤ 7 hari', () {
      expect(_status('Plus', DateTime(2027, 1, 5, 8)).expiryAt(now),
          MembershipExpiry.active);
      expect(_status('Plus', DateTime(2027, 1, 4, 8)).expiryAt(now),
          MembershipExpiry.ending);
      expect(_status('Plus', DateTime(2026, 12, 28, 23)).expiryAt(now),
          MembershipExpiry.ending);
      expect(_status('Standard', null).expiryAt(now), MembershipExpiry.active);
    });

    test('berakhir: lewat tanggal atau dalam masa tenggang', () {
      expect(_status('Plus', DateTime(2026, 12, 28, 20)).expiryAt(now),
          MembershipExpiry.ended);
      expect(
          _status('Plus', DateTime(2026, 12, 26), grace: DateTime(2027, 1, 2))
              .expiryAt(now),
          MembershipExpiry.ended);
    });
  });

  testWidgets('sisa 5 hari: pengingat amber, lalu Perpanjang Sekarang',
      (tester) async {
    await _page(tester, _membership('Plus', const Duration(days: 5)));
    expect(find.text('Membership kamu akan segera berakhir'), findsOneWidget);
    expect(
        find.text('Langganan REXTRA CLUB kamu akan berakhir dalam 5 hari. '
            'Perpanjang sekarang untuk tetap menikmati akses fitur tanpa '
            'gangguan.'),
        findsOneWidget);
    expect(find.text('Sisa 5 hari'), findsOneWidget);
    expect(find.text('Perpanjang'), findsOneWidget);
    await _tap(tester, find.text('Perpanjang Sekarang'));
    expect(find.text('AT /club/plans'), findsOneWidget);
  });

  testWidgets('masih lama: tanpa pengingat, tombol Upgrade Paket',
      (tester) async {
    await _page(tester, _membership('Plus', const Duration(days: 200)));
    expect(find.text('Membership kamu akan segera berakhir'), findsNothing);
    expect(find.textContaining('Aktif hingga '), findsOneWidget);
    expect(find.text('Sisa 200 hari'), findsOneWidget);
    expect(find.text('Upgrade Paket'), findsOneWidget);
  });

  testWidgets('masa tenggang: Membership berakhir, merah lembut',
      (tester) async {
    await _page(
        tester,
        _membership('Plus', const Duration(days: -2),
            grace: const Duration(days: 5)));
    expect(find.text('Membership kamu sudah berakhir'), findsOneWidget);
    expect(
        find.textContaining('agar tidak kembali ke Standard'), findsOneWidget);
    expect(find.text('Perpanjang Sekarang'), findsOneWidget);
    expect(find.text('Membership kamu akan segera berakhir'), findsNothing);
  });

  testWidgets('uji coba Starter hampir selesai: ajakan pilih paket',
      (tester) async {
    await _page(tester, _membership('Starter', const Duration(days: 3)));
    expect(
        find.text('Masa uji coba kamu akan segera berakhir'), findsOneWidget);
    expect(
        find.text('Masa uji coba Starter kamu akan berakhir dalam 3 hari. '
            'Pilih paket REXTRA CLUB untuk tetap menikmati akses fitur '
            'tanpa gangguan.'),
        findsOneWidget);
    await _tap(tester, find.text('Pilih Paket Sekarang'));
    expect(find.text('AT /club/plans'), findsOneWidget);
  });

  testWidgets('tombol cepat Top Up Token', (tester) async {
    await _page(tester, _membership('Plus', const Duration(days: 200)));
    await _tap(tester, find.text('Top Up Token'));
    expect(find.text('AT /token'), findsOneWidget);
  });

  testWidgets('tombol cepat Riwayat Transaksi', (tester) async {
    await _page(tester, _membership('Plus', const Duration(days: 200)));
    await _tap(tester, find.text('Riwayat Transaksi'));
    expect(find.text('AT /club/transactions'), findsOneWidget);
  });

  testWidgets('Max: Kelola Paket; Standard: Pilih Paket', (tester) async {
    await _page(tester, _membership('Max', const Duration(days: 200)));
    expect(find.text('Kelola Paket'), findsOneWidget);
    await _page(tester, fixture('club_membership_standard.json') as Map);
    expect(find.text('Pilih Paket'), findsOneWidget);
    expect(find.text('Membership kamu akan segera berakhir'), findsNothing);
  });
}
