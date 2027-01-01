import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/kenalidiri/data/career_profile_api.dart';
import 'package:rextra_app/features/kenalidiri/presentation/kenalidiri_history_page.dart';
import 'package:rextra_app/features/persona/domain/persona_models.dart';
import 'package:rextra_app/features/persona/presentation/providers/persona_provider.dart';

import 'support/fake_adapter.dart';
import 'support/fixed_persona.dart';

Map<String, Object?> _entry(int id, String goal, String session,
        {String code = ''}) =>
    {
      'id': id,
      'status': session == 'completed'
          ? 'completed'
          : session == 'cancelled'
              ? 'abandoned'
              : 'ongoing',
      'started_at': '2026-12-2${id}T08:00:00Z',
      'session_token': 't$id',
      'test_goal': goal,
      'session_status': session,
      'riasec_code': code.isEmpty ? null : code,
    };

Future<void> _pump(WidgetTester tester, List<Object?> entries) async {
  tester.view.physicalSize = const Size(393 * 3, 1600 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  Widget page(String t) => Scaffold(body: Text(t));
  final router = GoRouter(initialLocation: '/kenali/history', routes: [
    GoRoute(path: '/kenali', builder: (_, __) => page('HOME')),
    GoRoute(
        path: '/kenali/history',
        builder: (_, __) => const KenaliDiriHistoryPage()),
    GoRoute(path: '/kenali/info', builder: (_, __) => page('INFO')),
    for (final p in [
      '/kenali/riasec/:token',
      '/kenali/ikigai/:token',
      '/kenali/result/personality/:token',
      '/kenali/result/recommendation/:token',
      '/kenali/result/fit-check/:token',
    ])
      GoRoute(
          path: p,
          builder: (_, s) =>
              page('GO ${p.replaceAll(':token', s.pathParameters['token']!)}')),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      personaProvider.overrideWith((ref) =>
          FixedPersona(personaState(PersonaType.builder, education: true))),
      careerProfileApiProvider
          .overrideWithValue(CareerProfileApi(fakeDio(FakeAdapter({
        'GET /token/wallet/balance': const FakeReply(200, {
          'data': {'balance': 0}
        }),
        'GET /kenali-diri/history': FakeReply(200, entries),
      })))),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
}

Future<void> _tab(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(Tab, label));
  await tester.pumpAndSettle();
}

void main() {
  final all = [
    _entry(1, 'RECOMMENDATION', 'riasec_ongoing'),
    _entry(2, 'RECOMMENDATION', 'riasec_completed', code: 'RIA'),
    _entry(3, 'RECOMMENDATION', 'ikigai_ongoing', code: 'SEC'),
    _entry(4, 'RECOMMENDATION', 'completed', code: 'IAS'),
    _entry(5, 'FIT_CHECK', 'completed', code: 'IR'),
    _entry(6, 'RECOMMENDATION', 'cancelled'),
  ];

  testWidgets('tab Selesai: rekomendasi dan kecocokan', (tester) async {
    await _pump(tester, all);
    expect(find.text('Rekomendasi Profesi'), findsOneWidget);
    expect(find.text('Kecocokan Profesi'), findsOneWidget);
    expect(find.text('Selesai'), findsNWidgets(3)); // tab + 2 chips
    expect(find.text('Dibatalkan'), findsOneWidget); // tab only

    await tester.tap(find.text('IAS'));
    await tester.pumpAndSettle();
    expect(find.text('GO /kenali/result/recommendation/t4'), findsOneWidget);
  });

  testWidgets('kecocokan selesai membuka hasil fit-check', (tester) async {
    await _pump(tester, all);
    await tester.tap(find.text('IR'));
    await tester.pumpAndSettle();
    expect(find.text('GO /kenali/result/fit-check/t5'), findsOneWidget);
  });

  testWidgets('tab Berlangsung: chip dan tujuan per status', (tester) async {
    await _pump(tester, all);
    await _tab(tester, 'Berlangsung');
    expect(find.text('RIASEC selesai · Ikigai belum dibuka'), findsOneWidget);
    expect(find.text('Ikigai berlangsung'), findsOneWidget);
    expect(find.text('Berlangsung'), findsNWidgets(2)); // tab + chip

    await tester.tap(find.text('RIASEC selesai · Ikigai belum dibuka'));
    await tester.pumpAndSettle();
    expect(find.text('GO /kenali/result/personality/t2'), findsOneWidget);
  });

  testWidgets('Berlangsung: RIASEC dan Ikigai dilanjutkan', (tester) async {
    await _pump(tester, all);
    await _tab(tester, 'Berlangsung');
    await tester.tap(find.text('Ikigai berlangsung'));
    await tester.pumpAndSettle();
    expect(find.text('GO /kenali/ikigai/t3'), findsOneWidget);
  });

  testWidgets('RIASEC berlangsung dibuka lagi', (tester) async {
    await _pump(tester, all);
    await _tab(tester, 'Berlangsung');
    await tester.tap(find.text('Berlangsung').last);
    await tester.pumpAndSettle();
    expect(find.text('GO /kenali/riasec/t1'), findsOneWidget);
  });

  testWidgets('dibatalkan hanya di tab Dibatalkan dan tidak bisa dibuka',
      (tester) async {
    await _pump(tester, all);
    await _tab(tester, 'Dibatalkan');
    expect(find.text('Dibatalkan'), findsNWidgets(2)); // tab + chip
    await tester.tap(find.text('Dibatalkan').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('GO '), findsNothing);
  });

  testWidgets('tes ulang diberi nomor, yang paling baru ditandai',
      (tester) async {
    await _pump(tester, all);
    // Hasil RIASEC ada di tes 2, 3, 4, dan 5: nomornya 1 sampai 4.
    expect(find.text('Tes ke-3'), findsOneWidget);
    expect(find.text('Tes ke-4'), findsOneWidget);
    expect(find.text('Terbaru'), findsOneWidget);
    await _tab(tester, 'Berlangsung');
    expect(find.text('Tes ke-1'), findsOneWidget);
    expect(find.text('Tes ke-2'), findsOneWidget);
    expect(find.text('Terbaru'), findsNothing);
    await _tab(tester, 'Dibatalkan');
    expect(find.textContaining('Tes ke-'), findsNothing);
  });

  testWidgets('kosong: teks ajakan mulai tes', (tester) async {
    await _pump(tester, const []);
    expect(
        find.text(
            'Belum ada riwayat tes. Mulai Tes Profil Karier untuk melihat hasilmu di sini.'),
        findsOneWidget);
  });
}
