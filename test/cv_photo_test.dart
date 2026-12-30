import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/core/photo/photo_crop.dart';
import 'package:rextra_app/core/photo/photo_return.dart';
import 'package:rextra_app/features/cv/data/cv_repository.dart';
import 'package:rextra_app/features/cv/presentation/cv_photo_page.dart';

import 'package:rextra_app/features/cv/presentation/cv_routes.dart';

import 'support/fake_adapter.dart';

const _none = 'GET /cv-photo';

class _Picker {
  _Picker(this.next);
  Uint8List? next;
  final List<bool> calls = [];
  Future<Uint8List?> pick({required bool camera}) async {
    calls.add(camera);
    return next;
  }
}

/// Opens /cv/foto from a host page so the page's result can be checked.
Future<(FakeAdapter, List<Object?>)> _pump(
  WidgetTester tester,
  Map<String, FakeReply> replies,
  _Picker picker, {
  double width = 393,
  double height = 2400,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({...replies});
  final results = <Object?>[];
  final router = GoRouter(initialLocation: '/host', routes: [
    GoRoute(
      path: '/host',
      builder: (context, _) => Scaffold(
        body: TextButton(
          onPressed: () async => results.add(await context.push('/cv/foto')),
          child: const Text('BUKA'),
        ),
      ),
    ),
    GoRoute(path: '/cv/foto', builder: (_, __) => const CvPhotoPage()),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      cvRepositoryProvider
          .overrideWithValue(CvRepository(dio: fakeDio(adapter))),
      pickPhotoProvider.overrideWithValue(picker.pick),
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
  await tester.pumpAndSettle();
  await tester.tap(find.text('BUKA'));
  await _settle(tester);
  return (adapter, results);
}

/// Image decoding and PNG export run outside the fake clock.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester
        .runAsync(() => Future.delayed(const Duration(milliseconds: 60)));
    await tester.pump();
    // A busy machine needs longer than 60 ms to decode the photo.
    for (var n = 0;
        n < 100 && tester.any(find.byType(CircularProgressIndicator));
        n++) {
      await tester
          .runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await _settle(tester);
}

Map<String, FakeReply> _empty() =>
    {_none: FakeReply(200, fixture('cv_photo_none.json'))};

Future<void> _pickPortrait(WidgetTester tester) async {
  await _tap(tester, find.text('Pilih dari galeri'));
  expect(find.byKey(const Key('cv-crop')), findsOneWidget);
}

void main() {
  testWidgets('belum ada foto: panduan, privasi, dan tombol pilih',
      (tester) async {
    await _pump(tester, _empty(), _Picker(null));
    expect(find.text('Foto CV'), findsOneWidget);
    expect(find.textContaining('jas/blazer'), findsWidgets);
    expect(find.textContaining('Selfie'), findsOneWidget);
    expect(find.textContaining('tidak dikirim ke REXTRA AI'), findsOneWidget);
    expect(find.text('Pilih dari galeri'), findsOneWidget);
    expect(find.text('Ambil foto'), findsOneWidget);
  });

  testWidgets('batal memilih: tetap di panduan', (tester) async {
    final picker = _Picker(null);
    await _pump(tester, _empty(), picker);
    await _tap(tester, find.text('Ambil foto'));
    expect(picker.calls, [true]);
    expect(find.byKey(const Key('cv-crop')), findsNothing);
  });

  testWidgets('foto terlalu kecil dan bukan JPG/PNG ditolak di perangkat',
      (tester) async {
    final picker = _Picker(fixtureBytes('photos/small_450x600.png'));
    final (adapter, _) = await _pump(tester, _empty(), picker);
    await _tap(tester, find.text('Pilih dari galeri'));
    expect(find.text('Resolusi foto minimal 600×800 piksel.'), findsOneWidget);
    picker.next = fixtureBytes('photos/not_photo.gif');
    await _tap(tester, find.text('Pilih dari galeri'));
    expect(find.text('Foto harus berformat JPG atau PNG.'), findsOneWidget);
    picker.next = Uint8List(6 << 20)..setAll(0, [0xff, 0xd8, 0xff]);
    await _tap(tester, find.text('Pilih dari galeri'));
    expect(find.text('Ukuran foto maksimal 5 MB.'), findsOneWidget);
    expect(adapter.requests.where((r) => r.method == 'PUT'), isEmpty);
  });

  testWidgets('potong 3:4, centang semua, simpan: unggah 600x800 PNG',
      (tester) async {
    final picker = _Picker(fixtureBytes('photos/portrait_1200x1600.png'));
    final (adapter, results) = await _pump(
        tester,
        {
          ..._empty(),
          'PUT /cv-photo': FakeReply(200, fixture('cv_photo_saved.json')),
        },
        picker);
    await _pickPortrait(tester);
    for (final k in [
      'cv-check-formal',
      'cv-check-background',
      'cv-check-selfie'
    ]) {
      await _tap(tester, find.byKey(Key(k)));
    }
    await _tap(tester, find.byKey(const Key('cv-photo-save')));
    final i = adapter.requests.indexWhere((r) => r.method == 'PUT');
    final form = adapter.bodies[i] as FormData;
    expect(Map.fromEntries(form.fields), {
      'formal': 'true',
      'plain_background': 'true',
      'not_selfie': 'true',
    });
    final file = form.files.single;
    expect(file.key, 'photo');
    final bytes = await tester.runAsync(() async =>
        (await file.value.clone().finalize().toList())
            .expand((b) => b)
            .toList());
    // PNG signature, then IHDR width and height.
    expect(bytes!.sublist(0, 4), [0x89, 0x50, 0x4e, 0x47]);
    final ihdr = ByteData.sublistView(Uint8List.fromList(bytes), 16, 24);
    expect([ihdr.getUint32(0), ihdr.getUint32(4)], [600, 800]);
    expect(results, [true]);
  });

  testWidgets(
      'centang kurang: peringatan selfie; Ganti foto kembali, Tetap pakai mengunggah',
      (tester) async {
    final picker = _Picker(fixtureBytes('photos/portrait_1200x1600.png'));
    final (adapter, results) = await _pump(
        tester,
        {
          ..._empty(),
          'PUT /cv-photo': FakeReply(200, fixture('cv_photo_saved.json')),
        },
        picker);
    await _pickPortrait(tester);
    await _tap(tester, find.byKey(const Key('cv-check-formal')));
    await _tap(tester, find.byKey(const Key('cv-photo-save')));
    expect(
        find.text(
            'Foto ini terlihat seperti selfie. CV Profesional sebaiknya memakai foto formal dengan jas.'),
        findsOneWidget);
    await _tap(tester, find.widgetWithText(FilledButton, 'Ganti foto'));
    expect(find.byKey(const Key('cv-crop')), findsNothing);
    expect(find.text('Pilih dari galeri'), findsOneWidget);

    await _pickPortrait(tester);
    await _tap(tester, find.byKey(const Key('cv-photo-save')));
    await _tap(tester, find.text('Tetap pakai'));
    final form =
        adapter.bodies[adapter.requests.indexWhere((r) => r.method == 'PUT')]
            as FormData;
    expect(Map.fromEntries(form.fields)['formal'], 'false');
    expect(results, [true]);
  });

  testWidgets('server menolak: pesan tampil, tetap di halaman', (tester) async {
    final picker = _Picker(fixtureBytes('photos/portrait_1200x1600.png'));
    final (_, results) = await _pump(
        tester,
        {
          ..._empty(),
          'PUT /cv-photo': FakeReply(422, fixture('cv_photo_bad.json')),
        },
        picker);
    await _pickPortrait(tester);
    for (final k in [
      'cv-check-formal',
      'cv-check-background',
      'cv-check-selfie'
    ]) {
      await _tap(tester, find.byKey(Key(k)));
    }
    await _tap(tester, find.byKey(const Key('cv-photo-save')));
    expect(find.text('Foto harus dipotong dengan rasio 3:4.'), findsOneWidget);
    expect(find.byKey(const Key('cv-crop')), findsOneWidget);
    expect(results, isEmpty);
  });

  testWidgets('foto tersimpan: pratinjau dan hapus dengan konfirmasi',
      (tester) async {
    final (adapter, _) = await _pump(
        tester,
        {
          'GET /cv-photo': FakeReply(200, fixture('cv_photo_saved.json')),
          'GET /cv-photo/image':
              FakeReply(200, fixtureBytes('photos/saved_600x800.jpg')),
          'DELETE /cv-photo':
              const FakeReply(200, {'success': true, 'data': null}),
        },
        _Picker(null));
    expect(find.byKey(const Key('cv-photo-current')), findsOneWidget);
    // The saved fixture has not_selfie false.
    expect(find.textContaining('belum memenuhi semua syarat'), findsOneWidget);
    await _tap(tester, find.text('Hapus foto'));
    expect(find.text('Hapus foto CV?'), findsOneWidget);
    await _tap(tester, find.widgetWithText(FilledButton, 'Hapus'));
    expect(adapter.requests.where((r) => r.method == 'DELETE'), hasLength(1));
    expect(find.byKey(const Key('cv-photo-current')), findsNothing);
  });

  testWidgets('gagal memuat: pesan dan coba lagi', (tester) async {
    final (adapter, _) = await _pump(
        tester,
        {
          _none: const FakeReply(500, {'success': false})
        },
        _Picker(null));
    expect(find.text('Coba lagi'), findsOneWidget);
    adapter.replies[_none] = FakeReply(200, fixture('cv_photo_none.json'));
    await _tap(tester, find.text('Coba lagi'));
    expect(find.text('Pilih dari galeri'), findsOneWidget);
  });

  testWidgets('aplikasi mati saat kamera terbuka: foto CV dikembalikan',
      (tester) async {
    tester.view.physicalSize = const Size(393, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        cvRepositoryProvider.overrideWithValue(
            CvRepository(dio: fakeDio(FakeAdapter(_empty())))),
        lostPhotoProvider.overrideWithValue(
            () async => fixtureBytes('photos/portrait_1200x1600.png')),
      ],
      child: MaterialApp.router(
          routerConfig: GoRouter(
              initialLocation: '/cv/foto?pulihkan=1', routes: cvRoutes)),
    ));
    await _settle(tester);
    expect(find.byKey(const Key('cv-crop')), findsOneWidget);
  });

  testWidgets('lebar 320 dan teks 1,6x tanpa overflow', (tester) async {
    final picker = _Picker(fixtureBytes('photos/portrait_1200x1600.png'));
    await _pump(tester, _empty(), picker,
        width: 320, height: 3600, textScale: 1.6);
    expect(tester.takeException(), isNull);
    await _pickPortrait(tester);
    expect(tester.takeException(), isNull);
  });
}
