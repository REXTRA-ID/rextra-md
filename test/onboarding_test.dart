import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/auth/presentation/onboarding_pager.dart';

Future<void> _pump(WidgetTester tester) async {
  final router = GoRouter(initialLocation: '/onboarding', routes: [
    GoRoute(path: '/onboarding', builder: (_, __) => const OnboardingPager()),
    GoRoute(
        path: '/login',
        builder: (_, __) => const Scaffold(body: Text('LOGIN'))),
    GoRoute(
        path: '/register',
        builder: (_, __) => const Scaffold(body: Text('REGISTER'))),
  ]);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.pump();
}

Future<void> _swipe(WidgetTester tester) async {
  await tester.drag(find.byType(PageView), const Offset(-500, 0));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('tombol hanya di halaman terakhir, Masuk ke login',
      (tester) async {
    await _pump(tester);
    expect(
        find.text('Buat rencana karir yang mudah dan praktis'), findsOneWidget);
    expect(find.text('Masuk'), findsNothing);
    await _swipe(tester);
    expect(find.text('Catat kegiatan yang mendukung capaian karir'),
        findsOneWidget);
    expect(find.text('Masuk'), findsNothing);
    await _swipe(tester);
    expect(find.text('Tingkatkan Peluang Lolos Seleksi Rekrutmen Kerja'),
        findsOneWidget);
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('LOGIN'), findsOneWidget);
  });

  testWidgets('Daftar ke register; slide otomatis berhenti di halaman terakhir',
      (tester) async {
    await _pump(tester);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Daftar'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Daftar'), findsOneWidget,
        reason: 'tidak kembali ke halaman 1');
    await tester.tap(find.text('Daftar'));
    await tester.pumpAndSettle();
    expect(find.text('REGISTER'), findsOneWidget);
  });
}
