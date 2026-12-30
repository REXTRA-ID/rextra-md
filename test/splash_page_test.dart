import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/auth/presentation/splash_page.dart';

Future<void> _pump(WidgetTester tester,
    {bool reduceMotion = false, bool ready = true}) async {
  imageCache.clear();
  imageCache.clearLiveImages();
  if (ready) {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      for (final a in splashImages) {
        await precacheImage(
            AssetImage(a), tester.element(find.byType(SizedBox)));
      }
    });
  }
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
  await tester.pump(); // tick pertama animasi
}

void main() {
  testWidgets('splash menampilkan garis melingkar bergerak lalu ke onboarding',
      (tester) async {
    await _pump(tester);
    expect(find.byKey(const Key('splash-loops')), findsOneWidget);
    expect(find.byKey(const Key('splash-logo-draw')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2000));
    expect(find.text('ONBOARDING'), findsNothing);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    expect(find.text('ONBOARDING'), findsOneWidget);
  });

  testWidgets('logogram terisi dulu, baru tulisan terbuka di kanannya',
      (tester) async {
    await _pump(tester);
    final logo = find.byKey(const Key('splash-logo-draw'));
    final word = find.byKey(const Key('splash-word'));
    final middle = tester.getSize(find.byType(SplashPage)).width / 2;

    // Selama logogram terisi: di tengah, tanpa tulisan.
    await tester.pump(const Duration(milliseconds: 900));
    expect(tester.getSize(word).width, 0);
    expect(tester.getCenter(logo).dx, closeTo(middle, 1));

    await tester.pump(const Duration(milliseconds: 500));
    final part = tester.getSize(word).width;
    expect(part, greaterThan(0));

    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.getSize(word).width, greaterThan(part));
    expect(tester.getCenter(logo).dx, lessThan(middle));
    expect(
        tester.getTopLeft(word).dx, greaterThan(tester.getTopRight(logo).dx));
    // Berhenti utuh, tidak mengulang.
    final full = tester.getSize(word).width;
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.getSize(word).width, full);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  });

  testWidgets('animasi menunggu gambar logo, tetapi tidak menahan selamanya',
      (tester) async {
    await _pump(tester, ready: false);
    await tester.pump(const Duration(milliseconds: 900));
    // Gambar belum siap: belum maju.
    expect(tester.getSize(find.byKey(const Key('splash-word'))).width, 0);
    await tester.pump(splashDuration);
    expect(find.text('ONBOARDING'), findsNothing);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(find.text('ONBOARDING'), findsOneWidget);
  });

  testWidgets('kurangi gerakan: tanpa garis bergerak, tetap lanjut',
      (tester) async {
    await _pump(tester, reduceMotion: true);
    expect(find.byKey(const Key('splash-loops')), findsNothing);
    expect(tester.getSize(find.byKey(const Key('splash-word'))).width,
        greaterThan(0));
    await tester.pump(splashDuration);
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
