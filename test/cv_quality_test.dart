import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/cv/data/cv_repository.dart';
import 'package:rextra_app/features/cv/domain/cv_models.dart';
import 'package:rextra_app/features/cv/domain/cv_quality.dart';
import 'package:rextra_app/features/cv/presentation/cv_routes.dart';

import 'support/adult.dart';
import 'support/fake_adapter.dart';
import 'support/open_plans.dart';

const _before = 'Membantu tim dalam proyek';
const _after =
    'Menganalisis data transportasi publik untuk menyusun rekomendasi kebijakan dan meraih Juara 2 dari 85 tim.';

Map _doc() => fixture('cv_score_document.json') as Map;
String get _id => (_doc()['data'] as Map)['id'] as String;
String get _score => '/cv-documents/$_id/score';

Map<String, FakeReply> _replies(String score) => {
      'GET $_score': FakeReply(200, fixture(score)),
      'GET /cv-documents/$_id': FakeReply(200, _doc()),
      'PUT /cv-documents/$_id': FakeReply(200, _doc()),
      'GET /cv-photo': FakeReply(200, fixture('cv_photo_none.json')),
    };

/// Skill 60 karakter dan satu pengalaman tanpa organisasi.
Map _longDoc() {
  final doc = _doc();
  final content = (doc['data'] as Map)['content'] as Map;
  (content['skills']['hard'] as List)
      .add('Pemodelan statistik dan peramalan deret waktu untuk penjualan');
  (content['items'] as List)
      .firstWhere((i) => i['section'] == 'experience')['organization'] = '';
  return doc;
}

Future<FakeAdapter> _pump(WidgetTester tester, Map<String, FakeReply> replies,
    {String? location, double width = 393, double height = 4000}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({...replies});
  await tester.pumpWidget(ProviderScope(
    overrides: [
      openPlansOverride,
      adultOverride,
      cvRepositoryProvider
          .overrideWithValue(CvRepository(dio: fakeDio(adapter))),
    ],
    child: MaterialApp.router(
        routerConfig: GoRouter(
            initialLocation: location ?? '/cv/$_id/kualitas',
            routes: cvRoutes)),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

Iterable<int> _calls(FakeAdapter a, String method, String path) sync* {
  for (var i = 0; i < a.requests.length; i++) {
    if (a.requests[i].method == method && a.requests[i].path == path) yield i;
  }
}

List<Map> _puts(FakeAdapter a) => [
      for (final i in _calls(a, 'PUT', '/cv-documents/$_id'))
        (a.bodies[i] as Map)['content'] as Map
    ];

List _bullets(Map content) =>
    [for (final i in content['items'] as List) ...(i['bullets'] as List)];

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  group('replaceCvText', () {
    final content = CvDocument.fromJson(_doc()['data'] as Map).content;
    final item = content.items.firstWhere((i) => i.bullets.contains(_before));

    test('hanya mengganti poin yang sama di kegiatan itu', () {
      final out = replaceCvText(content, item.activityId, _before, 'Baru')!;
      final changed =
          out.items.firstWhere((i) => i.activityId == item.activityId);
      expect(changed.bullets, ['Baru']);
      expect(out.items.length, content.items.length);
      expect(out.summary, content.summary);
    });

    test('ringkasan', () {
      expect(
          replaceCvText(content, 'summary', content.summary, 'Baru')!.summary,
          'Baru');
    });

    test('null bila teksnya sudah berubah', () {
      expect(replaceCvText(content, item.activityId, 'lain', 'Baru'), isNull);
      expect(replaceCvText(content, 'summary', 'lain', 'Baru'), isNull);
    });
  });

  testWidgets('ringkasan hasil, status tiap kriteria, tanpa angka 0-100',
      (tester) async {
    await _pump(tester, _replies('cv_score_reviewed.json'));
    expect(find.text('4 dari 7 kriteria sudah baik'), findsOneWidget);
    expect(find.text('3 perlu perbaikan'), findsOneWidget);
    expect(find.text('Perlu perbaikan'), findsNWidgets(3));
    expect(find.text('Baik'), findsNWidgets(4));
    expect(find.textContaining('/100'), findsNothing);
    // What needs work comes first.
    final first = tester.getTopLeft(find.text('Ringkasan').first).dy;
    final good = tester.getTopLeft(find.text('Keterbacaan ATS & format')).dy;
    expect(first, lessThan(good));
  });

  testWidgets('"Mengapa penting" dibuka per kriteria', (tester) async {
    await _pump(tester, _replies('cv_score_reviewed.json'));
    const why =
        'Jurusan dan tahun lulus sering menjadi syarat minimum lowongan.';
    expect(find.text(why), findsNothing);
    await _tap(tester, find.byKey(const Key('cv-why-education')));
    expect(find.text(why), findsOneWidget);
  });

  testWidgets('nilai dengan AI: hasil baru dan sisa jatah', (tester) async {
    final adapter = await _pump(tester, {
      ..._replies('cv_score_before.json'),
      'POST $_score': FakeReply(200, fixture('cv_score_reviewed.json')),
    });
    expect(find.text('Belum dinilai'), findsOneWidget);
    expect(find.textContaining('Sisa 3 dari 3'), findsOneWidget);
    expect(find.text('Terapkan'), findsNothing);
    await _tap(tester, find.text('Nilai dengan AI'));
    expect(_calls(adapter, 'POST', _score), hasLength(1));
    expect(find.textContaining('Sisa 2 dari 3'), findsOneWidget);
    expect(find.text('Nilai ulang dengan AI'), findsOneWidget);
    expect(find.text('Terapkan'), findsOneWidget);
  });

  testWidgets('AI gagal: pesan server tampil dan bisa dicoba lagi',
      (tester) async {
    await _pump(tester, {
      ..._replies('cv_score_before.json'),
      'POST $_score': const FakeReply(503, {
        'success': false,
        'message':
            'CV belum bisa dinilai. Jatah penilaianmu tidak berkurang. Coba lagi sebentar.',
        'error': 'cv_ai_unavailable',
      }),
    });
    await _tap(tester, find.text('Nilai dengan AI'));
    expect(find.textContaining('Jatah penilaianmu tidak berkurang'),
        findsOneWidget);
    expect(find.text('Nilai dengan AI'), findsOneWidget);
  });

  testWidgets('jatah habis: tanpa tombol, cek otomatis tetap ada',
      (tester) async {
    final used = fixture('cv_score_reviewed.json') as Map;
    (used['data'] as Map)['reviews_left'] = 0;
    await _pump(tester, {
      ..._replies('cv_score_reviewed.json'),
      'GET $_score': FakeReply(200, used),
    });
    expect(find.textContaining('sudah dipakai 3 kali'), findsOneWidget);
    expect(find.textContaining('dengan AI'), findsNothing);
    expect(find.text('Terapkan'), findsOneWidget);
  });

  testWidgets('CV Inggris: saran diberi catatan bahwa itu terjemahan',
      (tester) async {
    const plain = 'Saran AI. Pastikan isinya benar.';
    const translated = 'Saran AI. Cek dulu, ini terjemahan dari teksmu.';
    // An older server does not send the language.
    for (final language in ['en', 'id', null]) {
      final score = fixture('cv_score_reviewed.json') as Map;
      (score['data'] as Map)['language'] = language;
      await tester.pumpWidget(const SizedBox());
      await _pump(
          tester,
          {
            ..._replies('cv_score_reviewed.json'),
            'GET $_score': FakeReply(200, score),
          },
          width: 320);
      expect(find.text(translated),
          language == 'en' ? findsOneWidget : findsNothing);
      expect(
          find.text(plain), language == 'en' ? findsNothing : findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('terapkan saran, lalu urungkan', (tester) async {
    final adapter = await _pump(tester, _replies('cv_score_reviewed.json'));
    expect(find.text(_before), findsOneWidget);
    expect(find.text(_after), findsOneWidget);
    adapter.replies['GET $_score'] =
        FakeReply(200, fixture('cv_score_applied.json'));
    await _tap(tester, find.text('Terapkan'));
    expect(_bullets(_puts(adapter).single), contains(_after));
    expect(_bullets(_puts(adapter).single), isNot(contains(_before)));
    expect(find.text('Terapkan'), findsNothing);
    expect(find.text('Saran diterapkan'), findsOneWidget);

    final applied = _doc();
    for (final i in (applied['data'] as Map)['content']['items'] as List) {
      i['bullets'] = [
        for (final b in i['bullets'] as List) b == _before ? _after : b
      ];
    }
    adapter.replies['GET /cv-documents/$_id'] = FakeReply(200, applied);
    adapter.replies['GET $_score'] =
        FakeReply(200, fixture('cv_score_reviewed.json'));
    await _tap(tester, find.text('Urungkan'));
    expect(_bullets(_puts(adapter).last), contains(_before));
    expect(_bullets(_puts(adapter).last), isNot(contains(_after)));
    expect(find.text('Terapkan'), findsOneWidget);
  });

  testWidgets('"Urungkan" yang muncul selalu langsung bekerja', (tester) async {
    final adapter = await _pump(tester, _replies('cv_score_reviewed.json'));
    adapter.delay = const Duration(seconds: 1);
    await tester.tap(find.text('Terapkan'));
    for (var i = 0; i < 80 && find.text('Urungkan').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final loads = _calls(adapter, 'GET', '/cv-documents/$_id').length;
    await tester.pump(const Duration(milliseconds: 300));
    tester.widget<SnackBarAction>(find.byType(SnackBarAction)).onPressed.call();
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(_calls(adapter, 'GET', '/cv-documents/$_id').length,
        greaterThan(loads));
  });

  testWidgets('teks sudah berubah di tempat lain: tidak menimpa',
      (tester) async {
    final changed = _doc();
    for (final i in (changed['data'] as Map)['content']['items'] as List) {
      i['bullets'] = ['Teks lain'];
    }
    final adapter = await _pump(tester, {
      ..._replies('cv_score_reviewed.json'),
      'GET /cv-documents/$_id': FakeReply(200, changed),
    });
    await _tap(tester, find.text('Terapkan'));
    expect(_puts(adapter), isEmpty);
    expect(find.textContaining('sudah berubah'), findsOneWidget);
  });

  testWidgets('masalah tanpa saran: ke editor', (tester) async {
    await _pump(tester, _replies('cv_score_reviewed.json'),
        location: '/cv/$_id');
    await _tap(tester, find.byKey(const Key('cv-quality-entry')));
    expect(find.byKey(const Key('cv-edit-ats')), findsNothing);
    await _tap(tester, find.byKey(const Key('cv-edit-summary')));
    expect(find.text('Edit CV'), findsOneWidget);
  });

  testWidgets('gagal memuat: pesan dan coba lagi', (tester) async {
    final adapter = await _pump(tester, {
      'GET $_score': const FakeReply(500, {'success': false}),
    });
    expect(find.text('Kualitas CV belum bisa dimuat'), findsOneWidget);
    adapter.replies['GET $_score'] =
        FakeReply(200, fixture('cv_score_reviewed.json'));
    await _tap(tester, find.text('Coba lagi'));
    expect(find.text('4 dari 7 kriteria sudah baik'), findsOneWidget);
  });

  testWidgets('lebar 320 dan teks 1,6x tanpa overflow', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(tester, _replies('cv_score_reviewed.json'),
        width: 320, height: 9000);
    expect(tester.takeException(), isNull);
    expect(find.text('Terapkan'), findsOneWidget);
    // The button grows with its label instead of cutting it.
    final label = tester.getRect(find.text('Nilai ulang dengan AI'));
    final button = tester.getRect(find.byKey(const Key('cv-review')));
    expect(button.top <= label.top && button.bottom >= label.bottom, isTrue);
  });

  group('dari editor', () {
    testWidgets('lebar 320 dan teks 1,6x sampai kartu skill', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pump(
          tester,
          {
            ..._replies('cv_score_reviewed.json'),
            'GET /cv-documents/$_id': FakeReply(200, _longDoc()),
          },
          location: '/cv/$_id',
          width: 320);
      final org = find.text('Nama organisasi atau perusahaan');
      var orgSeen = false;
      final list =
          tester.state<ScrollableState>(find.byType(Scrollable).first).position;
      while (find.byKey(const Key('cv-add-skill')).evaluate().isEmpty) {
        orgSeen |= org.evaluate().isNotEmpty;
        expect(list.pixels, lessThan(list.maxScrollExtent));
        list.jumpTo((list.pixels + 1000).clamp(0, list.maxScrollExtent));
        await tester.pumpAndSettle();
      }
      expect(orgSeen, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('perubahan disimpan dulu, dan draf dimuat ulang setelah saran',
        (tester) async {
      final adapter = await _pump(tester, _replies('cv_score_reviewed.json'),
          location: '/cv/$_id');
      await tester.enterText(
          find.byKey(const Key('cv-city')), 'Kota Yogyakarta');
      await tester.pump();
      await _tap(tester, find.byKey(const Key('cv-quality-entry')));
      expect(
          (_puts(adapter).single['contact'] as Map)['city'], 'Kota Yogyakarta');
      expect(find.text('Kualitas CV'), findsOneWidget);
      final loads = _calls(adapter, 'GET', '/cv-documents/$_id').length;
      await _tap(tester, find.text('Terapkan'));
      await _tap(tester, find.byTooltip('Kembali'));
      expect(find.text('Edit CV'), findsOneWidget);
      // One read to apply, one to show the changed draft.
      expect(_calls(adapter, 'GET', '/cv-documents/$_id').length, loads + 2);
    });

    testWidgets('simpan gagal: tetap di editor', (tester) async {
      await _pump(
          tester,
          {
            ..._replies('cv_score_reviewed.json'),
            'PUT /cv-documents/$_id':
                FakeReply(400, fixture('cv_update_bad.json')),
          },
          location: '/cv/$_id');
      await tester.enterText(find.byKey(const Key('cv-city')), 'X');
      await tester.pump();
      await _tap(tester, find.byKey(const Key('cv-quality-entry')));
      expect(find.text('Edit CV'), findsOneWidget);
      expect(find.textContaining('Data CV tidak valid'), findsOneWidget);
    });

    testWidgets('skill bisa ditambah dan dihapus', (tester) async {
      final adapter = await _pump(tester, _replies('cv_score_reviewed.json'),
          location: '/cv/$_id', height: 12000);
      await tester.enterText(find.byKey(const Key('cv-add-skill')), 'Python');
      await _tap(tester, find.text('Tambah skill'));
      await tester.enterText(find.byKey(const Key('cv-add-skill')), 'python');
      await _tap(tester, find.text('Tambah skill'));
      await _tap(tester, find.byTooltip('Hapus SQL'));
      await _tap(tester, find.byKey(const Key('cv-save')));
      final skills = _puts(adapter).single['skills'] as Map;
      expect(skills['hard'], ['Analisis Data', 'Python']);
      expect(skills['tools'], ['Microsoft Excel']);
    });

    testWidgets('organisasi kosong bisa diisi', (tester) async {
      final doc = _doc();
      final item = ((doc['data'] as Map)['content']['items'] as List)
          .firstWhere((i) => i['section'] == 'experience') as Map;
      item['organization'] = '';
      final id = item['activity_id'];
      final adapter = await _pump(
          tester,
          {
            ..._replies('cv_score_reviewed.json'),
            'GET /cv-documents/$_id': FakeReply(200, doc),
          },
          location: '/cv/$_id',
          height: 12000);
      await tester.enterText(find.byKey(Key('cv-org-$id')), 'PT Sari');
      await tester.pump();
      await _tap(tester, find.byKey(const Key('cv-save')));
      final sent = (_puts(adapter).single['items'] as List)
          .firstWhere((i) => i['activity_id'] == id) as Map;
      expect(sent['organization'], 'PT Sari');
    });
  });
}
