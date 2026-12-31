import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/auth/data/auth_service.dart';
import 'package:rextra_app/features/auth/presentation/forgot_password_pages.dart';

import 'support/fake_adapter.dart';

Future<FakeAdapter> _pump(WidgetTester tester,
    {String token = 'tok',
    FakeReply reply = const FakeReply(200, {'success': true})}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({
    'POST /auth/change': reply,
  });
  final router = GoRouter(initialLocation: '/forgot/new', routes: [
    GoRoute(
        path: '/forgot/new',
        builder: (_, __) => NewPasswordPage(
            token: token, auth: AuthService(dio: fakeDio(adapter)))),
    GoRoute(
        path: '/forgot',
        builder: (_, __) => const Scaffold(body: Text('MINTA'))),
    GoRoute(
        path: '/forgot/expired',
        builder: (_, s) => ForgotPasswordExpiredPage(
            email: s.uri.queryParameters['email'] ?? '')),
    GoRoute(
        path: '/forgot/success',
        builder: (_, __) => const PasswordResetSuccessPage()),
    GoRoute(
        path: '/login',
        builder: (_, __) => const Scaffold(body: Text('LOGIN'))),
  ]);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.pumpAndSettle();
  return adapter;
}

Future<void> _submit(WidgetTester tester) async {
  await tester.enterText(find.byType(TextFormField).at(0), 'RahasiaBaru1');
  await tester.enterText(find.byType(TextFormField).at(1), 'RahasiaBaru1');
  await tester.tap(find.widgetWithText(ElevatedButton, 'Reset Password'));
  await tester.pumpAndSettle();
}

const _expired = FakeReply(401, {
  'success': false,
  'message': 'failed change password',
  'error': 'Invalid or expired token',
});

void main() {
  testWidgets('tautan sudah dipakai: halaman kedaluwarsa dengan email pemilik',
      (tester) async {
    final claims = base64Url
        .encode(utf8.encode(jsonEncode({'email': 'rara+uji@contoh.id'})))
        .replaceAll('=', '');
    await _pump(tester, token: 'a.$claims.b', reply: _expired);
    await _submit(tester);
    expect(find.text('Reset Kata Sandi Gagal'), findsOneWidget);
    expect(find.text('Kirim Ulang'), findsOneWidget);
    expect(
        tester
            .widget<ForgotPasswordExpiredPage>(
                find.byType(ForgotPasswordExpiredPage))
            .email,
        'rara+uji@contoh.id');
  });

  testWidgets('token rusak: minta tautan dari awal', (tester) async {
    await _pump(tester, token: 'rusak', reply: _expired);
    await _submit(tester);
    expect(find.text('MINTA'), findsOneWidget);
  });

  testWidgets('tanpa token: langsung minta tautan baru', (tester) async {
    await _pump(tester, token: '');
    expect(find.text('MINTA'), findsOneWidget);
  });

  testWidgets('tidak ada internet: isian tetap ada, tautan tidak disalahkan',
      (tester) async {
    await _pump(tester, reply: const FakeReply.offline());
    await _submit(tester);
    expect(find.text('Buat Kata Sandi Baru'), findsOneWidget);
    expect(
        find.textContaining('Tidak bisa terhubung ke server'), findsOneWidget);
    expect(find.text('RahasiaBaru1'), findsNWidgets(2));
  });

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
