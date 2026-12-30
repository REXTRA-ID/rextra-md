import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/core/brand/brand_widgets.dart';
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
    expect(find.text('Buat rencana karier yang mudah dan praktis'),
        findsOneWidget);
    expect(find.text('Masuk'), findsNothing);
    await _swipe(tester);
    expect(find.text('Catat kegiatan yang mendukung capaian karier'),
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

  testWidgets('tiap halaman memakai pose Rexi yang sesuai isinya',
      (tester) async {
    await _pump(tester);
    RexiPose pose() => tester.widget<Rexi>(find.byType(Rexi)).pose;
    expect(pose(), RexiPose.peta);
    await _swipe(tester);
    expect(pose(), RexiPose.dokumen);
    await _swipe(tester);
    expect(pose(), RexiPose.laptop);
  });

  testWidgets('muat di layar kecil dengan huruf besar', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(tester);
    await _swipe(tester);
    await _swipe(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Masuk').hitTestable(), findsOneWidget);
    expect(find.text('Daftar').hitTestable(), findsOneWidget);
  });
}
