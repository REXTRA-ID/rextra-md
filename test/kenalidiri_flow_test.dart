import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/jejakstudi/presentation/providers/jejak_studi_provider.dart';
import 'package:rextra_app/features/kenalidiri/data/career_profile_api.dart';
import 'package:rextra_app/features/kenalidiri/kenalidiri_controller.dart';
import 'package:rextra_app/features/kenalidiri/presentation/ikigai_test_page.dart';
import 'package:rextra_app/features/kenalidiri/presentation/kenalidiri_pages.dart';
import 'package:rextra_app/features/kenalidiri/presentation/profession_picker_page.dart';
import 'package:rextra_app/features/kenalidiri/presentation/personality_result_page.dart';
import 'package:rextra_app/features/kenalidiri/presentation/riasec_test_page.dart';
import 'package:rextra_app/features/persona/data/persona_repository.dart';
import 'package:rextra_app/features/persona/domain/persona_models.dart';
import 'package:rextra_app/features/persona/presentation/providers/persona_provider.dart';

import 'support/adult.dart';
import 'support/fake_adapter.dart';
import 'support/open_plans.dart';
import 'support/fixed_persona.dart';

class _FakeMissions extends PersonaRepository {
  final List<String> completed = [];
  @override
  Future<PersonaTransition?> completeMission(String missionKey) async {
    completed.add(missionKey);
    return null;
  }
}

const _token = 'tok';

Map<String, FakeReply> _base({int balance = 0}) => {
      'GET /token/wallet/balance': FakeReply(200, {
        'success': true,
        'data': {'balance': balance}
      }),
      'GET /kenali-diri/history': const FakeReply(200, {'data': []}),
    };

Future<FakeAdapter> _pump(
  WidgetTester tester,
  String location,
  Map<String, FakeReply> replies, {
  _FakeMissions? missions,
  bool realIkigai = false,
  bool realRiasec = true,
  PersonaType persona = PersonaType.pathfinder,
}) async {
  tester.view.physicalSize = const Size(393 * 3, 852 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  Widget page(String t) => Scaffold(body: Text(t));
  final router = GoRouter(initialLocation: location, routes: [
    GoRoute(path: '/kenali', builder: (_, __) => page('HOME')),
    GoRoute(
        path: '/kenali/info', builder: (_, __) => const KenaliDiriInfoPage()),
    GoRoute(
        path: '/kenali/fit-check/pick',
        builder: (_, __) => const ProfessionPickerPage()),
    GoRoute(
        path: '/kenali/riasec/:token',
        builder: (_, s) => realRiasec
            ? RiasecTestPage(token: s.pathParameters['token']!)
            : page('RIASEC ${s.pathParameters['token']}')),
    GoRoute(
        path: '/kenali/result/personality/:token',
        builder: (_, s) =>
            PersonalityResultPage(token: s.pathParameters['token']!)),
    GoRoute(
        path: '/kenali/result/fit-check/:token',
        builder: (_, s) => page('FIT ${s.pathParameters['token']}')),
    GoRoute(
        path: '/kenali/ikigai/:token',
        builder: (_, s) => realIkigai
            ? IkigaiTestPage(token: s.pathParameters['token']!)
            : page('IKIGAI ${s.pathParameters['token']}')),
    GoRoute(
        path: '/kamus-karier/:slug/kecocokan',
        builder: (_, s) => page('KAMUS FIT ${s.pathParameters['slug']}')),
    GoRoute(
        path: '/kenali/result/recommendation/:token',
        builder: (_, s) => page('REC ${s.pathParameters['token']}')),
  ]);
  final adapter = FakeAdapter(replies);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      openPlansOverride,
      adultOverride,
      personaProvider.overrideWith(
          (ref) => FixedPersona(personaState(persona, education: true))),
      careerProfileApiProvider
          .overrideWithValue(CareerProfileApi(fakeDio(adapter))),
      jejakPersonaRepositoryProvider
          .overrideWithValue(missions ?? _FakeMissions()),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

Map<String, FakeReply> _riasecReplies() => {
      ..._base(),
      'GET /career-profile/session/$_token':
          FakeReply(200, fixture('session_state.json')),
      'GET /career-profile/riasec/questions':
          FakeReply(200, fixture('riasec_questions.json')),
      'POST /career-profile/riasec/submit':
          FakeReply(200, fixture('riasec_submit.json')),
    };

Future<void> _answer(WidgetTester tester, int number, int value) async {
  final f = find.byKey(ValueKey('q$number-$value'));
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pump();
}

Future<void> _tapButton(WidgetTester tester, String label) async {
  final f = find.widgetWithText(ElevatedButton, label);
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.scrollUntilVisible(find.byType(TextField), 200,
      scrollable: find.byType(Scrollable).first);
  await tester.enterText(find.byType(TextField), text);
  await tester.pump();
}

bool _enabled(WidgetTester tester, String label) =>
    tester
        .widget<ElevatedButton>(find.widgetWithText(ElevatedButton, label))
        .onPressed !=
    null;

void main() {
  group('routeForSession', () {
    test('memetakan status sesi ke halaman', () {
      expect(routeForSession('riasec_ongoing', 'RECOMMENDATION', 't'),
          '/kenali/riasec/t');
      expect(routeForSession('riasec_completed', 'RECOMMENDATION', 't'),
          '/kenali/result/personality/t');
      expect(routeForSession('ikigai_ongoing', 'RECOMMENDATION', 't'),
          '/kenali/ikigai/t');
      expect(routeForSession('completed', 'RECOMMENDATION', 't'),
          '/kenali/result/recommendation/t');
      expect(routeForSession('completed', 'FIT_CHECK', 't'),
          '/kenali/result/fit-check/t');
      expect(routeForSession('cancelled', 'RECOMMENDATION', 't'), isNull);
    });
  });

  group('RIASEC', () {
    testWidgets('soal pertama mengikuti question_ids[0]', (tester) async {
      await _pump(tester, '/kenali/riasec/$_token', _riasecReplies());
      await _tapButton(tester, 'Lanjutkan');
      expect(find.text('Soal ke 1 dari 72'), findsOneWidget);
      // question_ids[0] == 25
      expect(
          find.text(
              'Saya senang mendesain tampilan antarmuka digital (UI/UX) yang menarik dan mudah digunakan'),
          findsOneWidget);
    });

    testWidgets(
        'kirim baru aktif setelah 72 jawaban; Sangat Setuju = 5; misi ditandai',
        (tester) async {
      final missions = _FakeMissions();
      final adapter = await _pump(
          tester, '/kenali/riasec/$_token', _riasecReplies(),
          missions: missions);
      await _tapButton(tester, 'Lanjutkan');

      final ids = (fixture('session_state.json') as Map)['question_ids']
          as List<dynamic>;
      for (var page = 0; page < 6; page++) {
        final pageIds = ids.skip(page * 12).take(12).cast<int>().toList();
        for (var i = 0; i < pageIds.length; i++) {
          final last = page == 5 && i == pageIds.length - 1;
          if (last) {
            expect(_enabled(tester, 'Kirim Jawaban'), isFalse);
          }
          await _answer(tester, pageIds[i], 5);
        }
        if (page < 5) {
          await _tapButton(tester, 'Bagian Berikutnya');
        }
      }
      expect(_enabled(tester, 'Kirim Jawaban'), isTrue);
      adapter.replies['GET /career-profile/session/$_token'] =
          const FakeReply(200, {
        'session_token': _token,
        'test_goal': 'RECOMMENDATION',
        'status': 'riasec_completed',
        'question_ids': [],
        'ikigai_unlocked': false,
      });
      await _tapButton(tester, 'Kirim Jawaban');

      final submit = adapter.requests
          .lastWhere((r) => r.path == '/career-profile/riasec/submit');
      final responses = (submit.data as Map)['responses'] as List;
      expect(responses, hasLength(72));
      expect(responses.every((r) => (r as Map)['answer_value'] == 5), isTrue);
      expect(missions.completed, ['career_recommendation_tried']);
      expect(find.byType(PersonalityResultPage), findsOneWidget);
    });
  });

  group('buka Ikigai', () {
    Map<String, FakeReply> personalityReplies(int balance) => {
          ..._base(balance: balance),
          'GET /career-profile/session/$_token': const FakeReply(200, {
            'session_token': _token,
            'test_goal': 'RECOMMENDATION',
            'status': 'riasec_completed',
            'question_ids': [],
            'ikigai_unlocked': false,
          }),
          'GET /career-profile/riasec/result/$_token':
              FakeReply(200, fixture('riasec_submit.json')),
          'GET /career-profile/result/personality/$_token':
              FakeReply(200, fixture('personality.json')),
          'POST /career-profile/ikigai/start':
              FakeReply(200, fixture('ikigai_start.json')),
        };

    testWidgets(
        'saldo 2: server menolak dengan 402, sheet Tambah token terbuka',
        (tester) async {
      final replies = personalityReplies(2);
      replies['POST /career-profile/ikigai/start'] =
          FakeReply(402, fixture('error_402_insufficient.json'));
      final adapter =
          await _pump(tester, '/kenali/result/personality/$_token', replies);
      expect(find.text('Saldo tokenmu: 2'), findsOneWidget);
      await _tapButton(tester, 'Buka Ikigai · 3 token');
      expect(find.text('Tambah token'), findsOneWidget);
      expect(
          adapter.requests
              .where((r) => r.path == '/career-profile/ikigai/start'),
          hasLength(1));
    });

    testWidgets('sesi selesai: kartu mengarah ke rekomendasi, bukan Ikigai',
        (tester) async {
      final replies = personalityReplies(2);
      replies['GET /career-profile/session/$_token'] = const FakeReply(200, {
        'session_token': _token,
        'test_goal': 'RECOMMENDATION',
        'status': 'completed',
        'question_ids': [],
        'ikigai_unlocked': true,
      });
      await _pump(tester, '/kenali/result/personality/$_token', replies);
      expect(find.text('Lanjutkan ke Ikigai'), findsNothing);
      expect(find.text('Hasil Ikigai sudah siap'), findsOneWidget);
      await _tapButton(tester, 'Lihat Rekomendasi Profesi');
      expect(find.text('REC $_token'), findsOneWidget);
    });

    testWidgets('saldo lama 2 tapi token sudah ditambah: Ikigai tetap terbuka',
        (tester) async {
      await _pump(
          tester, '/kenali/result/personality/$_token', personalityReplies(2));
      await _tapButton(tester, 'Buka Ikigai · 3 token');
      expect(find.text('IKIGAI $_token'), findsOneWidget);
    });

    testWidgets('saldo 5: dua ketukan cepat hanya memanggil startIkigai sekali',
        (tester) async {
      final adapter = await _pump(
          tester, '/kenali/result/personality/$_token', personalityReplies(5));
      final f = find.widgetWithText(ElevatedButton, 'Buka Ikigai · 3 token');
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.tap(f, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(
          adapter.requests
              .where((r) => r.path == '/career-profile/ikigai/start'),
          hasLength(1));
      expect(find.text('IKIGAI $_token'), findsOneWidget);
    });
  });

  group('Ikigai', () {
    Map<String, FakeReply> ikigaiReplies(List<String> done) => {
          ..._base(balance: 2),
          'GET /career-profile/session/$_token': FakeReply(200, {
            'session_token': _token,
            'test_goal': 'RECOMMENDATION',
            'status': 'ikigai_ongoing',
            'question_ids': [],
            'ikigai_unlocked': true,
            'ikigai_dimensions_completed': done,
          }),
          'GET /career-profile/ikigai/content/$_token':
              FakeReply(200, fixture('ikigai_content.json')),
          'GET /career-profile/ikigai/dimensions':
              FakeReply(200, fixture('ikigai_dimensions.json')),
          'POST /career-profile/ikigai/submit-dimension':
              FakeReply(200, fixture('ikigai_submit_dimension.json')),
        };

    Future<FakeAdapter> open(WidgetTester tester, List<String> done) async {
      final a = await _pump(
          tester, '/kenali/ikigai/$_token', ikigaiReplies(done),
          realIkigai: true);
      await _tapButton(tester, 'Lanjutkan');
      return a;
    }

    List<RequestOptionsLike> submits(FakeAdapter a) => a.requests
        .where((r) => r.path == '/career-profile/ikigai/submit-dimension')
        .map((r) => RequestOptionsLike(r.data as Map))
        .toList();

    testWidgets('melanjutkan dari dimensi pertama yang belum dijawab',
        (tester) async {
      await open(tester, ['what_you_love']);
      expect(find.text('Soal ke 2 dari 4'), findsOneWidget);
    });

    testWidgets('opsi profesi diawali nama profesi', (tester) async {
      await open(tester, []);
      expect(find.text('Soal ke 1 dari 4'), findsOneWidget);
      expect(find.text('Backend Systems Architect'), findsOneWidget);
      expect(find.text('Lainnya – Tulis Sendiri'), findsOneWidget);
    });

    testWidgets('Lainnya: isian wajib minimal, lalu terkirim tanpa profesi',
        (tester) async {
      final a = await open(tester, []);
      await tester.ensureVisible(find.text('Lainnya – Tulis Sendiri'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lainnya – Tulis Sendiri'));
      await tester.pumpAndSettle();
      expect(find.text('Ceritakan preferensimu'), findsOneWidget);
      await _type(tester, 'pendek');
      await _tapButton(tester, 'Lanjut');
      expect(find.textContaining('minimal'), findsWidgets);
      expect(submits(a), isEmpty);

      await _type(
          tester, 'Saya paling semangat saat merapikan data yang berantakan.');
      await _tapButton(tester, 'Lanjut');
      expect(submits(a), hasLength(1));
      expect(submits(a).single.body['selected_profession_ids'], isEmpty);
      expect(submits(a).single.body['dimension_name'], 'what_you_love');
      expect(find.text('Soal ke 2 dari 4'), findsOneWidget);
    });

    testWidgets('pesan galat panjang utuh, dan muat saat keyboard terbuka',
        (tester) async {
      const pesan =
          'Layanan sedang sibuk dan belum bisa menyimpan jawabanmu. Coba lagi beberapa saat lagi, jawabanmu tetap ada di layar ini.';
      final a = await open(tester, []);
      a.replies['POST /career-profile/ikigai/submit-dimension'] =
          const FakeReply(500, {'success': false, 'message': pesan});
      await tester.ensureVisible(find.text('Lainnya – Tulis Sendiri'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lainnya – Tulis Sendiri'));
      await tester.pumpAndSettle();
      await _type(
          tester, 'Saya paling semangat saat merapikan data yang berantakan.');
      await _tapButton(tester, 'Lanjut');

      tester.view.physicalSize = const Size(320 * 2, 700 * 2);
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      bool terpotong() => tester
          .renderObject<RenderParagraph>(find.descendant(
              of: find.text(pesan), matching: find.byType(RichText)))
          .didExceedMaxLines;
      expect(tester.takeException(), isNull);
      expect(terpotong(), isFalse);
      expect(tester.getSize(find.text(pesan)).height, greaterThan(60));

      tester.view.viewInsets = const FakeViewPadding(bottom: 600);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Coba lagi').hitTestable(), findsOneWidget);
    });

    testWidgets(
        'gagal di dimensi terakhir: Coba lagi mengirim ulang, lalu selesai',
        (tester) async {
      final a = await open(tester, [
        'what_you_love',
        'what_you_are_good_at',
        'what_the_world_needs',
      ]);
      expect(find.text('Soal ke 4 dari 4'), findsOneWidget);
      a.replies['POST /career-profile/ikigai/submit-dimension'] =
          const FakeReply(500, {
        'success': false,
        'message':
            'Gagal menghitung rekomendasimu. Kirim lagi jawaban terakhir untuk mencoba ulang.'
      });
      await tester.ensureVisible(find.text('Backend Systems Architect'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Backend Systems Architect'));
      await tester.pumpAndSettle();
      expect(find.text('Mengapa Sesuai untukmu?'), findsOneWidget);
      await _type(
          tester, 'Saya ingin dibayar untuk merancang sistem yang andal.');
      await _tapButton(tester, 'Selesai');
      expect(find.text('Coba lagi'), findsOneWidget);
      expect(find.text('Saya ingin dibayar untuk merancang sistem yang andal.'),
          findsOneWidget);

      a.replies['POST /career-profile/ikigai/submit-dimension'] =
          FakeReply(200, fixture('ikigai_completion.json'));
      await _tapButton(tester, 'Coba lagi');
      expect(submits(a), hasLength(2));
      expect(submits(a).last.body['selected_profession_ids'], [7]);
      expect(find.text('Berhasil Dituntaskan!'), findsOneWidget);
      await _tapButton(tester, 'Lihat Hasil');
      expect(find.text('REC $_token'), findsOneWidget);
    });
  });

  group('Ikigai selesai di server', () {
    testWidgets('jawaban terakhir gagal terkirim tapi sesi sudah selesai',
        (tester) async {
      final replies = {
        ..._base(balance: 0),
        'GET /career-profile/session/$_token': const FakeReply(200, {
          'session_token': _token,
          'test_goal': 'RECOMMENDATION',
          'status': 'ikigai_ongoing',
          'question_ids': [],
          'ikigai_unlocked': true,
          'ikigai_dimensions_completed': [
            'what_you_love',
            'what_you_are_good_at',
            'what_the_world_needs',
          ],
        }),
        'GET /career-profile/ikigai/content/$_token':
            FakeReply(200, fixture('ikigai_content.json')),
        'GET /career-profile/ikigai/dimensions':
            FakeReply(200, fixture('ikigai_dimensions.json')),
        'POST /career-profile/ikigai/submit-dimension': const FakeReply(502, {
          'success': false,
          'message': 'Layanan Kenali Diri mengalami gangguan.'
        }),
      };
      final a = await _pump(tester, '/kenali/ikigai/$_token', replies,
          realIkigai: true);
      await _tapButton(tester, 'Lanjutkan');
      await tester.ensureVisible(find.text('Backend Systems Architect'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Backend Systems Architect'));
      await tester.pumpAndSettle();
      await _type(
          tester, 'Saya ingin dibayar untuk merancang sistem yang andal.');
      // The server finished scoring; only the reply was lost.
      a.replies['GET /career-profile/session/$_token'] = const FakeReply(200, {
        'session_token': _token,
        'test_goal': 'RECOMMENDATION',
        'status': 'completed',
        'question_ids': [],
        'ikigai_unlocked': true,
      });
      await _tapButton(tester, 'Selesai');
      expect(find.text('Berhasil Dituntaskan!'), findsOneWidget);
      expect(find.text('Coba lagi'), findsNothing);
    });
  });

  group('mulai tes', () {
    Map<String, FakeReply> startReplies() => {
          ..._base(),
          'POST /career-profile/recommendation/start':
              FakeReply(200, fixture('start_recommendation.json')),
          'POST /career-profile/fit-check/start':
              FakeReply(200, fixture('start_fit_check.json')),
          'GET /jelajah-profesi/professions':
              FakeReply(200, fixture('professions_search.json')),
        };
    int calls(FakeAdapter a, String path) =>
        a.requests.where((r) => r.path == path).length;

    testWidgets('Pathfinder: langsung rekomendasi tanpa sheet', (tester) async {
      final a = await _pump(tester, '/kenali/info', startReplies(),
          realRiasec: false);
      await tester.tap(find.text('Mulai Kenali Diri'));
      await tester.pumpAndSettle();
      expect(find.text('Apa tujuan tesmu?'), findsNothing);
      expect(calls(a, '/career-profile/recommendation/start'), 1);
      expect(find.textContaining('RIASEC '), findsOneWidget);
    });

    testWidgets('Builder: sheet tujuan, cek kecocokan, pilih profesi 7',
        (tester) async {
      final a = await _pump(tester, '/kenali/info', startReplies(),
          realRiasec: false, persona: PersonaType.builder);
      await tester.tap(find.text('Mulai Kenali Diri'));
      await tester.pumpAndSettle();
      expect(find.text('Apa tujuan tesmu?'), findsOneWidget);
      expect(find.text('RIASEC + Ikigai'), findsOneWidget);
      expect(calls(a, '/career-profile/recommendation/start'), 0);

      await tester.tap(find.text('Cek kecocokan dengan profesi targetku'));
      await tester.pumpAndSettle();
      expect(find.text('Cari profesi digital…'), findsOneWidget);
      expect(_enabled(tester, 'Mulai Tes'), isFalse);

      await tester.enterText(find.byType(TextField), 'backend');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      final search =
          a.requests.lastWhere((r) => r.path == '/jelajah-profesi/professions');
      expect(search.queryParameters['search'], 'backend');

      await tester.tap(find.text('Backend Systems Architect'));
      await tester.pumpAndSettle();
      expect(_enabled(tester, 'Mulai Tes'), isTrue);
      await _tapButton(tester, 'Mulai Tes');
      final start = a.requests
          .singleWhere((r) => r.path == '/career-profile/fit-check/start');
      expect((start.data as Map)['target_profession_id'], 7);
      expect(find.textContaining('RIASEC '), findsOneWidget);
    });

    testWidgets('Builder memilih rekomendasi: mulai rekomendasi',
        (tester) async {
      final a = await _pump(tester, '/kenali/info', startReplies(),
          realRiasec: false, persona: PersonaType.achiever);
      await tester.tap(find.text('Mulai Kenali Diri'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dapatkan rekomendasi profesi'));
      await tester.pumpAndSettle();
      expect(calls(a, '/career-profile/recommendation/start'), 1);
    });
  });

  group('sudah pernah tes', () {
    Map<String, Object?> entry(int id, String goal, String status,
            {String? code}) =>
        {
          'id': id,
          'status': status == 'completed' ? 'completed' : 'ongoing',
          'started_at': '2026-12-2${id}T08:00:00Z',
          'session_token': 'lama$id',
          'test_goal': goal,
          'session_status': status,
          'riasec_code': code,
        };
    Map<String, FakeReply> replies(List<Object?> history) => {
          ..._base(),
          'GET /kenali-diri/history': FakeReply(200, history),
          'POST /career-profile/recommendation/start':
              FakeReply(200, fixture('start_recommendation.json')),
          'POST /career-profile/fit-check/start':
              FakeReply(200, fixture('start_fit_check.json')),
          'GET /jelajah-profesi/professions':
              FakeReply(200, fixture('professions_search.json')),
          for (final id in [1, 2, 3]) ...{
            'GET /career-profile/session/lama$id': FakeReply(200, {
              'session_token': 'lama$id',
              'test_goal': 'RECOMMENDATION',
              'status': 'riasec_completed',
              'question_ids': <int>[],
              'ikigai_unlocked': false,
            }),
          },
        };
    int starts(FakeAdapter a) => a.requests
        .where((r) =>
            r.path == '/career-profile/recommendation/start' ||
            r.path == '/career-profile/fit-check/start')
        .length;
    bool asked(FakeAdapter a, String path) =>
        a.requests.any((r) => r.path == path);

    Future<FakeAdapter> begin(WidgetTester tester, List<Object?> history,
        {PersonaType persona = PersonaType.pathfinder}) async {
      final a = await _pump(tester, '/kenali/info', replies(history),
          realRiasec: false, persona: persona);
      await tester.tap(find.text('Mulai Kenali Diri'));
      await tester.pumpAndSettle();
      return a;
    }

    Future<void> pickProfession(WidgetTester tester) async {
      await tester.tap(find.text('Cek kecocokan dengan profesi targetku'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Backend Systems Architect'));
      await tester.pumpAndSettle();
      await _tapButton(tester, 'Mulai Tes');
    }

    testWidgets('RIASEC selesai: ditanya dulu, lanjut membuka hasil lama',
        (tester) async {
      final a = await begin(tester, [
        entry(1, 'RECOMMENDATION', 'completed', code: 'SEC'),
        entry(2, 'RECOMMENDATION', 'riasec_completed', code: 'IAS'),
      ]);
      expect(starts(a), 0);
      expect(find.text('Kamu sudah tes RIASEC'), findsOneWidget);
      expect(find.textContaining('IAS · Tes ke-2'), findsOneWidget);
      await tester.tap(find.text('Lanjut ke Ikigai'));
      await tester.pumpAndSettle();
      expect(asked(a, '/career-profile/session/lama2'), isTrue);
      expect(starts(a), 0);
    });

    testWidgets('RIASEC selesai: tes ulang memulai tes baru', (tester) async {
      final a = await begin(tester, [
        entry(2, 'RECOMMENDATION', 'riasec_completed', code: 'IAS'),
      ]);
      await tester.tap(find.text('Tes ulang RIASEC'));
      await tester.pumpAndSettle();
      expect(starts(a), 1);
      expect(find.textContaining('RIASEC '), findsOneWidget);
    });

    testWidgets('ditutup: tidak terjadi apa-apa', (tester) async {
      final a = await begin(tester, [
        entry(2, 'RECOMMENDATION', 'riasec_completed', code: 'IAS'),
      ]);
      await tester.tap(find.byTooltip('Tutup'));
      await tester.pumpAndSettle();
      expect(starts(a), 0);
      expect(find.text('Mulai Kenali Diri'), findsOneWidget);
      expect(_enabled(tester, 'Mulai Kenali Diri'), isTrue);
    });

    testWidgets('Ikigai selesai: hasil terbaru, atau tes ulang dengan biayanya',
        (tester) async {
      await begin(tester, [
        entry(3, 'RECOMMENDATION', 'completed', code: 'IAS'),
        entry(1, 'RECOMMENDATION', 'riasec_completed', code: 'SEC'),
      ]);
      expect(find.text('Kamu sudah menyelesaikan tes ini'), findsOneWidget);
      expect(find.textContaining('3 token'), findsWidgets);
      await tester.tap(find.text('Lihat hasil terbaru'));
      await tester.pumpAndSettle();
      expect(find.text('REC lama3'), findsOneWidget);
    });

    /// Tes ulang yang terlanjur terbuka di atas riwayat [old].
    Map<String, FakeReply> withOpen(List<Object?> old,
            {String goal = 'RECOMMENDATION'}) =>
        replies([entry(3, goal, 'riasec_ongoing'), ...old])
          ..['POST /career-profile/recommendation/start'] =
              FakeReply(409, fixture('error_409_active.json'))
          ..['POST /career-profile/fit-check/start'] =
              FakeReply(409, fixture('error_409_active.json'));
    const openTitle = 'Kamu masih punya tes yang belum selesai.';
    bool cancelled(FakeAdapter a) =>
        a.requests.any((r) => r.path.endsWith('/cancel'));

    testWidgets('tes ulang terlanjur terbuka: hasil lama tetap bisa dipakai',
        (tester) async {
      final a = await _pump(
          tester,
          '/kenali/info',
          withOpen([
            entry(2, 'RECOMMENDATION', 'riasec_completed', code: 'IAS'),
          ]),
          realRiasec: false);
      await tester.tap(find.text('Mulai Kenali Diri'));
      await tester.pumpAndSettle();
      expect(find.text(openTitle), findsOneWidget);
      expect(find.text('Kamu sudah tes RIASEC'), findsNothing);
      expect(find.text('Lanjutkan tes ini'), findsOneWidget);
      expect(find.text('Batalkan & mulai baru'), findsOneWidget);
      await tester.tap(find.text('Lanjut ke Ikigai'));
      await tester.pumpAndSettle();
      expect(asked(a, '/career-profile/session/lama2'), isTrue);
      expect(cancelled(a), isFalse);
    });

    testWidgets('cek kecocokan dengan tes terbuka: pakai hasil terakhir',
        (tester) async {
      final a = await _pump(
          tester,
          '/kenali/fit-check/pick',
          withOpen([
            entry(2, 'RECOMMENDATION', 'completed', code: 'IAS'),
          ]),
          realRiasec: false,
          persona: PersonaType.builder);
      await tester.tap(find.text('Backend Systems Architect'));
      await tester.pumpAndSettle();
      await _tapButton(tester, 'Mulai Tes');
      await tester.tap(find.text('Pakai hasil terakhir'));
      await tester.pumpAndSettle();
      expect(find.text('KAMUS FIT backend-systems-architect'), findsOneWidget);
      expect(cancelled(a), isFalse);
    });

    testWidgets('tes terbuka tanpa hasil lama: dialognya dua pilihan',
        (tester) async {
      await _pump(tester, '/kenali/info', withOpen(const []),
          realRiasec: false);
      await tester.tap(find.text('Mulai Kenali Diri'));
      await tester.pumpAndSettle();
      expect(find.text(openTitle), findsOneWidget);
      for (final t in [
        'Lanjut ke Ikigai',
        'Lihat hasil terbaru',
        'Pakai hasil terakhir'
      ]) {
        expect(find.text(t), findsNothing);
      }
    });

    testWidgets('Ikigai berlangsung: tidak ada pilihan kembar', (tester) async {
      final r = replies([
        entry(3, 'RECOMMENDATION', 'ikigai_ongoing', code: 'IAS'),
      ]);
      r['POST /career-profile/recommendation/start'] = const FakeReply(409, {
        'message': 'Masih ada tes.',
        'data': {
          'error': 'active_session_exists',
          'message': 'Masih ada tes.',
          'active_session_token': 'lama3',
          'active_session_status': 'ikigai_ongoing',
          'active_session_test_goal': 'RECOMMENDATION',
        }
      });
      await _pump(tester, '/kenali/info', r, realRiasec: false);
      await tester.tap(find.text('Mulai Kenali Diri'));
      await tester.pumpAndSettle();
      expect(find.text(openTitle), findsOneWidget);
      expect(find.text('Lanjut ke Ikigai'), findsNothing);
      await tester.tap(find.text('Lanjutkan'));
      await tester.pumpAndSettle();
      expect(find.text('IKIGAI lama3'), findsOneWidget);
    });

    testWidgets('dialog tiga pilihan muat di layar 320 dengan teks besar',
        (tester) async {
      await _pump(
          tester,
          '/kenali/info',
          withOpen([
            entry(2, 'RECOMMENDATION', 'riasec_completed', code: 'IAS'),
          ]));
      tester.view.physicalSize = const Size(320 * 2, 600 * 2);
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mulai Kenali Diri'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final t in [
        'Lanjut ke Ikigai',
        'Lanjutkan tes ini',
        'Batalkan & mulai baru'
      ]) {
        await tester.ensureVisible(find.text(t));
        expect(find.text(t).hitTestable(), findsOneWidget, reason: t);
      }
    });

    testWidgets('tes dibatalkan tidak dihitung sebagai hasil', (tester) async {
      final a = await begin(tester, [
        entry(2, 'RECOMMENDATION', 'cancelled'),
      ]);
      expect(starts(a), 1);
    });

    testWidgets('riwayat gagal dimuat: diberi tahu, tes tidak dimulai',
        (tester) async {
      final r = replies(const [])
        ..['GET /kenali-diri/history'] = const FakeReply.offline();
      final a = await _pump(tester, '/kenali/info', r, realRiasec: false);
      await tester.tap(find.text('Mulai Kenali Diri'));
      await tester.pumpAndSettle();
      expect(starts(a), 0);
      expect(find.byType(SnackBar), findsOneWidget);
    });

    testWidgets('cek kecocokan: pakai hasil terakhir tanpa tes lagi',
        (tester) async {
      final a = await begin(
          tester,
          [
            entry(2, 'RECOMMENDATION', 'riasec_completed', code: 'IAS'),
          ],
          persona: PersonaType.builder);
      await pickProfession(tester);
      expect(starts(a), 0);
      await tester.tap(find.text('Pakai hasil terakhir'));
      await tester.pumpAndSettle();
      expect(find.text('KAMUS FIT backend-systems-architect'), findsOneWidget);
      expect(starts(a), 0);
    });

    testWidgets('cek kecocokan: tes ulang tetap bisa', (tester) async {
      final a = await begin(
          tester, [entry(2, 'FIT_CHECK', 'completed', code: 'IR')],
          persona: PersonaType.builder);
      await pickProfession(tester);
      await tester.tap(find.text('Tes ulang RIASEC'));
      await tester.pumpAndSettle();
      expect(starts(a), 1);
    });

    testWidgets('hanya punya cek kecocokan: dijelaskan kenapa tes lagi',
        (tester) async {
      final a =
          await begin(tester, [entry(2, 'FIT_CHECK', 'completed', code: 'IR')]);
      expect(starts(a), 0);
      expect(find.textContaining('hanya berlaku untuk cek kecocokan'),
          findsOneWidget);
      await tester.tap(find.text('Mulai tes baru'));
      await tester.pumpAndSettle();
      expect(starts(a), 1);
    });

    testWidgets('pertanyaannya muat di layar 320 dengan teks besar',
        (tester) async {
      await _pump(
          tester,
          '/kenali/info',
          replies([
            entry(3, 'RECOMMENDATION', 'completed', code: 'IAS'),
          ]));
      tester.view.physicalSize = const Size(320 * 2, 600 * 2);
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mulai Kenali Diri'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Tes ulang'));
      expect(find.text('Tes ulang'), findsOneWidget);
    });
  });

  testWidgets('pemilih profesi muat di layar 320 dengan keyboard terbuka',
      (tester) async {
    await _pump(tester, '/kenali/fit-check/pick', {
      ..._base(),
      'GET /jelajah-profesi/professions':
          FakeReply(200, fixture('professions_search.json')),
    });
    tester.view.physicalSize = const Size(320 * 2, 700 * 2);
    tester.view.devicePixelRatio = 2;
    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Backend Engineer'), findsOneWidget);
  });

  testWidgets('halaman info muat di layar 320 dengan teks besar',
      (tester) async {
    await _pump(tester, '/kenali/info', _base());
    tester.view.physicalSize = const Size(320 * 2, 700 * 2);
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.bySemanticsLabel('Subtest: 2'), findsOneWidget);
  });
}

class RequestOptionsLike {
  final Map body;
  RequestOptionsLike(this.body);
}
