import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/panduan/guide_content.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/eksplorasi/data/exploration_repository.dart';
import 'package:rextra_app/features/eksplorasi/presentation/eksplorasi_widgets.dart';
import 'package:rextra_app/features/eksplorasi/presentation/kalender_page.dart';

import 'support/fake_adapter.dart';
import 'support/guide.dart';

/// Kalender (menu Beranda): tenggat tahap seleksi dari Pantau Kegiatan.
/// Fixture: Magang Data Analyst (aktif) punya Pendaftaran 5 Jan (lolos) dan
/// Tes 11 Jan (menunggu); kegiatan selesai dan berhenti tidak ditampilkan.
Future<FakeAdapter> _pump(WidgetTester tester, FakeReply list,
    {double width = 393, double textScale = 1}) async {
  tester.view.physicalSize = Size(width, 1600) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({'GET /exploration/activities': list});
  final router = GoRouter(initialLocation: '/kalender', routes: [
    GoRoute(path: '/kalender', builder: (_, __) => const KalenderPage()),
    GoRoute(
        path: '/home', builder: (_, __) => const Scaffold(body: Text('HOME'))),
    GoRoute(
        path: '/eksplorasi/tambah',
        builder: (_, __) => const Scaffold(body: Text('TAMBAH'))),
    GoRoute(
        path: '/eksplorasi/:id',
        builder: (_, s) =>
            Scaffold(body: Text('DETAIL ${s.pathParameters['id']}'))),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      explorationRepositoryProvider
          .overrideWithValue(ExplorationRepository(dio: fakeDio(adapter))),
      explorationTodayProvider.overrideWithValue(DateTime(2027, 1, 10)),
    ],
    child: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: MaterialApp.router(routerConfig: router),
    ),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

final _list = FakeReply(200, fixture('exploration_activities.json'));
const _empty = FakeReply(200, {'success': true, 'data': []});

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('bulan ini, hari bertenggat ditandai dan bisa dibaca',
      (tester) async {
    await _pump(tester, _list);
    expect(find.text('Januari 2027'), findsOneWidget);
    expect(find.bySemanticsLabel('11 Januari, 1 tenggat'), findsOneWidget);
    expect(find.bySemanticsLabel('5 Januari, 1 tenggat'), findsOneWidget);
    expect(find.bySemanticsLabel('12 Januari'), findsOneWidget,
        reason: 'kegiatan yang berhenti tidak ikut');
    // Hari ini (10 Jan) terpilih dan tidak punya tenggat.
    expect(find.text('Tidak ada tenggat di tanggal ini.'), findsOneWidget);
  });

  testWidgets('memilih tanggal menampilkan tahapnya, ketuk membuka kegiatan',
      (tester) async {
    await _pump(tester, _list);
    await _tap(tester, find.bySemanticsLabel('11 Januari, 1 tenggat'));
    expect(find.text('Tes'), findsOneWidget);
    expect(find.text('Magang Data Analyst'), findsOneWidget);
    expect(find.text('Besok'), findsOneWidget);
    await _tap(tester, find.text('Magang Data Analyst'));
    expect(find.textContaining('DETAIL '), findsOneWidget);
  });

  testWidgets('tahap yang sudah lewat tetap terlihat dengan hasilnya',
      (tester) async {
    await _pump(tester, _list);
    await _tap(tester, find.bySemanticsLabel('5 Januari, 1 tenggat'));
    expect(find.text('Pendaftaran'), findsOneWidget);
    expect(find.text('Lolos'), findsOneWidget);
  });

  testWidgets('tanggal bisa diaktifkan pembaca layar', (tester) async {
    await _pump(tester, _list);
    final node =
        tester.getSemantics(find.bySemanticsLabel('11 Januari, 1 tenggat'));
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
  });

  testWidgets('pindah bulan', (tester) async {
    await _pump(tester, _list);
    await _tap(tester, find.byTooltip('Bulan berikutnya'));
    expect(find.text('Februari 2027'), findsOneWidget);
    await _tap(tester, find.byTooltip('Bulan sebelumnya'));
    await _tap(tester, find.byTooltip('Bulan sebelumnya'));
    expect(find.text('Desember 2026'), findsOneWidget);
    expect(find.bySemanticsLabel('31 Desember'), findsOneWidget);
  });

  testWidgets('belum ada tenggat sama sekali: arahkan ke Pantau Kegiatan',
      (tester) async {
    await _pump(tester, _empty);
    expect(find.text('Belum ada tenggat'), findsOneWidget);
    await _tap(tester, find.text('Tambah Kegiatan'));
    expect(find.text('TAMBAH'), findsOneWidget);
  });

  testWidgets('gagal memuat: bisa coba lagi', (tester) async {
    final adapter = await _pump(tester, const FakeReply(500, {}));
    expect(find.text('Kalender belum bisa dimuat'), findsOneWidget);
    adapter.replies['GET /exploration/activities'] = _list;
    await _tap(tester, find.text('Coba lagi'));
    expect(find.text('Januari 2027'), findsOneWidget);
  });

  for (final (w, scale) in [(320.0, 1.0), (320.0, 1.3), (393.0, 1.0)]) {
    testWidgets('tanpa overflow di $w, teks ${scale}x', (tester) async {
      await _pump(tester, _list, width: w, textScale: scale);
      await _tap(tester, find.bySemanticsLabel('11 Januari, 1 tenggat'));
      expect(tester.takeException(), isNull);
    });
  }

  for (final size in const [Size(393, 852), Size(320, 640)]) {
    testWidgets('Panduan Rexi di layar ${size.width.toInt()}', (tester) async {
      signInForGuide();
      await _pump(tester, _list);
      expect(await walkGuide(tester, GuideId.kalender, size: size),
          ['kalender.bulan']);
    });
  }
}
