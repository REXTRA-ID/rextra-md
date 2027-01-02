import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/core/widgets/date_input_field.dart';
import 'package:rextra_app/core/utils/external_link.dart';
import 'package:rextra_app/features/auth/data/auth_service.dart';
import 'package:rextra_app/features/cv/data/cv_repository.dart';
import 'package:rextra_app/features/cv/presentation/cv_routes.dart';
import 'package:rextra_app/features/kenalidiri/data/career_profile_api.dart';
import 'package:rextra_app/features/kenalidiri/presentation/personality_result_page.dart';
import 'package:rextra_app/features/profil_studi/lengkapi_profil_page.dart';
import 'package:rextra_app/features/umur/age_info.dart';
import 'package:rextra_app/features/umur/ai_data_page.dart';
import 'package:rextra_app/features/umur/ai_gate.dart';

import 'support/adult.dart';
import 'support/fake_adapter.dart';

FakeReply me(String access, [String born = '']) => FakeReply(200, {
      'data': {
        'personal_info': {
          'study_complete': true,
          'study_status': 'mahasiswa',
          'institution': 'UGM',
          'semester': 3,
          'birth_date': born,
          'ai_access': access,
        }
      }
    });

Future<FakeAdapter> _pump(WidgetTester tester, FakeReply me,
    {FakeReply? save,
    FakeReply? consent,
    Widget Function(FakeAdapter)? page,
    List<RouteBase>? routes,
    String location = '/',
    Map<String, FakeReply> over = const {},
    List<Uri>? opened,
    Size size = const Size(393, 852),
    double text = 1}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final adapter = FakeAdapter({
    'GET /auth/me': me,
    if (save != null) 'PUT /auth/me/birth-date': save,
    if (consent != null) 'PUT /auth/me/ai-consent': consent,
    ...over,
  });
  final dio = fakeDio(adapter);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      ageRepositoryProvider.overrideWithValue(AgeRepository(dio: dio)),
      cvRepositoryProvider.overrideWithValue(CvRepository(dio: dio)),
      careerProfileApiProvider.overrideWithValue(CareerProfileApi(dio)),
      openExternalProvider.overrideWithValue((uri) async {
        opened?.add(uri);
        return true;
      }),
    ],
    child: MaterialApp.router(
        routerConfig: GoRouter(
            initialLocation: location,
            routes: routes ??
                [
                  GoRoute(
                      path: '/',
                      builder: (_, __) =>
                          page?.call(adapter) ??
                          const AiGate(
                              fallback: '/home',
                              child: Scaffold(body: Text('FITUR AI')))),
                  GoRoute(
                      path: '/home',
                      builder: (_, __) => const Scaffold(body: Text('HOME'))),
                ])),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

Iterable<Object?> _sent(FakeAdapter a, String method) sync* {
  for (var i = 0; i < a.requests.length; i++) {
    if (a.requests[i].method == method) yield a.bodies[i];
  }
}

void main() {
  final year = DateTime.now().year;

  test('umur dihitung sampai hari ulang tahun', () {
    final born = DateTime(2008, 12, 30);
    expect(ageOn(born, DateTime(2026, 12, 29)), 17);
    expect(ageOn(born, DateTime(2026, 12, 30)), 18);
    expect(apiDate(DateTime(2005, 3, 4)), '2005-03-04');
  });

  testWidgets('18 tahun ke atas langsung masuk', (tester) async {
    await _pump(tester, me('allowed', '2000-01-02'));
    expect(find.text('FITUR AI'), findsOneWidget);
  });

  testWidgets('server tidak menjawab: diteruskan, server yang memutuskan',
      (tester) async {
    await _pump(tester, const FakeReply.offline());
    expect(find.text('FITUR AI'), findsOneWidget);
  });

  testWidgets('di bawah 18: dijelaskan, tidak bisa lanjut', (tester) async {
    final opened = <Uri>[];
    await _pump(tester, me('age_restricted', '2009-03-05'), opened: opened);
    expect(find.text('FITUR AI'), findsNothing);
    expect(find.textContaining('mulai 5 Mar 2027'), findsOneWidget);
    expect(find.textContaining('tidak terpotong'), findsOneWidget);
    expect(find.byKey(const Key('tanggal-lahir')), findsNothing);
    await tester.tap(find.textContaining('Hubungi Bantuan'));
    expect(opened.single.host, 'wa.me');
    await tester.tap(find.text('Kembali'));
    await tester.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('belum ada tanggal lahir: ditanya sekali lalu lanjut',
      (tester) async {
    final a = await _pump(tester, me('birth_date_required'),
        save: me('allowed', '${year - 18}-01-15'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Tanggal lahir wajib diisi'), findsOneWidget);
    expect(_sent(a, 'PUT'), isEmpty);
    await pickBirthDate(tester, year - 18);
    expect(find.textContaining('Umurmu 1'), findsOneWidget);
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(_sent(a, 'PUT').single, {'birth_date': '${year - 18}-01-15'});
    expect(find.text('FITUR AI'), findsOneWidget);
  });

  testWidgets('belum setuju: dijelaskan dulu, setuju lalu lanjut',
      (tester) async {
    final a = await _pump(tester, me('consent_required', '2000-01-02'),
        consent: me('allowed', '2000-01-02'));
    expect(find.text('FITUR AI'), findsNothing);
    expect(find.textContaining('Rextra AI'), findsOneWidget);
    expect(find.textContaining('penyedia AI pihak ketiga'), findsOneWidget);
    expect(find.textContaining('Gemini'), findsNothing);
    expect(find.text('Yang dikirim'), findsOneWidget);
    expect(find.text('Yang tidak dikirim'), findsOneWidget);
    expect(_sent(a, 'PUT'), isEmpty);
    await tester.ensureVisible(find.text('Setuju dan lanjut'));
    await tester.tap(find.text('Setuju dan lanjut'));
    await tester.pumpAndSettle();
    expect(_sent(a, 'PUT').single, {'agree': true});
    expect(find.text('FITUR AI'), findsOneWidget);
  });

  testWidgets('nanti saja: tidak ada yang disimpan', (tester) async {
    final a = await _pump(tester, me('consent_required', '2000-01-02'));
    await tester.ensureVisible(find.text('Nanti saja'));
    await tester.tap(find.text('Nanti saja'));
    await tester.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
    expect(_sent(a, 'PUT'), isEmpty);
  });

  testWidgets('persetujuan gagal tersimpan: tetap di halaman', (tester) async {
    await _pump(tester, me('consent_required', '2000-01-02'),
        consent: const FakeReply.offline());
    await tester.ensureVisible(find.text('Setuju dan lanjut'));
    await tester.tap(find.text('Setuju dan lanjut'));
    await tester.pumpAndSettle();
    expect(find.textContaining('belum tersimpan'), findsOneWidget);
    expect(find.text('FITUR AI'), findsNothing);
  });

  testWidgets('tanggal lahir, lalu persetujuan, lalu tujuan semula',
      (tester) async {
    final a = await _pump(tester, me('birth_date_required'),
        save: me('consent_required', '${year - 18}-01-15'),
        consent: me('allowed', '${year - 18}-01-15'));
    await pickBirthDate(tester, year - 18);
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('FITUR AI'), findsNothing);
    await tester.ensureVisible(find.text('Setuju dan lanjut'));
    await tester.tap(find.text('Setuju dan lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('FITUR AI'), findsOneWidget);
    expect(_sent(a, 'PUT'), hasLength(2));
  });

  testWidgets('profil publik tidak memerlukan persetujuan AI', (tester) async {
    bool? ok;
    await _pump(tester, me('consent_required', '2000-01-02'),
        page: (_) => Consumer(
            builder: (context, ref, __) => TextButton(
                onPressed: () async => ok = await ensureAiAccess(context, ref,
                    copy: AgeCopy.publicProfile),
                child: const Text('Bagikan'))));
    await tester.tap(find.text('Bagikan'));
    await tester.pumpAndSettle();
    expect(ok, isTrue);
  });

  group('Fitur AI dan datamu', () {
    testWidgets('yang sudah setuju bisa menarik persetujuan', (tester) async {
      final a = await _pump(tester, me('allowed', '2000-01-02'),
          page: (_) => const AiDataPage(),
          consent: me('consent_required', '2000-01-02'));
      expect(find.text('Kamu sudah setuju'), findsOneWidget);
      await tester.ensureVisible(find.text('Tarik persetujuan'));
      await tester.tap(find.text('Tarik persetujuan'));
      await tester.pumpAndSettle();
      expect(_sent(a, 'PUT'), isEmpty);
      await tester.ensureVisible(find.text('Ya, tarik persetujuan'));
      await tester.tap(find.text('Ya, tarik persetujuan'));
      await tester.pumpAndSettle();
      expect(_sent(a, 'PUT').single, {'agree': false});
      expect(find.text('Kamu belum setuju'), findsOneWidget);
      expect(find.text('Setuju'), findsOneWidget);
    });

    testWidgets('gagal dimuat bisa dicoba lagi', (tester) async {
      await _pump(tester, const FakeReply.offline(),
          page: (_) => const AiDataPage());
      expect(find.text('Coba lagi'), findsOneWidget);
      expect(find.text('Tarik persetujuan'), findsNothing);
    });

    for (final (access, text) in [
      ('age_restricted', 'untuk usia 18 tahun'),
      ('birth_date_required', 'tanggal lahir'),
    ]) {
      testWidgets(access, (tester) async {
        await _pump(tester, me(access, '2012-01-01'),
            page: (_) => const AiDataPage());
        expect(find.textContaining(text), findsWidgets);
        expect(find.text('Setuju'), findsNothing);
        expect(find.text('Tarik persetujuan'), findsNothing);
      });
    }
  });

  testWidgets('umur di bawah 18 tahun bisa dipilih, supaya tidak dikarang',
      (tester) async {
    await _pump(tester, me('birth_date_required'));
    final field = tester.widget<DateInputField>(find.byType(DateInputField));
    final now = DateTime.now();
    expect(field.lastDate, DateTime(now.year - 5, now.month, now.day));
  });

  testWidgets('ternyata di bawah 18 setelah diisi', (tester) async {
    await _pump(tester, me('birth_date_required'),
        save: me('age_restricted', '${year - 16}-01-15'));
    await pickBirthDate(tester, year - 16);
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('mulai 15 Jan ${year + 2}'), findsOneWidget);
    expect(find.text('FITUR AI'), findsNothing);
  });

  testWidgets('gagal menyimpan: isian tetap dan bisa dicoba lagi',
      (tester) async {
    await _pump(tester, me('birth_date_required'),
        save: const FakeReply.offline());
    await pickBirthDate(tester, year - 18);
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('belum tersimpan'), findsOneWidget);
    expect(find.text('15-01-${year - 18}'), findsOneWidget);
    expect(find.text('Simpan'), findsOneWidget);
  });

  for (final path in ['/cv/buat', '/cv/x/lowongan/y/versi']) {
    testWidgets('$path tertutup sebelum mengisi form', (tester) async {
      final a = await _pump(tester, me('age_restricted', '2012-01-01'),
          routes: cvRoutes, location: path);
      expect(find.textContaining('untuk usia 18 tahun'), findsOneWidget);
      expect(a.requests.map((r) => r.path), ['/auth/me']);
    });
  }

  testWidgets('kualitas CV terbuka, hanya penilaian AI yang tertutup',
      (tester) async {
    final a = await _pump(tester, me('age_restricted', '2012-01-01'),
        routes: cvRoutes,
        location: '/cv/x/kualitas',
        size: const Size(393, 4000),
        over: {
          'GET /cv-documents/x/score':
              FakeReply(200, fixture('cv_score_before.json')),
        });
    await tester.tap(find.byKey(const Key('cv-review')));
    await tester.pumpAndSettle();
    expect(find.textContaining('untuk usia 18 tahun'), findsOneWidget);
    await tester.tap(find.text('Kembali'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cv-review')), findsOneWidget);
    expect(_sent(a, 'POST'), isEmpty);
  });

  testWidgets('Ikigai tidak dibuka dan token tidak dipakai', (tester) async {
    final a = await _pump(tester, me('age_restricted', '2012-01-01'),
        size: const Size(393, 6000),
        page: (_) => const PersonalityResultPage(token: 'tok'),
        over: {
          'GET /career-profile/session/tok': FakeReply(200, {
            ...fixture('session_state.json') as Map,
            'session_token': 'tok',
            'status': 'riasec_completed',
          }),
          'GET /career-profile/riasec/result/tok':
              FakeReply(200, fixture('riasec_result.json')),
          'GET /career-profile/result/personality/tok':
              FakeReply(200, fixture('personality.json')),
        });
    await tester.tap(find.text('Buka Ikigai · 3 token'));
    await tester.pumpAndSettle();
    expect(find.textContaining('untuk usia 18 tahun'), findsOneWidget);
    expect(_sent(a, 'POST'), isEmpty);
  });

  group('Lengkapi Profil', () {
    Widget page(FakeAdapter a) => LengkapiProfilPage(
        auth: AuthService(dio: fakeDio(a)),
        age: AgeRepository(dio: fakeDio(a)),
        next: '/home');
    const ok = {
      'PUT /auth/me/study': FakeReply(200, {'success': true})
    };

    testWidgets('menanyakan tanggal lahir yang belum ada', (tester) async {
      final a = await _pump(tester, me('birth_date_required'),
          page: page,
          over: ok,
          save: me('allowed', '${year - 18}-01-15'),
          size: const Size(393, 1400));
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.text('Tanggal lahir wajib diisi'), findsOneWidget);
      await pickBirthDate(tester, year - 18);
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(_sent(a, 'PUT').first, {'birth_date': '${year - 18}-01-15'});
      expect(_sent(a, 'PUT'), hasLength(2));
      expect(find.text('HOME'), findsOneWidget);
    });

    testWidgets('yang sudah ada hanya ditampilkan', (tester) async {
      final a = await _pump(tester, me('allowed', '2005-03-04'),
          page: page, over: ok, size: const Size(393, 1400));
      expect(find.textContaining('04-03-2005'), findsOneWidget);
      expect(find.byKey(const Key('tanggal-lahir')), findsNothing);
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(_sent(a, 'PUT'), hasLength(1));
    });
  });

  for (final access in [
    'birth_date_required',
    'age_restricted',
    'consent_required'
  ]) {
    testWidgets('layar 320 dengan teks 1,6×: $access', (tester) async {
      await _pump(tester, me(access, '2012-01-01'),
          size: const Size(320, 640), text: 1.6);
      expect(tester.takeException(), isNull);
    });
  }
}
