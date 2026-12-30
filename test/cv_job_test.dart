import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/cv/data/cv_repository.dart';
import 'package:rextra_app/features/cv/domain/cv_education.dart';
import 'package:rextra_app/features/cv/domain/cv_models.dart';
import 'package:rextra_app/features/cv/presentation/cv_routes.dart';

import 'support/adult.dart';
import 'support/fake_adapter.dart';
import 'support/open_plans.dart';

Map _doc() => fixture('cv_job_document.json') as Map;
Map _fit([String name = 'cv_job_fit.json']) => fixture(name) as Map;
String get _id => (_doc()['data'] as Map)['id'] as String;
String get _checks => '/cv-documents/$_id/job-checks';
String _check([String name = 'cv_job_fit.json']) =>
    (_fit(name)['data'] as Map)['id'] as String;
String get _ad => (_fit()['data'] as Map)['ad_text'] as String;

Map<String, FakeReply> _replies() => {
      'GET $_checks': FakeReply(200, fixture('cv_job_checks_empty.json')),
      'POST $_checks': FakeReply(200, _fit()),
      'GET $_checks/${_check()}': FakeReply(200, _fit()),
      'GET $_checks/${_check('cv_job_multi.json')}':
          FakeReply(200, _fit('cv_job_multi.json')),
      'GET /cv-documents/$_id': FakeReply(200, _doc()),
      'PUT /cv-documents/$_id': FakeReply(200, _doc()),
      'GET /cv-photo': FakeReply(200, fixture('cv_photo_none.json')),
    };

Future<FakeAdapter> _pump(WidgetTester tester, String page,
    {Map<String, FakeReply> over = const {},
    double width = 393,
    double height = 4000}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({..._replies(), ...over});
  await tester.pumpWidget(ProviderScope(
    overrides: [
      openPlansOverride,
      adultOverride,
      cvRepositoryProvider
          .overrideWithValue(CvRepository(dio: fakeDio(adapter))),
    ],
    child: MaterialApp.router(
        routerConfig:
            GoRouter(initialLocation: '/cv/$_id$page', routes: cvRoutes)),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

List<Map> _bodies(FakeAdapter a, String method) => [
      for (var i = 0; i < a.requests.length; i++)
        if (a.requests[i].method == method) a.bodies[i] as Map
    ];

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> _paste(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const Key('job-text')), text);
  await _tap(tester, find.text('Cek kecocokan'));
}

void main() {
  testWidgets('dari editor: tempel, lihat hasil, kembali ke editor',
      (tester) async {
    final adapter = await _pump(tester, '');
    await _tap(tester, find.byKey(const Key('cv-job-entry')));
    expect(find.text('Gratis. Sisa 3 dari 3 lowongan untuk draf ini.'),
        findsOneWidget);
    await _paste(tester, _ad);
    final sent = _bodies(adapter, 'POST').single;
    expect(sent['text'], _ad);
    expect(sent['request_id'], hasLength(36));
    expect(find.text('4 dari 8 syarat terlihat di CV'), findsOneWidget);
    expect(
        find.text('Data Analyst Intern · PT Contoh Digital'), findsOneWidget);
    expect(find.text('Kamu punya, belum terlihat di CV (2)'), findsOneWidget);
    expect(find.text('Cek sendiri (2)'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    await _tap(tester, find.byKey(const Key('job-edit')));
    expect(find.text('Edit CV'), findsOneWidget);
  });

  testWidgets('teks pendek ditolak tanpa memanggil server', (tester) async {
    final adapter = await _pump(tester, '/lowongan');
    await _paste(tester, 'Lowongan admin');
    expect(find.textContaining('terlalu pendek'), findsOneWidget);
    expect(_bodies(adapter, 'POST'), isEmpty);
  });

  testWidgets('koneksi putus: teks tetap ada, request_id sama; teks lain baru',
      (tester) async {
    final adapter = await _pump(tester, '/lowongan',
        over: {'POST $_checks': const FakeReply.offline()});
    await _paste(tester, _ad);
    expect(find.textContaining('jatah hanya terpakai sekali'), findsOneWidget);
    expect(find.text(_ad), findsOneWidget);
    await _tap(tester, find.text('Cek kecocokan'));
    await _paste(tester, '$_ad Tambahan.');
    final ids = [for (final b in _bodies(adapter, 'POST')) b['request_id']];
    expect(ids, hasLength(3));
    expect(ids[1], ids[0]);
    expect(ids[2], isNot(ids[0]));
  });

  testWidgets('bukan lowongan: pesan server, teks tetap ada', (tester) async {
    await _pump(tester, '/lowongan', over: {
      'POST $_checks': FakeReply(422, fixture('cv_job_not_found.json'))
    });
    await _paste(tester, _ad);
    expect(
        find.textContaining('Syarat lowongan tidak ditemukan'), findsOneWidget);
    expect(find.text(_ad), findsOneWidget);
  });

  testWidgets('jatah habis: hasil lama tetap bisa dibuka', (tester) async {
    await _pump(tester, '/lowongan',
        over: {'GET $_checks': FakeReply(200, fixture('cv_job_checks.json'))});
    expect(find.byKey(const Key('job-text')), findsNothing);
    expect(find.textContaining('sudah habis'), findsOneWidget);
    await _tap(tester, find.byKey(Key('job-${_check()}')));
    expect(find.text('Kecocokan CV'), findsOneWidget);
  });

  testWidgets('saya menguasai ini: masuk ke skill CV lalu hasil diperbarui',
      (tester) async {
    final adapter = await _pump(tester, '/lowongan/${_check()}');
    await _tap(tester, find.byKey(const Key('job-add-dbt')));
    adapter.replies['GET $_checks/${_check()}'] =
        FakeReply(200, _fit('cv_job_fit_added.json'));
    await _tap(tester, find.text('Tambahkan'));
    final skills =
        ((_bodies(adapter, 'PUT').single['content'] as Map)['skills'] as Map);
    expect(skills['tools'], contains('dbt'));
    expect(find.text('5 dari 8 syarat terlihat di CV'), findsOneWidget);
  });

  testWidgets('batal menambah skill tidak mengubah CV', (tester) async {
    final adapter = await _pump(tester, '/lowongan/${_check()}');
    await _tap(tester, find.byKey(const Key('job-add-dbt')));
    await _tap(tester, find.text('Batal'));
    expect(_bodies(adapter, 'PUT'), isEmpty);
  });

  testWidgets('gagal menyimpan skill: pesan tampil, hasil tetap',
      (tester) async {
    await _pump(tester, '/lowongan/${_check()}', over: {
      'PUT /cv-documents/$_id': const FakeReply(500, {'success': false})
    });
    await _tap(tester, find.byKey(const Key('job-add-dbt')));
    await _tap(tester, find.text('Tambahkan'));
    expect(find.text('CV belum bisa disimpan.'), findsOneWidget);
    expect(find.text('4 dari 8 syarat terlihat di CV'), findsOneWidget);
  });

  testWidgets('beberapa posisi: pilih dulu; iklan berbayar diperingatkan',
      (tester) async {
    final adapter =
        await _pump(tester, '/lowongan/${_check('cv_job_multi.json')}');
    expect(find.text('Posisi mana yang kamu lamar?'), findsOneWidget);
    expect(find.byKey(const Key('job-payment')), findsOneWidget);
    expect(find.textContaining('syarat terlihat'), findsNothing);
    await _tap(tester, find.byKey(const Key('job-position-1')));
    expect(adapter.requests.last.queryParameters['position'], 1);
    expect(find.textContaining('syarat terlihat'), findsOneWidget);
    expect(find.textContaining('berbahasa Inggris'), findsOneWidget);
    await _tap(tester, find.byKey(const Key('job-change-position')));
    expect(find.text('Posisi mana yang kamu lamar?'), findsOneWidget);
  });

  testWidgets('lebar 320 dan teks 1,6x tanpa overflow', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final page in [
      '',
      '/lowongan',
      '/lowongan/${_check()}',
      '/lowongan/${_check('cv_job_multi.json')}'
    ]) {
      await _pump(tester, page, width: 320, height: 9000, over: {
        'GET $_checks': FakeReply(200, {
          'data': {
            ...(fixture('cv_job_checks.json') as Map)['data'] as Map,
            'checks_left': 1
          }
        })
      });
      expect(tester.takeException(), isNull, reason: page);
      await tester.pumpWidget(const SizedBox());
    }
  });

  test('menambah skill: kelompok, kembar, dan batas', () {
    const s = CvSkills(hard: ['SQL']);
    expect(addCvSkill(s, 'Kotlin').skills!.hard, ['SQL', 'Kotlin']);
    expect(addCvSkill(s, 'Kotlin', tool: true).skills!.tools, ['Kotlin']);
    expect(addCvSkill(s, 'Figma').skills!.tools, ['Figma']);
    expect(addCvSkill(s, ' sql ').problem, 'sql sudah ada di daftar skill.');
    final full = CvSkills(hard: [for (var i = 0; i < 20; i++) 'S$i']);
    expect(addCvSkill(full, 'Kotlin').skills, isNull);
  });
}
