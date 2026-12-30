import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/kenalidiri/presentation/kenali_widgets.dart';
import 'package:rextra_app/features/kenalidiri/presentation/kenalidiri_pages.dart';

Future<void> _pump(WidgetTester tester, String location) async {
  tester.view.physicalSize = const Size(393, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(initialLocation: '/kenali/info', routes: [
    GoRoute(
      path: '/kenali/info',
      builder: (_, __) => const Scaffold(body: Text('INFO')),
      routes: [
        GoRoute(path: 'riasec', builder: (_, __) => const RiasecIntroPage()),
        GoRoute(path: 'ikigai', builder: (_, __) => const IkigaiIntroPage()),
      ],
    ),
  ]);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  router.push(location);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('intro RIASEC: ringkasan, langkah pilihan ganda, kembali',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, '/kenali/info/riasec');
    expect(find.text('Tes RIASEC'), findsOneWidget);
    expect(find.text('Subtest 1'), findsOneWidget);
    expect(find.bySemanticsLabel('Soal: 72'), findsOneWidget);
    expect(find.bySemanticsLabel('Tahap: 6'), findsOneWidget);
    expect(find.bySemanticsLabel('Biaya: Gratis'), findsOneWidget);
    expect(find.textContaining('Pilih opsi'), findsOneWidget);
    // Enam ubin huruf RIASEC.
    expect(find.byType(RiasecTile), findsNWidgets(6));

    await tester.tap(find.text('Kembali ke Kenali Diri'));
    await tester.pumpAndSettle();
    expect(find.text('INFO'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('intro Ikigai: 4 dimensi, langkah isian, bukan pilihan ganda',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, '/kenali/info/ikigai');
    expect(find.text('Ikigai'), findsOneWidget);
    expect(find.text('Subtest 2'), findsOneWidget);
    expect(find.bySemanticsLabel('Dimensi: 4'), findsOneWidget);
    expect(find.bySemanticsLabel('Biaya: 3 token'), findsOneWidget);
    expect(find.textContaining('Pilih opsi'), findsNothing);
    expect(find.textContaining('jelaskan alasannya'), findsOneWidget);
    expect(find.byType(RiasecTile), findsNothing);
    semantics.dispose();
  });
}
