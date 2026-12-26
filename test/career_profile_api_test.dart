import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/kenalidiri/data/career_profile_api.dart';

import 'support/fake_adapter.dart';

const _token = '883adefd-e55f-4387-8668-53ad72cd4341';

({CareerProfileApi api, FakeAdapter adapter}) _api(
    Map<String, FakeReply> replies) {
  final adapter = FakeAdapter(replies);
  return (api: CareerProfileApi(fakeDio(adapter)), adapter: adapter);
}

void main() {
  group('parses real backend responses', () {
    test('start recommendation', () async {
      final t = _api({
        'POST /career-profile/recommendation/start':
            FakeReply(200, fixture('start_recommendation.json')),
      });
      final s = await t.api.startRecommendation();
      expect(s.token, isNotEmpty);
      expect(s.testGoal, 'RECOMMENDATION');
      expect(s.questionIds, hasLength(72));
    });

    test('start fit check sends the profession id only', () async {
      final t = _api({
        'POST /career-profile/fit-check/start':
            FakeReply(200, fixture('start_fit_check.json')),
      });
      final s = await t.api.startFitCheck(7);
      expect(s.testGoal, 'FIT_CHECK');
      expect(t.adapter.bodies.single, {'target_profession_id': 7});
    });

    test('session state', () async {
      final t = _api({
        'GET /career-profile/session/abc':
            FakeReply(200, fixture('session_state.json')),
      });
      final s = await t.api.getSession('abc');
      expect(s.status, 'riasec_ongoing');
      expect(s.questionIds, hasLength(72));
      expect(s.ikigaiUnlocked, isFalse);
      expect(s.ikigaiDimensionsCompleted, isEmpty);
    });

    test('session state lists answered Ikigai dimensions', () async {
      final t = _api({
        'GET /career-profile/session/abc': const FakeReply(200, {
          'session_token': 'abc',
          'test_goal': 'RECOMMENDATION',
          'status': 'ikigai_ongoing',
          'question_ids': [],
          'ikigai_unlocked': true,
          'ikigai_dimensions_completed': ['what_you_love'],
        }),
      });
      final s = await t.api.getSession('abc');
      expect(s.ikigaiDimensionsCompleted, ['what_you_love']);
    });

    test('questions carry number and type', () async {
      final t = _api({
        'GET /career-profile/riasec/questions':
            FakeReply(200, fixture('riasec_questions.json')),
      });
      final qs = await t.api.getQuestions();
      expect(qs, hasLength(72));
      expect(qs.first.number, 1);
      expect(qs.first.type, 'R');
      expect(qs[12].type, 'I');
      expect(qs.first.text, isNotEmpty);
    });

    test('riasec submit and saved result', () async {
      final t = _api({
        'POST /career-profile/riasec/submit':
            FakeReply(200, fixture('riasec_submit.json')),
        'GET /career-profile/riasec/result/$_token':
            FakeReply(200, fixture('riasec_result.json')),
      });
      final r = await t.api
          .submitRiasec(_token, {for (var i = 1; i <= 72; i++) i: 3});
      expect(r.scores['I'], 60);
      expect(r.code, 'I');
      expect(r.totalCandidates, 4);
      expect(r.testGoal, 'RECOMMENDATION');
      final saved = await t.api.getRiasecResult(_token);
      expect(saved.scores['R'], 48);
    });

    test('personality', () async {
      final t = _api({
        'GET /career-profile/result/personality/$_token':
            FakeReply(200, fixture('personality.json')),
      });
      final p = await t.api.getPersonality(_token);
      expect(p.code, 'I');
      expect(p.topTypes.first.name, 'Investigative');
      expect(p.strengths, isNotEmpty);
    });

    test('fit check result', () async {
      final t = _api({
        'GET /career-profile/result/fit-check/abc':
            FakeReply(200, fixture('fit_check.json')),
      });
      final f = await t.api.getFitCheck('abc');
      expect(f.category, 'MEDIUM');
      expect(f.targetName, 'Backend Systems Architect');
      expect(f.reasons, hasLength(2));
      expect(f.implication, isNotEmpty);
      expect(f.userCode, 'I');
    });

    test('ikigai start, content and dimensions', () async {
      final t = _api({
        'POST /career-profile/ikigai/start':
            FakeReply(200, fixture('ikigai_start.json')),
        'GET /career-profile/ikigai/content/$_token':
            FakeReply(200, fixture('ikigai_content.json')),
        'GET /career-profile/ikigai/dimensions':
            FakeReply(200, fixture('ikigai_dimensions.json')),
      });
      final c = await t.api.startIkigai(_token);
      expect(c.candidates, hasLength(4));
      expect(c.candidates.first.professionName, 'Backend Systems Architect');
      expect(c.candidates.first.options['what_you_love'], isNotNull);
      expect(t.adapter.requests.single.receiveTimeout,
          const Duration(seconds: 120));
      final again = await t.api.getIkigaiContent(_token);
      expect(again.candidates.first.professionId, 7);
      final dims = await t.api.getDimensions();
      expect(dims.map((d) => d.key), [
        'what_you_love',
        'what_you_are_good_at',
        'what_the_world_needs',
        'what_you_can_be_paid_for',
      ]);
      expect(dims.first.minChars, 20);
      expect(dims.first.questionPrompt, isNotEmpty);
    });

    test('dimension submit: progress, then completion', () async {
      var t = _api({
        'POST /career-profile/ikigai/submit-dimension':
            FakeReply(200, fixture('ikigai_submit_dimension.json')),
      });
      final progress = await t.api.submitDimension(
          token: _token,
          dimension: 'what_you_love',
          professionIds: [7],
          reasoning: 'Alasan yang cukup panjang.');
      expect(progress.completed, isFalse);
      expect(progress.remaining, hasLength(3));
      expect(t.adapter.bodies.single, {
        'session_token': _token,
        'dimension_name': 'what_you_love',
        'selected_profession_ids': [7],
        'selection_type': 'selected',
        'reasoning_text': 'Alasan yang cukup panjang.',
      });

      t = _api({
        'POST /career-profile/ikigai/submit-dimension':
            FakeReply(200, fixture('ikigai_completion.json')),
      });
      final done = await t.api.submitDimension(
          token: _token,
          dimension: 'what_you_can_be_paid_for',
          professionIds: [7],
          reasoning: 'Alasan yang cukup panjang.');
      expect(done.completed, isTrue);
      expect(done.topProfessionIds, [7, 13]);
    });

    test('submitDimension with no profession sends not_selected', () async {
      final t = _api({
        'POST /career-profile/ikigai/submit-dimension':
            FakeReply(200, fixture('ikigai_submit_dimension.json')),
      });
      await t.api.submitDimension(
          token: _token,
          dimension: 'what_the_world_needs',
          professionIds: const [],
          reasoning: 'Ceritakan preferensiku.');
      final body = t.adapter.bodies.single as Map;
      expect(body['selection_type'], 'not_selected');
      expect(body['selected_profession_ids'], isEmpty);
    });

    test('recommendation result', () async {
      final t = _api({
        'GET /career-profile/result/recommendation/$_token':
            FakeReply(200, fixture('recommendation.json')),
      });
      final r = await t.api.getRecommendation(_token);
      expect(r.professions, hasLength(2));
      expect(r.professions.first.name, 'Backend Systems Architect');
      expect(r.professions.first.matchPercentage, 45.0);
      expect(r.professions.first.love, 12.5);
      expect(r.scores['I'], 60);
      expect(r.riasecCode, 'I');
      expect(r.ikigaiSummary['what_you_love'], isNotEmpty);
    });

    test('history', () async {
      final t = _api({
        'GET /kenali-diri/history': FakeReply(200, fixture('history.json'))
      });
      final h = await t.api.getHistory();
      expect(h.map((e) => e.sessionStatus),
          ['completed', 'riasec_completed', 'cancelled']);
      expect(h.first.testGoal, 'FIT_CHECK');
      expect(h.first.riasecCode, 'I');
      expect(h.last.riasecCode, isNull);
      expect(h.first.startedAt.year, 2026);
    });

    test('balance, redeem and profession search', () async {
      final t = _api({
        'GET /token/wallet/balance':
            FakeReply(200, fixture('wallet_balance.json')),
        'POST /vouchers/redeem': FakeReply(200, fixture('redeem.json')),
        'GET /jelajah-profesi/professions':
            FakeReply(200, fixture('professions_search.json')),
      });
      expect(await t.api.getBalance(), 0);
      final r = await t.api.redeem(' rextra-bvcn-efs4-wfcw ');
      expect(r.tokensAdded, 5);
      expect(r.balance, 5);
      expect(t.adapter.bodies[1], {'code': 'rextra-bvcn-efs4-wfcw'});
      final ps = await t.api.searchProfessions('backend');
      expect(ps.first.id, 4);
      expect(ps.first.name, 'Backend Engineer');
      expect(t.adapter.requests.last.queryParameters,
          {'search': 'backend', 'limit': 20});
    });
  });

  group('maps errors', () {
    test('insufficient token maps to InsufficientTokenException', () async {
      final t = _api({
        'POST /career-profile/ikigai/start': FakeReply(402, {
          'success': false,
          'message': 'Token belum cukup. Butuh 3 token, saldomu 2.',
          'error': 'insufficient_tokens',
          'error_code': 'AI402',
          'data': {'error': 'insufficient_tokens', 'balance': 2, 'required': 3},
        }),
      });
      final e = await t.api
          .startIkigai(_token)
          .then<Object?>((_) => null, onError: (Object e) => e);
      expect(e, isA<InsufficientTokenException>());
      expect((e as InsufficientTokenException).balance, 2);
      expect(e.required, 3);
    });

    test('real 402 fixture parses', () async {
      final t = _api({
        'POST /career-profile/ikigai/start':
            FakeReply(402, fixture('error_402_insufficient.json'))
      });
      expect(() => t.api.startIkigai(_token),
          throwsA(isA<InsufficientTokenException>()));
    });

    test('ikigai_locked maps to IkigaiLockedException', () async {
      final t = _api({
        'GET /career-profile/ikigai/content/x': FakeReply(402, {
          'success': false,
          'message': 'Buka Ikigai dulu untuk melanjutkan.',
          'error': 'ikigai_locked',
          'error_code': 'AI402',
          'data': {'error': 'ikigai_locked'},
        }),
      });
      expect(() => t.api.getIkigaiContent('x'),
          throwsA(isA<IkigaiLockedException>()));
    });

    test('409 active session maps to ActiveSessionException', () async {
      final t = _api({
        'POST /career-profile/fit-check/start':
            FakeReply(409, fixture('error_409_active.json'))
      });
      final e = await t.api
          .startFitCheck(7)
          .then<Object?>((_) => null, onError: (Object e) => e);
      expect(e, isA<ActiveSessionException>());
      final a = e as ActiveSessionException;
      expect(a.token, isNotEmpty);
      expect(a.testGoal, 'FIT_CHECK');
      expect(a.status, 'riasec_ongoing');
    });

    test('403 education_required maps to GateException', () async {
      final t = _api({
        'POST /career-profile/recommendation/start': FakeReply(403, {
          'success': false,
          'message': 'Simpan data pendidikanmu di Jejak Studi dulu.',
          'error': 'education_required',
          'error_code': 'E4030',
          'data': null,
        }),
      });
      final e = await t.api
          .startRecommendation()
          .then<Object?>((_) => null, onError: (Object e) => e);
      expect(e, isA<GateException>());
      expect((e as GateException).code, 'education_required');
    });

    test('voucher already used is a plain 409 ApiException', () async {
      final t = _api({
        'POST /vouchers/redeem':
            FakeReply(409, fixture('error_409_redeemed.json'))
      });
      final e = await t.api
          .redeem('X')
          .then<Object?>((_) => null, onError: (Object e) => e);
      expect(e, isA<ApiException>());
      expect(e, isNot(isA<ActiveSessionException>()));
      expect((e as ApiException).status, 409);
      expect(e.message, 'Kode akses sudah dipakai');
    });

    test('unknown voucher is 404', () async {
      final t = _api({
        'POST /vouchers/redeem': FakeReply(404, fixture('error_404_code.json'))
      });
      expect(
        () => t.api.redeem('X'),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 404)),
      );
    });

    test('submitRiasec sends 72 int question ids', () async {
      final t = _api({
        'POST /career-profile/riasec/submit':
            FakeReply(200, fixture('riasec_submit.json'))
      });
      await t.api
          .submitRiasec(_token, {for (var i = 72; i >= 1; i--) i: (i % 5) + 1});
      final body = t.adapter.bodies.single as Map;
      final responses = body['responses'] as List;
      expect(body['session_token'], _token);
      expect(responses, hasLength(72));
      expect(responses.map((r) => (r as Map)['question_id']).toSet(),
          {for (var i = 1; i <= 72; i++) i});
      final first = responses.first as Map;
      expect(first['question_id'], isA<int>());
      expect(first['answer_value'], isA<int>());
      expect(first['answered_at'], isA<String>());
      expect(first.containsKey('question_type'), isFalse);
    });
  });
}
