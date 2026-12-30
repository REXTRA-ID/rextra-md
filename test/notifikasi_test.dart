import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/notifikasi/push.dart';
import 'package:rextra_app/features/notifikasi/push_host.dart';
import 'package:rextra_app/features/notifikasi/push_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_adapter.dart';
import 'support/fake_push.dart';

const _on = FakeReply(200, {
  'data': {'enabled': true, 'project_id': 'rextra-environment'}
});
const _ok = FakeReply(200, {'data': null});

FakeAdapter _server({FakeReply config = _on, FakeReply save = _ok}) =>
    FakeAdapter({
      'GET /push/config': config,
      'PUT /push/device': save,
      'DELETE /push/device': _ok,
    });

List<String> _calls(FakeAdapter a) =>
    [for (final r in a.requests) '${r.method} ${r.path}'];

ProviderContainer _container(FakeAdapter a, FakePush push) {
  final c = ProviderContainer(overrides: [
    pushMessagingProvider.overrideWithValue(push),
    pushDioProvider.overrideWithValue(fakeDio(a)),
  ]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('belum dinyalakan: izin tidak diminta dan HP tidak didaftarkan',
      () async {
    final a = _server(), push = FakePush();
    final c = _container(a, push);
    await c.read(pushProvider.notifier).refresh();
    expect(c.read(pushProvider), PushState.off);
    expect(push.asked, isFalse);
    expect(_calls(a), ['GET /push/config']);
  });

  for (final (name, config, project) in [
    (
      'server mati',
      const FakeReply(200, {
        'data': {'enabled': false, 'project_id': ''}
      }),
      'rextra-environment'
    ),
    ('server lama', const FakeReply(404, {}), 'rextra-environment'),
    ('offline', const FakeReply.offline(), 'rextra-environment'),
    ('project lain', _on, 'try-oauth-73caf'),
    ('bukan Android', _on, null),
  ]) {
    test('tidak tersedia: $name', () async {
      final c = _container(_server(config: config), FakePush(project: project));
      await c.read(pushProvider.notifier).refresh();
      expect(c.read(pushProvider), PushState.unavailable);
    });
  }

  test('nyala, didaftarkan lagi saat aplikasi dibuka, lalu dimatikan',
      () async {
    final a = _server(), push = FakePush();
    final c = _container(a, push);
    final n = c.read(pushProvider.notifier);
    await n.refresh();
    expect(await n.turnOn(), isNull);
    expect(c.read(pushProvider), PushState.on);
    expect(a.bodies.last, {
      'token': 'token-hp',
      'project_id': 'rextra-environment',
      'platform': 'android'
    });

    final again = _container(a, push);
    await again.read(pushProvider.notifier).refresh();
    expect(again.read(pushProvider), PushState.on);
    expect(_calls(a).last, 'PUT /push/device');

    push.changes.add('token-baru');
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect((a.bodies.last as Map)['token'], 'token-baru');

    expect(await again.read(pushProvider.notifier).turnOff(), isNull);
    expect(again.read(pushProvider), PushState.off);
    expect(_calls(a).last, 'DELETE /push/device');
    expect(push.forgotten, isTrue);
  });

  test('izin ditolak atau server gagal: tetap mati, dengan penjelasan',
      () async {
    final a = _server(), push = FakePush(permission: false);
    final n = _container(a, push).read(pushProvider.notifier);
    await n.refresh();
    expect(await n.turnOn(), contains('Pengaturan HP'));
    expect(_calls(a), ['GET /push/config']);

    final c = _container(_server(save: const FakeReply(500, {})), FakePush());
    await c.read(pushProvider.notifier).refresh();
    expect(await c.read(pushProvider.notifier).turnOn(), contains('Coba lagi'));
    expect(c.read(pushProvider), PushState.off);
  });

  test('keluar akun melepas HP ini hanya kalau notifikasi menyala', () async {
    final a = _server(), push = FakePush();
    await unregisterPush(fakeDio(a), push);
    expect(a.requests, isEmpty);
    final n = _container(a, push).read(pushProvider.notifier);
    await n.refresh();
    await n.turnOn();
    await unregisterPush(fakeDio(a), push);
    expect(_calls(a).last, 'DELETE /push/device');
    expect(push.forgotten, isTrue);
  });

  for (final (name, reply) in [
    ('offline', const FakeReply.offline()),
    ('sesi habis', const FakeReply(401, {})),
    ('server tanpa notifikasi', const FakeReply(404, {})),
  ]) {
    test('keluar akun tetap menghapus token HP: $name', () async {
      SharedPreferences.setMockInitialValues({'push_enabled': true});
      final a = FakeAdapter({'DELETE /push/device': reply}), push = FakePush();
      await unregisterPush(fakeDio(a), push);
      expect(_calls(a), ['DELETE /push/device']);
      expect(push.forgotten, isTrue);
    });
  }

  test('hanya halaman yang dikenal yang boleh dibuka dari notifikasi', () {
    for (final r in [
      '/club/payment/TRX-1',
      '/club/status',
      '/kalender',
      '/eksplorasi/0b1c-2d'
    ]) {
      expect(pushRoute(r), r);
    }
    for (final r in [
      null,
      '',
      'https://a.b',
      '//a.b',
      '/login',
      '/club/payment/../x',
      '/eksplorasi/tambah?x=1'
    ]) {
      expect(pushRoute(r), isNull, reason: '$r');
    }
  });

  Future<GoRouter> pumpHost(WidgetTester tester, FakePush push, FakeAdapter a,
      {String start = '/home', bool loggedIn = true}) async {
    FakeSession.install(loggedIn);
    final router = GoRouter(initialLocation: start, routes: [
      for (final p in ['/home', '/login', '/club/status', '/kalender'])
        GoRoute(path: p, builder: (_, __) => Scaffold(body: Text('hal $p'))),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        pushMessagingProvider.overrideWithValue(push),
        pushDioProvider.overrideWithValue(fakeDio(a)),
        pushSessionProvider.overrideWithValue(() async => FakeSession.loggedIn),
      ],
      child: MaterialApp.router(
          routerConfig: router,
          builder: (_, child) => PushHost(router: router, child: child!)),
    ));
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets('ketukan saat aplikasi terbuka langsung ke halamannya',
      (tester) async {
    final push = FakePush();
    final router = await pumpHost(tester, push, _server());
    push.taps.add('/club/status');
    await tester.pumpAndSettle();
    expect(find.text('hal /club/status'), findsOneWidget);
    expect(router.canPop(), isTrue);
  });

  testWidgets('ketukan saat sesi habis: masuk dulu, lalu dibuka dari Beranda',
      (tester) async {
    final push = FakePush()..launch = '/kalender';
    final router = await pumpHost(tester, push, _server(),
        start: '/login', loggedIn: false);
    expect(find.text('hal /login'), findsOneWidget);
    FakeSession.loggedIn = true;
    router.go('/home');
    await tester.pumpAndSettle();
    expect(find.text('hal /kalender'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('hal /home'), findsOneWidget);
  });

  testWidgets('kabar saat aplikasi terbuka tampil di bawah dan bisa dibuka',
      (tester) async {
    final push = FakePush();
    await pumpHost(tester, push, _server());
    push.notices.add(
        const PushNotice('Paket Plus berakhir besok', 'Isi', '/club/status'));
    await tester.pumpAndSettle();
    expect(find.text('Paket Plus berakhir besok'), findsOneWidget);
    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    expect(find.text('hal /club/status'), findsOneWidget);
  });

  testWidgets('kabar di dalam aplikasi hilang sendiri', (tester) async {
    final push = FakePush();
    await pumpHost(tester, push, _server());
    push.notices
        .add(const PushNotice('Pembayaran berhasil', 'Isi', '/club/status'));
    await tester.pumpAndSettle();
    expect(find.text('Pembayaran berhasil'), findsOneWidget);
    await tester.pump(const Duration(seconds: 9));
    await tester.pumpAndSettle();
    expect(find.text('Pembayaran berhasil'), findsNothing);
  });

  for (final width in [320.0, 393.0]) {
    testWidgets('sakelar dan ajakan muat di $width dengan teks 160%',
        (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final a = _server();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          pushMessagingProvider.overrideWithValue(FakePush()),
          pushDioProvider.overrideWithValue(fakeDio(a)),
        ],
        child: MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
                size: Size(width, 900),
                textScaler: const TextScaler.linear(1.6)),
            child: Scaffold(
                body: ListView(children: const [
              PushSwitchCard(),
              PushPrompt(message: 'Kami kabari saat pembayaranmu masuk.'),
            ])),
          ),
        ),
      ));
      expect(find.text('Notifikasi'), findsNothing);
      final c = ProviderScope.containerOf(
          tester.element(find.byType(PushSwitchCard, skipOffstage: false)));
      unawaited(c.read(pushProvider.notifier).refresh());
      await tester.pumpAndSettle();
      expect(find.text('Notifikasi'), findsOneWidget);
      expect(find.text('Nyalakan'), findsOneWidget);
      await tester.tap(find.text('Nyalakan'));
      await tester.pumpAndSettle();
      expect(find.text('Nyalakan'), findsNothing);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      expect(find.text('Notifikasi menyala.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('"Nanti saja" menyembunyikan ajakan untuk seterusnya',
      (tester) async {
    Future<void> pump() async {
      await tester.pumpWidget(ProviderScope(
        key: UniqueKey(),
        overrides: [
          pushMessagingProvider.overrideWithValue(FakePush()),
          pushDioProvider.overrideWithValue(fakeDio(_server())),
        ],
        child: const MaterialApp(
            home: Scaffold(body: PushPrompt(message: 'Pesan'))),
      ));
      unawaited(
          ProviderScope.containerOf(tester.element(find.byType(PushPrompt)))
              .read(pushProvider.notifier)
              .refresh());
      await tester.pumpAndSettle();
    }

    await pump();
    await tester.tap(find.text('Nanti saja'));
    await tester.pumpAndSettle();
    expect(find.text('Pesan'), findsNothing);
    await pump();
    expect(find.text('Pesan'), findsNothing);
  });
}

/// Penanda sudah masuk atau belum, pengganti penyimpanan sesi.
class FakeSession {
  static bool loggedIn = true;
  static void install(bool value) => loggedIn = value;
}
