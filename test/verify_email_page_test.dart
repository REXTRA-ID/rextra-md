import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/auth/data/auth_service.dart';
import 'package:rextra_app/features/auth/presentation/verify_email_page.dart';

import 'support/fake_adapter.dart';

Future<FakeAdapter> _pump(WidgetTester tester, FakeReply resend,
    {String mode = 'sent'}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({'POST /auth/send-email': resend});
  final router = GoRouter(
      initialLocation: '/verify?mode=$mode&email=rextra%40gmail.com',
      routes: [
        GoRoute(
          path: '/verify',
          builder: (_, s) => VerifyEmailPage(
            mode: s.uri.queryParameters['mode'] ?? 'sent',
            email: s.uri.queryParameters['email'] ?? '',
            auth: AuthService(dio: fakeDio(adapter)),
          ),
        ),
        GoRoute(
            path: '/register',
            builder: (_, __) => const Scaffold(body: Text('REGISTER'))),
        GoRoute(
            path: '/login',
            builder: (_, __) => const Scaffold(body: Text('LOGIN'))),
      ]);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.pumpAndSettle();
  return adapter;
}

void main() {
  testWidgets('email terkirim: judul desain, alamat email, Ganti Email',
      (tester) async {
    await _pump(tester, const FakeReply(200, {'success': true}));
    expect(find.text('Verifikasi Email Berhasil Terkirim!'), findsOneWidget);
    expect(find.textContaining('rextra@gmail.com', findRichText: true),
        findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Ganti Email'));
    await tester.pumpAndSettle();
    expect(find.text('REGISTER'), findsOneWidget);
  });

  testWidgets('kirim ulang berhasil mengirim ke alamat yang sama',
      (tester) async {
    final adapter =
        await _pump(tester, const FakeReply(200, {'success': true}));
    await tester.tap(find.byKey(const Key('verify-resend')));
    await tester.pumpAndSettle();
    expect((adapter.bodies.single as Map)['email'], 'rextra@gmail.com');
    expect(find.text('Verifikasi Email Dikirim Ulang'), findsOneWidget);
  });

  testWidgets('kirim ulang ditolak: layar Gagal Terkirim tanpa janji waktu',
      (tester) async {
    await _pump(tester,
        const FakeReply(429, {'success': false, 'message': 'too many'}));
    await tester.tap(find.byKey(const Key('verify-resend')));
    await tester.pumpAndSettle();
    expect(find.text('Verifikasi Email Gagal Terkirim'), findsOneWidget);
    expect(find.textContaining('1 jam', findRichText: true), findsNothing);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Kembali'));
    await tester.pumpAndSettle();
    expect(find.text('Verifikasi Email Berhasil Terkirim!'), findsOneWidget);
  });
}
