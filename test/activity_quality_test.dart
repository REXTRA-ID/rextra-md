import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/cv/data/cv_repository.dart';
import 'package:rextra_app/features/persona/domain/persona_models.dart';
import 'package:rextra_app/features/portfolio/data/portfolio_repository.dart';
import 'package:rextra_app/features/portfolio/presentation/portfolio_routes.dart';

import 'support/adult.dart';
import 'support/fake_adapter.dart';
import 'support/open_plans.dart';
import 'support/fixed_persona.dart';

Map _activity() => fixture('activity_reviewed.json') as Map;
String get _id => (_activity()['data'] as Map)['id'] as String;
String get _path => '/portfolio/activities/$_id';
String get _before => (_activity()['data'] as Map)['activities'] as String;
const _after =
    'Membangun dashboard penjualan menggunakan Looker Studio dan melakukan pembersihan data sebanyak 12.000 baris menggunakan Python.';

Map<String, FakeReply> _replies(String quality) => {
      'GET $_path': FakeReply(200, _activity()),
      'PUT $_path': FakeReply(200, _activity()),
      'GET $_path/quality': FakeReply(200, fixture(quality)),
      'GET /portfolio/categories':
          FakeReply(200, fixture('portfolio_categories.json')),
    };

Future<FakeAdapter> _pump(WidgetTester tester, Map<String, FakeReply> replies,
    {bool page = true, double width = 393, double height = 2400}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({...replies});
  final dio = fakeDio(adapter);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      openPlansOverride,
      adultOverride,
      cvRepositoryProvider.overrideWithValue(CvRepository(dio: dio)),
      portfolioRepositoryProvider
          .overrideWithValue(PortfolioRepository(dio: dio)),
      ...missionOverrides(adapter, state: personaState(PersonaType.pathfinder)),
    ],
    child: MaterialApp.router(
        routerConfig: GoRouter(
            initialLocation:
                '/portofolio/kegiatan/$_id${page ? '/kualitas' : ''}',
            routes: portfolioRoutes)),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

List<Map> _puts(FakeAdapter a) => [
      for (var i = 0; i < a.requests.length; i++)
        if (a.requests[i].method == 'PUT') a.bodies[i] as Map
    ];

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('detail: ringkasan kualitas, tanpa "Segera hadir"',
      (tester) async {
    await _pump(tester, _replies('activity_quality_applied.json'), page: false);
    expect(find.textContaining('Segera hadir'), findsNothing);
    expect(find.text('1 dari 3 kriteria sudah baik'), findsOneWidget);
    await _tap(tester, find.text('Cek kualitas'));
    expect(find.text('Kualitas Kegiatan'), findsOneWidget);
  });

  testWidgets('detail: kualitas gagal dimuat, kegiatan tetap tampil',
      (tester) async {
    await _pump(
        tester,
        {
          ..._replies('activity_quality_applied.json'),
          'GET $_path/quality': const FakeReply(500, {'success': false}),
        },
        page: false);
    expect(find.text('Magang Analis Data'), findsOneWidget);
    expect(find.text('Belum bisa dimuat.'), findsOneWidget);
    expect(find.text('Cek kualitas'), findsOneWidget);
  });

  testWidgets('nilai dengan AI: gratis, sisa jatah berkurang', (tester) async {
    await _pump(tester, {
      ..._replies('activity_quality_before.json'),
      'POST $_path/quality':
          FakeReply(200, fixture('activity_quality_reviewed.json')),
    });
    expect(find.textContaining('Gratis, sisa 2 dari 2'), findsOneWidget);
    expect(find.textContaining('5 token'), findsNothing);
    await _tap(tester, find.text('Nilai dengan AI'));
    expect(find.textContaining('sisa 1 dari 2'), findsOneWidget);
    expect(find.text(_after), findsOneWidget);
  });

  testWidgets('jatah habis: teks kegiatan, bukan CV', (tester) async {
    final used = fixture('activity_quality_reviewed.json') as Map;
    (used['data'] as Map)['reviews_left'] = 0;
    await _pump(tester, {
      ..._replies('activity_quality_reviewed.json'),
      'GET $_path/quality': FakeReply(200, used),
    });
    expect(find.textContaining('kegiatan ini sudah dipakai 2 kali'),
        findsOneWidget);
    expect(find.textContaining('dengan AI'), findsNothing);
  });

  testWidgets('terapkan hanya mengubah satu isian, lalu urungkan',
      (tester) async {
    final adapter =
        await _pump(tester, _replies('activity_quality_reviewed.json'));
    adapter.replies['GET $_path/quality'] =
        FakeReply(200, fixture('activity_quality_applied.json'));
    await _tap(tester, find.text('Terapkan'));
    final original = _activity()['data'] as Map;
    final sent = _puts(adapter).single;
    expect(sent['activities'], _after);
    for (final k in ['name', 'role', 'outcomes', 'location', 'end_date']) {
      expect(sent[k], original[k], reason: k);
    }
    adapter.replies['GET $_path'] = FakeReply(200, {
      'success': true,
      'data': {...original, 'activities': _after}
    });
    await _tap(tester, find.text('Urungkan'));
    expect(_puts(adapter).last['activities'], _before);
  });

  testWidgets('simpan saran gagal: pesan tampil, bisa dicoba lagi',
      (tester) async {
    await _pump(tester, {
      ..._replies('activity_quality_reviewed.json'),
      'PUT $_path': const FakeReply(500, {'success': false}),
    });
    await _tap(tester, find.text('Terapkan'));
    expect(find.text('Gagal menyimpan kegiatan'), findsOneWidget);
    expect(find.text('Terapkan'), findsOneWidget);
  });

  testWidgets('edit kegiatan, simpan, lalu laporan dimuat ulang',
      (tester) async {
    final adapter =
        await _pump(tester, _replies('activity_quality_reviewed.json'));
    await _tap(tester, find.byKey(const Key('cv-edit-proof')));
    expect(find.text('Kualitas Kegiatan'), findsNothing);
    adapter.replies['GET $_path/quality'] =
        FakeReply(200, fixture('activity_quality_applied.json'));
    await _tap(tester, find.text('Simpan'));
    expect(find.text('Kualitas Kegiatan'), findsOneWidget);
    expect(find.text('1 dari 3 kriteria sudah baik'), findsOneWidget);
  });

  testWidgets('lebar 320 dan teks 1,6x tanpa overflow', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final page in [true, false]) {
      await _pump(tester, _replies('activity_quality_reviewed.json'),
          page: page, width: 320, height: 5000);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
