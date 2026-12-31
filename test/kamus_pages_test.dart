import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/panduan/guide_content.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/kamus_karier/data/kamus_repository.dart';
import 'package:rextra_app/features/kamus_karier/presentation/kamus_routes.dart';
import 'package:rextra_app/features/kamus_karier/presentation/kamus_tab_view.dart';

import 'support/fake_adapter.dart';
import 'support/fixed_persona.dart';
import 'support/guide.dart';

const _list = 'GET /jelajah-profesi/professions';
const _detail = 'GET /jelajah-profesi/professions/backend-engineer';

Future<FakeAdapter> _pump(WidgetTester tester, Map<String, FakeReply> replies,
    {String location = '/tab',
    double height = 1400,
    double width = 393,
    ThemeData? theme}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({
    'GET /jelajah-profesi/categories':
        FakeReply(200, fixture('kamus_categories.json')),
    _list: FakeReply(200, fixture('kamus_professions.json')),
    _detail: FakeReply(200, fixture('kamus_detail.json')),
    ...replies,
  });
  final router = GoRouter(initialLocation: location, routes: [
    GoRoute(
        path: '/tab', builder: (_, __) => const Scaffold(body: KamusTabView())),
    ...kamusDetailRoutes,
    GoRoute(
        path: '/rencana-karier/buat',
        builder: (_, s) =>
            Scaffold(body: Text('FORM ${s.uri.queryParameters['posisi']}'))),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      kamusRepositoryProvider
          .overrideWithValue(KamusRepository(dio: fakeDio(adapter))),
      ...missionOverrides(adapter),
    ],
    child: MaterialApp.router(theme: theme, routerConfig: router),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

List<Map<String, dynamic>> _listQueries(FakeAdapter a) => [
      for (final r in a.requests)
        if (r.path == '/jelajah-profesi/professions') r.queryParameters
    ];

void main() {
  testWidgets('daftar: judul, kategori, kartu profesi dengan angka',
      (tester) async {
    await _pump(tester, {});
    expect(find.text('Kamus Karier Digital'), findsOneWidget);
    expect(find.bySemanticsLabel('Kategori Semua'), findsOneWidget);
    expect(find.bySemanticsLabel('Kategori Business'), findsOneWidget);
    expect(find.text('Backend Engineer'), findsOneWidget);
    expect(
        find.bySemanticsLabel(RegExp(
            r'Backend Engineer.*0 orang menambahkan ke rencana karier.*0 orang menyukai')),
        findsOneWidget);
  });

  testWidgets('memilih kategori memfilter daftar', (tester) async {
    final a = await _pump(tester, {});
    await tester.tap(find.bySemanticsLabel('Kategori Business'));
    await tester.pumpAndSettle();
    expect(_listQueries(a).last['main_category_id'], 6);
    await tester.tap(find.bySemanticsLabel('Kategori Semua'));
    await tester.pumpAndSettle();
    expect(_listQueries(a).last.containsKey('main_category_id'), isFalse);
  });

  testWidgets('pencarian dikirim setelah jeda dan hasil kosong dijelaskan',
      (tester) async {
    final a = await _pump(tester, {});
    a.replies[_list] = FakeReply(200, fixture('kamus_professions_empty.json'));
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump(const Duration(milliseconds: 100));
    expect(_listQueries(a).last.containsKey('search'), isFalse);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(_listQueries(a).last['search'], 'zzz');
    expect(find.text('Profesi tidak ditemukan'), findsOneWidget);
  });

  testWidgets('gagal memuat daftar: pesan dan coba lagi', (tester) async {
    final a = await _pump(tester, {_list: const FakeReply(500, {})});
    expect(find.text('Daftar profesi belum bisa dimuat.'), findsOneWidget);
    a.replies[_list] = FakeReply(200, fixture('kamus_professions.json'));
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Backend Engineer'), findsOneWidget);
  });

  testWidgets('kartu membuka detail; bagian tanpa data disembunyikan',
      (tester) async {
    await _pump(tester, {});
    await tester.tap(find.text('Backend Engineer'));
    await tester.pumpAndSettle();
    // Tab Profil terbuka lebih dulu.
    expect(find.text('Tentang Profesi'), findsOneWidget);
    expect(find.text('Tugas & Tanggung Jawab'), findsOneWidget);
    expect(find.text('Relevansi dengan RIASEC'), findsOneWidget);
    expect(find.text('Keahlian Utama yang Dibutuhkan'), findsNothing);
    await tester.tap(find.text('Kualifikasi'));
    await tester.pumpAndSettle();
    expect(find.text('Keahlian Utama yang Dibutuhkan'), findsOneWidget);
    expect(find.text('Keahlian Pendukung yang Dibutuhkan'), findsNothing);
    await tester.tap(find.text('Prospek'));
    await tester.pumpAndSettle();
    expect(find.text('Karier & Jalur Karier'), findsNothing);
    expect(find.text('Data bagian ini belum tersedia.'), findsOneWidget);
    expect(find.textContaining('Lorem'), findsNothing);
  });

  testWidgets('membuka detail profesi menyelesaikan misi Jelajah Profesi',
      (tester) async {
    final a =
        await _pump(tester, {}, location: '/kamus-karier/backend-engineer');
    expect(sentMissions(a), ['career_dictionary_accessed']);
  });

  testWidgets('daftar profesi saja belum menyelesaikan misi', (tester) async {
    final a = await _pump(tester, {});
    expect(sentMissions(a), isEmpty);
  });

  testWidgets('detail lengkap: jalur karier, gaji, keahlian pendukung',
      (tester) async {
    await _pump(
        tester, {_detail: FakeReply(200, fixture('kamus_detail_full.json'))},
        location: '/kamus-karier/backend-engineer', height: 3000);
    expect(find.text('RI'), findsOneWidget);
    await tester.tap(find.text('Kualifikasi'));
    await tester.pumpAndSettle();
    expect(find.text('Komunikasi'), findsOneWidget);
    expect(find.text('Docker'), findsOneWidget);
    expect(find.text('Teknik Informatika'), findsOneWidget);
    await tester.tap(find.text('Prospek'));
    await tester.pumpAndSettle();
    expect(find.text('Junior Backend Engineer'), findsOneWidget);
    expect(find.textContaining('Rp6 jt – Rp9 jt'), findsOneWidget);
    expect(find.bySemanticsLabel('12 orang menambahkan ke rencana karier'),
        findsOneWidget);
  });

  testWidgets('suka: angka naik dan permintaan terkirim', (tester) async {
    final a = await _pump(
        tester,
        {
          _detail: FakeReply(200, fixture('kamus_detail_full.json')),
          'POST /jelajah-profesi/favorites':
              const FakeReply(200, {'success': true}),
        },
        location: '/kamus-karier/backend-engineer');
    await tester.tap(find.bySemanticsLabel(RegExp('Sukai profesi ini')));
    await tester.pumpAndSettle();
    expect(a.bodies.last, {'profession_id': 4});
    expect(find.bySemanticsLabel(RegExp('Batal menyukai.*8 orang menyukai')),
        findsOneWidget);
  });

  testWidgets('suka gagal: angka kembali dan ada pesan', (tester) async {
    await _pump(
        tester,
        {
          _detail: FakeReply(200, fixture('kamus_detail_full.json')),
          'POST /jelajah-profesi/favorites': const FakeReply(500, {}),
        },
        location: '/kamus-karier/backend-engineer');
    await tester.tap(find.bySemanticsLabel(RegExp('Sukai profesi ini')));
    await tester.pumpAndSettle();
    expect(find.text('Gagal menyukai profesi. Coba lagi.'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Sukai profesi ini.*7 orang menyukai')),
        findsOneWidget);
  });

  testWidgets('tombol tambah ke rencana karier membawa nama profesi',
      (tester) async {
    await _pump(tester, {}, location: '/kamus-karier/backend-engineer');
    await tester.tap(find.text('Tambah ke Rencana Karier'));
    await tester.pumpAndSettle();
    expect(find.text('FORM Backend Engineer'), findsOneWidget);
  });

  testWidgets('profesi tidak ada: pesan jelas dan tombol kembali',
      (tester) async {
    await _pump(
        tester,
        {
          'GET /jelajah-profesi/professions/hilang':
              const FakeReply(404, {'success': false}),
        },
        location: '/kamus-karier/hilang');
    expect(find.text('Profesi tidak ditemukan.'), findsOneWidget);
    expect(find.byTooltip('Kembali'), findsOneWidget);
    expect(find.text('Tambah ke Rencana Karier'), findsNothing);
    // Mencoba lagi tidak akan mengubah hasil 404.
    expect(find.text('Coba lagi'), findsNothing);
    expect(find.text('Kembali ke Kamus Karier'), findsOneWidget);
  });

  testWidgets('detail gagal dimuat (bukan 404): bisa coba lagi',
      (tester) async {
    final a = await _pump(tester, {_detail: const FakeReply(500, {})},
        location: '/kamus-karier/backend-engineer');
    expect(find.text('Detail profesi belum bisa dimuat.'), findsOneWidget);
    a.replies[_detail] = FakeReply(200, fixture('kamus_detail.json'));
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Tentang Profesi'), findsOneWidget);
  });

  testWidgets('kategori terpilih menampilkan banner kategorinya',
      (tester) async {
    await _pump(tester, {});
    expect(find.bySemanticsLabel(RegExp('Jelajah Profesi kategori')),
        findsNothing);
    await tester.tap(find.bySemanticsLabel('Kategori Business'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Jelajah Profesi kategori Business'),
        findsOneWidget);
  });

  testWidgets('kolom cari memakai teks komponen', (tester) async {
    await _pump(tester, {});
    expect(find.text('Ketikkan nama profesi digital'), findsOneWidget);
  });

  testWidgets('Tentang Profesi panjang bisa dibuka dan ditutup',
      (tester) async {
    await _pump(
        tester, {_detail: FakeReply(200, fixture('kamus_detail_full.json'))},
        location: '/kamus-karier/backend-engineer');
    await tester.tap(find.text('Lihat Selengkapnya'));
    await tester.pumpAndSettle();
    expect(find.text('Lihat Lebih Sedikit'), findsOneWidget);
    await tester.tap(find.text('Lihat Lebih Sedikit'));
    await tester.pumpAndSettle();
    expect(find.text('Lihat Selengkapnya'), findsOneWidget);
  });

  testWidgets('daftar dan detail muat di layar 320', (tester) async {
    await _pump(tester, {}, width: 320, height: 640);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Backend Engineer'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  for (final size in const [Size(393, 852), Size(320, 640)]) {
    testWidgets('Panduan Rexi di layar ${size.width.toInt()}', (tester) async {
      signInForGuide();
      await _pump(tester, {});
      expect(await walkGuide(tester, GuideId.kamus, size: size),
          ['kamus.cari', 'kamus.kategori', 'kamus.profesi']);
    });
  }

  for (final size in const [Size(393, 852), Size(320, 640)]) {
    for (final data in ['kamus_detail.json', 'kamus_detail_full.json']) {
      testWidgets(
          'Panduan Rexi di detail profesi, layar ${size.width.toInt()}, $data',
          (tester) async {
        signInForGuide();
        await _pump(
            tester,
            {
              _detail: FakeReply(200, fixture(data)),
              '$_detail/fit': FakeReply(200, fixture('kamus_fit_medium.json')),
            },
            location: '/kamus-karier/backend-engineer');
        expect(await walkGuide(tester, GuideId.profesi, size: size),
            [for (final s in guideSteps[GuideId.profesi]!) s.id]);
        // Rexi tidak diam di halaman berikutnya.
        expect(await walkGuide(tester, GuideId.kecocokan, size: size),
            ['kecocokan.kode', 'kecocokan.hasil', 'kecocokan.lanjut']);
      });
    }

    testWidgets('Panduan Rexi di kecocokan sebelum tes, ${size.width.toInt()}',
        (tester) async {
      signInForGuide();
      await _pump(tester,
          {'$_detail/fit': FakeReply(200, fixture('kamus_fit_no_riasec.json'))},
          location: '/kamus-karier/backend-engineer/kecocokan');
      expect(await walkGuide(tester, GuideId.kecocokan, size: size),
          ['kecocokan.tes']);
    });
  }

  testWidgets('teks 1,6x di layar 320: bagian wajib ketuk tetap bisa diketuk',
      (tester) async {
    signInForGuide();
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(
        tester,
        {
          _detail: FakeReply(200, fixture('kamus_detail_full.json')),
          '$_detail/fit': FakeReply(200, fixture('kamus_fit_medium.json')),
        },
        width: 320,
        height: 640);
    await waitGuide(tester);
    // Kamus, detail, lalu kecocokan: hanya dengan mengetuk sorotan.
    for (var i = 0;
        i < 20 && find.text('Dua kode, kita bandingkan').evaluate().isEmpty;
        i++) {
      await tester.tap(find.byKey(const Key('panduan-sorotan')),
          warnIfMissed: false);
      await tester.pumpAndSettle();
      await waitGuide(tester);
    }
    expect(find.text('Dua kode, kita bandingkan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
