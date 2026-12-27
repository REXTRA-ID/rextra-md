import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/auth/presentation/splash_page.dart';

Future<void> _pump(WidgetTester tester, {bool reduceMotion = false}) async {
  final router = GoRouter(initialLocation: '/', routes: [
    GoRoute(path: '/', builder: (_, __) => const SplashPage()),
    GoRoute(
        path: '/onboarding',
        builder: (_, __) => const Scaffold(body: Text('ONBOARDING'))),
  ]);
  await tester.pumpWidget(MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: MaterialApp.router(routerConfig: router),
  ));
}

void main() {
  testWidgets('splash menampilkan garis melingkar bergerak lalu ke onboarding',
      (tester) async {
    await _pump(tester);
    expect(find.byKey(const Key('splash-loops')), findsOneWidget);
    expect(find.byKey(const Key('splash-logo-draw')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.text('ONBOARDING'), findsNothing);
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pumpAndSettle();
    expect(find.text('ONBOARDING'), findsOneWidget);
  });

  testWidgets('kurangi gerakan: tanpa garis bergerak, tetap lanjut',
      (tester) async {
    await _pump(tester, reduceMotion: true);
    expect(find.byKey(const Key('splash-loops')), findsNothing);
    await tester.pump(const Duration(milliseconds: 2200));
    await tester.pumpAndSettle();
    expect(find.text('ONBOARDING'), findsOneWidget);
  });

  test('garis latar adalah segmen yang menempuh lintasan melingkar ke atas',
      () {
    const size = Size(393, 852);
    final start = SplashLoopsPainter.segment(size, 0.12, 26, 0.05);
    final later = SplashLoopsPainter.segment(size, 0.12, 26, 0.6);
    // Segmen bergerak naik di sepanjang lintasan.
    expect(later.getBounds().center.dy, lessThan(start.getBounds().center.dy));
    // Bentuknya lingkaran-lingkaran: lebar segmen hampir 2x jari-jari.
    expect(later.getBounds().width, greaterThan(40));
  });

  test('garis logogram tergambar bertahap sesuai progres', () {
    final half = LogoStroke.partial(0.5);
    final full = LogoStroke.partial(1);
    double len(Path p) => p.computeMetrics().fold(0.0, (a, m) => a + m.length);
    expect(len(half), closeTo(len(full) / 2, len(full) * 0.02));
    expect(len(LogoStroke.partial(0)), 0);
  });
}
