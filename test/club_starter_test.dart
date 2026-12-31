import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/club/data/club_repository.dart';
import 'package:rextra_app/features/club/presentation/free_trial_offer_page.dart';

import 'support/fake_adapter.dart';

Map<String, FakeReply> _replies({
  FakeReply? membership,
  FakeReply claim = const FakeReply(200, {'success': true}),
}) =>
    {
      'GET /my/membership': membership ??
          FakeReply(200, fixture('club_membership_standard.json')),
      'POST /my/claim-starter': claim,
    };

Future<FakeAdapter> _pump(WidgetTester tester, Map<String, FakeReply> replies,
    {Size size = const Size(393, 852)}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter(replies);
  final router =
      GoRouter(initialLocation: '/club/free-trial?next=/kenali', routes: [
    GoRoute(
      path: '/club/free-trial',
      builder: (_, s) =>
          FreeTrialOfferPage(next: s.uri.queryParameters['next'] ?? '/home'),
    ),
    GoRoute(
        path: '/kenali',
        builder: (_, __) => const Scaffold(body: Text('KENALI'))),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      clubRepositoryProvider
          .overrideWithValue(ClubRepository(dio: fakeDio(adapter))),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

void main() {
  group('ClubRepository', () {
    test('membaca status Standard dari backend', () async {
      final repo = ClubRepository(dio: fakeDio(FakeAdapter(_replies())));
      final m = await repo.fetch();
      expect(m!.planName, 'Standard');
      expect(m.hasClaimedStarter, isFalse);
      expect(m.expiredAt, isNull);
      expect(m.canClaimStarter, isTrue);
    });

    test('membaca Starter beserta tanggal berakhir', () async {
      final repo = ClubRepository(
          dio: fakeDio(FakeAdapter(_replies(
              membership:
                  FakeReply(200, fixture('club_membership_starter.json'))))));
      final m = await repo.fetch();
      expect(m!.planName, 'Starter');
      expect(m.hasClaimedStarter, isTrue);
      expect(m.expiredAt, DateTime.utc(2027, 1, 26, 9, 18, 57));
      expect(m.canClaimStarter, isFalse);
    });

    test('gagal memuat memberi null', () async {
      final repo = ClubRepository(
          dio: fakeDio(FakeAdapter(
              _replies(membership: const FakeReply(500, {'success': false})))));
      expect(await repo.fetch(), isNull);
    });

    test('klaim Starter: 200 berhasil, selain itu gagal', () async {
      final ok = FakeAdapter(_replies());
      expect(await ClubRepository(dio: fakeDio(ok)).claimStarter(), isTrue);
      expect(ok.requests.single.path, '/my/claim-starter');
      expect(ok.requests.single.method, 'POST');

      final refused = FakeAdapter(
          _replies(claim: const FakeReply(400, {'success': false})));
      expect(
          await ClubRepository(dio: fakeDio(refused)).claimStarter(), isFalse);
    });

    test('label status per paket', () {
      MembershipStatus s(String plan) => MembershipStatus(
          planName: plan, hasClaimedStarter: false, paidCycleCount: 0);
      expect(membershipLabel(null), '-');
      expect(membershipLabel(s('Standard')), 'Standard - NON CLUB');
      expect(membershipLabel(s('Starter')), 'Starter - FREE TRIAL');
      expect(membershipLabel(s('Basic')), 'Basic - REXTRA CLUB');
      expect(membershipLabel(s('Max')), 'Max - REXTRA CLUB');
    });

    test('uji coba 7 hari baru diingatkan 3 hari sebelum habis', () {
      final start = DateTime(2026, 12, 1, 10);
      MembershipExpiry at(int trial, int left) {
        final end = start.add(Duration(days: trial));
        return MembershipStatus(
                planName: 'Starter',
                hasClaimedStarter: true,
                paidCycleCount: 0,
                startedAt: start,
                expiredAt: end)
            .expiryAt(end.subtract(Duration(days: left)));
      }

      expect(at(7, 7), MembershipExpiry.active);
      expect(at(7, 4), MembershipExpiry.active);
      expect(at(7, 3), MembershipExpiry.ending);
      expect(at(30, 7), MembershipExpiry.ending);
    });

    test('Club yang pernah dibeli tidak bisa klaim Starter', () {
      const m = MembershipStatus(
          planName: 'Standard', hasClaimedStarter: false, paidCycleCount: 1);
      expect(m.canClaimStarter, isFalse);
    });
  });

  group('FreeTrialOfferPage', () {
    testWidgets('menawarkan Free Trial 30 hari tanpa token', (tester) async {
      await _pump(tester, _replies());
      expect(
          find.text('Coba Starter Plan gratis 30\u00A0hari'), findsOneWidget);
      expect(find.textContaining('tidak termasuk token'), findsOneWidget);
      expect(find.text('Klaim Free Trial'), findsOneWidget);
      expect(find.text('Nanti saja'), findsOneWidget);
    });

    testWidgets('akun yang baru dihapus: 7 hari, dan disebut alasannya',
        (tester) async {
      await _pump(
          tester,
          _replies(
              membership: const FakeReply(200, {
            'data': {'plan_name': 'Standard', 'starter_trial_days': 7}
          })));
      expect(find.text('Coba Starter Plan gratis 7\u00A0hari'), findsOneWidget);
      expect(
          find.textContaining('dihapus kurang dari 1 bulan'), findsOneWidget);
      expect(find.textContaining('30'), findsNothing);
    });

    testWidgets('klaim lalu lanjut ke tujuan', (tester) async {
      final replies = _replies();
      final adapter = await _pump(tester, replies);
      replies['GET /my/membership'] =
          FakeReply(200, fixture('club_membership_starter.json'));
      await tester.tap(find.text('Klaim Free Trial'));
      await tester.pumpAndSettle();
      expect(adapter.requests.where((r) => r.method == 'POST'), hasLength(1));
      expect(find.text('Free Trial aktif'), findsOneWidget);
      expect(find.text('Berlaku sampai 26 Januari 2027'), findsOneWidget);
      await tester.tap(find.text('Lanjutkan'));
      await tester.pumpAndSettle();
      expect(find.text('KENALI'), findsOneWidget);
    });

    testWidgets('Nanti saja: tetap Standard, tanpa klaim', (tester) async {
      final adapter = await _pump(tester, _replies());
      await tester.tap(find.text('Nanti saja'));
      await tester.pumpAndSettle();
      expect(find.text('KENALI'), findsOneWidget);
      expect(adapter.requests.where((r) => r.method == 'POST'), isEmpty);
    });

    testWidgets('klaim ditolak: pesan dan bisa coba lagi', (tester) async {
      await _pump(
          tester, _replies(claim: const FakeReply(400, {'success': false})));
      await tester.tap(find.text('Klaim Free Trial'));
      await tester.pumpAndSettle();
      expect(find.text('Free Trial belum bisa diklaim. Coba lagi.'),
          findsOneWidget);
      expect(find.text('Klaim Free Trial'), findsOneWidget);
    });

    testWidgets('sudah pernah klaim: langsung ke tujuan', (tester) async {
      await _pump(
          tester,
          _replies(
              membership:
                  FakeReply(200, fixture('club_membership_starter.json'))));
      expect(find.text('KENALI'), findsOneWidget);
    });

    testWidgets('status gagal dimuat: tidak menghalangi, lanjut ke tujuan',
        (tester) async {
      await _pump(tester,
          _replies(membership: const FakeReply(500, {'success': false})));
      expect(find.text('KENALI'), findsOneWidget);
    });

    testWidgets('muat di layar 320 tanpa overflow', (tester) async {
      await _pump(tester, _replies(), size: const Size(320, 568));
      expect(tester.takeException(), isNull);
      expect(find.text('Klaim Free Trial'), findsOneWidget);
    });
  });
}
