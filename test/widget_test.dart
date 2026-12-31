import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rextra_app/core/router.dart';
import 'package:rextra_app/core/storage/secure_storage.dart';
import 'package:rextra_app/main.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    // Build our real app
    await tester.pumpWidget(const ProviderScope(child: RextraApp()));

    // Karena tidak ada counter demo, kita tes widget lain yang pasti ada.
    // Misal, splash page teks atau logo.
    expect(find.byType(MaterialApp), findsOneWidget);
  });

  testWidgets('ikon jam putih di kepala biru, gelap di halaman terang',
      (tester) async {
    tester.view.physicalSize = const Size(786, 1704);
    tester.view.devicePixelRatio = 2;
    tester.view.padding = const FakeViewPadding(top: 64);
    addTearDown(tester.view.reset);
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    await AppSecureStorage.saveToken('token');
    await tester.pumpWidget(const ProviderScope(child: RextraApp()));

    Future<Brightness?> iconsAt(String path) async {
      router.go(path);
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(router.routerDelegate.currentConfiguration.uri.path, path);
      return SystemChrome.latestStyle?.statusBarIconBrightness;
    }

    expect(await iconsAt('/home'), Brightness.light);
    expect(await iconsAt('/club/status'), Brightness.dark);
    expect(await iconsAt('/kenali'), Brightness.light);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
