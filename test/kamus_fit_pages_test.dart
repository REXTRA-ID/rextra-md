import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/kamus_karier/data/kamus_repository.dart';
import 'package:rextra_app/features/kamus_karier/presentation/kamus_routes.dart';
import 'package:rextra_app/features/kamus_karier/presentation/kamus_tab_view.dart';

import 'support/fake_adapter.dart';
import 'support/fixed_persona.dart';

const _fitPath = 'GET /jelajah-profesi/professions/backend-engineer/fit';

Future<FakeAdapter> _pump(WidgetTester tester, Map<String, FakeReply> replies,
    {required String location}) async {
  tester.view.physicalSize = const Size(393, 2200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({
    'GET /jelajah-profesi/categories':
        FakeReply(200, fixture('kamus_categories.json')),
    'GET /jelajah-profesi/professions':
        FakeReply(200, fixture('kamus_professions.json')),
    'GET /jelajah-profesi/professions/backend-engineer':
        FakeReply(200, fixture('kamus_detail.json')),
    ...replies,
  });
  Widget stub(String text) => Scaffold(body: Text(text));
  final router = GoRouter(initialLocation: location, routes: [
    GoRoute(
        path: '/tab', builder: (_, __) => const Scaffold(body: KamusTabView())),
    ...kamusDetailRoutes,
    GoRoute(path: '/kenali', builder: (_, __) => stub('KENALI')),
    GoRoute(path: '/kenali/history', builder: (_, __) => stub('RIWAYAT')),
    GoRoute(
        path: '/home',
        builder: (_, s) => stub('HOME ${s.uri.queryParameters['tab']}')),
    GoRoute(
        path: '/rencana-karier/buat',
        builder: (_, s) => stub('FORM ${s.uri.queryParameters['posisi']}')),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      kamusRepositoryProvider
          .overrideWithValue(KamusRepository(dio: fakeDio(adapter))),
      ...missionOverrides(adapter),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('detail punya Cek Kecocokan yang membuka hasil', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(
        tester, {_fitPath: FakeReply(200, fixture('kamus_fit_medium.json'))},
        location: '/kamus-karier/backend-engineer');
    expect(find.text('berdasarkan profil karier'), findsOneWidget);
    await _tapText(tester, 'Cek Kecocokan');
    expect(find.text('Kecocokan Sedang'), findsOneWidget);
    expect(
        find.bySemanticsLabel('Profil karier kamu: kode IR, huruf dominan I'),
        findsOneWidget);
    expect(find.bySemanticsLabel('Profesi: kode RI, huruf dominan R'),
        findsOneWidget);
    expect(find.text('Komposisi huruf sama (I, R).'), findsOneWidget);
    expect(find.textContaining('Lorem'), findsNothing);
    semantics.dispose();
  });

  testWidgets('Sedang: Lihat Rekomendasi ke riwayat Kenali Diri',
      (tester) async {
    await _pump(
        tester, {_fitPath: FakeReply(200, fixture('kamus_fit_medium.json'))},
        location: '/kamus-karier/backend-engineer/kecocokan');
    await _tapText(tester, 'Lihat Rekomendasi');
    expect(find.text('RIWAYAT'), findsOneWidget);
  });

  testWidgets('Sedang: Tetap Buat Rencana membawa nama profesi',
      (tester) async {
    await _pump(
        tester, {_fitPath: FakeReply(200, fixture('kamus_fit_medium.json'))},
        location: '/kamus-karier/backend-engineer/kecocokan');
    await _tapText(tester, 'Tetap Buat Rencana');
    expect(find.text('FORM Backend Engineer'), findsOneWidget);
  });

  testWidgets('Tinggi: satu tombol utama Buat Rencana', (tester) async {
    await _pump(
        tester, {_fitPath: FakeReply(200, fixture('kamus_fit_high.json'))},
        location: '/kamus-karier/backend-engineer/kecocokan');
    expect(find.text('Kecocokan Tinggi'), findsOneWidget);
    expect(find.bySemanticsLabel('Tingkat kecocokan 3 dari 3 bintang'),
        findsOneWidget);
    expect(find.text('Tetap Lanjut'), findsNothing);
    await _tapText(tester, 'Buat Rencana');
    expect(find.text('FORM Backend Systems Architect'), findsOneWidget);
  });

  testWidgets('Rendah: Cari Alternatif kembali ke Kamus Karier',
      (tester) async {
    await _pump(
        tester, {_fitPath: FakeReply(200, fixture('kamus_fit_low.json'))},
        location: '/kamus-karier/backend-engineer/kecocokan');
    expect(find.text('Kecocokan Rendah'), findsOneWidget);
    expect(find.textContaining('bukan larangan'), findsOneWidget);
    await _tapText(tester, 'Cari Alternatif');
    expect(find.text('HOME kamus'), findsOneWidget);
  });

  testWidgets('bintang kecocokan Sedang: 2 dari 3', (tester) async {
    await _pump(
        tester, {_fitPath: FakeReply(200, fixture('kamus_fit_medium.json'))},
        location: '/kamus-karier/backend-engineer/kecocokan');
    expect(find.bySemanticsLabel('Tingkat kecocokan 2 dari 3 bintang'),
        findsOneWidget);
  });

  testWidgets('bintang kecocokan Rendah: 1 dari 3', (tester) async {
    await _pump(
        tester, {_fitPath: FakeReply(200, fixture('kamus_fit_low.json'))},
        location: '/kamus-karier/backend-engineer/kecocokan');
    expect(find.bySemanticsLabel('Tingkat kecocokan 1 dari 3 bintang'),
        findsOneWidget);
  });

  testWidgets('Rendah: Tetap Lanjut ke form rencana', (tester) async {
    await _pump(
        tester, {_fitPath: FakeReply(200, fixture('kamus_fit_low.json'))},
        location: '/kamus-karier/backend-engineer/kecocokan');
    await _tapText(tester, 'Tetap Lanjut');
    expect(find.textContaining('FORM Business Development'), findsOneWidget);
  });

  testWidgets('hasil kecocokan menyelesaikan misi Uji Kecocokan',
      (tester) async {
    final a = await _pump(
        tester, {_fitPath: FakeReply(200, fixture('kamus_fit_medium.json'))},
        location: '/kamus-karier/backend-engineer/kecocokan');
    expect(sentMissions(a), contains('profession_fit_checked'));
  });

  testWidgets('belum tes: misi Uji Kecocokan belum selesai', (tester) async {
    final a = await _pump(
        tester, {_fitPath: FakeReply(200, fixture('kamus_fit_no_riasec.json'))},
        location: '/kamus-karier/backend-engineer/kecocokan');
    expect(sentMissions(a), isNot(contains('profession_fit_checked')));
  });

  testWidgets('belum tes: arahkan ke Tes Profil Karier', (tester) async {
    await _pump(
        tester, {_fitPath: FakeReply(200, fixture('kamus_fit_no_riasec.json'))},
        location: '/kamus-karier/backend-engineer/kecocokan');
    expect(find.text('Ikuti Tes Profil Karier dulu'), findsOneWidget);
    expect(find.text('Kecocokan Sedang'), findsNothing);
    await _tapText(tester, 'Mulai Tes Profil Karier');
    expect(find.text('KENALI'), findsOneWidget);
  });

  testWidgets('profesi tanpa kode RIASEC: dijelaskan, tanpa hasil',
      (tester) async {
    await _pump(
        tester,
        {
          _fitPath: FakeReply(200, fixture('kamus_fit_no_profession_code.json'))
        },
        location: '/kamus-karier/backend-engineer/kecocokan');
    expect(find.text('Kode RIASEC profesi ini belum tersedia'), findsOneWidget);
    expect(find.textContaining('Kecocokan Tinggi'), findsNothing);
  });

  testWidgets('gagal dicek: pesan dan coba lagi', (tester) async {
    final a = await _pump(tester, {_fitPath: const FakeReply(500, {})},
        location: '/kamus-karier/backend-engineer/kecocokan');
    expect(find.text('Kecocokan profesi belum bisa dicek.'), findsOneWidget);
    a.replies[_fitPath] = FakeReply(200, fixture('kamus_fit_medium.json'));
    await _tapText(tester, 'Coba lagi');
    expect(find.text('Kecocokan Sedang'), findsOneWidget);
  });

  testWidgets('banner Kamus: sudah tes menampilkan kode profil karier',
      (tester) async {
    await _pump(
        tester,
        {
          'GET /jelajah-profesi/riasec-profile':
              FakeReply(200, fixture('kamus_riasec_profile.json')),
        },
        location: '/tab');
    expect(find.text('Cek Kecocokan Profesi'), findsOneWidget);
    expect(find.textContaining('Kode profil karier kamu IR'), findsOneWidget);
    expect(find.text('Mulai Tes Profil Karier'), findsNothing);
  });

  testWidgets('banner Kamus: belum tes mengajak ke Kenali Diri',
      (tester) async {
    await _pump(
        tester,
        {
          'GET /jelajah-profesi/riasec-profile':
              FakeReply(200, fixture('kamus_riasec_profile_none.json')),
        },
        location: '/tab');
    await _tapText(tester, 'Mulai Tes Profil Karier');
    expect(find.text('KENALI'), findsOneWidget);
  });

  testWidgets('banner Kamus disembunyikan kalau profil gagal dimuat',
      (tester) async {
    await _pump(
        tester,
        {
          'GET /jelajah-profesi/riasec-profile': const FakeReply(500, {}),
        },
        location: '/tab');
    expect(find.text('Cek Kecocokan Profesi'), findsNothing);
    expect(find.text('Backend Engineer'), findsOneWidget);
  });
}
