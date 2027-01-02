import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/core/phone_back.dart';
import 'package:rextra_app/core/storage/secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tombol back milik HP, bukan panah di dalam aplikasi.
void main() {
  late GoRouter router;
  late int left;

  Future<void> open(WidgetTester tester, String at) async {
    left = 0;
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.pop') left++;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    GoRoute page(String path) =>
        GoRoute(path: path, builder: (_, __) => Scaffold(body: Text(path)));
    router = GoRouter(initialLocation: at, routes: [
      for (final p in [
        '/home',
        '/login',
        '/onboarding',
        '/forgot',
        '/kenali',
        '/cv',
        '/umur',
        '/profil/lengkapi',
        '/persona/welcome',
        '/persona/info',
        '/persona/result',
      ])
        page(p),
      GoRoute(
          path: '/tes',
          builder: (_, __) => const PopScope(
              canPop: false, child: Scaffold(body: Text('/tes')))),
    ]);
    addTearDown(router.dispose);
    await tester
        .pumpWidget(MaterialApp.router(routerConfig: withPhoneBack(router)));
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  testWidgets('halaman tanpa halaman sebelumnya kembali ke Beranda',
      (tester) async {
    for (final at in ['/kenali', '/persona/result']) {
      await open(tester, at);
      await back(tester);
      expect(find.text('/home'), findsOneWidget, reason: at);
      expect(left, 0, reason: at);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('halaman yang ditumpuk kembali ke halaman sebelumnya',
      (tester) async {
    await open(tester, '/kenali');
    router.push('/cv');
    await tester.pumpAndSettle();
    await back(tester);
    expect(find.text('/kenali'), findsOneWidget);
    expect(left, 0);
  });

  testWidgets('dialog tertutup lebih dulu', (tester) async {
    await open(tester, '/kenali');
    showDialog<void>(
        context: tester.element(find.text('/kenali')),
        builder: (_) => const Text('dialog'));
    await tester.pumpAndSettle();
    await back(tester);
    expect(find.text('dialog'), findsNothing);
    expect(find.text('/kenali'), findsOneWidget);
  });

  testWidgets('halaman yang menahan back tetap terbuka', (tester) async {
    await open(tester, '/tes');
    await back(tester);
    expect(find.text('/tes'), findsOneWidget);
    expect(left, 0);
  });

  testWidgets('halaman pertama menyerahkan back ke HP', (tester) async {
    for (final at in [
      '/home',
      '/login',
      '/onboarding',
      '/umur',
      '/profil/lengkapi',
      '/persona/welcome',
    ]) {
      await open(tester, at);
      await back(tester);
      expect(find.text(at), findsOneWidget, reason: at);
      expect(left, 1, reason: at);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('tes persona pertama tidak terlewati lewat back', (tester) async {
    await open(tester, '/persona/info');
    await back(tester);
    expect(find.text('/persona/welcome'), findsOneWidget);
    expect(left, 0);
  });

  test('keluar akun menghapus persona yang tersimpan di HP', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlutterSecureStorage.setMockInitialValues({'auth_token': 'lama'});
    SharedPreferences.setMockInitialValues(
        {'last_persona': 'builder', 'pilihan_hp': true});
    await AppSecureStorage.deleteToken();
    final sp = await SharedPreferences.getInstance();
    expect(sp.getKeys(), {'pilihan_hp'});
    expect(await AppSecureStorage.readToken(), isNull);
  });
}
