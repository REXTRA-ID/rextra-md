import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/rencana_karier/data/career_plan_repository.dart';
import 'package:rextra_app/features/tautan/data/profile_link_repository.dart';
import 'package:rextra_app/features/tautan/presentation/tautan_routes.dart';

import 'support/fake_adapter.dart';
import 'support/phone_form.dart';

Map<String, dynamic> _plan(List<String> fields, List<String> positions) => {
      'id': 'p1',
      'name': 'Rencana',
      'study_program': 'Informatika',
      'level': 'S1',
      'graduation_year': 2027,
      'goal_term': 'short',
      'career_fields': fields,
      'target_positions': positions,
      'skills': <String>[],
      'industries': <String>[],
    };

FakeReply _plans(List<Map<String, dynamic>> plans) =>
    FakeReply(200, {'success': true, 'data': plans});

const _noLinks = FakeReply(200, {'success': true, 'data': []});

Future<FakeAdapter> _pump(WidgetTester tester, Map<String, FakeReply> replies,
    {double width = 393}) async {
  tester.view.physicalSize = Size(width, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({...replies});
  final dio = fakeDio(adapter);
  final router = GoRouter(initialLocation: '/profil/tautan', routes: [
    ...tautanRoutes,
    GoRoute(
        path: '/rencana-karier',
        builder: (_, __) => const Scaffold(body: Text('RENCANA'))),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      profileLinkRepositoryProvider
          .overrideWithValue(ProfileLinkRepository(dio: dio)),
      careerPlanRepositoryProvider
          .overrideWithValue(CareerPlanRepository(dio: dio)),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

Finder _field(String id) => find.byKey(Key('link-$id'));

Future<void> _save(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Simpan Tautan'));
  await tester.tap(find.text('Simpan Tautan'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('tanpa Rencana Karier: LinkedIn + Link Portofolio, ajakan isi',
      (tester) async {
    await _pump(tester, {
      'GET /profile/links': _noLinks,
      'GET /career-plans': _plans([]),
    });
    expect(_field('linkedin'), findsOneWidget);
    expect(_field('portfolio'), findsOneWidget);
    expect(_field('github'), findsNothing);
    expect(find.textContaining('Isi Rencana Karier'), findsOneWidget);
    await tester.tap(find.text('Buka Rencana Karier'));
    await tester.pumpAndSettle();
    expect(find.text('RENCANA'), findsOneWidget);
  });

  testWidgets('bidang IT: GitHub disarankan', (tester) async {
    await _pump(tester, {
      'GET /profile/links': _noLinks,
      'GET /career-plans': _plans([
        _plan(['Teknologi'], ['Backend Developer'])
      ]),
    });
    expect(find.text('Disarankan untuk bidang IT'), findsOneWidget);
    expect(_field('github'), findsOneWidget);
    expect(_field('behance'), findsNothing);
  });

  testWidgets('bidang desain: Behance, Dribbble, Instagram + peringatan sosmed',
      (tester) async {
    await _pump(tester, {
      'GET /profile/links': _noLinks,
      'GET /career-plans': _plans([
        _plan(['Desain & Kreatif'], ['UI/UX Designer'])
      ]),
    });
    expect(_field('behance'), findsOneWidget);
    expect(_field('dribbble'), findsOneWidget);
    expect(_field('instagram'), findsOneWidget);
    expect(find.textContaining('pantas dilihat HRD'), findsNothing);
    await tester.enterText(_field('instagram'), '@karya.saya');
    await tester.pumpAndSettle();
    expect(find.textContaining('pantas dilihat HRD'), findsOneWidget);
  });

  testWidgets('tautan tersimpan terisi; simpan mengirim urutan kolom',
      (tester) async {
    final adapter = await _pump(tester, {
      'GET /profile/links': FakeReply(200, fixture('profile_links_saved.json')),
      'GET /career-plans': _plans([
        _plan(['Teknologi'], [])
      ]),
      'PUT /profile/links': FakeReply(200, fixture('profile_links_saved.json')),
    });
    expect(find.text('https://github.com/qa-dev'), findsOneWidget);
    // Instagram tidak disarankan untuk IT, tapi sudah tersimpan: tetap tampil.
    expect(find.text('https://instagram.com/qa.karya'), findsOneWidget);
    await tester.enterText(_field('linkedin'), '');
    await _save(tester);
    final i = adapter.requests.indexWhere((r) => r.method == 'PUT');
    final links = (adapter.bodies[i] as Map)['links'] as List;
    expect(links.map((l) => (l as Map)['platform']),
        ['portfolio', 'github', 'instagram']);
    expect(find.text('Tautan tersimpan'), findsOneWidget);
  });

  testWidgets('isian salah: pesan di kolomnya, tidak terkirim', (tester) async {
    final adapter = await _pump(tester, {
      'GET /profile/links': _noLinks,
      'GET /career-plans': _plans([
        _plan(['Teknologi'], [])
      ]),
    });
    await tester.enterText(_field('github'), 'https://gitlab.com/abc');
    await _save(tester);
    expect(find.text('Tautan harus ke github.com'), findsOneWidget);
    expect(adapter.requests.where((r) => r.method == 'PUT'), isEmpty);
  });

  testWidgets('server menolak satu platform: pesan muncul di kolom itu',
      (tester) async {
    await _pump(tester, {
      'GET /profile/links': _noLinks,
      'GET /career-plans': _plans([
        _plan(['Teknologi'], [])
      ]),
      'PUT /profile/links': FakeReply(400, fixture('profile_links_bad.json')),
    });
    await tester.enterText(_field('github'), 'abc');
    await _save(tester);
    expect(
        find.text('Tautan GitHub belum valid. Periksa lagi.'), findsOneWidget);
  });

  testWidgets('Link Portofolio Google Drive: pengingat akses', (tester) async {
    await _pump(tester, {
      'GET /profile/links': _noLinks,
      'GET /career-plans': _plans([]),
    });
    await tester.enterText(
        _field('portfolio'), 'https://drive.google.com/drive/folders/x');
    await tester.pumpAndSettle();
    expect(
        find.textContaining('Siapa saja yang memiliki link'), findsOneWidget);
  });

  testWidgets('tambah tautan lain dari daftar', (tester) async {
    await _pump(tester, {
      'GET /profile/links': _noLinks,
      'GET /career-plans': _plans([]),
    });
    await tester.ensureVisible(find.text('Tambah tautan lain'));
    await tester.tap(find.text('Tambah tautan lain'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('GitHub'));
    await tester.pumpAndSettle();
    expect(_field('github'), findsOneWidget);
  });

  testWidgets('gagal memuat: pesan dan Coba lagi', (tester) async {
    final adapter = await _pump(tester, {
      'GET /profile/links': const FakeReply(500, {'success': false}),
      'GET /career-plans': _plans([]),
    });
    expect(find.text('Tautan belum bisa dimuat'), findsOneWidget);
    adapter.replies['GET /profile/links'] = _noLinks;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(_field('linkedin'), findsOneWidget);
  });

  testWidgets('layar sempit 320: tanpa overflow', (tester) async {
    await _pump(
        tester,
        {
          'GET /profile/links': _noLinks,
          'GET /career-plans': _plans([
            _plan(['Teknologi', 'Desain & Kreatif'], ['Digital Marketer'])
          ]),
        },
        width: 320);
    expect(tester.takeException(), isNull);
  });

  group('daftar tautan panjang di layar HP', () {
    Future<FakeAdapter> open(WidgetTester tester) async {
      final adapter = await _pump(tester, {
        'GET /profile/links': _noLinks,
        'GET /career-plans': _plans([
          _plan(['Teknologi', 'Desain & Kreatif'], ['UI/UX Designer'])
        ]),
        'PUT /profile/links': FakeReply(400, fixture('profile_links_bad.json')),
      });
      while (find.text('Tambah tautan lain').evaluate().isNotEmpty) {
        await tester.tap(find.text('Tambah tautan lain'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(ListTile).first);
        await tester.pumpAndSettle();
      }
      return adapter;
    }

    testWidgets('isian salah di atas layar ditolak dan diperlihatkan',
        (tester) async {
      final adapter = await open(tester);
      await tester.enterText(_field('github'), 'https://gitlab.com/abc');
      await submitFromBottom(tester, find.text('Simpan Tautan'), height: 500);
      expect(adapter.requests.where((r) => r.method == 'PUT'), isEmpty);
      expectOnScreen(tester, 'Tautan harus ke github.com', height: 500);
    });

    testWidgets('penolakan server juga diperlihatkan', (tester) async {
      await open(tester);
      await tester.enterText(_field('github'), 'abc');
      await submitFromBottom(tester, find.text('Simpan Tautan'), height: 500);
      expectOnScreen(tester, 'Tautan GitHub belum valid. Periksa lagi.',
          height: 500);
    });
  });
}
