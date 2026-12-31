import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/panduan/guide_content.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/eksplorasi/data/exploration_repository.dart';
import 'package:rextra_app/features/eksplorasi/presentation/eksplorasi_routes.dart';
import 'package:rextra_app/features/eksplorasi/presentation/eksplorasi_widgets.dart';
import 'package:rextra_app/features/portfolio/data/portfolio_repository.dart';

import 'support/fake_adapter.dart';
import 'support/open_plans.dart';
import 'support/phone_form.dart';
import 'support/guide.dart';

const _created = '117c8dc8-62e9-4778-8bea-56699ffb7235';
const _magang = '00000000-0000-4000-8000-000000000001';
const _lomba = '00000000-0000-4000-8000-000000000003';

Map _data(String f) => (fixture(f) as Map)['data'] as Map;

Future<FakeAdapter> _pump(WidgetTester tester, Map<String, FakeReply> replies,
    {String location = '/eksplorasi', double width = 393}) async {
  tester.view.physicalSize = Size(width, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({
    'GET /exploration/types': FakeReply(200, fixture('exploration_types.json')),
    'GET /portfolio/categories':
        FakeReply(200, fixture('portfolio_categories.json')),
    ...replies,
  });
  final dio = fakeDio(adapter);
  final router = GoRouter(initialLocation: location, routes: [
    ...eksplorasiRoutes,
    GoRoute(
        path: '/home', builder: (_, __) => const Scaffold(body: Text('HOME'))),
    GoRoute(
        path: '/portofolio/kegiatan/:id',
        builder: (_, s) =>
            Scaffold(body: Text('PORTOFOLIO ${s.pathParameters['id']}'))),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      openPlansOverride,
      explorationRepositoryProvider
          .overrideWithValue(ExplorationRepository(dio: dio)),
      portfolioRepositoryProvider
          .overrideWithValue(PortfolioRepository(dio: dio)),
      explorationTodayProvider.overrideWithValue(DateTime(2027, 1, 10)),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

Map? _lastBody(FakeAdapter a, String method, String path) {
  for (var i = a.requests.length - 1; i >= 0; i--) {
    if (a.requests[i].method == method && a.requests[i].path == path) {
      return a.bodies[i] as Map?;
    }
  }
  return null;
}

Future<void> _pick(WidgetTester tester, String key, String option) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('kosong: penjelasan dan tombol Tambah Kegiatan', (tester) async {
    await _pump(tester, {
      'GET /exploration/activities':
          const FakeReply(200, {'success': true, 'data': []}),
    });
    expect(find.text('Belum ada kegiatan'), findsOneWidget);
    expect(find.text('Tenggat terdekat'), findsNothing);
    await tester.tap(find.text('Tambah Kegiatan'));
    await tester.pumpAndSettle();
    expect(find.text('Jenis Kegiatan'), findsOneWidget);
  });

  testWidgets('gagal memuat: pesan dan Coba lagi memuat ulang', (tester) async {
    final a = await _pump(tester, {
      'GET /exploration/activities':
          const FakeReply(500, {'success': false, 'error': 'server sibuk'}),
    });
    expect(find.text('Kegiatan belum bisa dimuat'), findsOneWidget);
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(a.requests.where((r) => r.path == '/exploration/activities'),
        hasLength(2));
  });

  testWidgets(
      'daftar: tenggat terdekat dari kegiatan aktif, filter Aktif/Selesai/Berhenti',
      (tester) async {
    await _pump(tester, {
      'GET /exploration/activities':
          FakeReply(200, fixture('exploration_activities.json')),
    });
    // Tes 11 Jan (besok); tahap kegiatan yang dibatalkan tidak ikut.
    expect(find.text('Tenggat terdekat'), findsOneWidget);
    expect(find.text('Tes · 11 Jan 2027'), findsOneWidget);
    expect(find.text('Besok'), findsOneWidget);
    expect(find.text('Tes · 12 Jan 2027'), findsNothing);

    expect(find.text('Aktif (2)'), findsOneWidget);
    expect(find.text('Magang Data Analyst'), findsWidgets);
    expect(find.text('Kursus SQL Dasar'), findsOneWidget);
    expect(find.text('Tahap berikutnya: Tes · 11 Jan 2027'), findsOneWidget);
    expect(find.text('1 Feb 2027 – 1 Mar 2027'), findsOneWidget);
    expect(find.text('Lomba UI/UX Nasional'), findsNothing);

    await tester.tap(find.text('Selesai (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Lomba UI/UX Nasional'), findsOneWidget);
    expect(find.text('Tersimpan di Portofolio'), findsOneWidget);

    await tester.tap(find.text('Berhenti (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Program Fresh Graduate'), findsWidgets);
    expect(find.text('Dibatalkan'), findsOneWidget);
  });

  testWidgets('tambah: wajib diisi, lalu magang dikirim tanpa tahapan',
      (tester) async {
    final a = await _pump(
        tester,
        {
          'POST /exploration/activities':
              FakeReply(200, fixture('exploration_activity_created.json')),
          'GET /exploration/activities/$_created':
              FakeReply(200, fixture('exploration_activity_created.json')),
        },
        location: '/eksplorasi/tambah');

    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih jenis kegiatan'), findsWidgets);
    expect(find.text('Nama kegiatan wajib diisi'), findsOneWidget);

    await _pick(tester, 'exploration-type', 'Magang/KP');
    // Magang berseleksi: tahapan umum ditambahkan server.
    expect(find.textContaining('Tahap seleksi yang umum'), findsOneWidget);
    await tester.enterText(
        find.byKey(const Key('exploration-name')), ' Magang Data Analyst ');
    await tester.enterText(
        find.byKey(const Key('exploration-link')), 'contoh.com');
    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Awali dengan https://'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('exploration-link')), '');
    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    final body = _lastBody(a, 'POST', '/exploration/activities')!;
    expect(body['name'], 'Magang Data Analyst');
    expect(body['type'], 'Magang/KP');
    expect(body['has_selection'], isTrue);
    expect(body['status'], 'planned');
    expect(body.containsKey('stages'), isFalse);
    // Lanjut ke detail dengan tahapan dari server.
    expect(find.text('Detail Kegiatan'), findsOneWidget);
    expect(find.text('Seleksi berkas'), findsOneWidget);
  });

  testWidgets('detail: ketuk tahap untuk mencatat hasilnya', (tester) async {
    final a = await _pump(
        tester,
        {
          'GET /exploration/activities/$_created':
              FakeReply(200, fixture('exploration_activity_created.json')),
          'PUT /exploration/activities/$_created':
              FakeReply(200, fixture('exploration_activity_created.json')),
        },
        location: '/eksplorasi/$_created');
    expect(find.text('Ubah Kegiatan'), findsOneWidget);
    await tester.tap(find.byKey(const Key('detail-stage-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lolos').last);
    await tester.pumpAndSettle();
    final body = _lastBody(a, 'PUT', '/exploration/activities/$_created')!;
    final stages = (body['stages'] as List).cast<Map>();
    expect(stages, hasLength(5));
    expect(stages.first['status'], 'passed');
    expect(stages[1]['status'], 'waiting');
    expect(body['name'], 'Magang Data Analyst');
    expect(find.text('Tahap diperbarui'), findsOneWidget);
  });

  testWidgets('ubah: tahapan bisa diganti nama, dihapus, dan ditambah',
      (tester) async {
    final a = await _pump(
        tester,
        {
          'GET /exploration/activities/$_created':
              FakeReply(200, fixture('exploration_activity_created.json')),
          'PUT /exploration/activities/$_created':
              FakeReply(200, fixture('exploration_activity_created.json')),
        },
        location: '/eksplorasi/$_created/edit');
    await _pick(tester, 'exploration-status', 'Berjalan');
    await tester.scrollUntilVisible(find.byKey(const Key('stage-4')), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('stage-2-name')), 'Tes coding');
    await tester.ensureVisible(find.byTooltip('Hapus tahap 5'));
    await tester.tap(find.byTooltip('Hapus tahap 5'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('exploration-add-stage')));
    await tester.tap(find.byKey(const Key('exploration-add-stage')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const Key('stage-4-name')), 'Medical check-up');
    await tester.scrollUntilVisible(find.text('Simpan'), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    final body = _lastBody(a, 'PUT', '/exploration/activities/$_created')!;
    expect(body['status'], 'ongoing');
    expect([
      for (final s in body['stages'] as List) s['name']
    ], [
      'Pendaftaran',
      'Seleksi berkas',
      'Tes coding',
      'Wawancara',
      'Medical check-up',
    ]);
  });

  testWidgets(
      'selesai: Simpan ke Portofolio terisi, pilih semester, lalu ke item Portofolio',
      (tester) async {
    final done = _data('exploration_activity_done.json');
    final id = done['id'] as String;
    final a = await _pump(
        tester,
        {
          'GET /exploration/activities/$id':
              FakeReply(200, fixture('exploration_activity_done.json')),
          'GET /portfolio/semesters':
              FakeReply(200, fixture('portfolio_semesters.json')),
          'POST /exploration/activities/$id/portfolio':
              FakeReply(200, fixture('exploration_to_portfolio.json')),
        },
        location: '/eksplorasi/$id');
    expect(find.textContaining('Simpan ke Portofolio supaya'), findsOneWidget);
    await tester.tap(find.text('Simpan ke Portofolio'));
    await tester.pumpAndSettle();

    expect(find.text('Semester Portofolio'), findsOneWidget);
    expect(find.text('Magang Data Analyst'), findsOneWidget); // nama terisi
    expect(find.text('Magang'), findsWidgets); // kategori dari jenis
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih semester'), findsWidgets);
    expect(find.text('Peran wajib diisi'), findsOneWidget);

    await _pick(tester, 'activity-semester', 'Semester 3');
    await tester.enterText(
        find.byKey(const Key('activity-role')), 'Data Analyst Intern');
    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    final body = _lastBody(a, 'POST', '/exploration/activities/$id/portfolio')!;
    final sem = ((fixture('portfolio_semesters.json') as Map)['data'] as List)
        .first as Map;
    expect(body['semester_id'], sem['id']);
    expect(body['name'], 'Magang Data Analyst');
    expect(body['category'], 'Magang');
    expect(body['is_finished'], isTrue);
    expect(body['start_date'], '2026-02-01');
    expect(body['role'], 'Data Analyst Intern');
    // Penyelenggara dari Eksplorasi terisi untuk CV.
    expect(body['organization'], 'PT Contoh');
    expect(body['proof_link'], '');
    final pid = _data('exploration_to_portfolio.json')['id'];
    expect(find.text('PORTOFOLIO $pid'), findsOneWidget);
  });

  testWidgets('sudah tersimpan: server menolak, pesan jelas', (tester) async {
    final id = _data('exploration_activity_done.json')['id'] as String;
    await _pump(
        tester,
        {
          'GET /exploration/activities/$id':
              FakeReply(200, fixture('exploration_activity_done.json')),
          'GET /portfolio/semesters':
              FakeReply(200, fixture('portfolio_semesters.json')),
          'POST /exploration/activities/$id/portfolio':
              FakeReply(409, fixture('exploration_to_portfolio_conflict.json')),
        },
        location: '/eksplorasi/$id/portofolio');
    await _pick(tester, 'activity-semester', 'Semester 3');
    await tester.enterText(find.byKey(const Key('activity-role')), 'Intern');
    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Kegiatan ini sudah tersimpan di Portofolio.'),
        findsOneWidget);
  });

  testWidgets('tanpa semester Portofolio: tombol Tambah semester',
      (tester) async {
    final id = _data('exploration_activity_done.json')['id'] as String;
    await _pump(
        tester,
        {
          'GET /exploration/activities/$id':
              FakeReply(200, fixture('exploration_activity_done.json')),
          'GET /portfolio/semesters':
              const FakeReply(200, {'success': true, 'data': []}),
        },
        location: '/eksplorasi/$id/portofolio');
    expect(find.textContaining('Belum ada semester'), findsOneWidget);
    expect(find.byKey(const Key('activity-add-semester')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('activity-role')), 'Intern');
    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Tambahkan semester dulu'), findsOneWidget);
  });

  testWidgets('sudah di Portofolio: tombol Lihat di Portofolio',
      (tester) async {
    final list =
        (fixture('exploration_activities.json') as Map)['data'] as List;
    final lomba = list.cast<Map>().firstWhere((x) => x['id'] == _lomba);
    await _pump(
        tester,
        {
          'GET /exploration/activities/$_lomba':
              FakeReply(200, {'success': true, 'data': lomba}),
        },
        location: '/eksplorasi/$_lomba');
    await tester.tap(find.text('Lihat di Portofolio'));
    await tester.pumpAndSettle();
    expect(find.text('PORTOFOLIO ${lomba['portfolio_activity_id']}'),
        findsOneWidget);
  });

  testWidgets('hapus: konfirmasi lalu kembali ke daftar', (tester) async {
    final list =
        (fixture('exploration_activities.json') as Map)['data'] as List;
    final magang = list.cast<Map>().firstWhere((x) => x['id'] == _magang);
    final a = await _pump(
        tester,
        {
          'GET /exploration/activities':
              FakeReply(200, fixture('exploration_activities.json')),
          'GET /exploration/activities/$_magang':
              FakeReply(200, {'success': true, 'data': magang}),
          'DELETE /exploration/activities/$_magang':
              const FakeReply(200, {'success': true, 'data': null}),
        },
        location: '/eksplorasi/$_magang');
    await tester.ensureVisible(find.text('Hapus Kegiatan'));
    await tester.tap(find.text('Hapus Kegiatan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(a.requests.where((r) => r.method == 'DELETE'), hasLength(1));
    expect(find.text('Eksplorasi'), findsOneWidget);
  });

  testWidgets('lebar 320: daftar dan detail tidak meluap', (tester) async {
    await _pump(
        tester,
        {
          'GET /exploration/activities':
              FakeReply(200, fixture('exploration_activities.json')),
        },
        width: 320);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Tes · 11 Jan 2027'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('kolom kosong di atas layar tetap ditolak dan diperlihatkan',
      (tester) async {
    final a = await _pump(
        tester,
        {
          'GET /exploration/activities/$_created':
              FakeReply(200, fixture('exploration_activity_created.json')),
        },
        location: '/eksplorasi/$_created/edit');
    await tester.enterText(find.byKey(const Key('exploration-name')), '');
    await submitFromBottom(tester, find.text('Simpan'));
    expect(a.requests.where((r) => r.method == 'PUT'), isEmpty);
    expectOnScreen(tester, 'Nama kegiatan wajib diisi');
  });

  for (final size in const [Size(393, 852), Size(320, 640)]) {
    testWidgets('Panduan Rexi di layar ${size.width.toInt()}', (tester) async {
      signInForGuide();
      await _pump(tester, {
        'GET /exploration/activities':
            FakeReply(200, fixture('exploration_activities.json')),
      });
      expect(await walkGuide(tester, GuideId.kegiatan, size: size),
          ['kegiatan.jelajah', 'kegiatan.tambah', 'kegiatan.saringan']);
    });
  }
}
