import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/home/data/home_repository.dart';
import 'package:rextra_app/features/rencana_karier/data/career_plan_repository.dart';
import 'package:rextra_app/features/rencana_karier/presentation/rencana_karier_routes.dart';

import 'support/fake_adapter.dart';

Map _plan() => (fixture('career_plans.json') as Map)['data'][0] as Map;

Future<FakeAdapter> _pump(WidgetTester tester, Map<String, FakeReply> replies,
    {String location = '/rencana-karier'}) async {
  tester.view.physicalSize = const Size(393, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({
    'GET /auth/me': const FakeReply(200, {
      'data': {
        'personal_info': {'username': 'Budi Utomo'}
      }
    }),
    ...replies,
  });
  final dio = fakeDio(adapter);
  final router = GoRouter(initialLocation: location, routes: [
    ...rencanaKarierRoutes,
    GoRoute(
        path: '/home', builder: (_, __) => const Scaffold(body: Text('HOME'))),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      careerPlanRepositoryProvider
          .overrideWithValue(CareerPlanRepository(dio: dio)),
      homeRepositoryProvider.overrideWithValue(HomeRepository(dio: dio)),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

Future<void> _pick(WidgetTester tester, String field, String option) async {
  await tester.ensureVisible(find.byKey(Key('plan-$field')));
  await tester.tap(find.byKey(Key('plan-$field')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('belum ada rencana: intro, lalu Buat Sekarang membuka form',
      (tester) async {
    await _pump(tester, {
      'GET /career-plans': const FakeReply(200, {'success': true, 'data': []}),
    });
    expect(
        find.text('Halo, Selamat Datang di Rencana Karier!'), findsOneWidget);
    await tester.tap(find.text('Buat Sekarang'));
    await tester.pumpAndSettle();
    expect(find.text('Buat Rencana'), findsOneWidget);
    // nama terisi dari akun
    expect(find.text('Budi Utomo'), findsOneWidget);
  });

  testWidgets('target posisi wajib; rencana tersimpan lalu layar berhasil',
      (tester) async {
    final adapter = await _pump(
        tester,
        {
          'POST /career-plans':
              FakeReply(200, {'success': true, 'data': _plan()}),
          'GET /career-plans/${_plan()['id']}':
              FakeReply(200, {'success': true, 'data': _plan()}),
        },
        location: '/rencana-karier/buat');

    await tester.enterText(
        find.byKey(const Key('plan-study_program')), 'Sistem Informasi');
    await _pick(tester, 'level', 'S1');
    await _pick(tester, 'year', '2026');
    await _pick(tester, 'term', GoalTerm.medium.label);

    await tester.ensureVisible(find.text('Simpan Rencana'));
    await tester.tap(find.text('Simpan Rencana'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih minimal satu target posisi'), findsOneWidget);
    expect(adapter.requests.where((r) => r.method == 'POST'), isEmpty);

    await _pick(tester, 'target_positions', 'UI/UX Designer');
    await tester.ensureVisible(find.text('Simpan Rencana'));
    await tester.tap(find.text('Simpan Rencana'));
    await tester.pumpAndSettle();

    final body = adapter.bodies.last as Map;
    expect(body['name'], 'Budi Utomo');
    expect(body['level'], 'S1');
    expect(body['graduation_year'], 2026);
    expect(body['goal_term'], 'medium');
    expect(body['target_positions'], ['UI/UX Designer']);
    expect(find.textContaining('Rencana Berhasil Dibuat'), findsOneWidget);

    await tester.tap(find.text('Lihat Rencana'));
    await tester.pumpAndSettle();
    expect(find.text('Rencana Karier'), findsOneWidget);
    expect(find.text('Hapus Rencana'), findsOneWidget);
  });

  testWidgets('posisi dari Kenali Diri sudah terpilih', (tester) async {
    await _pump(tester, {},
        location: '/rencana-karier/buat?posisi=Data%20Scientist');
    expect(find.text('Data Scientist'), findsOneWidget);
  });

  testWidgets('daftar rencana: buka, ubah, simpan, lalu hapus', (tester) async {
    final id = _plan()['id'];
    final adapter = await _pump(tester, {
      'GET /career-plans': FakeReply(200, {
        'success': true,
        'data': [_plan()]
      }),
      'GET /career-plans/$id':
          FakeReply(200, {'success': true, 'data': _plan()}),
      'PUT /career-plans/$id':
          FakeReply(200, {'success': true, 'data': _plan()}),
      'DELETE /career-plans/$id': const FakeReply(200, {'success': true}),
    });
    expect(find.text('Rencana Karier Saya'), findsOneWidget);
    await tester.tap(find.text('UI/UX Designer'));
    await tester.pumpAndSettle();

    await _pick(tester, 'term', GoalTerm.long.label);
    await tester.tap(find.text('Simpan Rencana'));
    await tester.pumpAndSettle();
    final put = adapter.requests.lastWhere((r) => r.method == 'PUT');
    expect((put.data as Map)['goal_term'], 'long');

    await tester.tap(find.text('UI/UX Designer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus Rencana'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Hapus'));
    await tester.pumpAndSettle();
    expect(adapter.requests.any((r) => r.method == 'DELETE'), isTrue);
  });

  testWidgets('gagal memuat lalu Coba lagi memuat ulang daftar',
      (tester) async {
    final adapter = await _pump(tester, {
      'GET /career-plans':
          const FakeReply(500, {'success': false, 'error': 'server sibuk'}),
    });
    expect(find.text('Rencana karier belum bisa dimuat'), findsOneWidget);
    adapter.replies['GET /career-plans'] =
        const FakeReply(200, {'success': true, 'data': []});
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(
        find.text('Halo, Selamat Datang di Rencana Karier!'), findsOneWidget);
  });
}
