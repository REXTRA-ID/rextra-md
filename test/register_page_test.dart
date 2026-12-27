import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/auth/data/auth_service.dart';
import 'package:rextra_app/features/auth/presentation/register_page.dart';

import 'support/fake_adapter.dart';

Future<FakeAdapter> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({
    'POST /auth/register': const FakeReply(200, {
      'success': true,
      'message': 'success register account',
      'data': {'id': 'u1'},
    }),
  });
  final router = GoRouter(initialLocation: '/register', routes: [
    GoRoute(
        path: '/register',
        builder: (_, __) => RegisterPage(auth: AuthService(dio: fakeDio(adapter)))),
    GoRoute(
        path: '/verify',
        builder: (_, s) =>
            Scaffold(body: Text('VERIFY ${s.uri.queryParameters['email']}'))),
  ]);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.pumpAndSettle();
  return adapter;
}

Future<void> _type(WidgetTester tester, String label, String text) async {
  await tester.enterText(find.byKey(Key('register-$label')), text);
}

void main() {
  testWidgets('form mengikuti desain baru, tanpa tombol Google',
      (tester) async {
    await _pump(tester);
    for (final t in [
      'Daftar Akun',
      'Nama Lengkap',
      'Institusi Pendidikan',
      'Semester',
      'Alamat Email',
      'Nomor HP',
      'Kata Sandi',
      'Konfirmasi Kata Sandi',
    ]) {
      expect(find.text(t), findsWidgets, reason: t);
    }
    expect(find.text('Google'), findsNothing);
  });

  testWidgets('mengirim institusi dan semester ke backend', (tester) async {
    final adapter = await _pump(tester);
    await _type(tester, 'name', 'Budi Santoso');
    await _type(tester, 'institution', 'Universitas Gadjah Mada');
    await _type(tester, 'email', 'budi@example.com');
    await _type(tester, 'phone', '081234567890');
    await _type(tester, 'password', 'Rahasia123');
    await _type(tester, 'confirm', 'Rahasia123');

    await tester.tap(find.byKey(const Key('register-semester')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('3').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Daftar'));
    await tester.pumpAndSettle();

    final body = adapter.bodies.single as Map;
    expect(body['institution'], 'Universitas Gadjah Mada');
    expect(body['semester'], 3);
    expect(body['email'], 'budi@example.com');
    expect(find.text('VERIFY budi@example.com'), findsOneWidget);
  });

  testWidgets('semester wajib dipilih', (tester) async {
    final adapter = await _pump(tester);
    await _type(tester, 'name', 'Budi Santoso');
    await _type(tester, 'institution', 'UGM');
    await _type(tester, 'email', 'budi@example.com');
    await _type(tester, 'phone', '081234567890');
    await _type(tester, 'password', 'Rahasia123');
    await _type(tester, 'confirm', 'Rahasia123');
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Daftar'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih semester kamu'), findsOneWidget);
    expect(adapter.requests, isEmpty);
  });

  testWidgets('tautan syarat dan ketentuan membuka dokumennya, tanpa lorem',
      (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const Key('register-terms')));
    await tester.pumpAndSettle();
    expect(find.text('Syarat dan Ketentuan'), findsOneWidget);
    expect(find.textContaining('Lorem'), findsNothing);
    await tester.tap(find.byTooltip('Tutup'));
    await tester.pumpAndSettle();
    expect(find.text('Daftar Akun'), findsOneWidget);
  });
}
