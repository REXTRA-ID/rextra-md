import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/club/data/checkout_repository.dart';
import 'package:rextra_app/features/cv/data/cv_repository.dart';
import 'package:rextra_app/features/cv/domain/cv_models.dart';
import 'package:rextra_app/features/cv/domain/cv_tailor.dart';
import 'package:rextra_app/features/cv/presentation/cv_routes.dart';

import 'support/adult.dart';
import 'support/fake_adapter.dart';
import 'support/open_plans.dart';

Map _data(String name) =>
    (fixture('cv_tailor_$name.json') as Map)['data'] as Map;
String get _source => _data('document')['id'] as String;
String get _check => _data('fit')['id'] as String;
String get _version => _data('version')['id'] as String;
String get _fitPath => '/cv-documents/$_source/job-checks/$_check';
String get _tailorPath => '$_fitPath/tailor';
String get _tailorPage => '/cv/$_source/lowongan/$_check/versi';
String get _resultPage => '/cv/$_version/perubahan';

FakeReply _ok(Map data) => FakeReply(200, {'success': true, 'data': data});
FakeReply _balance(int n) => _ok({'balance': n});
Map _fit(Map<String, Object?> over) => {..._data('fit'), ...over};

/// Menjawab GET dan PUT versi CV dengan isi terakhir yang disimpan.
class _Server extends FakeAdapter {
  _Server(super.replies);

  List<Map> sent(String method) => [
        for (var i = 0; i < requests.length; i++)
          if (requests[i].method == method) bodies[i] as Map
      ];

  Map get saved => sent('PUT').last['content'] as Map;
  void keepSaved() => replies['GET /cv-documents/$_version'] =
      replies['PUT /cv-documents/$_version'] =
          _ok({..._data('version'), 'content': saved});
}

Future<_Server> _pump(WidgetTester tester, String location,
    {Map<String, FakeReply> over = const {},
    double width = 393,
    double height = 5000}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final versionCheck = (_data('version')['job'] as Map)['check_id'];
  final adapter = _Server({
    'GET $_fitPath': _ok(_data('fit')),
    'POST $_tailorPath': _ok(_data('version')),
    'GET /cv-documents/$_version': _ok(_data('version')),
    'PUT /cv-documents/$_version': _ok(_data('version')),
    'GET /cv-documents/$_version/job-checks/$versionCheck':
        _ok(_data('version_fit')),
    'GET /cv-photo': FakeReply(200, fixture('cv_photo_none.json')),
    'GET /token/wallet/balance': _balance(7),
    ...over,
  });
  final dio = fakeDio(adapter);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      openPlansOverride,
      adultOverride,
      cvRepositoryProvider.overrideWithValue(CvRepository(dio: dio)),
      checkoutRepositoryProvider
          .overrideWithValue(CheckoutRepository(dio: dio)),
    ],
    child: MaterialApp.router(
        routerConfig: GoRouter(initialLocation: location, routes: [
      ...cvRoutes,
      GoRoute(
          path: '/token',
          builder: (c, __) => Scaffold(
              body: TextButton(
                  onPressed: () => c.pop(), child: const Text('TOKEN')))),
    ])),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> _buy(WidgetTester tester) async {
  await _tap(tester, find.text('Buat Versi CV'));
  await _tap(tester, find.text('Gunakan 4 token'));
}

void main() {
  testWidgets('dari kecocokan sampai melihat perubahan', (tester) async {
    final adapter = await _pump(tester, '/cv/$_source/lowongan/$_check');
    await _tap(tester, find.text('Buat versi · 4 token'));
    expect(find.text('Biaya: 4 token · Saldo kamu: 7 token'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Data Analyst Intern'),
        findsOneWidget);
    await _buy(tester);
    final sent = adapter.sent('POST').single;
    expect(sent['request_id'], hasLength(36));
    expect(sent['position'], 0);
    expect(sent['target_position'], 'Data Analyst Intern');
    expect(find.text('Perubahan CV'), findsOneWidget);
    expect(
        find.text('Data Analyst Intern · PT Contoh Digital'), findsOneWidget);
    expect(find.text('Anggota · Proyek Penjualan'), findsOneWidget);
    expect(find.text('Mengolah data Proyek Penjualan'), findsOneWidget);
    await _tap(tester, find.text('Buka di editor'));
    expect(find.text('Edit CV'), findsOneWidget);
    expect(find.byKey(const Key('cv-changes-entry')), findsOneWidget);
  });

  testWidgets('batal di dialog: tidak ada yang dikirim', (tester) async {
    final adapter = await _pump(tester, _tailorPage);
    await _tap(tester, find.text('Buat Versi CV'));
    await _tap(tester, find.text('Batal'));
    expect(adapter.sent('POST'), isEmpty);
  });

  testWidgets('posisi kosong ditolak', (tester) async {
    final adapter = await _pump(tester, _tailorPage);
    await tester.enterText(find.byKey(const Key('tailor-target')), ' ');
    await _tap(tester, find.text('Buat Versi CV'));
    expect(find.text('Isi posisi yang kamu lamar'), findsOneWidget);
    expect(adapter.sent('POST'), isEmpty);
  });

  testWidgets('koneksi putus dan 503: id sama; posisi lain: id baru',
      (tester) async {
    final adapter = await _pump(tester, _tailorPage,
        over: {'POST $_tailorPath': const FakeReply.offline()});
    await _buy(tester);
    expect(find.textContaining('token hanya terpotong sekali'), findsOneWidget);
    expect(find.text('Versi CV belum diterima'), findsOneWidget);
    adapter.replies['POST $_tailorPath'] = const FakeReply(503, {
      'success': false,
      'error': 'cv_ai_unavailable',
      'message': 'Versi CV belum bisa dibuat. Token tidak terpotong.'
    });
    await _tap(tester, find.text('Coba lagi'));
    await _tap(tester, find.text('Coba lagi'));
    await _tap(tester, find.text('Kembali'));
    await tester.enterText(
        find.byKey(const Key('tailor-target')), 'BI Analyst');
    await _buy(tester);
    final ids = [for (final b in adapter.sent('POST')) b['request_id']];
    expect(ids, hasLength(4));
    expect({ids[0], ids[1], ids[2]}, hasLength(1));
    expect(ids[3], isNot(ids[0]));
  });

  testWidgets('saldo kurang: top up lalu saldo dibaca ulang', (tester) async {
    final adapter = await _pump(tester, _tailorPage,
        over: {'GET /token/wallet/balance': _balance(3)});
    expect(find.text('Buat Versi CV'), findsNothing);
    await _tap(tester, find.text('Top Up Token'));
    adapter.replies['GET /token/wallet/balance'] = _balance(8);
    await _tap(tester, find.text('TOKEN'));
    expect(find.text('Buat Versi CV'), findsOneWidget);
  });

  testWidgets('saldo tidak terbaca: server yang menolak', (tester) async {
    await _pump(tester, _tailorPage, over: {
      'GET /token/wallet/balance': const FakeReply(500, {'success': false}),
      'POST $_tailorPath':
          FakeReply(402, fixture('cv_tailor_insufficient.json')),
    });
    expect(find.text('Biaya: 4 token'), findsOneWidget);
    await _buy(tester);
    expect(find.text('Token belum cukup'), findsOneWidget);
    await _tap(tester, find.text('Kembali'));
    expect(find.text('Biaya: 4 token · Saldo kamu: 1 token'), findsOneWidget);
  });

  testWidgets('tidak ada perubahan: dijelaskan, tanpa coba lagi',
      (tester) async {
    await _pump(tester, _tailorPage, over: {
      'POST $_tailorPath': const FakeReply(422, {
        'success': false,
        'error': 'no_changes',
        'message': 'CV-mu bisa dipakai apa adanya. Token tidak terpotong.'
      })
    });
    await _buy(tester);
    expect(find.text('Tidak ada yang perlu diubah'), findsOneWidget);
    expect(find.text('Coba lagi'), findsNothing);
  });

  testWidgets('beda bahasa diperingatkan sebelum bayar', (tester) async {
    await _pump(tester, _tailorPage, over: {
      'GET $_fitPath': _ok(_fit({'language': 'en', 'language_differs': true}))
    });
    expect(find.byKey(const Key('tailor-language')), findsOneWidget);
  });

  testWidgets('kecocokan: tanpa bukti, versi, server lama, sudah dibuat',
      (tester) async {
    final page = '/cv/$_source/lowongan/$_check';
    for (final (state, none) in [
      ('no_evidence', findsOneWidget),
      ('version', findsNothing),
      (null, findsNothing)
    ]) {
      await _pump(tester, page, over: {
        'GET $_fitPath': _ok(_fit({'tailor': state}))
      });
      expect(find.byKey(const Key('tailor-entry')), findsNothing);
      expect(find.byKey(const Key('tailor-none')), none);
      await tester.pumpWidget(const SizedBox());
    }
    await _pump(tester, page, over: {
      'GET $_fitPath': _ok(_fit({'version_id': _version}))
    });
    await _tap(tester, find.text('Buka versi'));
    expect(find.text('Perubahan CV'), findsOneWidget);
  });

  testWidgets('pakai yang lama lalu kembali ke versi lowongan', (tester) async {
    final adapter = await _pump(tester, _resultPage);
    await _tap(tester, find.byKey(const Key('tailor-change-0')));
    expect((adapter.saved['summary'] as Map)['text'], 'Ringkasan dari AI.');
    // The fake answered with the old content; now it keeps what was saved.
    adapter.keepSaved();
    await tester.pumpWidget(const SizedBox());
    final again = await _pump(tester, _resultPage, over: {...adapter.replies});
    expect(find.text('Pakai yang untuk lowongan ini'), findsOneWidget);
    await _tap(tester, find.byKey(const Key('tailor-change-0')));
    expect((again.saved['summary'] as Map)['text'],
        startsWith('Mahasiswa S1 Statistika'));
  });

  testWidgets('kegiatan disembunyikan bisa ditampilkan lagi', (tester) async {
    final adapter = await _pump(tester, _resultPage);
    final off =
        ((_data('version')['job'] as Map)['turned_off'] as List).first as Map;
    await _tap(tester, find.byKey(Key('tailor-item-${off['activity_id']}')));
    final item = (adapter.saved['items'] as List)
        .cast<Map>()
        .firstWhere((i) => i['activity_id'] == off['activity_id']);
    expect(item['included'], isTrue);
  });

  testWidgets('teks yang sudah disunting tidak ditimpa', (tester) async {
    final version = _data('version');
    final content = {
      ...version['content'] as Map,
      'summary': {'suggestion': '', 'text': 'Tulisanku sendiri.'}
    };
    final adapter = await _pump(tester, _resultPage);
    adapter.replies['GET /cv-documents/$_version'] =
        _ok({...version, 'content': content});
    await _tap(tester, find.byKey(const Key('tailor-change-0')));
    expect(adapter.sent('PUT'), isEmpty);
    expect(find.textContaining('tidak ditimpa'), findsOneWidget);
    expect(find.text('Sudah kamu ubah di editor.'), findsOneWidget);
  });

  testWidgets('gagal menyimpan: pesan tampil, pilihan tetap', (tester) async {
    await _pump(tester, _resultPage, over: {
      'PUT /cv-documents/$_version': const FakeReply(500, {'success': false})
    });
    await _tap(tester, find.byKey(const Key('tailor-change-0')));
    expect(find.text('CV belum bisa disimpan.'), findsOneWidget);
    expect(find.text('Pakai yang lama'), findsNWidgets(2));
  });

  testWidgets('versi Inggris minta artinya dicek; usulan ditolak disebut',
      (tester) async {
    final v = _data('version');
    await _pump(tester, _resultPage, over: {
      'GET /cv-documents/$_version': _ok({
        ...v,
        'language': 'en',
        'job': {...v['job'] as Map, 'rejected': 2}
      })
    });
    expect(find.byKey(const Key('tailor-translated')), findsOneWidget);
    expect(find.textContaining('2 usulan AI tidak dipakai'), findsOneWidget);
  });

  testWidgets('dari editor: perubahan dibuka, kembali ke editor',
      (tester) async {
    await _pump(tester, '/cv/$_version');
    await _tap(tester, find.byKey(const Key('cv-changes-entry')));
    await _tap(tester, find.byKey(const Key('tailor-fit')));
    expect(find.text('Kecocokan CV'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Perubahan CV'), findsOneWidget);
    await _tap(tester, find.text('Buka di editor'));
    expect(find.text('Edit CV'), findsOneWidget);
  });

  testWidgets('lebar 320 dan teks 1,6x tanpa overflow', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final page in [
      '/cv/$_source/lowongan/$_check',
      _tailorPage,
      _resultPage,
      '/cv/$_version'
    ]) {
      await _pump(tester, page, width: 320, height: 9000);
      expect(tester.takeException(), isNull, reason: page);
      await tester.pumpWidget(const SizedBox());
    }
    await _pump(tester, _tailorPage,
        width: 320,
        height: 480,
        over: {'POST $_tailorPath': const FakeReply.offline()});
    await tester.scrollUntilVisible(find.text('Buat Versi CV'), 200,
        scrollable: find.byType(Scrollable).first);
    await _buy(tester);
    expect(find.byKey(const Key('cv-failure')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('poin baru: hapus, kembalikan, batas, dan suntingan', () {
    final doc = CvDocument.fromJson(_data('version'));
    final added = doc.job!.changes.firstWhere((c) => c.isNew);
    List<String> bullets(CvContent c) =>
        c.items.firstWhere((i) => i.activityId == added.activityId).bullets;
    expect(cvChangeState(doc.content, added), CvChangeState.tailored);
    final without = removeCvBullet(doc.content, added)!;
    expect(bullets(without), isNot(contains(added.after)));
    expect(cvChangeState(without, added), CvChangeState.edited);
    expect(removeCvBullet(without, added), isNull);
    expect(bullets(restoreCvBullet(without, added)!).first, added.after);
    expect(restoreCvBullet(doc.content, added), isNull);
    final full = without.copyWith(items: [
      for (final i in without.items)
        i.copyWith(bullets: [for (var n = 0; n < cvMaxBullets; n++) '$n'])
    ]);
    expect(restoreCvBullet(full, added), isNull);
  });

  test('riwayat: versi lowongan dan perusahaannya', () {
    final list = [
      for (final j in (fixture('cv_tailor_list.json') as Map)['data'] as List)
        CvSummary.fromJson(j as Map)
    ];
    expect([for (final c in list) (c.forJob, c.company)],
        [(true, 'PT Contoh Digital'), (false, '')]);
  });
}
