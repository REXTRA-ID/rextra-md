import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/auth/data/auth_service.dart';
import 'package:rextra_app/features/auth/presentation/verification_result_page.dart';

import 'support/fake_adapter.dart';

/// Tombol "Buka aplikasi REXTRA" di halaman verifikasi milik backend.
String _tokenFor(Map<String, Object> claims) {
  String part(Object o) =>
      base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  return '${part({'alg': 'HS256'})}.${part(claims)}.x';
}

Future<GoRouter> _open(WidgetTester tester, FakeReply reply,
    {required String token}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(initialLocation: '/awal', routes: [
    GoRoute(path: '/awal', builder: (_, __) => const Text('AWAL')),
    GoRoute(
      path: '/verifikasi-akun',
      builder: (_, s) => VerificationResultPage(
        token: s.uri.queryParameters['token'] ?? '',
        auth:
            AuthService(dio: fakeDio(FakeAdapter({'GET /auth/verify': reply}))),
      ),
    ),
    GoRoute(
        path: '/verify',
        builder: (_, s) => Scaffold(body: Text('KIRIM ${s.uri.query}'))),
    GoRoute(
        path: '/login',
        builder: (_, __) => const Scaffold(body: Text('LOGIN'))),
  ]);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.pumpAndSettle();
  // Cara Android menyerahkan tautan ke aplikasi yang sudah terbuka.
  await router.routeInformationProvider.didPushRouteInformation(
      RouteInformation(
          uri: Uri.parse('rextra://app/verifikasi-akun?token=$token')));
  await tester.pumpAndSettle();
  return router;
}

const _expired = FakeReply(401, {
  'success': false,
  'message': 'failed verify account',
  'error': 'Invalid or expired token',
});

void main() {
  testWidgets('tautan dari browser: Verifikasi Berhasil, lalu ke login',
      (tester) async {
    await _open(tester, const FakeReply(200, {'success': true}),
        token: 'a.b.c');
    expect(find.text('Verifikasi Berhasil!'), findsOneWidget);
    await tester.tap(find.text('Masuk Sekarang'));
    await tester.pumpAndSettle();
    expect(find.text('LOGIN'), findsOneWidget);
  });

  testWidgets('tautan kedaluwarsa: pesan Indonesia dan jalan minta yang baru',
      (tester) async {
    await _open(tester, _expired,
        token: _tokenFor({'email': 'rara+uji@contoh.id'}));
    expect(find.textContaining('expired'), findsNothing);
    expect(find.textContaining('sudah tidak berlaku'), findsOneWidget);
    await tester.tap(find.text('Minta Tautan Baru'));
    await tester.pumpAndSettle();
    expect(find.text('KIRIM mode=expired&email=rara%2Buji%40contoh.id'),
        findsOneWidget);
  });

  testWidgets('tidak ada internet: Coba Lagi, bukan minta tautan baru',
      (tester) async {
    await _open(tester, const FakeReply.offline(),
        token: _tokenFor({'email': 'rara@contoh.id'}));
    expect(find.text('Tidak bisa terhubung ke server'), findsOneWidget);
    expect(find.text('Minta Tautan Baru'), findsNothing);
    await tester.tap(find.text('Coba Lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Coba Lagi'), findsOneWidget);
  });

  testWidgets('token rusak: tidak error, kembali ke login', (tester) async {
    await _open(tester, _expired, token: 'rusak');
    expect(find.text('Minta Tautan Baru'), findsNothing);
    await tester.tap(find.text('Kembali ke Login'));
    await tester.pumpAndSettle();
    expect(find.text('LOGIN'), findsOneWidget);
  });

  test('Android hanya membuka halaman verifikasi dan sandi baru dari luar', () {
    final manifest =
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    final data = RegExp(r'<data[^>]*android:scheme="rextra"[^>]*>')
        .allMatches(manifest)
        .map((m) => m[0]!)
        .toList();
    expect(data, hasLength(2));
    for (final (i, path) in ['/verifikasi-akun', '/forgot/new'].indexed) {
      expect(data[i], contains('android:host="app"'));
      expect(data[i], contains('android:path="$path"'));
    }
  });
}
