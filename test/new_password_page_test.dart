import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/core/router.dart' as app;
import 'package:rextra_app/features/auth/data/auth_service.dart';
import 'package:rextra_app/features/auth/presentation/forgot_password_pages.dart';
import 'package:rextra_app/features/auth/presentation/verification_result_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_adapter.dart';

/// Token palsu yang isinya menyebut [email].
String _tokenOf(String email) {
  final claims = base64Url
      .encode(utf8.encode(jsonEncode({'email': email})))
      .replaceAll('=', '');
  return 'a.$claims.b';
}

/// Tanpa Firebase dan Google, yang tidak ada di tes.
class _Auth extends AuthService {
  _Auth(FakeAdapter adapter) : super(dio: fakeDio(adapter));
  static var ended = 0;
  static var fails = false;

  @override
  Future<void> endLocalSession() async {
    ended++;
    if (fails) throw StateError('penyimpanan rusak');
  }
}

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
        builder: (_, __) =>
            NewPasswordPage(token: token, auth: _Auth(adapter))),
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
  await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)));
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
  setUp(() {
    _Auth.ended = 0;
    _Auth.fails = false;
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  for (final (name, stored, reply, ended) in [
    ('akun yang sama: sesi di HP ini ikut berakhir', 'Rara@contoh.id', 200, 1),
    ('akun lain yang sedang masuk dibiarkan', 'budi@contoh.id', 200, 0),
    ('gagal mengganti: sesi dibiarkan', 'rara@contoh.id', 500, 0),
  ]) {
    testWidgets(name, (tester) async {
      FlutterSecureStorage.setMockInitialValues(
          {'auth_token': _tokenOf(stored)});
      await _pump(tester,
          token: _tokenOf('rara@contoh.id'),
          reply: FakeReply(reply, {'success': reply == 200}));
      await _submit(tester);
      expect(_Auth.ended, ended);
      expect(find.text('Kata Sandi Berhasil Diperbarui'),
          reply == 200 ? findsOneWidget : findsNothing);
    });
  }

  testWidgets('gagal membersihkan HP: kata sandi tetap dilaporkan berhasil',
      (tester) async {
    _Auth.fails = true;
    FlutterSecureStorage.setMockInitialValues(
        {'auth_token': _tokenOf('rara@contoh.id')});
    await _pump(tester, token: _tokenOf('rara@contoh.id'));
    await _submit(tester);
    expect(_Auth.ended, 1);
    expect(find.text('Kata Sandi Berhasil Diperbarui'), findsOneWidget);
    expect(find.textContaining('semua perangkat'), findsOneWidget);
  });

  testWidgets('tautan sudah dipakai: halaman kedaluwarsa dengan email pemilik',
      (tester) async {
    await _pump(tester, token: _tokenOf('rara+uji@contoh.id'), reply: _expired);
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

  testWidgets('tautan lain saat halamannya masih terbuka: mulai dari awal',
      (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
        ProviderScope(child: MaterialApp.router(routerConfig: app.router)));
    Future<void> open(String link) async {
      app.router.go(link);
      await tester.pumpAndSettle();
    }

    await open('/forgot/new?token=lama');
    await tester.enterText(find.byType(TextFormField).at(0), 'RahasiaBaru1');
    await open('/forgot/new?token=baru');
    expect(find.text('RahasiaBaru1'), findsNothing);
    await open('/forgot/new');
    expect(find.byType(ForgotPasswordRequestPage), findsOneWidget);

    await open('/verifikasi-akun');
    final before = tester.state(find.byType(VerificationResultPage));
    app.router.go('/verifikasi-akun?token=baru');
    await tester.pump();
    await tester.pump();
    expect(tester.state(find.byType(VerificationResultPage)), isNot(before));
    await open('/login');
  });
}
