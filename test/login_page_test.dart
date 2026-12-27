import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/auth/data/auth_service.dart';
import 'package:rextra_app/features/auth/presentation/login_page.dart';

import 'support/fake_adapter.dart';

Future<FakeAdapter> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({});
  final router = GoRouter(initialLocation: '/login', routes: [
    GoRoute(
        path: '/login',
        builder: (_, __) => LoginPage(auth: AuthService(dio: fakeDio(adapter)))),
    GoRoute(
        path: '/forgot', builder: (_, __) => const Scaffold(body: Text('FORGOT'))),
    GoRoute(
        path: '/register',
        builder: (_, __) => const Scaffold(body: Text('REGISTER'))),
  ]);
  await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)));
  await tester.pumpAndSettle();
  return adapter;
}

void main() {
  testWidgets('kolom kosong tidak dikirim', (tester) async {
    final adapter = await _pump(tester);
    expect(find.text('Masuk Akun'), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Email wajib diisi'), findsOneWidget);
    expect(find.text('Kata sandi wajib diisi'), findsOneWidget);
    expect(adapter.requests, isEmpty);
  });

  testWidgets('tautan Lupa Kata Sandi dan Daftar', (tester) async {
    await _pump(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Lupa Kata Sandi?'));
    await tester.pumpAndSettle();
    expect(find.text('FORGOT'), findsOneWidget);
  });

  testWidgets('tautan Daftar Disini membuka pendaftaran', (tester) async {
    await _pump(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Daftar Disini'));
    await tester.pumpAndSettle();
    expect(find.text('REGISTER'), findsOneWidget);
  });
}
