import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/core/photo/photo_crop.dart';
import 'package:rextra_app/features/auth/data/auth_service.dart';
import 'package:rextra_app/features/club/data/checkout_repository.dart';
import 'package:rextra_app/features/club/data/club_repository.dart';
import 'package:rextra_app/features/foto_profil/profile_photo.dart';
import 'package:rextra_app/features/foto_profil/profile_photo_page.dart';
import 'package:rextra_app/features/home/presentation/profile_tab_view.dart';
import 'package:rextra_app/features/persona/data/persona_repository.dart';

import 'package:rextra_app/core/photo/photo_return.dart';
import 'package:rextra_app/features/notifikasi/push_host.dart';
import 'package:rextra_app/features/tautan/presentation/tautan_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_adapter.dart';

const _image = 'GET /profile-photo/image';
const _none = FakeReply(404, {
  'success': false,
  'message': 'Belum ada foto profil.',
  'error': 'photo_not_found',
});
const _ok = FakeReply(200, {'success': true, 'data': null});
FakeReply get _saved =>
    FakeReply(200, fixtureBytes('photos/saved_600x800.jpg'));

final _photo = find.byKey(const Key('profile-photo'));
final _crop = find.byType(PhotoCropFrame);

/// Membuka tab Profil dengan halaman foto dan layar masuk sebagai rute lain.
Future<(FakeAdapter, GoRouter)> _pump(
  WidgetTester tester,
  FakeReply photo, {
  Uint8List? picked,
  double width = 393,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(width, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({
    _image: photo,
    'PUT /profile-photo': _ok,
    'DELETE /profile-photo': _ok,
    'GET /auth/me': const FakeReply(200, {
      'data': {
        'personal_info': {'username': 'Budi Santoso', 'email': 'b@x.id'}
      }
    }),
    'GET /my/membership': const FakeReply(200, {
      'success': true,
      'data': {'plan_name': 'Plus'},
    }),
  });
  final dio = fakeDio(adapter);
  final router = GoRouter(routes: [
    GoRoute(
        path: '/',
        builder: (_, __) => Scaffold(
            body: ProfileTabView(
                auth: AuthService(dio: dio),
                personaRepo: PersonaRepository(dio: dio)))),
    GoRoute(path: '/profil/foto', builder: (_, __) => const ProfilePhotoPage()),
    GoRoute(
        path: '/login',
        builder: (_, __) => const Scaffold(body: Text('MASUK'))),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      clubRepositoryProvider.overrideWithValue(ClubRepository(dio: dio)),
      checkoutRepositoryProvider
          .overrideWithValue(CheckoutRepository(dio: dio)),
      profilePhotoRepositoryProvider
          .overrideWithValue(ProfilePhotoRepository(dio: dio)),
      pickPhotoProvider
          .overrideWithValue(({required bool camera}) async => picked),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
    ),
  ));
  await _settle(tester);
  return (adapter, router);
}

/// Image decoding and PNG export run outside the fake clock.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester
        .runAsync(() => Future.delayed(const Duration(milliseconds: 40)));
    await tester.pump();
    for (var n = 0;
        n < 100 && tester.any(find.byType(CircularProgressIndicator));
        n++) {
      await tester
          .runAsync(() => Future.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 40));
    }
  }
  // Transisi halaman, lalu satu frame untuk membuang halaman lama.
  await tester.pump(const Duration(seconds: 1));
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await _settle(tester);
}

Iterable<RequestOptions> _sent(FakeAdapter a, String method) =>
    a.requests.where((r) => r.method == method);

void main() {
  testWidgets('pilih, potong, simpan: PNG 512x512 dan Profil ikut berganti',
      (tester) async {
    final (adapter, _) = await _pump(tester, _none,
        picked: fixtureBytes('photos/portrait_1200x1600.png'));
    expect(_photo, findsNothing);
    await _tap(tester, find.byKey(const Key('profile-photo-edit')));
    expect(find.text('Hapus foto'), findsNothing);
    expect(find.text('Coba lagi'), findsNothing);
    await _tap(tester, find.text('Pilih dari galeri'));
    expect(_crop, findsOneWidget);
    // Yang terlihat harus sama dengan yang dipotong.
    expect(
        tester.getSize(find.byType(InteractiveViewer)), tester.getSize(_crop));

    adapter.replies[_image] = _saved;
    await _tap(tester, find.text('Simpan foto'));
    final i = adapter.requests.indexWhere((r) => r.method == 'PUT');
    final file = (adapter.bodies[i] as FormData).files.single;
    expect(file.key, 'photo');
    final bytes = await tester.runAsync(() async =>
        (await file.value.clone().finalize().toList())
            .expand((b) => b)
            .toList());
    final ihdr = ByteData.sublistView(Uint8List.fromList(bytes!), 16, 24);
    expect([ihdr.getUint32(0), ihdr.getUint32(4)], [512, 512]);

    expect(find.byType(ProfilePhotoPage), findsNothing);
    expect(find.text('Foto profil diperbarui.'), findsOneWidget);
    expect(_photo, findsOneWidget);
  });

  testWidgets(
      'foto terlalu kecil ditolak di perangkat; batal tidak berbuat apa',
      (tester) async {
    final (adapter, router) = await _pump(tester, _none,
        picked: fixtureBytes('photos/small_450x600.png'));
    router.push('/profil/foto');
    await _settle(tester);
    await _tap(tester, find.text('Ambil foto'));
    expect(find.text('Resolusi foto minimal 512×512 piksel.'), findsOneWidget);
    expect(_crop, findsNothing);
    expect(_sent(adapter, 'PUT'), isEmpty);
  });

  testWidgets('gagal menyimpan: pesan tampil, potongan tetap ada',
      (tester) async {
    final (adapter, router) = await _pump(tester, _none,
        picked: fixtureBytes('photos/portrait_1200x1600.png'));
    router.push('/profil/foto');
    await _settle(tester);
    await _tap(tester, find.text('Pilih dari galeri'));
    adapter.replies['PUT /profile-photo'] = const FakeReply(503, {
      'success': false,
      'message': 'Foto sedang tidak bisa dimuat atau disimpan.',
      'error': 'photo_unavailable',
    });
    await _tap(tester, find.text('Simpan foto'));
    expect(find.text('Foto sedang tidak bisa dimuat atau disimpan.'),
        findsOneWidget);
    adapter.replies['PUT /profile-photo'] = const FakeReply.offline();
    await _tap(tester, find.text('Simpan foto'));
    expect(find.text('Koneksi terputus. Coba lagi.'), findsOneWidget);
    expect(_crop, findsOneWidget);
    // Kembali dari potong ke halaman foto, bukan keluar.
    await _tap(tester, find.text('Pilih foto lain'));
    expect(find.text('Pilih dari galeri'), findsOneWidget);
  });

  testWidgets('hapus meminta konfirmasi, lalu kembali ke ikon', (tester) async {
    final (adapter, router) = await _pump(tester, _saved);
    expect(_photo, findsOneWidget);
    router.push('/profil/foto');
    await _settle(tester);
    await _tap(tester, find.text('Hapus foto'));
    await _tap(tester, find.text('Batal'));
    expect(_sent(adapter, 'DELETE'), isEmpty);
    await _tap(tester, find.text('Hapus foto'));
    adapter.replies[_image] = _none;
    await _tap(tester, find.widgetWithText(FilledButton, 'Hapus'));
    expect(_sent(adapter, 'DELETE'), hasLength(1));
    expect(_photo, findsNothing);
    expect(find.text('Hapus foto'), findsNothing);
  });

  testWidgets('sudah dihapus tetapi muat ulang gagal: foto lama tidak tampil',
      (tester) async {
    final (adapter, router) = await _pump(tester, _saved);
    router.push('/profil/foto');
    await _settle(tester);
    await _tap(tester, find.text('Hapus foto'));
    adapter.replies[_image] = const FakeReply.offline();
    await _tap(tester, find.widgetWithText(FilledButton, 'Hapus'));
    expect(_photo, findsNothing);
    expect(find.text('Foto profilmu belum bisa dimuat.'), findsOneWidget);
    router.pop();
    await _settle(tester);
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(_photo, findsNothing);
  });

  testWidgets('gagal memuat bukan berarti belum ada foto', (tester) async {
    // 404 dari server yang belum mengenal foto profil.
    final (adapter, router) =
        await _pump(tester, const FakeReply(404, {'message': 'route'}));
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(_photo, findsNothing);
    router.push('/profil/foto');
    await _settle(tester);
    expect(find.text('Foto profilmu belum bisa dimuat.'), findsOneWidget);
    adapter.replies[_image] = _saved;
    await _tap(tester, find.text('Coba lagi'));
    expect(_photo, findsOneWidget);
    expect(find.text('Hapus foto'), findsOneWidget);
  });

  testWidgets('foto akun ini tidak terbawa ke akun berikutnya', (tester) async {
    final (adapter, router) = await _pump(tester, _saved);
    expect(_photo, findsOneWidget);
    final container =
        ProviderScope.containerOf(tester.element(find.byType(ProfileTabView)));
    router.go('/login');
    await tester.pumpAndSettle();
    expect(container.exists(profilePhotoProvider), isFalse);
    // Jawaban akun berikutnya gagal: tidak boleh menampilkan foto lama.
    adapter.replies[_image] = const FakeReply.offline();
    router.go('/');
    await _settle(tester);
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(_photo, findsNothing);
  });

  testWidgets('lebar 320 dan teks 1,6x tanpa overflow', (tester) async {
    final (_, router) = await _pump(tester, _saved,
        picked: fixtureBytes('photos/portrait_1200x1600.png'),
        width: 320,
        textScale: 1.6);
    expect(tester.takeException(), isNull);
    router.push('/profil/foto');
    await _settle(tester);
    expect(tester.takeException(), isNull);
    await _tap(tester, find.text('Pilih dari galeri'));
    expect(_crop, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('aplikasi mati saat kamera terbuka', () {
    final lost = fixtureBytes('photos/portrait_1200x1600.png');
    List<String> note(Duration age, [String page = '/profil/foto']) =>
        [page, DateTime.now().subtract(age).toIso8601String()];

    /// Aplikasi yang menyala lagi: splash, lalu Beranda.
    Future<GoRouter> restart(WidgetTester tester,
        {List<String>? saved, bool session = true}) async {
      SharedPreferences.setMockInitialValues(
          {if (saved != null) 'photo_return': saved});
      tester.view.physicalSize = const Size(393, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dio = fakeDio(FakeAdapter({_image: _none}));
      final router = GoRouter(initialLocation: '/splash', routes: [
        for (final p in ['/splash', '/home'])
          GoRoute(path: p, builder: (_, __) => Scaffold(body: Text(p))),
        ...tautanRoutes,
      ]);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          clubRepositoryProvider.overrideWithValue(ClubRepository(dio: dio)),
          checkoutRepositoryProvider
              .overrideWithValue(CheckoutRepository(dio: dio)),
          profilePhotoRepositoryProvider
              .overrideWithValue(ProfilePhotoRepository(dio: dio)),
          pushSessionProvider.overrideWithValue(() async => session),
          lostPhotoProvider.overrideWithValue(() async => lost),
        ],
        child: MaterialApp.router(
            routerConfig: router,
            builder: (_, child) => PushHost(router: router, child: child!)),
      ));
      await _settle(tester);
      router.go('/home');
      await _settle(tester);
      return router;
    }

    testWidgets('foto dikembalikan di layar atur posisi, sekali saja',
        (tester) async {
      final router = await restart(tester, saved: note(Duration.zero));
      expect(find.text('Atur Posisi Foto'), findsOneWidget);
      expect(_crop, findsOneWidget);
      expect(await PhotoReturn.take(), isNull);
      router.go('/home');
      await _settle(tester);
      expect(find.byType(ProfilePhotoPage), findsNothing);
    });

    testWidgets('tidak membuka apa pun tanpa catatan, sesi, atau bila basi',
        (tester) async {
      for (final (saved, session) in [
        (null, true),
        (note(Duration.zero), false),
        (note(const Duration(minutes: 16)), true),
        (note(Duration.zero, '/club/status'), true),
      ]) {
        await restart(tester, saved: saved, session: session);
        expect(find.text('/home'), findsOneWidget);
        expect(find.byType(ProfilePhotoPage), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('catatan hanya ada selama memilih foto', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final during = <bool>[];
      late WidgetRef ref;
      await tester.pumpWidget(ProviderScope(
        overrides: [
          pickPhotoProvider.overrideWithValue(({required bool camera}) async {
            during.add((await SharedPreferences.getInstance())
                .containsKey('photo_return'));
            throw Exception('izin ditolak');
          }),
        ],
        child: Consumer(builder: (_, r, __) {
          ref = r;
          return const SizedBox();
        }),
      ));
      await expectLater(
          pickPhotoFor(ref, '/profil/foto', camera: true), throwsException);
      expect(during, [true]);
      expect(await PhotoReturn.take(), isNull);
    });
  });
}
