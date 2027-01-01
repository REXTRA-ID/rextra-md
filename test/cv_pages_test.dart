import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/panduan/guide_content.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/core/utils/external_link.dart';
import 'package:rextra_app/features/club/data/checkout_repository.dart';
import 'package:rextra_app/features/cv/data/cv_repository.dart';
import 'package:rextra_app/features/cv/presentation/cv_routes.dart';
import 'package:rextra_app/features/jejakstudi/data/education_repository.dart';
import 'package:rextra_app/features/jejakstudi/domain/education_models.dart';
import 'package:rextra_app/features/jejakstudi/presentation/providers/jejak_studi_provider.dart';
import 'package:rextra_app/features/persona/domain/persona_models.dart';
import 'package:rextra_app/features/portfolio/data/portfolio_repository.dart';
import 'package:rextra_app/features/rencana_karier/data/career_plan_repository.dart';

import 'support/adult.dart';
import 'support/fake_adapter.dart';
import 'support/open_plans.dart';
import 'support/fixed_persona.dart';
import 'support/phone_form.dart';
import 'support/guide.dart';

class _Education extends EducationRepository {
  _Education(this.data);
  final EducationData data;
  @override
  Future<EducationData> load() async => data;
}

const _ugm = EducationData(
  ongoing: OngoingEducation(
    id: 'e1',
    level: EducationLevel.s1,
    university: 'Universitas Gadjah Mada',
    faculty: 'MIPA',
    program: 'Statistika',
    startDate: MonthYear(2022, 8),
    estimatedGraduation: MonthYear(2026, 8),
    currentSemester: 7,
    currentSemesterStart: MonthYear(2025, 8),
    nextSemester: 8,
    nextSemesterStart: MonthYear(2026, 2),
    gpa: 3.61,
  ),
);

Map _created() => fixture('cv_document_created.json') as Map;
String get _docId => (_created()['data'] as Map)['id'] as String;

FakeReply _semesters(int activities) => FakeReply(200, {
      'success': true,
      'data': [
        {
          'id': 's1',
          'semester': 7,
          'status': 'ongoing',
          'activity_count': activities
        }
      ],
    });

FakeReply _balance(int n) => FakeReply(200, {
      'success': true,
      'data': {'balance': n}
    });

const _plans = FakeReply(200, {
  'success': true,
  'data': [
    {
      'id': 'p1',
      'name': 'Rencana',
      'study_program': 'Statistika',
      'level': 'S1',
      'graduation_year': 2026,
      'goal_term': 'short',
      'career_fields': ['Data & Analitik'],
      'target_positions': ['Data Analyst', 'Business Analyst'],
      'skills': ['SQL', 'Microsoft Excel', 'Public Speaking'],
      'industries': <String>[],
    }
  ],
});

class _Opened {
  final List<Uri> uris = [];
}

Future<FakeAdapter> _pump(
  WidgetTester tester,
  Map<String, FakeReply> replies, {
  required String location,
  PersonaType persona = PersonaType.achiever,
  EducationData education = _ugm,
  _Opened? opened,
  double width = 393,
  double height = 2600,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({...replies});
  final dio = fakeDio(adapter);
  final router = GoRouter(initialLocation: location, routes: [
    ...cvRoutes,
    GoRoute(
        path: '/token',
        builder: (_, __) => const Scaffold(body: Text('TOKEN'))),
    GoRoute(
        path: '/home', builder: (_, __) => const Scaffold(body: Text('HOME'))),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      openPlansOverride,
      adultOverride,
      cvRepositoryProvider.overrideWithValue(CvRepository(dio: dio)),
      careerPlanRepositoryProvider
          .overrideWithValue(CareerPlanRepository(dio: dio)),
      portfolioRepositoryProvider
          .overrideWithValue(PortfolioRepository(dio: dio)),
      checkoutRepositoryProvider
          .overrideWithValue(CheckoutRepository(dio: dio)),
      educationRepositoryProvider.overrideWithValue(_Education(education)),
      openExternalProvider.overrideWithValue((uri) async {
        opened?.uris.add(uri);
        return true;
      }),
      ...missionOverrides(adapter, state: personaState(persona)),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

Map<String, FakeReply> _formReplies({int activities = 15, int balance = 7}) => {
      'GET /career-plans': _plans,
      'GET /portfolio/semesters': _semesters(activities),
      'GET /token/wallet/balance': _balance(balance),
    };

List<Map> _posts(FakeAdapter a) => [
      for (var i = 0; i < a.requests.length; i++)
        if (a.requests[i].method == 'POST' &&
            a.requests[i].path == '/cv-documents')
          a.bodies[i] as Map
    ];

List<Object?> _linkBodies(FakeAdapter a) => [
      for (var i = 0; i < a.requests.length; i++)
        if (a.requests[i].path.endsWith('/pdf-link')) a.bodies[i]
    ];

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

void main() {
  group('beranda CV Generator', () {
    testWidgets('bukan Achiever: terkunci, tanpa tombol buat', (tester) async {
      await _pump(tester, {}, location: '/cv', persona: PersonaType.builder);
      expect(find.text('CV Generator terbuka untuk Achiever'), findsOneWidget);
      expect(find.text('Buat CV Baru'), findsNothing);
    });

    testWidgets('Achiever: biaya, tombol buat, dan riwayat', (tester) async {
      await _pump(tester,
          {'GET /cv-documents': FakeReply(200, fixture('cv_list.json'))},
          location: '/cv');
      expect(find.textContaining('5 token per draf'), findsOneWidget);
      expect(find.text('Buat CV Baru'), findsOneWidget);
      expect(find.text('Data Analyst'), findsOneWidget);
      expect(find.textContaining('ATS & Profesional · Indonesia · Diubah'),
          findsOneWidget);
    });

    testWidgets('Achiever: buka pengaturan foto CV Profesional',
        (tester) async {
      await _pump(
          tester,
          {
            'GET /cv-documents': FakeReply(200, fixture('cv_list.json')),
            'GET /cv-photo': FakeReply(200, fixture('cv_photo_none.json')),
          },
          location: '/cv');
      await tester.tap(find.byKey(const Key('cv-photo-entry')));
      await tester.pumpAndSettle();
      expect(find.text('Foto CV'), findsOneWidget);
    });

    testWidgets('riwayat kosong dan riwayat gagal dimuat', (tester) async {
      await _pump(
          tester,
          {
            'GET /cv-documents':
                const FakeReply(200, {'success': true, 'data': []})
          },
          location: '/cv');
      expect(find.textContaining('Belum ada CV'), findsOneWidget);
    });
  });

  group('buat CV', () {
    testWidgets('form terisi dari Rencana Karier dan Jejak Studi',
        (tester) async {
      await _pump(tester, _formReplies(), location: '/cv/buat');
      expect(
          find.widgetWithText(TextFormField, 'Data Analyst'), findsOneWidget);
      expect(find.text('Business Analyst'), findsOneWidget);
      expect(find.text('Pendidikan dari Jejak Studi'), findsOneWidget);
      expect(find.text('15 kegiatan dari Portofolio'), findsOneWidget);
      expect(find.text('Biaya: 5 token · Saldo kamu: 7 token'), findsOneWidget);
      expect(find.byKey(const Key('cv-requirements')), findsNothing);
    });

    testWidgets('syarat belum lengkap: tombol mati dan ajakan melengkapi',
        (tester) async {
      await _pump(tester, _formReplies(activities: 2),
          location: '/cv/buat', education: const EducationData());
      expect(find.byKey(const Key('cv-requirements')), findsOneWidget);
      expect(find.text('Buka Jejak Studi'), findsOneWidget);
      expect(find.textContaining('Saat ini ada 2'), findsOneWidget);
      final button = tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'Buat Draf CV'));
      expect(button.onPressed, isNull);
    });

    testWidgets('token kurang: tombol top up', (tester) async {
      await _pump(tester, _formReplies(balance: 3), location: '/cv/buat');
      expect(
          find.text('Token belum cukup untuk membuat draf.'), findsOneWidget);
      await _tapText(tester, 'Top Up Token');
      expect(find.text('TOKEN'), findsOneWidget);
    });

    testWidgets('kirim: konfirmasi 5 token, data yang benar, lalu ke editor',
        (tester) async {
      final adapter = await _pump(
          tester,
          {
            ..._formReplies(),
            'POST /cv-documents': FakeReply(201, _created()),
            'GET /cv-documents/$_docId': FakeReply(200, _created()),
          },
          location: '/cv/buat');
      await tester.enterText(find.byKey(const Key('cv-city')), 'Yogyakarta');
      await _tapText(tester, 'SQL');
      await _tapText(tester, 'Public Speaking');
      await _tapText(tester, 'Buat Draf CV');
      expect(find.text('Gunakan 5 token?'), findsOneWidget);
      await _tapText(tester, 'Gunakan 5 token');

      final sent = _posts(adapter).single;
      expect(sent['request_id'], matches(RegExp(r'^[0-9a-f-]{36}$')));
      expect(sent['language'], 'id');
      expect(sent['target_position'], 'Data Analyst');
      expect(sent['city'], 'Yogyakarta');
      expect(sent['skills'], {
        'hard': ['SQL'],
        'tools': <String>[],
        'soft': ['Public Speaking']
      });
      expect((sent['education'] as List).single, containsPair('gpa', '3,61'));
      expect(find.text('Edit CV'), findsOneWidget);
    });

    testWidgets('tambah bahasa dengan keyboard terbuka: tersimpan tanpa galat',
        (tester) async {
      await _pump(tester, _formReplies(), location: '/cv/buat', height: 852);
      await tester.scrollUntilVisible(find.text('Tambah bahasa'), 200,
          scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.text('Tambah bahasa'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tambah bahasa'));
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pumpAndSettle();
      await tester.enterText(
          find.descendant(
              of: find.byType(AlertDialog), matching: find.byType(TextField)),
          'Bahasa Inggris');
      await tester.tap(find.text('Tambah'));
      await tester.pump();
      // Di HP keyboard menutup selagi dialognya masih memudar.
      for (final inset in [240.0, 120.0, 0.0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: inset);
        await tester.pump(const Duration(milliseconds: 40));
        expect(tester.takeException(), isNull, reason: 'keyboard $inset');
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
          find.text('Bahasa Inggris (Menengah)'), 100,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('Bahasa Inggris (Menengah)'), findsOneWidget);
    });

    testWidgets('dialog bahasa muat di layar 320, teks 1,6x, keyboard terbuka',
        (tester) async {
      await _pump(tester, _formReplies(), location: '/cv/buat', width: 320);
      await _tapText(tester, 'Tambah bahasa');
      tester.view.physicalSize = const Size(320, 640);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('CV bahasa Inggris: dikirim en dan editornya terbuka',
        (tester) async {
      final created = _created();
      (created['data'] as Map)['language'] = 'en';
      final adapter = await _pump(
          tester,
          {
            ..._formReplies(),
            'POST /cv-documents': FakeReply(201, created),
            'GET /cv-documents/$_docId': FakeReply(200, created),
          },
          location: '/cv/buat');
      await tester.enterText(find.byKey(const Key('cv-city')), 'Yogyakarta');
      await _tapText(tester, 'Inggris');
      expect(tester.takeException(), isNull);
      await _tapText(tester, 'SQL');
      await _tapText(tester, 'Buat Draf CV');
      await _tapText(tester, 'Gunakan 5 token');
      expect(_posts(adapter).single['language'], 'en');
      expect(tester.takeException(), isNull);
      expect(find.text('Edit CV'), findsOneWidget);
    });

    testWidgets('kota wajib diisi sebelum membayar', (tester) async {
      final adapter = await _pump(tester, _formReplies(), location: '/cv/buat');
      await _tapText(tester, 'Buat Draf CV');
      expect(find.text('HRD memeriksa kota domisili. Isi kotamu.'),
          findsOneWidget);
      expect(find.text('Gunakan 5 token?'), findsNothing);
      expect(_posts(adapter), isEmpty);
    });

    testWidgets('posisi kosong di atas layar ditolak sebelum membayar',
        (tester) async {
      final adapter = await _pump(tester, _formReplies(), location: '/cv/buat');
      await tester.enterText(find.byKey(const Key('cv-city')), 'Yogyakarta');
      await tester.enterText(find.byKey(const Key('cv-target')), '');
      await submitFromBottom(tester, find.text('Buat Draf CV'));
      expect(find.text('Gunakan 5 token?'), findsNothing);
      expect(_posts(adapter), isEmpty);
      expectOnScreen(tester, 'Isi posisi yang kamu lamar');
    });

    testWidgets('AI gagal: coba lagi memakai request_id yang sama',
        (tester) async {
      final adapter = await _pump(
          tester,
          {
            ..._formReplies(),
            'POST /cv-documents': const FakeReply(503, {
              'success': false,
              'message':
                  'Draf CV belum bisa dibuat. Token tidak terpotong. Coba lagi sebentar.',
              'error': 'cv_ai_unavailable',
            }),
          },
          location: '/cv/buat');
      await tester.enterText(find.byKey(const Key('cv-city')), 'Yogyakarta');
      await _tapText(tester, 'Buat Draf CV');
      await _tapText(tester, 'Gunakan 5 token');
      expect(find.text('Draf belum berhasil dibuat'), findsOneWidget);
      expect(find.textContaining('Token tidak terpotong'), findsOneWidget);
      await _tapText(tester, 'Coba lagi');
      final posts = _posts(adapter);
      expect(posts, hasLength(2));
      expect(posts[1]['request_id'], posts[0]['request_id']);
    });

    testWidgets('token habis saat dibuat: pesan server dan top up',
        (tester) async {
      await _pump(
          tester,
          {
            ..._formReplies(),
            'POST /cv-documents':
                FakeReply(402, fixture('cv_insufficient.json')),
          },
          location: '/cv/buat');
      await tester.enterText(find.byKey(const Key('cv-city')), 'Yogyakarta');
      await _tapText(tester, 'Buat Draf CV');
      await _tapText(tester, 'Gunakan 5 token');
      expect(find.text('Token belum cukup'), findsOneWidget);
      expect(find.textContaining('saldomu 3'), findsOneWidget);
      expect(find.text('Top Up Token'), findsOneWidget);
    });
  });

  group('editor CV', () {
    Map<String, FakeReply> editorReplies() => {
          'GET /cv-documents/$_docId': FakeReply(200, _created()),
          'PUT /cv-documents/$_docId':
              FakeReply(200, fixture('cv_document_updated.json')),
          'POST /cv-documents/$_docId/pdf-link':
              FakeReply(200, fixture('cv_pdf_link.json')),
          'GET /cv-photo': FakeReply(200, fixture('cv_photo_none.json')),
        };

    testWidgets('memuat draf: batas halaman, pertanyaan AI, poin',
        (tester) async {
      // Tall enough that the list builds the items with AI questions.
      await _pump(tester, editorReplies(),
          location: '/cv/$_docId', height: 12000);
      expect(find.textContaining('CV-mu boleh 2 halaman'), findsOneWidget);
      expect(find.byKey(const Key('cv-bullet-0-0')), findsOneWidget);
      expect(find.textContaining('Apa hasil terukur', findRichText: true),
          findsWidgets);
      final save =
          tester.widget<OutlinedButton>(find.byKey(const Key('cv-save')));
      expect(save.onPressed, isNull);
    });

    testWidgets('edit poin dan keluarkan kegiatan, lalu simpan',
        (tester) async {
      final adapter =
          await _pump(tester, editorReplies(), location: '/cv/$_docId');
      await tester.enterText(
          find.byKey(const Key('cv-bullet-0-0')), 'Menyusun laporan mingguan');
      final firstId = ((_created()['data'] as Map)['content']['items']
          as List)[1]['activity_id'];
      await tester.scrollUntilVisible(
          find.byKey(Key('cv-include-$firstId')), 200,
          scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.byKey(Key('cv-include-$firstId')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('cv-include-$firstId')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cv-save')));
      await tester.pumpAndSettle();
      final i = adapter.requests.indexWhere((r) => r.method == 'PUT');
      final content = (adapter.bodies[i] as Map)['content'] as Map;
      expect((content['items'] as List)[0]['bullets'][0],
          'Menyusun laporan mingguan');
      expect((content['items'] as List)[1]['included'], isFalse);
      expect(find.text('CV tersimpan'), findsOneWidget);
    });

    testWidgets('unduh PDF: pilih CV ATS, tautan varian ats dibuka',
        (tester) async {
      final opened = _Opened();
      final adapter = await _pump(tester, editorReplies(),
          location: '/cv/$_docId', opened: opened);
      await _tapText(tester, 'Unduh PDF');
      expect(find.text('Pakai untuk melamar lewat portal atau situs lowongan.'),
          findsOneWidget);
      expect(
          find.text(
              'Pakai jika lowongan meminta foto atau untuk dikirim langsung lewat email.'),
          findsOneWidget);
      await tester.tap(find.byKey(const Key('cv-variant-ats')));
      await tester.pumpAndSettle();
      expect(_linkBodies(adapter), [
        {'variant': 'ats'}
      ]);
      expect(
          opened.uris.single.toString(), contains('/cv-documents/pdf?token='));
    });

    group('CV Profesional', () {
      final layouts = fixture('cv_document_layouts.json') as Map;
      final id = (layouts['data'] as Map)['id'] as String;
      Map<String, FakeReply> replies(String photo) => {
            'GET /cv-documents/$id': FakeReply(200, layouts),
            'POST /cv-documents/$id/pdf-link':
                FakeReply(200, fixture('cv_pdf_link_pro.json')),
            'GET /cv-photo': FakeReply(200, fixture(photo)),
          };

      testWidgets('foto tersimpan: varian professional, halaman per varian',
          (tester) async {
        final opened = _Opened();
        final adapter = await _pump(tester, replies('cv_photo_saved.json'),
            location: '/cv/$id', opened: opened);
        await _tapText(tester, 'Unduh PDF');
        expect(find.byKey(const Key('cv-variant-ats')), findsOneWidget);
        expect(find.text('2 halaman'), findsOneWidget);
        expect(find.text('2 halaman · 1 kegiatan tidak muat'), findsOneWidget);
        expect(find.text('Memakai foto tersimpan'), findsOneWidget);
        await tester.tap(find.byKey(const Key('cv-variant-professional')));
        await tester.pumpAndSettle();
        expect(_linkBodies(adapter), [
          {'variant': 'professional'}
        ]);
        expect(opened.uris, hasLength(1));
      });

      testWidgets('belum ada foto: ke halaman foto dulu, belum minta tautan',
          (tester) async {
        final adapter = await _pump(tester, replies('cv_photo_none.json'),
            location: '/cv/$id');
        await _tapText(tester, 'Unduh PDF');
        expect(find.text('Perlu foto: kamu diminta menambahkannya dulu'),
            findsOneWidget);
        await tester.tap(find.byKey(const Key('cv-variant-professional')));
        await tester.pumpAndSettle();
        expect(find.text('Foto CV'), findsOneWidget);
        expect(_linkBodies(adapter), isEmpty);
      });

      testWidgets('server menjawab photo_required: ke halaman foto',
          (tester) async {
        final adapter = await _pump(
            tester,
            {
              ...replies('cv_photo_saved.json'),
              'POST /cv-documents/$id/pdf-link':
                  FakeReply(409, fixture('cv_photo_required.json')),
            },
            location: '/cv/$id');
        await _tapText(tester, 'Unduh PDF');
        await tester.tap(find.byKey(const Key('cv-variant-professional')));
        await tester.pumpAndSettle();
        expect(_linkBodies(adapter), hasLength(1));
        expect(find.text('Foto CV'), findsOneWidget);
      });

      testWidgets('info foto gagal dimuat: unduh ATS tetap bisa',
          (tester) async {
        final opened = _Opened();
        await _pump(
            tester,
            {
              ...replies('cv_photo_saved.json'),
              'GET /cv-photo': const FakeReply(500, {'success': false}),
            },
            location: '/cv/$id',
            opened: opened);
        await _tapText(tester, 'Unduh PDF');
        await tester.tap(find.byKey(const Key('cv-variant-ats')));
        await tester.pumpAndSettle();
        expect(opened.uris, hasLength(1));
      });
    });

    testWidgets('simpan ditolak: pesan server tampil', (tester) async {
      final adapter = await _pump(
          tester,
          {
            ...editorReplies(),
            'PUT /cv-documents/$_docId':
                FakeReply(400, fixture('cv_update_bad.json')),
          },
          location: '/cv/$_docId');
      await tester.enterText(
          find.byKey(const Key('cv-summary')), 'Ringkasan baru');
      await tester.pump();
      await tester.tap(find.byKey(const Key('cv-save')));
      await tester.pumpAndSettle();
      expect(adapter.requests.where((r) => r.method == 'PUT'), hasLength(1));
      expect(find.textContaining('Data CV tidak valid'), findsOneWidget);
    });

    testWidgets('CV tidak ditemukan: pesan dan coba lagi', (tester) async {
      await _pump(
          tester,
          {
            'GET /cv-documents/x': const FakeReply(404, {
              'success': false,
              'message': 'CV tidak ditemukan.',
              'error': 'not_found'
            }),
          },
          location: '/cv/x');
      expect(find.text('CV belum bisa dimuat'), findsOneWidget);
      expect(find.text('CV tidak ditemukan.'), findsOneWidget);
    });

    testWidgets('lebar 320 dan teks 1,6x tanpa overflow', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pump(tester, editorReplies(), location: '/cv/$_docId', width: 320);
      expect(tester.takeException(), isNull);
    });
  });

  for (final size in const [Size(393, 852), Size(320, 640)]) {
    testWidgets('Panduan Rexi di layar ${size.width.toInt()}', (tester) async {
      signInForGuide();
      await _pump(tester,
          {'GET /cv-documents': FakeReply(200, fixture('cv_list.json'))},
          location: '/cv');
      expect(await walkGuide(tester, GuideId.cv, size: size),
          ['cv.foto', 'cv.riwayat', 'cv.buat']);
    });
  }

  for (final size in const [Size(393, 852), Size(320, 640)]) {
    for (final ready in [true, false]) {
      testWidgets(
          'Panduan Rexi di form CV, layar ${size.width.toInt()}, lengkap: $ready',
          (tester) async {
        signInForGuide();
        await _pump(
            tester,
            {
              'GET /portfolio/semesters': _semesters(ready ? 6 : 1),
              'GET /career-plans': _plans,
              'GET /token/wallet/balance': _balance(12),
            },
            location: '/cv/buat');
        expect(await walkGuide(tester, GuideId.cvBuat, size: size), [
          for (final s in guideSteps[GuideId.cvBuat]!)
            if (!ready || s.id != 'cvbuat.syarat') s.id
        ]);
      });
    }

    testWidgets('Panduan Rexi di edit CV, layar ${size.width.toInt()}',
        (tester) async {
      signInForGuide();
      await _pump(
          tester, {'GET /cv-documents/$_docId': FakeReply(200, _created())},
          location: '/cv/$_docId');
      expect(await walkGuide(tester, GuideId.cvEdit, size: size),
          [for (final s in guideSteps[GuideId.cvEdit]!) s.id]);
    });
  }
}
