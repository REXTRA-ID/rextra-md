import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/core/utils/external_link.dart';
import 'package:rextra_app/features/eksplorasi/data/catalog_models.dart';
import 'package:rextra_app/features/eksplorasi/data/exploration_repository.dart';
import 'package:rextra_app/features/eksplorasi/presentation/eksplorasi_routes.dart';
import 'package:rextra_app/features/eksplorasi/presentation/eksplorasi_widgets.dart';
import 'package:rextra_app/features/portfolio/data/portfolio_repository.dart';

import 'support/fake_adapter.dart';
import 'support/open_plans.dart';

/// Eksplorasi > Jelajah Kegiatan (RFS Eksplorasi A): katalog kegiatan dari
/// admin, filter label per jenis, dan "Pantau kegiatan ini".

Map _data(String f) => (fixture(f) as Map)['data'] as Map;

final _list = _data('exploration_catalog.json');
final _magang = (_list['items'] as List)[0] as Map;
final _magangId = _magang['id'] as String;
final _trackedId =
    _data('exploration_catalog_item_tracked.json')['tracked_activity_id']
        as String;

Map<String, FakeReply> _replies({Object? catalog}) => {
      'GET /exploration/types':
          FakeReply(200, fixture('exploration_types.json')),
      'GET /exploration/activities':
          const FakeReply(200, {'success': true, 'data': []}),
      'GET /exploration/catalog/filters':
          FakeReply(200, fixture('exploration_catalog_filters.json')),
      'GET /exploration/catalog':
          FakeReply(200, catalog ?? fixture('exploration_catalog.json')),
      'GET /exploration/catalog/$_magangId':
          FakeReply(200, fixture('exploration_catalog_item.json')),
      'GET /exploration/recommendations': _rec(),
    };

/// Jawaban rekomendasi; bawaan: punya rencana, tidak ada yang cocok.
FakeReply _rec(
        {bool plan = true,
        List<String> unknown = const [],
        List<String> missing = const [],
        List<Map> items = const []}) =>
    FakeReply(200, {
      'success': true,
      'data': {
        'has_plan': plan,
        'positions': plan ? ['Backend Engineer'] : [],
        'unknown_positions': unknown,
        'missing_skills': missing,
        'items': items,
      }
    });

Map _recItem(int n,
        {List<String> skills = const [], List<String> positions = const []}) =>
    {
      ..._magang,
      'id': 'r$n',
      'title': 'Cocok $n',
      'skills': skills,
      'positions': positions,
    };

Future<FakeAdapter> _pump(WidgetTester tester, Map<String, FakeReply> replies,
    {String at = '/eksplorasi/jelajah',
    double width = 393,
    List<Uri>? opened}) async {
  tester.view.physicalSize = Size(width, 1800) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter(replies);
  final dio = fakeDio(adapter);
  final router = GoRouter(initialLocation: at, routes: [
    ...eksplorasiRoutes,
    GoRoute(
        path: '/home', builder: (_, __) => const Scaffold(body: Text('HOME'))),
    GoRoute(
        path: '/rencana-karier/buat',
        builder: (_, __) => const Scaffold(body: Text('RENCANA'))),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      openPlansOverride,
      explorationRepositoryProvider
          .overrideWithValue(ExplorationRepository(dio: dio)),
      portfolioRepositoryProvider
          .overrideWithValue(PortfolioRepository(dio: dio)),
      explorationTodayProvider.overrideWithValue(DateTime(2026, 12, 28)),
      openExternalProvider.overrideWithValue((uri) async {
        opened?.add(uri);
        return true;
      }),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

Map<String, dynamic> _lastQuery(FakeAdapter a) => a.requests
    .lastWhere((r) => r.path == '/exploration/catalog')
    .queryParameters;

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// Repositori yang menahan jawaban katalog sampai tes melepasnya, untuk
/// meniru jawaban server yang datang tidak berurutan.
class _HeldRepo extends ExplorationRepository {
  _HeldRepo(FakeAdapter a) : super(dio: fakeDio(a));
  final calls = <(CatalogQuery, int, Completer<CatalogPage>)>[];

  @override
  Future<CatalogPage> catalog(CatalogQuery q, {int page = 1}) {
    final c = Completer<CatalogPage>();
    calls.add((q, page, c));
    return c.future;
  }
}

CatalogItem _item(String title) =>
    CatalogItem(id: title, title: title, type: 'Kursus');

Future<_HeldRepo> _pumpHeld(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 1800) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final repo = _HeldRepo(FakeAdapter(_replies()));
  final router = GoRouter(
      initialLocation: '/eksplorasi/jelajah', routes: eksplorasiRoutes);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      openPlansOverride,
      explorationRepositoryProvider.overrideWithValue(repo)
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pump();
  await tester.pump();
  return repo;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  group('Rekomendasi', () {
    const key = 'GET /exploration/recommendations';

    testWidgets('kartu memuat alasan, tiga dulu lalu semuanya', (tester) async {
      await _pump(tester, {
        ..._replies(),
        key: _rec(missing: [
          'Golang',
          'Redis'
        ], items: [
          _recItem(1,
              skills: ['Golang', 'Redis'], positions: ['Backend Engineer']),
          _recItem(2, skills: ['A', 'B', 'C', 'D', 'E']),
          _recItem(3, positions: ['Backend Engineer']),
          _recItem(4, skills: ['Redis']),
        ]),
      });
      expect(find.text('Cocok dengan rencanamu'), findsOneWidget);
      expect(find.text('Semua kegiatan'), findsOneWidget);
      expect(
          find.text(
              'Menyebut Golang dan Redis, yang belum terlihat di portofoliomu. '
              'Menyebut posisi targetmu: Backend Engineer.'),
          findsOneWidget);
      expect(
          find.text('Menyebut A, B, C, dan 2 lainnya, yang belum terlihat di '
              'portofoliomu.'),
          findsOneWidget);
      expect(find.text('Cocok 4'), findsNothing);
      await _tap(tester, find.text('Tampilkan semua (4)'));
      expect(find.text('Cocok 4'), findsOneWidget);
    });

    testWidgets('sedang mencari atau menyaring: tidak menghalangi hasil',
        (tester) async {
      await _pump(tester, {
        ..._replies(),
        key: _rec(items: [
          _recItem(1, skills: ['Golang'])
        ])
      });
      await _tap(tester, find.byKey(const Key('group-Rekrutmen Kerja')));
      expect(find.text('Cocok dengan rencanamu'), findsNothing);
      expect(find.text('Semua kegiatan'), findsNothing);
      expect(find.text('Magang Data Analyst'), findsOneWidget);
    });

    testWidgets('belum punya rencana: arahkan membuatnya', (tester) async {
      await _pump(tester, {..._replies(), key: _rec(plan: false)});
      await _tap(tester, find.text('Buat Rencana Karier'));
      expect(find.text('RENCANA'), findsOneWidget);
    });

    testWidgets('tidak ada yang cocok: sebut skill yang dicari',
        (tester) async {
      await _pump(tester, {
        ..._replies(),
        key: _rec(missing: ['Golang', 'Redis'])
      });
      expect(
          find.text('Belum ada kegiatan di katalog yang menyebut posisi '
              'targetmu atau skill yang belum terlihat di portofoliomu: '
              'Golang dan Redis.'),
          findsOneWidget);
    });

    testWidgets('posisi tidak dikenal Kamus Karier: katakan', (tester) async {
      await _pump(tester, {
        ..._replies(),
        key: _rec(unknown: ['Backend Engineer'])
      });
      expect(
          find.textContaining(
              'Backend Engineer belum ada di Kamus Karier, jadi skill-nya '
              'belum bisa dibandingkan.'),
          findsOneWidget);
    });

    testWidgets('katalog kosong: skill yang bisa dicari sendiri tetap tampil',
        (tester) async {
      await _pump(tester, {
        ..._replies(catalog: fixture('exploration_catalog_empty.json')),
        key: _rec(missing: ['Golang', 'Redis'])
      });
      expect(find.text('Katalog kegiatan belum tersedia'), findsOneWidget);
      expect(
          find.text('Skill untuk targetmu yang belum terlihat di portofolio: '
              'Golang dan Redis.'),
          findsOneWidget);
      expect(find.text('Cocok dengan rencanamu'), findsNothing);
    });

    testWidgets('gagal dimuat: katalog tetap tampil, bisa dicoba lagi',
        (tester) async {
      final a = await _pump(tester, {
        ..._replies(),
        key: const FakeReply(500, {'success': false, 'message': 'x'})
      });
      expect(find.text('Magang Data Analyst'), findsOneWidget);
      expect(find.text('Rekomendasi belum bisa dimuat.'), findsOneWidget);
      int n() => a.requests
          .where((r) => r.path == '/exploration/recommendations')
          .length;
      final before = n();
      await _tap(tester, find.text('Coba lagi'));
      expect(n(), before + 1);
    });
  });

  group('Data', () {
    test('filter: kelompok, label per jenis, dan kota', () async {
      final repo = ExplorationRepository(dio: fakeDio(FakeAdapter(_replies())));
      final f = await repo.catalogFilters();
      expect(f.groups, ['Persiapan Karier', 'Rekrutmen Kerja']);
      expect(f.cities, ['Jakarta Selatan']);
      expect(f.labelsFor('Magang/KP').map((l) => l.key),
          ['work_scheme', 'city', 'compensation', 'duration']);
      expect(f.typesIn('Rekrutmen Kerja').map((t) => t.name),
          ['Magang/KP', 'Program Fresh Graduate']);
      // Tanpa jenis: hanya label yang berlaku untuk semua jenis.
      expect(f.labelsFor(null).map((l) => l.key), ['city', 'duration']);
      expect(f.labelsFor(null).last.options.map((o) => o.value), [
        '1_4_weeks',
        '1_3_months',
        '3_6_months',
        '6_months_plus',
        'self_paced'
      ]);
    });

    test('daftar: hanya isian yang terisi dikirim, label terbaca', () async {
      final adapter = FakeAdapter(_replies());
      final repo = ExplorationRepository(dio: fakeDio(adapter));
      final page = await repo.catalog(
          const CatalogQuery(group: 'Rekrutmen Kerja', search: ' data '),
          page: 2);
      expect(adapter.requests.last.queryParameters,
          {'group': 'Rekrutmen Kerja', 'search': 'data', 'page': 2});
      final m = page.items.first;
      expect(m.title, 'Magang Data Analyst');
      expect(m.workScheme?.label, 'Hybrid');
      expect(m.compensation?.label, 'Uang saku');
      expect(m.mode, isNull);
      expect(m.deadline, DateTime(2027, 1, 6));
      expect(m.hasSelection, isTrue);
      expect(page.hasMore, isFalse);
    });

    test('kegiatan dari katalog membawa catalog_item_id', () {
      const input = ExplorationInput(
          name: 'A',
          type: 'Kursus',
          status: ActivityStatus.planned,
          catalogItemId: 'abc');
      expect(input.toJson()['catalog_item_id'], 'abc');
      expect(
          const ExplorationInput(
                  name: 'A', type: 'Kursus', status: ActivityStatus.planned)
              .toJson()
              .containsKey('catalog_item_id'),
          isFalse);
    });
  });

  group('Daftar', () {
    testWidgets('masuk dari Pantau Kegiatan', (tester) async {
      await _pump(tester, _replies(), at: '/eksplorasi');
      await _tap(tester, find.text('Jelajah Kegiatan'));
      expect(find.text('Magang Data Analyst'), findsOneWidget);
    });

    testWidgets('kartu: jenis, penyelenggara, label, dan tenggat',
        (tester) async {
      await _pump(tester, _replies(), width: 320);
      expect(find.text('Magang Data Analyst'), findsOneWidget);
      expect(find.text('Kursus SQL Dasar'), findsOneWidget);
      expect(find.text('PT Contoh'), findsOneWidget);
      for (final l in ['Hybrid', 'Jakarta Selatan', 'Uang saku', '3–6 Bulan']) {
        expect(find.text(l), findsWidgets, reason: l);
      }
      expect(find.text('Daftar sampai 6 Jan 2027'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('katalog masih kosong: jujur, arahkan catat sendiri',
        (tester) async {
      await _pump(
          tester, _replies(catalog: fixture('exploration_catalog_empty.json')));
      expect(find.text('Katalog kegiatan belum tersedia'), findsOneWidget);
      expect(find.text('Hapus filter'), findsNothing);
      await _tap(tester, find.text('Catat kegiatan sendiri'));
      expect(find.text('Jenis Kegiatan'), findsOneWidget);
    });

    bool searchFocused(WidgetTester tester) => tester
        .widget<TextField>(find.byKey(const Key('catalog-search')))
        .focusNode!
        .hasFocus;

    testWidgets('dari kolom cari Beranda: langsung siap mengetik',
        (tester) async {
      await _pump(tester, _replies(), at: '/eksplorasi/jelajah?cari=1');
      expect(searchFocused(tester), isTrue);
    });

    testWidgets('dari kolom cari Beranda, katalog kosong: keyboard tak menutup',
        (tester) async {
      await _pump(
          tester, _replies(catalog: fixture('exploration_catalog_empty.json')),
          at: '/eksplorasi/jelajah?cari=1');
      expect(searchFocused(tester), isFalse);
      expect(find.text('Catat kegiatan sendiri'), findsOneWidget);
    });

    testWidgets('dibuka biasa: kolom cari tidak langsung aktif',
        (tester) async {
      await _pump(tester, _replies());
      expect(searchFocused(tester), isFalse);
    });

    testWidgets('cari dan kelompok dikirim ke server', (tester) async {
      final a = await _pump(tester, _replies());
      await tester.enterText(find.byKey(const Key('catalog-search')), 'data');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(_lastQuery(a), {'search': 'data', 'page': 1});
      await _tap(tester, find.byKey(const Key('group-Rekrutmen Kerja')));
      expect(_lastQuery(a),
          {'search': 'data', 'group': 'Rekrutmen Kerja', 'page': 1});
    });

    testWidgets('filter: label mengikuti jenis, yang tak berlaku dibuang',
        (tester) async {
      final a = await _pump(tester, _replies());
      await _tap(tester, find.byKey(const Key('catalog-filter')));
      // Tanpa jenis: hanya Lokasi dan Durasi.
      expect(find.text('Skema Kerja'), findsNothing);
      expect(find.text('Lokasi'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('jf-type-Magang/KP')));
      expect(find.text('Skema Kerja'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('jf-work_scheme-hybrid')));
      await _tap(tester, find.byKey(const Key('jf-city-Jakarta Selatan')));
      await _tap(tester, find.text('Terapkan'));
      expect(_lastQuery(a), {
        'type': 'Magang/KP',
        'work_scheme': 'hybrid',
        'city': 'Jakarta Selatan',
        'page': 1
      });
      expect(find.text('Filter (3)'), findsOneWidget);

      await _tap(tester, find.byKey(const Key('catalog-filter')));
      await _tap(tester, find.byKey(const Key('jf-type-Kursus')));
      expect(find.text('Skema Kerja'), findsNothing);
      await _tap(tester, find.text('Terapkan'));
      expect(_lastQuery(a),
          {'type': 'Kursus', 'city': 'Jakarta Selatan', 'page': 1});
    });

    testWidgets('daring atau WFH: pilihan kota disembunyikan dan dibuang',
        (tester) async {
      final a = await _pump(tester, _replies());
      await _tap(tester, find.byKey(const Key('catalog-filter')));
      await _tap(tester, find.byKey(const Key('jf-type-Kursus')));
      await _tap(tester, find.byKey(const Key('jf-city-Jakarta Selatan')));
      await _tap(tester, find.byKey(const Key('jf-mode-online')));
      expect(find.byKey(const Key('jf-city-Jakarta Selatan')), findsNothing);
      await _tap(tester, find.text('Terapkan'));
      expect(_lastQuery(a), {'type': 'Kursus', 'mode': 'online', 'page': 1});
    });

    testWidgets('kelompok lain: jenis yang tidak termasuk dibuang',
        (tester) async {
      final a = await _pump(tester, _replies());
      await _tap(tester, find.byKey(const Key('catalog-filter')));
      await _tap(tester, find.byKey(const Key('jf-type-Kursus')));
      await _tap(tester, find.text('Terapkan'));
      await _tap(tester, find.byKey(const Key('group-Rekrutmen Kerja')));
      expect(_lastQuery(a), {'group': 'Rekrutmen Kerja', 'page': 1});
    });

    testWidgets('tidak ada yang cocok: hapus filter', (tester) async {
      final replies = _replies();
      final a = await _pump(tester, replies);
      replies['GET /exploration/catalog'] =
          FakeReply(200, fixture('exploration_catalog_empty.json'));
      await _tap(tester, find.byKey(const Key('group-Persiapan Karier')));
      expect(find.text('Tidak ada kegiatan yang cocok'), findsOneWidget);
      expect(find.text('Katalog kegiatan belum tersedia'), findsNothing);
      replies['GET /exploration/catalog'] =
          FakeReply(200, fixture('exploration_catalog.json'));
      await _tap(tester, find.text('Hapus filter'));
      expect(_lastQuery(a), {'page': 1});
      expect(find.text('Magang Data Analyst'), findsOneWidget);
    });

    testWidgets('gagal dimuat: coba lagi', (tester) async {
      final replies = _replies(catalog: const {});
      replies['GET /exploration/catalog'] = const FakeReply(500, {});
      await _pump(tester, replies);
      expect(find.text('Katalog belum bisa dimuat'), findsOneWidget);
      replies['GET /exploration/catalog'] =
          FakeReply(200, fixture('exploration_catalog.json'));
      await _tap(tester, find.text('Coba lagi'));
      expect(find.text('Magang Data Analyst'), findsOneWidget);
    });

    testWidgets('halaman berikutnya ditambahkan', (tester) async {
      final more =
          Map<String, dynamic>.from(fixture('exploration_catalog.json') as Map);
      more['data'] = {...(more['data'] as Map), 'has_more': true};
      final replies = _replies(catalog: more);
      final a = await _pump(tester, replies);
      replies['GET /exploration/catalog'] = FakeReply(200, {
        'success': true,
        'data': {
          'items': [
            {
              ...(_list['items'] as List)[1] as Map,
              'id': 'x3',
              'title': 'Lomba UI'
            }
          ],
          'page': 2,
          'has_more': false
        }
      });
      await _tap(tester, find.text('Muat lebih banyak'));
      expect(_lastQuery(a)['page'], 2);
      expect(find.text('Lomba UI'), findsOneWidget);
      expect(find.text('Magang Data Analyst'), findsOneWidget);
      expect(find.text('Muat lebih banyak'), findsNothing);
    });
  });

  group('Detail', () {
    testWidgets('isi, tautan, lalu pantau lewat formulir terisi',
        (tester) async {
      final opened = <Uri>[];
      final replies = _replies();
      replies['POST /exploration/activities'] =
          FakeReply(200, fixture('exploration_activity_created.json'));
      final a = await _pump(tester, replies,
          at: '/eksplorasi/jelajah/$_magangId', opened: opened, width: 320);
      expect(find.text('Magang Data Analyst'), findsOneWidget);
      expect(find.text('Membantu tim data menyiapkan laporan mingguan.'),
          findsOneWidget);
      expect(find.text('Skema Kerja'), findsOneWidget);
      expect(find.text('Kompensasi Program'), findsOneWidget);
      expect(find.text('6 Jan 2027'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await _tap(tester, find.text('Buka situs penyelenggara'));
      expect(opened, [Uri.parse('https://example.com/magang')]);

      await _tap(tester, find.text('Pantau kegiatan ini'));
      expect(find.widgetWithText(TextFormField, 'Magang Data Analyst'),
          findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'PT Contoh'), findsOneWidget);
      await _tap(tester, find.text('Simpan'));
      final sent = a.bodies[a.requests.lastIndexWhere(
              (r) => r.method == 'POST' && r.path == '/exploration/activities')]
          as Map;
      expect(sent['catalog_item_id'], _magangId);
      expect(sent['type'], 'Magang/KP');
      expect(sent['has_selection'], isTrue);
      expect(sent['link'], 'https://example.com/magang');
      expect(sent.containsKey('stages'), isFalse);
    });

    testWidgets('sudah dipantau: buka kegiatannya', (tester) async {
      final replies = _replies();
      replies['GET /exploration/catalog/$_magangId'] =
          FakeReply(200, fixture('exploration_catalog_item_tracked.json'));
      replies['GET /exploration/activities/$_trackedId'] =
          FakeReply(200, fixture('exploration_activity_created.json'));
      await _pump(tester, replies, at: '/eksplorasi/jelajah/$_magangId');
      expect(find.text('Pantau kegiatan ini'), findsNothing);
      await _tap(tester, find.text('Lihat di Pantau Kegiatan'));
      expect(find.text('Hapus Kegiatan'), findsOneWidget);
    });

    testWidgets('pendaftaran ditutup: tidak bisa dipantau', (tester) async {
      final closed = Map<String, dynamic>.from(
          fixture('exploration_catalog_item.json') as Map);
      closed['data'] = {...(closed['data'] as Map), 'is_closed': true};
      final replies = _replies();
      replies['GET /exploration/catalog/$_magangId'] = FakeReply(200, closed);
      await _pump(tester, replies, at: '/eksplorasi/jelajah/$_magangId');
      expect(find.text('Pendaftaran sudah ditutup'), findsOneWidget);
      expect(find.text('Pantau kegiatan ini'), findsNothing);
    });

    testWidgets('tidak ditemukan', (tester) async {
      final replies = _replies();
      replies['GET /exploration/catalog/$_magangId'] = const FakeReply(
          404, {'success': false, 'error': 'catalog item not found'});
      await _pump(tester, replies, at: '/eksplorasi/jelajah/$_magangId');
      expect(find.text('Kegiatan belum bisa dimuat'), findsOneWidget);
    });
  });

  group('Jawaban tidak berurutan', () {
    testWidgets('pilihan terakhir yang tampil', (tester) async {
      final repo = await _pumpHeld(tester);
      repo.calls[0].$3.complete(CatalogPage([_item('Awal')], 1, false));
      await _settle(tester);
      await tester.tap(find.byKey(const Key('group-Persiapan Karier')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('group-all')));
      await tester.pump();
      repo.calls[2].$3.complete(CatalogPage([_item('Baru')], 1, false));
      await _settle(tester);
      repo.calls[1].$3.complete(CatalogPage([_item('Lama')], 1, false));
      await _settle(tester);
      expect(find.text('Baru'), findsOneWidget);
      expect(find.text('Lama'), findsNothing);
    });

    testWidgets('muat lebih banyak dari saringan lama dibuang', (tester) async {
      final repo = await _pumpHeld(tester);
      repo.calls[0].$3.complete(CatalogPage([_item('Awal')], 1, true));
      await _settle(tester);
      await tester.tap(find.text('Muat lebih banyak'));
      await tester.pump();
      await tester.tap(find.byKey(const Key('group-Persiapan Karier')));
      await tester.pump();
      repo.calls[2].$3.complete(CatalogPage([_item('Baru')], 1, false));
      await _settle(tester);
      repo.calls[1].$3.complete(CatalogPage([_item('Lama')], 2, false));
      await _settle(tester);
      expect(find.text('Baru'), findsOneWidget);
      expect(find.text('Lama'), findsNothing);
      expect(find.text('Awal'), findsNothing);
    });

    testWidgets('kata yang sudah diketik ikut saat memilih kelompok',
        (tester) async {
      final repo = await _pumpHeld(tester);
      repo.calls[0].$3.complete(const CatalogPage([], 1, false));
      await _settle(tester);
      await tester.enterText(find.byKey(const Key('catalog-search')), 'sql');
      await tester.tap(find.byKey(const Key('group-Persiapan Karier')));
      await tester.pump();
      expect(repo.calls.last.$1.search, 'sql');
    });
  });
}
