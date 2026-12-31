import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/core/storage/secure_storage.dart';
import 'package:rextra_app/features/auth/data/auth_service.dart';
import 'package:rextra_app/features/auth/presentation/session_host.dart';
import 'package:rextra_app/features/auth/presentation/splash_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_adapter.dart';

/// Tanpa Firebase dan Google, yang tidak ada di tes.
class _Auth extends AuthService {
  _Auth(Dio dio) : super(dio: dio);
  @override
  Future<void> endLocalSession() => AppSecureStorage.deleteToken();
}

void main() {
  final start = DateTime(2027, 1, 4, 8);
  late DateTime now;
  late FakeAdapter adapter;

  setUp(() {
    now = start;
    AppSecureStorage.now = () => now;
    AppSecureStorage.idleEnded = false;
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({'push_enabled': true});
  });
  tearDown(() => AppSecureStorage.now = DateTime.now);

  Future<void> open(WidgetTester tester,
      {String at = '/home',
      FakeReply logout = const FakeReply(200, {})}) async {
    adapter = FakeAdapter({'DELETE /auth/logout': logout});
    final dio = fakeDio(adapter);
    Widget page(String text) => Scaffold(body: Center(child: Text(text)));
    final router = GoRouter(initialLocation: at, routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashPage()),
      GoRoute(path: '/onboarding', builder: (_, __) => page('ONBOARDING')),
      GoRoute(path: '/login', builder: (_, __) => page('LOGIN')),
      GoRoute(path: '/home', builder: (_, __) => page('BERANDA')),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp.router(
        routerConfig: router,
        builder: (_, child) => SessionHost(
            router: router, dio: dio, auth: _Auth(dio), child: child!),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  /// HP dikunci atau aplikasi lain dibuka selama [away], lalu kembali.
  Future<void> leave(WidgetTester tester, Duration away) async {
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    now = now.add(away);
    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  Future<void> afterSplash(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(SplashPage), findsOneWidget);
    await tester.pump(const Duration(seconds: 1)); // batas tunggu gambar
    await tester.pump(splashDuration);
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('89 menit ditinggal: tetap masuk', (tester) async {
    await AppSecureStorage.saveToken('tok');
    await open(tester);
    await leave(tester, const Duration(minutes: 89));
    expect(find.text('BERANDA'), findsOneWidget);
    expect(await AppSecureStorage.hasValidSession(), isTrue);
    // Membuka lagi dihitung memakai: hitungannya mulai dari awal.
    await leave(tester, const Duration(minutes: 89));
    expect(find.text('BERANDA'), findsOneWidget);
  });

  testWidgets('91 menit ditinggal: splash, lalu halaman masuk dengan sebabnya',
      (tester) async {
    await AppSecureStorage.saveToken('tok');
    await open(tester);
    await leave(tester, const Duration(minutes: 91));
    await afterSplash(tester);
    expect(find.text('LOGIN'), findsOneWidget);
    expect(find.textContaining('1 jam 30 menit'), findsOneWidget);
    expect(await AppSecureStorage.readToken(), isNull);

    // Server ikut mengakhiri login itu; pengingat di HP ini tetap berjalan.
    final sent = adapter.requests.single;
    expect('${sent.method} ${sent.path}', 'DELETE /auth/logout');
    expect(sent.headers['Authorization'], 'Bearer tok');
    expect((await SharedPreferences.getInstance()).getBool('push_enabled'),
        isTrue);
  });

  testWidgets('aplikasi ditutup lalu dibuka lagi setelah 91 menit',
      (tester) async {
    await AppSecureStorage.saveToken('tok');
    now = now.add(const Duration(minutes: 91));
    expect(await AppSecureStorage.hasValidSession(), isFalse);
    await open(tester, at: '/splash');
    await afterSplash(tester);
    expect(find.text('LOGIN'), findsOneWidget);
    expect(adapter.requests, hasLength(1));
  });

  testWidgets('layar dibiarkan terbuka tanpa disentuh', (tester) async {
    await AppSecureStorage.saveToken('tok');
    await open(tester);
    now = now.add(const Duration(minutes: 91));
    await tester.pump(const Duration(minutes: 1));
    await afterSplash(tester);
    expect(find.text('LOGIN'), findsOneWidget);
  });

  testWidgets('sentuhan dan ketikan dihitung memakai', (tester) async {
    await AppSecureStorage.saveToken('tok');
    await open(tester);
    now = now.add(const Duration(minutes: 60));
    await tester.tap(find.text('BERANDA'));
    now = now.add(const Duration(minutes: 60));
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    now = now.add(const Duration(minutes: 60));
    await tester.pump(const Duration(minutes: 1));
    await tester.pump();
    expect(find.text('BERANDA'), findsOneWidget);
    expect(adapter.requests, isEmpty);
  });

  testWidgets('sentuhan pertama setelah terlalu lama tidak memperpanjang',
      (tester) async {
    await AppSecureStorage.saveToken('tok');
    await open(tester);
    now = now.add(const Duration(minutes: 91));
    await tester.tap(find.text('BERANDA'));
    await tester.pump();
    await afterSplash(tester);
    expect(find.text('LOGIN'), findsOneWidget);
  });

  testWidgets('tanpa internet tetap keluar di HP ini', (tester) async {
    await AppSecureStorage.saveToken('tok');
    await open(tester, logout: const FakeReply.offline());
    await leave(tester, const Duration(minutes: 91));
    await afterSplash(tester);
    expect(find.text('LOGIN'), findsOneWidget);
    expect(await AppSecureStorage.readToken(), isNull);
  });

  testWidgets('belum masuk: tidak terjadi apa-apa', (tester) async {
    await open(tester, at: '/onboarding');
    await leave(tester, const Duration(hours: 5));
    expect(find.text('ONBOARDING'), findsOneWidget);
    expect(adapter.requests, isEmpty);
  });

  testWidgets('masuk setelah lama di halaman masuk: pemakaian tetap dihitung',
      (tester) async {
    await open(tester, at: '/login');
    now = now.add(const Duration(minutes: 100));
    await AppSecureStorage.saveToken('tok');
    for (var i = 0; i < 3; i++) {
      now = now.add(const Duration(minutes: 60));
      await tester.tap(find.text('LOGIN'));
      await tester.pump();
      await tester.pump();
    }
    expect(await AppSecureStorage.isIdle(), isFalse);
    expect(adapter.requests, isEmpty);
  });

  test('masuk lagi memulai hitungan baru', () async {
    await AppSecureStorage.saveToken('lama');
    now = now.add(const Duration(hours: 3));
    expect(await AppSecureStorage.isIdle(), isTrue);
    AppSecureStorage.idleEnded = true;
    await AppSecureStorage.saveToken('baru');
    expect(await AppSecureStorage.isIdle(), isFalse);
    expect(await AppSecureStorage.hasValidSession(), isTrue);
    expect(AppSecureStorage.idleEnded, isFalse);
  });

  test('login dari versi sebelumnya tidak langsung diputus', () async {
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'tok',
      'auth_login_at': start.subtract(const Duration(days: 2)).toIso8601String()
    });
    expect(await AppSecureStorage.hasValidSession(), isTrue);
    now = now.add(const Duration(minutes: 91));
    expect(await AppSecureStorage.hasValidSession(), isFalse);
  });
}
