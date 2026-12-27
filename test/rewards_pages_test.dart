import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/rewards/presentation/rewards_routes.dart';

Future<void> _pump(WidgetTester tester, String location) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(initialLocation: location, routes: [
    ...rewardsRoutes,
    GoRoute(
        path: '/home', builder: (_, __) => const Scaffold(body: Text('HOME'))),
  ]);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Hadiah Saya: kosong + segera hadir, tanpa hadiah palsu',
      (tester) async {
    await _pump(tester, '/hadiah');
    expect(find.text('Hadiah Saya'), findsOneWidget);
    expect(find.textContaining('segera hadir'), findsWidgets);
    expect(find.text('Tukar'), findsNothing);
    await tester.tap(find.text('Lihat Papan Peringkat'));
    await tester.pumpAndSettle();
    expect(find.text('Papan Peringkat'), findsOneWidget);
  });

  testWidgets('Papan Peringkat: tab Mingguan/Bulanan, tanpa nama atau poin',
      (tester) async {
    await _pump(tester, '/hadiah/peringkat');
    expect(find.text('Mingguan'), findsOneWidget);
    expect(find.text('Bulanan'), findsOneWidget);
    expect(find.textContaining('point'), findsNothing);
    expect(find.textContaining('Peringkat mingguan'), findsOneWidget);
    await tester.tap(find.text('Bulanan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Peringkat bulanan'), findsOneWidget);
    await tester.tap(find.text('Cek Misi Harian'));
    await tester.pumpAndSettle();
    expect(
        find.text('Misi harian segera hadir. Nantikan, ya!'), findsOneWidget);
  });
}
