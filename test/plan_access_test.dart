import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/akses/plan_access.dart';
import 'package:rextra_app/features/cv/data/cv_repository.dart';
import 'package:rextra_app/features/cv/presentation/cv_routes.dart';
import 'package:rextra_app/features/eksplorasi/presentation/eksplorasi_routes.dart';
import 'package:rextra_app/features/kenalidiri/data/career_profile_api.dart';
import 'package:rextra_app/features/kenalidiri/presentation/kenalidiri_pages.dart';
import 'package:rextra_app/features/persona/domain/persona_models.dart';
import 'package:rextra_app/features/portfolio/data/portfolio_repository.dart';
import 'package:rextra_app/features/portfolio/presentation/portfolio_routes.dart';
import 'package:rextra_app/features/rencana_karier/presentation/rencana_karier_routes.dart';

import 'support/adult.dart';
import 'support/fake_adapter.dart';
import 'support/fixed_persona.dart';

/// Hak akses paket: terbuka secara bawaan, dan bila admin menyalakannya,
/// paket yang membuka fiturnya disebut sebelum pengguna mengisi apa pun.

const _title = 'Belum termasuk paketmu';
const _cv = '11111111-1111-4111-8111-111111111111';

/// Semua fitur kecuali [open] tertutup, dengan [plans] sebagai pembukanya.
FakeReply _access(
        {Set<PlanFeature> open = const {},
        List<String> plans = const ['Plus', 'Max']}) =>
    FakeReply(200, {
      'success': true,
      'data': [
        for (final f in PlanFeature.values)
          {
            'key': f.key,
            'name': f.name,
            'allowed': open.contains(f),
            'plans': open.contains(f) ? [] : plans,
            'message':
                open.contains(f) ? '' : 'Fitur ${f.name} tersedia di paket X.',
          }
      ]
    });

final _replies = {
  'GET /access': _access(),
  'GET /cv-documents/$_cv/score':
      FakeReply(200, fixture('cv_score_before.json')),
  'GET /cv-documents/$_cv/job-checks':
      FakeReply(200, fixture('cv_job_checks_empty.json')),
  'GET /portfolio/activities/$_cv/quality':
      FakeReply(200, fixture('activity_quality_before.json')),
  'GET /portfolio/public': const FakeReply(200, {
    'success': true,
    'data': {
      'enabled': false,
      'headline': '',
      'show_education': true,
      'show_links': true,
      'show_proof': false,
      'activity_ids': ['a1'],
      'url': '',
      'activities': [
        {'id': 'a1', 'name': 'Lomba', 'role': 'Ketua', 'period': '2026'}
      ]
    }
  }),
};

Future<FakeAdapter> _pump(WidgetTester tester, String at,
    {Map<String, FakeReply>? replies}) async {
  tester.view.physicalSize = const Size(393, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final a = FakeAdapter(replies ?? {..._replies});
  final dio = fakeDio(a);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      adultOverride,
      planAccessProvider.overrideWithValue(PlanAccessRepository(dio: dio)),
      cvRepositoryProvider.overrideWithValue(CvRepository(dio: dio)),
      portfolioRepositoryProvider
          .overrideWithValue(PortfolioRepository(dio: dio)),
      careerProfileApiProvider.overrideWithValue(CareerProfileApi(dio)),
      ...missionOverrides(a, state: personaState(PersonaType.builder)),
    ],
    child: MaterialApp.router(
        routerConfig: GoRouter(initialLocation: at, routes: [
      ...cvRoutes,
      ...portfolioRoutes,
      ...eksplorasiRoutes,
      ...rencanaKarierRoutes,
      GoRoute(
          path: '/kenali/info', builder: (_, __) => const KenaliDiriInfoPage()),
      GoRoute(
          path: '/club/plans',
          builder: (context, __) => Scaffold(
              body: TextButton(
                  onPressed: () => context.pop(), child: const Text('PAKET')))),
    ])),
  ));
  await tester.pumpAndSettle();
  return a;
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Iterable<String> _writes(FakeAdapter a) => [
      for (final r in a.requests)
        if (r.method != 'GET') r.path
    ];

void main() {
  testWidgets('server lambat: formulir terbuka setelah 4 detik',
      (tester) async {
    final a = FakeAdapter({..._replies})..delay = const Duration(seconds: 30);
    PlanBlock? block;
    var done = false;
    PlanAccessRepository(dio: fakeDio(a))
        .blockOf(PlanFeature.cvDraft)
        .then((b) {
      block = b;
      done = true;
    });
    await tester.pump(const Duration(seconds: 3));
    expect(done, isFalse);
    await tester.pump(const Duration(seconds: 2));
    expect(done, isTrue);
    expect(block, isNull);
    await tester.pump(const Duration(seconds: 30));
  });

  group('Repositori', () {
    test('terbuka ditanya sekali, tertutup ditanya lagi', () async {
      final a = FakeAdapter({
        'GET /access': _access(open: {PlanFeature.cvDraft})
      });
      final r = PlanAccessRepository(dio: fakeDio(a));
      expect(await r.blockOf(PlanFeature.cvDraft), isNull);
      expect(await r.blockOf(PlanFeature.cvDraft), isNull);
      expect(a.requests, hasLength(1));
      final b = await r.blockOf(PlanFeature.cvReview);
      expect(b!.plans, ['Plus', 'Max']);
      expect(b.message, 'Fitur cvReview tersedia di paket X.');
      a.replies['GET /access'] = _access(open: {...PlanFeature.values});
      expect(await r.blockOf(PlanFeature.cvReview), isNull);
    });

    test('tanpa jawaban: tidak mengunci', () async {
      for (final reply in const [
        FakeReply.offline(),
        FakeReply(500, {'success': false}),
        FakeReply(200, {'success': true, 'data': null}),
        FakeReply(200, {'success': true, 'data': []}),
      ]) {
        final r = PlanAccessRepository(
            dio: fakeDio(FakeAdapter({'GET /access': reply})));
        expect(await r.blockOf(PlanFeature.cvDraft), isNull);
      }
    });
  });

  for (final (at, feature) in [
    ('/cv/buat', PlanFeature.cvDraft),
    ('/cv/$_cv/lowongan/$_cv/versi', PlanFeature.cvTailored),
    ('/rencana-karier/buat', PlanFeature.careerPlan),
    ('/eksplorasi/tambah', PlanFeature.activityTrack),
  ]) {
    testWidgets('halaman ${feature.name}: dicek sebelum formulir',
        (tester) async {
      final a = await _pump(tester, at);
      expect(find.text(_title), findsOneWidget);
      expect(find.textContaining('Fitur ${feature.name} tersedia'),
          findsOneWidget);
      a.replies['GET /access'] = _access(open: {feature});
      await _tap(tester, find.text('Lihat Paket'));
      await tester.tap(find.text('PAKET'));
      // Formulirnya memuat data sendiri, jadi tidak ditunggu sampai diam.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text(_title), findsNothing);
      expect(find.text('PAKET'), findsNothing);
    });
  }

  for (final (at, button, feature) in [
    ('/cv/$_cv/kualitas', 'Nilai dengan AI', PlanFeature.cvReview),
    (
      '/portofolio/kegiatan/$_cv/kualitas',
      'Nilai dengan AI',
      PlanFeature.activityReview
    ),
    ('/cv/$_cv/lowongan', 'Cek kecocokan', PlanFeature.cvJobCheck),
    ('/portofolio/publik', 'Aktifkan Tautan', PlanFeature.publicProfile),
    ('/kenali/info', 'Mulai Kenali Diri', PlanFeature.kenaliDiri),
  ]) {
    testWidgets('tombol ${feature.name}: tidak mengirim permintaan',
        (tester) async {
      final a = await _pump(tester, at);
      expect(find.text(_title), findsNothing);
      if (feature == PlanFeature.cvJobCheck) {
        await tester.enterText(find.byType(TextField), 'Syarat: Golang. ' * 30);
        await tester.pumpAndSettle();
      }
      await _tap(tester, find.text(button));
      expect(find.text(_title), findsOneWidget);
      expect(find.textContaining('Fitur ${feature.name} tersedia'),
          findsOneWidget);
      await _tap(tester, find.text('Kembali'));
      expect(find.text(button), findsOneWidget);
      expect(_writes(a), isEmpty);
    });
  }

  testWidgets('dibeli dari tombol: permintaannya lanjut dikirim',
      (tester) async {
    final a = await _pump(tester, '/cv/$_cv/kualitas');
    await _tap(tester, find.text('Nilai dengan AI'));
    a.replies['GET /access'] = _access(open: {PlanFeature.cvReview});
    await _tap(tester, find.text('Lihat Paket'));
    await _tap(tester, find.text('PAKET'));
    expect(_writes(a), ['/cv-documents/$_cv/score']);
  });

  testWidgets('Kenali Diri: tombolnya sibuk selama paket dicek',
      (tester) async {
    final a = await _pump(tester, '/kenali/info');
    a.delay = const Duration(seconds: 2);
    await tester.ensureVisible(find.text('Mulai Kenali Diri'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mulai Kenali Diri'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byType(CircularProgressIndicator),
        warnIfMissed: false);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(a.requests.where((r) => r.path == '/access'), hasLength(1));
    await _tap(tester, find.text('Kembali'));
    expect(find.text('Mulai Kenali Diri'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('belum ada paket yang membuka: tanpa tombol paket',
      (tester) async {
    await _pump(tester, '/cv/buat', replies: {
      ..._replies,
      'GET /access': _access(plans: const []),
    });
    expect(find.text('Lihat Paket'), findsNothing);
    expect(find.text('Kembali'), findsOneWidget);
  });
}
