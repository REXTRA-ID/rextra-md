import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/panduan/guide_content.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/cv/data/cv_repository.dart';
import 'package:rextra_app/features/persona/presentation/persona_missions.dart';
import 'package:rextra_app/features/persona/presentation/providers/persona_provider.dart';
import 'package:rextra_app/features/portfolio/data/portfolio_repository.dart';
import 'package:rextra_app/features/portfolio/presentation/portfolio_routes.dart';
import 'package:rextra_app/features/portfolio/presentation/portfolio_tab_view.dart';

import 'package:rextra_app/features/persona/domain/persona_models.dart';

import 'support/fake_adapter.dart';
import 'support/fixed_persona.dart';
import 'support/phone_form.dart';
import 'support/guide.dart';

const _semId = '99ecd1eb-0abc-47f6-8dea-7880e87b30ea';
const _actId = '1ab40a24-ed73-45ee-b9e2-4c466b22c141';

Map _detail() =>
    (fixture('portfolio_semester_detail.json') as Map)['data'] as Map;
Map _activity() => (_detail()['activities'] as List).first as Map;

Future<FakeAdapter> _pump(WidgetTester tester, Map<String, FakeReply> replies,
    {String location = '/tab', PersonaState? persona}) async {
  tester.view.physicalSize = const Size(393, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({
    'GET /portfolio/categories':
        FakeReply(200, fixture('portfolio_categories.json')),
    ...replies,
  });
  final router = GoRouter(initialLocation: location, routes: [
    GoRoute(
        path: '/tab',
        builder: (_, __) => const Scaffold(body: PortfolioTabView())),
    ...portfolioRoutes,
    GoRoute(
        path: '/home', builder: (_, __) => const Scaffold(body: Text('HOME'))),
    GoRoute(
        path: '/cv', builder: (_, __) => const Scaffold(body: Text('CV PAGE'))),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      portfolioRepositoryProvider
          .overrideWithValue(PortfolioRepository(dio: fakeDio(adapter))),
      cvRepositoryProvider
          .overrideWithValue(CvRepository(dio: fakeDio(adapter))),
      ...missionOverrides(adapter,
          state: persona ?? personaState(PersonaType.builder)),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

/// Permintaan simpan; pembacaan saran skill juga memakai POST.
bool _saves(RequestOptions r) =>
    r.method == 'POST' && !r.path.endsWith('/skills/detect');

Future<void> _pick(WidgetTester tester, String key, String option) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('tab kosong: empty state, CV Generator terkunci, tombol tambah',
      (tester) async {
    await _pump(tester, {
      'GET /portfolio/semesters':
          const FakeReply(200, {'success': true, 'data': []}),
    });
    expect(find.text('Portofolio Masih Kosong'), findsOneWidget);
    expect(find.text('CV ATS dari Portofolio'), findsOneWidget);
    expect(find.text('Terbuka setelah kamu menjadi Achiever.'), findsOneWidget);
    expect(find.text('Lihat syaratnya'), findsOneWidget);
    expect(find.textContaining('Segera hadir'), findsNothing);
    await tester.tap(find.text('Tambah Portofolio'));
    await tester.pumpAndSettle();
    expect(find.text('Status Portofolio'), findsOneWidget);
  });

  testWidgets('Achiever: kartu membuka CV Generator', (tester) async {
    await _pump(
        tester,
        {
          'GET /portfolio/semesters':
              const FakeReply(200, {'success': true, 'data': []}),
        },
        persona: personaState(PersonaType.achiever));
    expect(find.text('5 token per draf. Mengedit dan mengunduh ulang gratis.'),
        findsOneWidget);
    await tester.tap(find.byKey(const Key('open-cv')));
    await tester.pumpAndSettle();
    expect(find.text('CV PAGE'), findsOneWidget);
  });

  testWidgets('tab berisi: kartu semester membuka detail dengan tabel',
      (tester) async {
    await _pump(tester, {
      'GET /portfolio/semesters':
          FakeReply(200, fixture('portfolio_semesters.json')),
      'GET /portfolio/semesters/$_semId':
          FakeReply(200, fixture('portfolio_semester_detail.json')),
    });
    expect(find.text('Semester 3'), findsOneWidget);
    expect(find.text('1 kegiatan'), findsOneWidget);
    expect(find.text('Belum Selesai'), findsOneWidget);
    await tester.tap(find.text('Semester 3'));
    await tester.pumpAndSettle();
    expect(find.text('Nama Kegiatan'), findsOneWidget);
    expect(find.text('HMSI ITS 2024'), findsOneWidget);
    expect(find.text('Organisasi Intra Kampus'), findsOneWidget);
    // The app theme gives FilledButton blue text; on this blue button the
    // label must be set to white or it disappears.
    final detail = tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, 'Detail'));
    expect(detail.style?.foregroundColor?.resolve({}), Colors.white);
  });

  testWidgets('tambah semester mengirim semester + status lalu membuka detail',
      (tester) async {
    final adapter = await _pump(
        tester,
        {
          'POST /portfolio/semesters': FakeReply(201, {
            'success': true,
            'data': {
              'id': _semId,
              'semester': 3,
              'status': 'planned',
              'activity_count': 0
            }
          }),
          'GET /portfolio/semesters/$_semId': FakeReply(200, {
            'success': true,
            'data': {
              'id': _semId,
              'semester': 3,
              'status': 'planned',
              'activity_count': 0,
              'activities': []
            }
          }),
        },
        location: '/portofolio/tambah');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih semester'), findsWidgets);
    await _pick(tester, 'portfolio-semester', 'Semester 3');
    await _pick(tester, 'portfolio-status', 'Dalam Rencana');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    final i = adapter.requests.indexWhere(_saves);
    expect(adapter.bodies[i], {'semester': 3, 'status': 'planned'});
    expect(find.text('Portofolio Masih Kosong'), findsOneWidget);
    expect(find.text('Semester 3'), findsOneWidget);
  });

  testWidgets('semester sudah ada: pesan dari server tampil', (tester) async {
    await _pump(
        tester,
        {
          'POST /portfolio/semesters': const FakeReply(409,
              {'success': false, 'error': 'portfolio semester already exist'}),
        },
        location: '/portofolio/tambah');
    await _pick(tester, 'portfolio-semester', 'Semester 3');
    await _pick(tester, 'portfolio-status', 'Sudah Selesai');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Semester ini sudah ada di portofolio kamu.'),
        findsOneWidget);
  });

  testWidgets('kegiatan selesai wajib tanggal selesai; terkirim YYYY-MM-DD',
      (tester) async {
    final adapter = await _pump(
        tester,
        {
          'POST /portfolio/semesters/$_semId/activities':
              FakeReply(201, {'success': true, 'data': _activity()}),
          'GET /portfolio/activities/$_actId':
              FakeReply(200, {'success': true, 'data': _activity()}),
        },
        location: '/portofolio/semester/$_semId/kegiatan/baru');

    await _pick(tester, 'activity-category', 'Organisasi Intra Kampus');
    await tester.enterText(
        find.byKey(const Key('activity-name')), 'HMSI ITS 2024');
    await tester.enterText(find.byKey(const Key('activity-role')), 'Staf');
    await tester.tap(find.byKey(const Key('activity-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Isi tanggal selesai'), findsOneWidget);
    expect(adapter.requests.where(_saves), isEmpty);

    await tester.tap(find.byKey(const Key('activity-finished-no')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    final i = adapter.requests.indexWhere(_saves);
    final body = adapter.bodies[i] as Map;
    expect(body['name'], 'HMSI ITS 2024');
    expect(body['category'], 'Organisasi Intra Kampus');
    expect(body['is_finished'], false);
    expect(body['end_date'], '');
    expect(body['start_date'], matches(RegExp(r'^\d{4}-\d{2}-10$')));
    expect(find.text('Detail Kegiatan'), findsOneWidget);
    expect(find.text('Berhasil disimpan'), findsOneWidget);
  });

  testWidgets('detail kegiatan: tanggal Indonesia, hapus', (tester) async {
    final adapter = await _pump(
        tester,
        {
          'GET /portfolio/activities/$_actId':
              FakeReply(200, {'success': true, 'data': _activity()}),
          'DELETE /portfolio/activities/$_actId':
              const FakeReply(200, {'success': true, 'data': null}),
          'GET /portfolio/semesters/$_semId': FakeReply(200, {
            'success': true,
            'data': {..._detail(), 'activities': [], 'activity_count': 0}
          }),
        },
        location: '/portofolio/kegiatan/$_actId');
    expect(find.text('Sudah selesai'), findsOneWidget);
    expect(find.text('10 Jan 2024'), findsOneWidget);
    expect(find.text('16 Apr 2024'), findsOneWidget);
    expect(find.text('Staf'), findsOneWidget);
    expect(find.text('Edit Detail Kegiatan'), findsOneWidget);

    await tester.ensureVisible(find.text('Hapus Kegiatan'));
    await tester.tap(find.text('Hapus Kegiatan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(adapter.requests.any((r) => r.method == 'DELETE'), isTrue);
    expect(find.text('Portofolio Masih Kosong'), findsOneWidget);
  });

  // Data lama: ditandai selesai tapi tanggal selesainya masih di depan.
  Map futureFinished() =>
      {..._activity(), 'is_finished': true, 'end_date': '2999-02-27'};

  testWidgets('detail: tanggal selesai belum lewat tampil Sedang berjalan',
      (tester) async {
    await _pump(
        tester,
        {
          'GET /portfolio/activities/$_actId':
              FakeReply(200, {'success': true, 'data': futureFinished()}),
        },
        location: '/portofolio/kegiatan/$_actId');
    expect(find.text('Sedang berjalan'), findsOneWidget);
    expect(find.text('Sudah selesai'), findsNothing);
  });

  testWidgets('edit: tanggal selesai belum lewat terpilih Belum; Sudah ditolak',
      (tester) async {
    final adapter = await _pump(
        tester,
        {
          'GET /portfolio/activities/$_actId':
              FakeReply(200, {'success': true, 'data': futureFinished()}),
          'PUT /portfolio/activities/$_actId':
              FakeReply(200, {'success': true, 'data': _activity()}),
        },
        location: '/portofolio/kegiatan/$_actId/edit');

    await tester.tap(find.byKey(const Key('activity-finished-yes')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Belum lewat, pilih "Belum"'), findsOneWidget);
    expect(adapter.requests.where((r) => r.method == 'PUT'), isEmpty);

    await tester.tap(find.byKey(const Key('activity-finished-no')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    final i = adapter.requests.indexWhere((r) => r.method == 'PUT');
    expect((adapter.bodies[i] as Map)['is_finished'], false);
    expect((adapter.bodies[i] as Map)['end_date'], '2999-02-27');
  });

  testWidgets('edit: data lama selesai-di-masa-depan dibuka sebagai Belum',
      (tester) async {
    final adapter = await _pump(
        tester,
        {
          'GET /portfolio/activities/$_actId':
              FakeReply(200, {'success': true, 'data': futureFinished()}),
          'PUT /portfolio/activities/$_actId':
              FakeReply(200, {'success': true, 'data': _activity()}),
        },
        location: '/portofolio/kegiatan/$_actId/edit');
    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    final i = adapter.requests.indexWhere((r) => r.method == 'PUT');
    expect((adapter.bodies[i] as Map)['is_finished'], false);
  });

  testWidgets('edit kegiatan: isian terisi, PUT ke server', (tester) async {
    final adapter = await _pump(
        tester,
        {
          'GET /portfolio/activities/$_actId':
              FakeReply(200, {'success': true, 'data': _activity()}),
          'PUT /portfolio/activities/$_actId': FakeReply(200, {
            'success': true,
            'data': {..._activity(), 'role': 'Ketua'}
          }),
        },
        location: '/portofolio/kegiatan/$_actId/edit');
    expect(find.text('10-01-2024'), findsOneWidget);
    expect(find.text('16-04-2024'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('activity-role')), 'Ketua');
    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    final i = adapter.requests.indexWhere((r) => r.method == 'PUT');
    expect((adapter.bodies[i] as Map)['role'], 'Ketua');
    expect((adapter.bodies[i] as Map)['end_date'], '2024-04-16');
  });

  group('isian untuk CV (opsional)', () {
    testWidgets('organisasi, lokasi, dan tautan bukti ikut terkirim',
        (tester) async {
      final adapter = await _pump(
          tester,
          {
            'POST /portfolio/semesters/$_semId/activities':
                FakeReply(201, {'success': true, 'data': _activity()}),
            'GET /portfolio/activities/$_actId':
                FakeReply(200, {'success': true, 'data': _activity()}),
          },
          location: '/portofolio/semester/$_semId/kegiatan/baru');
      await _pick(tester, 'activity-category', 'Magang');
      await tester.enterText(
          find.byKey(const Key('activity-name')), 'Magang Data');
      await tester.enterText(find.byKey(const Key('activity-role')), 'Intern');
      await tester.tap(find.byKey(const Key('activity-finished-no')));
      await tester.tap(find.byKey(const Key('activity-start')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('10'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Untuk CV (opsional)'), findsOneWidget);
      await tester.enterText(
          find.byKey(const Key('activity-organization')), ' PT Contoh ');
      await tester.enterText(
          find.byKey(const Key('activity-location')), 'Jakarta');
      await tester.enterText(find.byKey(const Key('activity-proof')),
          'dicoding.com/certificates/ABC');
      await tester.ensureVisible(find.text('Simpan'));
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      final i = adapter.requests.indexWhere(_saves);
      final body = adapter.bodies[i] as Map;
      expect(body['organization'], 'PT Contoh');
      expect(body['location'], 'Jakarta');
      expect(body['proof_link'], 'https://dicoding.com/certificates/ABC');
    });

    testWidgets('tautan bukti tidak valid: pesan di kolomnya, tidak terkirim',
        (tester) async {
      final adapter = await _pump(
          tester,
          {
            'GET /portfolio/activities/$_actId':
                FakeReply(200, {'success': true, 'data': _activity()}),
          },
          location: '/portofolio/kegiatan/$_actId/edit');
      await tester.enterText(
          find.byKey(const Key('activity-proof')), 'bukan tautan');
      await tester.ensureVisible(find.text('Simpan'));
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(
          find.text(
              'Tautan tidak valid. Contoh: drive.google.com/... atau github.com/nama'),
          findsOneWidget);
      expect(adapter.requests.where((r) => r.method == 'PUT'), isEmpty);
    });

    testWidgets('tautan Google Drive: pengingat akses publik', (tester) async {
      await _pump(
          tester,
          {
            'GET /portfolio/activities/$_actId':
                FakeReply(200, {'success': true, 'data': _activity()}),
          },
          location: '/portofolio/kegiatan/$_actId/edit');
      await tester.enterText(find.byKey(const Key('activity-proof')),
          'https://drive.google.com/file/d/1');
      await tester.pumpAndSettle();
      expect(
          find.textContaining('Siapa saja yang memiliki link'), findsOneWidget);
    });

    testWidgets('edit dan detail menampilkan isian CV yang tersimpan',
        (tester) async {
      final withCv = {
        ..._activity(),
        'organization': 'PT Contoh',
        'location': 'Jakarta',
        'proof_link': 'https://contoh.id/sertifikat',
      };
      await _pump(
          tester,
          {
            'GET /portfolio/activities/$_actId':
                FakeReply(200, {'success': true, 'data': withCv}),
          },
          location: '/portofolio/kegiatan/$_actId');
      expect(find.text('PT Contoh'), findsOneWidget);
      expect(find.text('Jakarta'), findsOneWidget);
      expect(find.text('https://contoh.id/sertifikat'), findsOneWidget);
    });
  });

  testWidgets('setelah tambah semester lalu kembali, daftar di tab diperbarui',
      (tester) async {
    final adapter = await _pump(tester, {
      'GET /portfolio/semesters':
          const FakeReply(200, {'success': true, 'data': []}),
      'POST /portfolio/semesters': FakeReply(201, {
        'success': true,
        'data': {'id': _semId, 'semester': 3, 'status': 'ongoing'}
      }),
      'GET /portfolio/semesters/$_semId':
          FakeReply(200, fixture('portfolio_semester_detail.json')),
    });
    await tester.tap(find.text('Tambah Portofolio'));
    await tester.pumpAndSettle();
    await _pick(tester, 'portfolio-semester', 'Semester 3');
    await _pick(tester, 'portfolio-status', 'Belum Selesai');
    adapter.replies['GET /portfolio/semesters'] =
        FakeReply(200, fixture('portfolio_semesters.json'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('HMSI ITS 2024'), findsOneWidget);
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(find.text('1 kegiatan'), findsOneWidget);
  });

  testWidgets('setelah tambah kegiatan lalu kembali, tabel semester diperbarui',
      (tester) async {
    final act = _activity();
    final adapter = await _pump(
        tester,
        {
          'GET /portfolio/semesters/$_semId': FakeReply(200, {
            'success': true,
            'data': {..._detail(), 'activities': []}
          }),
          'POST /portfolio/semesters/$_semId/activities':
              FakeReply(201, {'success': true, 'data': act}),
          'GET /portfolio/activities/$_actId':
              FakeReply(200, {'success': true, 'data': act}),
        },
        location: '/portofolio/semester/$_semId');
    expect(find.text('Portofolio Masih Kosong'), findsOneWidget);
    await tester.tap(find.text('Tambah'));
    await tester.pumpAndSettle();
    await _pick(tester, 'activity-category', 'Organisasi Intra Kampus');
    await tester.enterText(
        find.byKey(const Key('activity-name')), 'HMSI ITS 2024');
    await tester.enterText(find.byKey(const Key('activity-role')), 'Staf');
    await tester.tap(find.byKey(const Key('activity-finished-no')));
    await tester.tap(find.byKey(const Key('activity-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    adapter.replies['GET /portfolio/semesters/$_semId'] =
        FakeReply(200, fixture('portfolio_semester_detail.json'));
    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Detail Kegiatan'), findsOneWidget);
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(find.text('Nama Kegiatan'), findsOneWidget);
    expect(find.text('HMSI ITS 2024'), findsOneWidget);
  });

  group('misi Portofolio (5 kegiatan)', () {
    FakeReply semesters(List<int> counts) => FakeReply(200, {
          'success': true,
          'data': [
            for (var i = 0; i < counts.length; i++)
              {
                'id': 'sem-$i',
                'semester': i + 1,
                'status': 'ongoing',
                'activity_count': counts[i]
              }
          ],
        });
    final mission =
        FakeReply(200, fixture('persona_mission_complete_achiever.json'));

    testWidgets('tab dengan total 5 kegiatan mencatat misi', (tester) async {
      final a = await _pump(tester, {
        'GET /portfolio/semesters': semesters([3, 2]),
        'PUT /persona/mission/complete': mission,
      });
      expect(sentMissions(a), [missionPortfolio]);
    });

    testWidgets('tab dengan 4 kegiatan tidak mencatat misi', (tester) async {
      final a = await _pump(tester, {
        'GET /portfolio/semesters': semesters([3, 1]),
        'PUT /persona/mission/complete': mission,
      });
      expect(sentMissions(a), isEmpty);
    });

    testWidgets('misi sudah selesai: tidak dikirim lagi', (tester) async {
      final a = await _pump(
          tester,
          {
            'GET /portfolio/semesters': semesters([9]),
            'PUT /persona/mission/complete': mission,
          },
          persona: PersonaState(
              finalPersona: PersonaType.achiever,
              missionStatus: const {missionPortfolio: true}));
      expect(sentMissions(a), isEmpty);
    });

    testWidgets('kegiatan kelima disimpan dari formulir: misi dicatat',
        (tester) async {
      final a = await _pump(
          tester,
          {
            'POST /portfolio/semesters/$_semId/activities':
                FakeReply(201, {'success': true, 'data': _activity()}),
            'GET /portfolio/activities/$_actId':
                FakeReply(200, {'success': true, 'data': _activity()}),
            'GET /portfolio/semesters': semesters([5]),
            'PUT /persona/mission/complete': mission,
          },
          location: '/portofolio/semester/$_semId/kegiatan/baru');
      await _pick(tester, 'activity-category', 'Organisasi Intra Kampus');
      await tester.enterText(
          find.byKey(const Key('activity-name')), 'HMSI ITS 2024');
      await tester.enterText(find.byKey(const Key('activity-role')), 'Staf');
      await tester.tap(find.byKey(const Key('activity-start')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('10'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('activity-finished-no')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Simpan'));
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.text('Detail Kegiatan'), findsOneWidget);
      expect(sentMissions(a), [missionPortfolio]);
    });
  });

  testWidgets('tab: skill dari kegiatan dan target yang membutuhkannya',
      (tester) async {
    await _pump(tester, {
      'GET /portfolio/semesters':
          FakeReply(200, fixture('portfolio_semesters.json')),
      'GET /portfolio/skills': FakeReply(200, {
        'success': true,
        'data': [
          {
            'name': 'Golang',
            'activities': [
              {'id': 'x', 'name': 'Lomba'},
              {'id': 'y', 'name': 'Magang'}
            ],
            'needed_for': ['Backend Engineer']
          },
          for (final n in ['A', 'B', 'C', 'D', 'E'])
            {
              'name': 'Skill $n',
              'activities': [
                {'id': 'x', 'name': 'Lomba'}
              ],
              'needed_for': []
            },
        ]
      }),
    });
    expect(find.text('2 kegiatan'), findsOneWidget);
    expect(find.text('Dibutuhkan untuk Backend Engineer'), findsOneWidget);
    expect(find.text('Skill E'), findsNothing);
    await tester.tap(find.text('Lihat 6 skill'));
    await tester.pumpAndSettle();
    expect(find.text('Skill E'), findsOneWidget);
    expect(find.text('Atur profil publik'), findsOneWidget);
  });

  testWidgets('kolom kosong di atas layar tetap ditolak dan diperlihatkan',
      (tester) async {
    final adapter = await _pump(
        tester,
        {
          'GET /portfolio/activities/$_actId':
              FakeReply(200, {'success': true, 'data': _activity()}),
        },
        location: '/portofolio/kegiatan/$_actId/edit');
    await tester.enterText(find.byKey(const Key('activity-name')), '');
    await submitFromBottom(tester, find.text('Simpan'));
    expect(adapter.requests.where((r) => r.method == 'PUT'), isEmpty);
    expectOnScreen(tester, 'Nama kegiatan wajib diisi');
  });

  for (final size in const [Size(393, 852), Size(320, 640)]) {
    testWidgets('Panduan Rexi di layar ${size.width.toInt()}', (tester) async {
      signInForGuide();
      await _pump(tester, {
        'GET /portfolio/semesters':
            FakeReply(200, fixture('portfolio_semesters.json')),
      });
      expect(await walkGuide(tester, GuideId.portofolio, size: size),
          ['portofolio.tambah', 'portofolio.cv', 'portofolio.publik']);
    });
  }

  testWidgets('Panduan Rexi: Achiever dibawa ke CV Generator', (tester) async {
    signInForGuide();
    await _pump(
        tester,
        {
          'GET /portfolio/semesters':
              FakeReply(200, fixture('portfolio_semesters.json')),
        },
        persona: personaState(PersonaType.achiever));
    expect(await walkGuide(tester, GuideId.portofolio),
        ['portofolio.tambah', 'portofolio.publik', 'portofolio.cv_buka']);
    expect(find.text('CV PAGE'), findsOneWidget);
  });
}
