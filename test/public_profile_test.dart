import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/portfolio/data/portfolio_repository.dart';
import 'package:rextra_app/features/portfolio/presentation/activity_skills.dart';
import 'package:rextra_app/features/portfolio/presentation/portfolio_routes.dart';
import 'package:rextra_app/features/umur/age_info.dart';

import 'support/fake_adapter.dart';
import 'support/open_plans.dart';

Map _settings({bool enabled = false, List ids = const [], String url = ''}) => {
      'success': true,
      'data': {
        'enabled': enabled,
        'headline': '',
        'show_education': true,
        'show_links': true,
        'show_proof': false,
        'activity_ids': ids,
        'access': 'allowed',
        'url': url,
        'activities': [
          {
            'id': 'a1',
            'name': 'Lomba Robot',
            'role': 'Ketua',
            'period': 'Mar 2026 – Jun 2026',
            'has_proof': true
          },
          {
            'id': 'a2',
            'name': 'Magang',
            'role': 'Staf',
            'period': 'Jul 2026 – sekarang',
            'has_proof': false
          },
        ]
      }
    };

class _Age extends AgeRepository {
  _Age(this.info);
  final AgeInfo info;
  @override
  Future<AgeInfo> load() async => info;
}

Future<FakeAdapter> _pump(WidgetTester tester, Map<String, FakeReply> replies,
    {AiAccess access = AiAccess.allowed}) async {
  tester.view.physicalSize = const Size(393, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter(replies);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      openPlansOverride,
      portfolioRepositoryProvider
          .overrideWithValue(PortfolioRepository(dio: fakeDio(adapter))),
      ageRepositoryProvider.overrideWithValue(_Age(AgeInfo(access: access))),
    ],
    child: MaterialApp.router(
        routerConfig: GoRouter(
            initialLocation: '/portofolio/publik', routes: portfolioRoutes)),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

void main() {
  const url = 'https://api.example.com/api/v1/p/kode';

  testWidgets('tidak ada yang tercentang; minimal satu kegiatan dipilih',
      (tester) async {
    final a = await _pump(tester, {
      'GET /portfolio/public': FakeReply(200, _settings()),
      'PUT /portfolio/public':
          FakeReply(200, _settings(enabled: true, ids: ['a1'], url: url)),
    });
    expect(find.text('Belum dibagikan'), findsOneWidget);
    await tester.tap(find.text('Aktifkan Tautan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pilih minimal satu kegiatan'), findsOneWidget);
    expect(a.requests.where((r) => r.method == 'PUT'), isEmpty);

    await tester.tap(find.text('Lomba Robot'));
    await tester.enterText(
        find.byKey(const Key('public-headline')), ' Mahasiswa ');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aktifkan Tautan'));
    await tester.pumpAndSettle();
    expect(a.bodies.last, {
      'enabled': true,
      'headline': 'Mahasiswa',
      'show_education': true,
      'show_links': true,
      'show_proof': false,
      'activity_ids': ['a1'],
    });
    expect(find.text(url), findsOneWidget);
    expect(find.text('Simpan Perubahan'), findsOneWidget);
  });

  testWidgets('di bawah 18 tahun tidak bisa dibagikan', (tester) async {
    final a = await _pump(
        tester, {'GET /portfolio/public': FakeReply(200, _settings())},
        access: AiAccess.ageRestricted);
    await tester.tap(find.text('Lomba Robot'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aktifkan Tautan'));
    await tester.pumpAndSettle();
    expect(
        find.text('Profil publik untuk usia 18 tahun ke atas'), findsOneWidget);
    expect(find.textContaining('AI'), findsNothing);
    expect(a.requests.where((r) => r.method == 'PUT'), isEmpty);
  });

  testWidgets('salin, ganti tautan, lalu berhenti membagikan', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') {
        copied = (c.arguments as Map)['text'];
      }
      return null;
    });
    final a = await _pump(tester, {
      'GET /portfolio/public':
          FakeReply(200, _settings(enabled: true, ids: ['a1'], url: url)),
      'POST /portfolio/public/new-link':
          FakeReply(200, _settings(enabled: true, ids: ['a1'], url: '${url}2')),
      'PUT /portfolio/public':
          FakeReply(200, _settings(ids: ['a1'], url: '${url}2')),
    });
    await tester.tap(find.text('Salin Tautan'));
    await tester.pumpAndSettle();
    expect(copied, url);

    // pilihan yang belum disimpan tidak hilang saat tautan diganti
    await tester.tap(find.text('Magang'));
    await tester.tap(find.text('Ganti Tautan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ganti'));
    await tester.pumpAndSettle();
    expect(find.text('${url}2'), findsOneWidget);
    expect(
        tester
            .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
            .map((c) => c.value),
        [true, true]);

    await tester.tap(find.text('Berhenti Membagikan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Berhenti'));
    await tester.pumpAndSettle();
    expect((a.bodies.last as Map)['enabled'], isFalse);
    expect(find.text('Belum dibagikan'), findsOneWidget);
  });

  testWidgets('gagal menyimpan: pilihan tetap dan alasannya tampil',
      (tester) async {
    await _pump(tester, {
      'GET /portfolio/public': FakeReply(200, _settings()),
      'PUT /portfolio/public': const FakeReply.offline(),
    });
    await tester.tap(find.text('Lomba Robot'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aktifkan Tautan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Periksa koneksi internetmu'), findsOneWidget);
    expect(
        tester
            .widget<CheckboxListTile>(find.byType(CheckboxListTile).first)
            .value,
        isTrue);
  });

  testWidgets('skill yang disebut di tulisan ditawarkan, tidak otomatis',
      (tester) async {
    final text = TextEditingController();
    addTearDown(text.dispose);
    final asked = <String>[];
    var value = <String>[];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ListView(children: [
      ActivitySkillField(
          options: const ['Golang', 'Redis'],
          initialValue: const [],
          enabled: true,
          sources: [text],
          detect: (t) async {
            asked.add(t);
            return ['Golang'];
          },
          onChanged: (v) => value = v),
    ]))));
    text.text = 'Memakai';
    await tester.pump(const Duration(milliseconds: 300));
    text.text = 'Memakai Golang';
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(asked, ['Memakai Golang']);
    expect(value, isEmpty);
    await tester.tap(find.widgetWithText(ActionChip, 'Golang'));
    await tester.pumpAndSettle();
    expect(value, ['Golang']);
    expect(find.byType(ActionChip), findsNothing);
    expect(find.widgetWithText(InputChip, 'Golang'), findsOneWidget);
  });
}
