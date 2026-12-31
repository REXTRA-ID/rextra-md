import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/cv/data/cv_repository.dart';
import 'package:rextra_app/features/cv/presentation/cv_routes.dart';
import 'package:rextra_app/features/cv/presentation/quality_page.dart';
import 'package:rextra_app/features/kenalidiri/data/career_profile_api.dart';
import 'package:rextra_app/features/kenalidiri/presentation/ikigai_test_page.dart';
import 'package:rextra_app/features/kenalidiri/presentation/personality_result_page.dart';
import 'package:rextra_app/features/kenalidiri/presentation/recommendation_result_page.dart';
import 'package:rextra_app/features/laporan_ai/ai_report.dart';
import 'package:rextra_app/features/portfolio/presentation/activity_quality.dart';

import 'support/fake_adapter.dart';

/// Tombol Laporkan ada di setiap layar yang menampilkan tulisan AI.
Future<FakeAdapter> _pump(WidgetTester tester, Map<String, FakeReply> replies,
    {Widget? page, String location = '/'}) async {
  tester.view.physicalSize = const Size(393, 30000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({
    'POST /ai-reports': const FakeReply(200, {'success': true}),
    ...replies,
  });
  final dio = fakeDio(adapter);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      cvRepositoryProvider.overrideWithValue(CvRepository(dio: dio)),
      careerProfileApiProvider.overrideWithValue(CareerProfileApi(dio)),
      aiReportRepositoryProvider
          .overrideWithValue(AiReportRepository(dio: dio)),
    ],
    child: MaterialApp.router(
        routerConfig: GoRouter(initialLocation: location, routes: [
      if (page != null) GoRoute(path: '/', builder: (_, __) => page),
      ...cvRoutes,
    ])),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

/// Mengirim laporan dan mengembalikan isinya.
Future<Map> _report(WidgetTester tester, FakeAdapter a) async {
  Future<void> tap(Finder f) async {
    await tester.ensureVisible(f);
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  await tap(find.byKey(const Key('ai-report')));
  await tap(find.text('Salah atau mengada-ada'));
  await tap(find.text('Kirim laporan'));
  final i = a.requests.lastIndexWhere((r) => r.path == '/ai-reports');
  final body = a.bodies[i] as Map;
  expect((body['content'] as String).trim(), isNotEmpty);
  return body;
}

FakeReply _json(String name) => FakeReply(200, fixture(name));
Map _data(String name) => (fixture(name) as Map)['data'] as Map;

FakeReply _session(String status) => FakeReply(200, {
      ...fixture('session_state.json') as Map,
      'session_token': 'tok',
      'status': status,
    });

void main() {
  testWidgets('hasil kepribadian', (tester) async {
    final a =
        await _pump(tester, page: const PersonalityResultPage(token: 'tok'), {
      'GET /career-profile/session/tok': _session('completed'),
      'GET /career-profile/riasec/result/tok': _json('riasec_result.json'),
      'GET /career-profile/result/personality/tok': _json('personality.json'),
    });
    final sent = await _report(tester, a);
    expect(sent['feature'], 'riasec');
    expect(sent['reference'], 'tok');
  });

  testWidgets('rekomendasi profesi', (tester) async {
    final a = await _pump(
        tester,
        page: const RecommendationResultPage(token: 'tok'),
        {
          'GET /career-profile/result/recommendation/tok':
              _json('recommendation.json')
        });
    expect((await _report(tester, a))['feature'], 'ikigai');
  });

  testWidgets('pilihan jawaban Ikigai', (tester) async {
    // Contoh aslinya direkam tanpa jawaban AI.
    final content = fixture('ikigai_content.json') as Map;
    ((content['candidates_with_content'] as List).first
            as Map)['dimension_options']['what_you_love'] =
        'Merancang sistem yang dipakai banyak orang.';
    final a = await _pump(tester, page: const IkigaiTestPage(token: 'tok'), {
      'GET /career-profile/session/tok': FakeReply(200, {
        ..._session('ikigai_ongoing').body! as Map,
        'ikigai_dimensions_completed': const [],
      }),
      'GET /career-profile/ikigai/content/tok': FakeReply(200, content),
      'GET /career-profile/ikigai/dimensions': _json('ikigai_dimensions.json'),
    });
    await tester.tap(find.byType(ElevatedButton).last);
    await tester.pumpAndSettle();
    final sent = await _report(tester, a);
    expect(sent['feature'], 'ikigai');
    expect(sent['content'],
        'Backend Systems Architect: Merancang sistem yang dipakai banyak orang.');
  });

  testWidgets('draf CV: hanya saran AI, tanpa kontak', (tester) async {
    final doc = _data('cv_document_created.json');
    final id = doc['id'];
    final a = await _pump(tester, location: '/cv/$id', {
      'GET /cv-documents/$id': _json('cv_document_created.json'),
      'GET /cv-photo': _json('cv_photo_none.json'),
    });
    final sent = await _report(tester, a);
    expect(sent['feature'], 'cv_draft');
    final contact = (doc['content'] as Map)['contact'] as Map;
    for (final key in ['email', 'phone']) {
      if ('${contact[key] ?? ''}'.isNotEmpty) {
        expect(sent['content'], isNot(contains('${contact[key]}')));
      }
    }
  });

  testWidgets('penilaian CV: setelah AI menilai saja', (tester) async {
    for (final (score, shown) in [
      ('cv_score_before.json', false),
      ('cv_score_reviewed.json', true),
    ]) {
      final a = await _pump(
          tester,
          page:
              QualityPage(key: ValueKey(score), subject: const CvSubject('x')),
          {'GET /cv-documents/x/score': _json(score)});
      expect(find.byKey(const Key('ai-report')),
          shown ? findsOneWidget : findsNothing);
      if (shown) expect((await _report(tester, a))['feature'], 'cv_review');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('penilaian kegiatan', (tester) async {
    final a = await _pump(
        tester,
        page: const QualityPage(subject: ActivitySubject('x')),
        {
          for (final path in [
            '/portfolio/activities/x/quality',
            '/portfolio-activities/x/quality'
          ])
            'GET $path': _json('activity_quality_reviewed.json')
        });
    expect((await _report(tester, a))['feature'], 'activity_review');
  });

  testWidgets('kecocokan lowongan: tanpa teks lowongannya', (tester) async {
    final fit = _data('cv_job_fit.json');
    final a = await _pump(tester, location: '/cv/x/lowongan/y', {
      'GET /cv-documents/x/job-checks/y': _json('cv_job_fit.json'),
    });
    final sent = await _report(tester, a);
    expect(sent['feature'], 'job_check');
    expect(sent['content'], isNot(contains(fit['ad_text'])));
  });

  testWidgets('versi CV per lowongan', (tester) async {
    final a = await _pump(tester, location: '/cv/x/perubahan', {
      'GET /cv-documents/x': _json('cv_tailor_version.json'),
    });
    expect((await _report(tester, a))['feature'], 'cv_tailor');
  });
}
