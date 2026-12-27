import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/auth/data/auth_service.dart';
import 'package:rextra_app/features/auth/presentation/forgot_password_pages.dart';

import 'support/fake_adapter.dart';

Future<FakeAdapter> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({
    'POST /auth/change': const FakeReply(200, {'success': true}),
  });
  final router = GoRouter(initialLocation: '/forgot/new', routes: [
    GoRoute(
        path: '/forgot/new',
        builder: (_, __) => NewPasswordPage(
            token: 'tok', auth: AuthService(dio: fakeDio(adapter)))),
    GoRoute(
        path: '/forgot/success',
        builder: (_, __) => const PasswordResetSuccessPage()),
    GoRoute(
        path: '/login', builder: (_, __) => const Scaffold(body: Text('LOGIN'))),
  ]);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.pumpAndSettle();
  return adapter;
}

void main() {
  testWidgets('kata sandi baru lalu layar berhasil, Kembali ke login',
      (tester) async {
    final adapter = await _pump(tester);
    expect(find.text('Buat Kata Sandi Baru'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), 'RahasiaBaru1');
    await tester.enterText(find.byType(TextFormField).at(1), 'RahasiaBaru1');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Reset Password'));
    await tester.pumpAndSettle();

    expect(adapter.requests.single.path, '/auth/change');
    expect(find.text('Kata Sandi Berhasil Diperbarui'), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Kembali'));
    await tester.pumpAndSettle();
    expect(find.text('LOGIN'), findsOneWidget);
  });

  testWidgets('konfirmasi berbeda tidak dikirim', (tester) async {
    final adapter = await _pump(tester);
    await tester.enterText(find.byType(TextFormField).at(0), 'RahasiaBaru1');
    await tester.enterText(find.byType(TextFormField).at(1), 'Lain12345');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Reset Password'));
    await tester.pumpAndSettle();
    expect(find.text('Konfirmasi kata sandi tidak sama'), findsOneWidget);
    expect(adapter.requests, isEmpty);
  });
}
