import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/panduan/guide_content.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/home/data/home_repository.dart';
import 'package:rextra_app/features/jejakstudi/data/education_repository.dart';
import 'package:rextra_app/features/jejakstudi/presentation/providers/jejak_studi_provider.dart';
import 'package:rextra_app/features/rencana_karier/data/career_plan_repository.dart';
import 'package:rextra_app/features/persona/presentation/persona_missions.dart';
import 'package:rextra_app/features/rencana_karier/presentation/rencana_karier_routes.dart';

import 'support/fake_adapter.dart';
import 'support/open_plans.dart';
import 'support/fixed_persona.dart';
import 'support/phone_form.dart';
import 'support/guide.dart';

/// Jawaban roadmap asli dari backend: Backend Engineer Intern (ada di Kamus
/// Karier) dan Data Scientist (belum ada).
Map _roadmap() => fixture('career_plan_roadmap.json') as Map;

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
    'GET /career-plans/${_plan()['id']}/roadmap': FakeReply(200, _roadmap()),
    ...replies,
  });
  final dio = fakeDio(adapter);
  final navigatorKey = GlobalKey<NavigatorState>();
  final router =
      GoRouter(navigatorKey: navigatorKey, initialLocation: location, routes: [
    ...rencanaKarierRoutes,
    GoRoute(
        path: '/persona/naik/builder',
        builder: (_, __) => const Scaffold(body: Text('PANDUAN'))),
    GoRoute(
        path: '/home', builder: (_, __) => const Scaffold(body: Text('HOME'))),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      openPlansOverride,
      careerPlanRepositoryProvider
          .overrideWithValue(CareerPlanRepository(dio: dio)),
      homeRepositoryProvider.overrideWithValue(HomeRepository(dio: dio)),
      educationRepositoryProvider.overrideWithValue(
          EducationRepository(dio: dio, userId: () async => null)),
      ...missionOverrides(adapter),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      builder: (_, child) =>
          PersonaUpgradeListener(navigatorKey: navigatorKey, child: child!),
    ),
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

    final body = adapter
            .bodies[adapter.requests.lastIndexWhere((r) => r.method == 'POST')]
        as Map;
    expect(body['name'], 'Budi Utomo');
    expect(body['level'], 'S1');
    expect(body['graduation_year'], 2026);
    expect(body['goal_term'], 'medium');
    expect(body['target_positions'], ['UI/UX Designer']);
    expect(find.textContaining('Rencana Berhasil Dibuat'), findsOneWidget);
    expect(sentMissions(adapter), contains('career_plan_created'));

    await tester.tap(find.text('Lihat Rencana'));
    await tester.pumpAndSettle();
    expect(find.text('Rencana Karier'), findsOneWidget);
    expect(find.text('Roadmap per semester'), findsOneWidget);
  });

  testWidgets('rencana pertama menuntaskan misi Pathfinder: naik ke Builder',
      (tester) async {
    final a = await _pump(
        tester,
        {
          'POST /career-plans':
              FakeReply(200, {'success': true, 'data': _plan()}),
          'GET /career-plans/${_plan()['id']}':
              FakeReply(200, {'success': true, 'data': _plan()}),
          'PUT /persona/mission/complete':
              FakeReply(200, fixture('persona_mission_complete_upgrade.json')),
        },
        location: '/rencana-karier/buat?posisi=UI%2FUX%20Designer');
    await tester.enterText(
        find.byKey(const Key('plan-study_program')), 'Sistem Informasi');
    await _pick(tester, 'level', 'S1');
    await _pick(tester, 'year', '2026');
    await _pick(tester, 'term', GoalTerm.medium.label);
    await tester.ensureVisible(find.text('Simpan Rencana'));
    await tester.tap(find.text('Simpan Rencana'));
    await tester.pumpAndSettle();

    expect(sentMissions(a), ['career_plan_created']);
    expect(find.textContaining('Rencana Berhasil Dibuat'), findsOneWidget);
    expect(find.text('Kamu naik ke Builder'), findsOneWidget);
    await tester.tap(find.text('Lihat yang Baru'));
    await tester.pumpAndSettle();
    expect(find.text('PANDUAN'), findsOneWidget);
  });

  testWidgets('sudah punya rencana: misi Rencana Karier tercatat',
      (tester) async {
    final a = await _pump(tester, {
      'GET /career-plans': FakeReply(200, {
        'success': true,
        'data': [_plan()]
      }),
    });
    expect(sentMissions(a), ['career_plan_created']);
  });

  testWidgets('belum punya rencana: misi belum selesai', (tester) async {
    final a = await _pump(tester, {
      'GET /career-plans': const FakeReply(200, {'success': true, 'data': []}),
    });
    expect(sentMissions(a), isEmpty);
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
    await tester.tap(find.text('Ubah Rencana'));
    await tester.pumpAndSettle();

    await _pick(tester, 'term', GoalTerm.long.label);
    await tester.tap(find.text('Simpan Rencana'));
    await tester.pumpAndSettle();
    final put = adapter.requests.lastWhere(
        (r) => r.method == 'PUT' && r.path.startsWith('/career-plans'));
    expect((put.data as Map)['goal_term'], 'long');

    // kembali ke halaman rencana, bukan ke daftar
    expect(find.text('Roadmap per semester'), findsOneWidget);
    await tester.tap(find.text('Ubah Rencana'));
    await tester.pumpAndSettle();
    adapter.replies['GET /career-plans'] =
        const FakeReply(200, {'success': true, 'data': []});
    await tester.tap(find.text('Hapus Rencana'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
    await tester.pumpAndSettle();
    expect(adapter.requests.any((r) => r.method == 'DELETE'), isTrue);
    // daftar dimuat ulang, rencana yang dihapus tidak tertinggal
    expect(
        find.text('Halo, Selamat Datang di Rencana Karier!'), findsOneWidget);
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

  final id = _plan()['id'];
  Map<String, FakeReply> planReplies() => {
        'GET /career-plans/$id':
            FakeReply(200, {'success': true, 'data': _plan()}),
        'PUT /career-plans/$id':
            FakeReply(200, {'success': true, 'data': _plan()}),
      };

  testWidgets('halaman rencana: skill dibagi tiga dan ditunjukkan buktinya',
      (tester) async {
    await _pump(tester, planReplies(), location: '/rencana-karier/$id');
    expect(find.text('Belum ada (9)'), findsOneWidget);
    expect(find.text('Kamu kuasai, belum ada buktinya (2)'), findsOneWidget);
    expect(find.text('Terlihat di Portofolio (1)'), findsOneWidget);
    expect(find.textContaining('Memakai Agile / Scrum untuk layanan lomba'),
        findsOneWidget);
    expect(find.text('1 dari 11 langkah selesai · 1 lewat target'),
        findsOneWidget);
    expect(find.text('Lewat target Oktober 2026'), findsOneWidget);
    // daftar panjang dilipat sampai diminta
    expect(find.text('System Design'), findsNothing);
    await tester.tap(find.text('Lihat 5 skill lainnya'));
    await tester.pumpAndSettle();
    expect(find.text('System Design'), findsOneWidget);
    expect(find.text('Di roadmap: Semester 6'), findsNWidgets(2));
    // semua skill sudah punya langkah
    expect(find.textContaining('Susun Langkah'), findsNothing);

    await tester.tap(find.text('Data Scientist'));
    await tester.pumpAndSettle();
    expect(find.textContaining('belum punya daftar skill untuk Data Scientist'),
        findsOneWidget);
    expect(find.text('Belum ada (9)'), findsNothing);
  });

  testWidgets('Sudah bisa menambah skill ke rencana dan bisa diurungkan',
      (tester) async {
    final a =
        await _pump(tester, planReplies(), location: '/rencana-karier/$id');
    List puts() => [
          for (final r in a.requests)
            if (r.method == 'PUT') (r.data as Map)['skills']
        ];
    await tester.tap(find.text('Sudah bisa').first);
    await tester.pumpAndSettle();
    expect(puts().last, ['Figma', 'Git & Version Control']);
    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();
    expect(puts().last, ['Figma']);
  });

  testWidgets('centang, ubah, tambah, dan hapus langkah', (tester) async {
    final road = _roadmap()['data'] as Map;
    final open = ((road['periods'] as List).first['steps'] as List)
        .firstWhere((s) => s['title'] == 'Pelajari Golang') as Map;
    final a = await _pump(
        tester,
        {
          ...planReplies(),
          for (final m in ['PUT', 'DELETE'])
            '$m /career-plans/$id/steps/${open['id']}':
                const FakeReply(200, {'success': true}),
          'POST /career-plans/$id/steps':
              const FakeReply(200, {'success': true}),
        },
        location: '/rencana-karier/$id');

    await tester.tap(find.byKey(Key('step-${open['id']}')));
    await tester.pumpAndSettle();
    expect(a.bodies[a.requests.lastIndexWhere((r) => r.method == 'PUT')], {
      'title': 'Pelajari Golang',
      'target_month': open['target_month'],
      'done': true
    });
    expect(find.textContaining('supaya Golang ada buktinya'), findsOneWidget);

    await tester.ensureVisible(find.text('Tambah langkah').at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tambah langkah').at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan Langkah'));
    await tester.pumpAndSettle();
    expect(find.text('Tulis langkahnya dulu'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('step-title')), 'Magang');
    await tester.tap(find.text('Simpan Langkah'));
    await tester.pumpAndSettle();
    expect(a.bodies[a.requests.lastIndexWhere((r) => r.method == 'POST')],
        {'title': 'Magang', 'target_month': '2027-07', 'done': false});
    expect(find.text('Tambah Langkah'), findsNothing);

    await tester.ensureVisible(find.text('Pelajari Golang'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pelajari Golang'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus Langkah'));
    await tester.pumpAndSettle();
    expect(a.requests.any((r) => r.method == 'DELETE'), isFalse);
    await tester.tap(find.text('Ya, hapus langkah ini'));
    await tester.pumpAndSettle();
    expect(a.requests.any((r) => r.method == 'DELETE'), isTrue);
  });

  testWidgets('langkah gagal disimpan: isian tetap ada dan alasannya tampil',
      (tester) async {
    await _pump(
        tester,
        {
          ...planReplies(),
          'POST /career-plans/$id/steps': const FakeReply(400,
              {'success': false, 'error': 'langkah maksimal 60 per rencana'}),
        },
        location: '/rencana-karier/$id');
    await tester.tap(find.text('Tambah langkah').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('step-title')), 'Magang');
    await tester.tap(find.text('Simpan Langkah'));
    await tester.pumpAndSettle();
    expect(find.text('langkah maksimal 60 per rencana'), findsOneWidget);
    expect(find.text('Magang'), findsOneWidget);
  });

  testWidgets('menyusun langkah dari skill yang belum ada', (tester) async {
    final road = _roadmap();
    for (final p in (road['data'] as Map)['periods'] as List) {
      p['steps'] = [];
    }
    for (final k in ['total', 'done', 'late']) {
      (road['data'] as Map)[k] = 0;
    }
    final a = await _pump(
        tester,
        {
          ...planReplies(),
          'GET /career-plans/$id/roadmap': FakeReply(200, road),
          'POST /career-plans/$id/steps/suggest': const FakeReply(200, {
            'success': true,
            'data': {'created': 9}
          }),
        },
        location: '/rencana-karier/$id');
    await tester.tap(find.text('Susun Langkah dari 9 Skill'));
    await tester.pumpAndSettle();
    expect(a.requests.where((r) => r.path.endsWith('/suggest')), hasLength(1));
    expect(find.textContaining('9 langkah ditambahkan'), findsOneWidget);
  });

  testWidgets('rencana gagal dimuat bisa dicoba lagi', (tester) async {
    final a = await _pump(
        tester,
        {
          ...planReplies(),
          'GET /career-plans/$id/roadmap': const FakeReply.offline(),
        },
        location: '/rencana-karier/$id');
    expect(find.text('Rencana ini belum bisa dimuat'), findsOneWidget);
    expect(find.textContaining('Periksa koneksi internetmu'), findsOneWidget);
    a.replies['GET /career-plans/$id/roadmap'] = FakeReply(200, _roadmap());
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Roadmap per semester'), findsOneWidget);
  });

  testWidgets('ubah rencana: gagal dimuat bisa dicoba lagi', (tester) async {
    final a = await _pump(
        tester, {'GET /career-plans/$id': const FakeReply.offline()},
        location: '/rencana-karier/$id/ubah');
    expect(find.text('Rencana ini belum bisa dimuat'), findsOneWidget);
    expect(find.text('Simpan Rencana'), findsNothing);
    a.replies.addAll(planReplies());
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Simpan Rencana'), findsOneWidget);
  });

  testWidgets('form terisi dari Jejak Studi; skill mengikuti posisi terpilih',
      (tester) async {
    await _pump(
        tester,
        {
          'GET /jejak-studi': const FakeReply(200, {
            'success': true,
            'data': {
              'ongoing': {
                'id': 'o',
                'level': 'smk',
                'institution': 'SMK Contoh',
                'program': 'RPL',
                'start_date': '2025-07',
                'end_date': '2028-05',
                'grade': 11
              }
            }
          }),
          'GET /career-plans/options': const FakeReply(200, {
            'success': true,
            'data': [
              {
                'name': 'Backend Engineer',
                'skills': ['Golang', 'Redis']
              }
            ]
          }),
        },
        location: '/rencana-karier/buat');
    expect(find.text('SMK'), findsOneWidget);
    expect(find.text('RPL'), findsOneWidget);
    expect(find.text('2028'), findsOneWidget);

    // 16 posisi: daftar panjang punya pencarian
    await tester.tap(find.byKey(const Key('plan-target_positions')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextField, 'Cari pilihan'), 'backend');
    await tester.pumpAndSettle();
    expect(find.text('Data Analyst'), findsNothing);
    await tester.tap(find.text('Backend Engineer'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('plan-target_positions')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('plan-skills')));
    await tester.pumpAndSettle();
    expect(find.text('Golang'), findsOneWidget);
  });

  testWidgets('kolom kosong di atas layar tetap ditolak dan diperlihatkan',
      (tester) async {
    final adapter = await _pump(tester, {},
        location: '/rencana-karier/buat?posisi=UI%2FUX%20Designer');
    await tester.enterText(
        find.byKey(const Key('plan-study_program')), 'Sistem Informasi');
    await _pick(tester, 'level', 'S1');
    await _pick(tester, 'year', '2026');
    await _pick(tester, 'term', GoalTerm.medium.label);
    await tester.enterText(find.byKey(const Key('plan-name')), '');
    await submitFromBottom(tester, find.text('Simpan Rencana'));
    expect(adapter.requests.where((r) => r.method == 'POST'), isEmpty);
    expectOnScreen(tester, 'Nama wajib diisi');
  });

  for (final size in const [Size(393, 852), Size(320, 640)]) {
    testWidgets('Panduan Rexi di layar ${size.width.toInt()}', (tester) async {
      signInForGuide();
      await _pump(tester, {
        'GET /career-plans': const FakeReply(200, {'data': []})
      });
      expect(await walkGuide(tester, GuideId.rencana, size: size),
          ['rencana.buat']);
    });
  }

  for (final size in const [Size(393, 852), Size(320, 640)]) {
    testWidgets('Panduan Rexi di roadmap, layar ${size.width.toInt()}',
        (tester) async {
      signInForGuide();
      await _pump(
          tester,
          {
            'GET /career-plans/${_plan()['id']}':
                FakeReply(200, {'success': true, 'data': _plan()}),
          },
          location: '/rencana-karier/${_plan()['id']}');
      expect(await walkGuide(tester, GuideId.roadmap, size: size),
          ['roadmap.kemajuan', 'roadmap.tambah']);
    });
  }
}
