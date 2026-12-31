import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/core/phone_frame.dart';
import 'package:rextra_app/core/router.dart';
import 'package:rextra_app/main.dart';

void main() {
  Future<Size> open(WidgetTester tester, Size window, {bool web = true}) async {
    tester.view.physicalSize = window;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(ProviderScope(
        child: PhoneFrame(enabled: web, child: const RextraApp())));
    router.go('/login');
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    return MediaQuery.sizeOf(rootNavigatorKey.currentContext!);
  }

  testWidgets('laptop: aplikasi tampil selebar HP di tengah', (tester) async {
    expect(await open(tester, const Size(1440, 900)), const Size(430, 900));
    final page = tester.getRect(find.byType(MaterialApp));
    expect(page.width, 430);
    expect(page.center.dx, 720);

    // Dialog dan lembar bawah ikut di dalam bingkai.
    showModalBottomSheet<void>(
        context: rootNavigatorKey.currentContext!,
        builder: (_) => const SizedBox(
            key: Key('lembar'), width: double.infinity, height: 200));
    await tester.pumpAndSettle();
    final sheet = tester.getRect(find.byKey(const Key('lembar')));
    expect(sheet.left, greaterThanOrEqualTo(page.left));
    expect(sheet.right, lessThanOrEqualTo(page.right));
  });

  testWidgets('layar tinggi: tingginya juga seukuran HP', (tester) async {
    expect(await open(tester, const Size(1440, 1400)), const Size(430, 932));
  });

  testWidgets('browser HP dan aplikasi HP memakai layar penuh', (tester) async {
    expect(await open(tester, const Size(393, 852)), const Size(393, 852));
    expect(await open(tester, const Size(1200, 800), web: false),
        const Size(1200, 800));
  });
}
