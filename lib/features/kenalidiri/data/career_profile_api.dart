import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import 'api_errors.dart';
import 'models/career_profile_models.dart';

export 'api_errors.dart';
export 'models/career_profile_models.dart';

final careerProfileApiProvider =
    Provider<CareerProfileApi>((ref) => CareerProfileApi(ApiClient.dio));

/// Kenali Diri through the Go backend (`/api/v1`). Career-profile routes are
/// forwarded to the AI service and come back unwrapped; token, voucher and
/// profession routes are Go's own and wrapped in `{success, message, data}`.
class CareerProfileApi {
  final Dio _dio;
  CareerProfileApi(this._dio);

  /// Ikigai calls wait on the LLM.
  static const llmTimeout = Duration(seconds: 120);

  // ── Session ──────────────────────────────────────────────────────────────

  Future<StartedSession> startRecommendation() async => StartedSession.fromJson(
      await _send('POST', '/career-profile/recommendation/start',
          data: const {}));

  Future<StartedSession> startFitCheck(int professionId) async =>
      StartedSession.fromJson(await _send(
          'POST', '/career-profile/fit-check/start',
          data: {'target_profession_id': professionId}));

  Future<SessionState> getSession(String token) async => SessionState.fromJson(
      await _send('GET', '/career-profile/session/$token'));

  Future<void> cancelSession(String token) async {
    await _send('POST', '/career-profile/session/$token/cancel');
  }

  // ── RIASEC ───────────────────────────────────────────────────────────────

  Future<List<RiasecQuestion>> getQuestions() async {
    final body = await _send('GET', '/career-profile/riasec/questions');
    return _items(body['data']).map(RiasecQuestion.fromJson).toList();
  }

  /// [answers] maps question number (1–72) to a value 1–5.
  Future<RiasecSubmitResult> submitRiasec(
      String token, Map<int, int> answers) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final ids = answers.keys.toList()..sort();
    final body = await _send('POST', '/career-profile/riasec/submit', data: {
      'session_token': token,
      'responses': [
        for (final id in ids)
          {'question_id': id, 'answer_value': answers[id], 'answered_at': now},
      ],
    });
    return RiasecSubmitResult.fromJson(body);
  }

  Future<RiasecSubmitResult> getRiasecResult(String token) async =>
      RiasecSubmitResult.fromJson(
          await _send('GET', '/career-profile/riasec/result/$token'));

  // ── Results ──────────────────────────────────────────────────────────────

  Future<PersonalityResult> getPersonality(String token) async =>
      PersonalityResult.fromJson(
          await _send('GET', '/career-profile/result/personality/$token'));

  Future<FitCheckResult> getFitCheck(String token) async =>
      FitCheckResult.fromJson(
          await _send('GET', '/career-profile/result/fit-check/$token'));

  Future<RecommendationResult> getRecommendation(String token) async =>
      RecommendationResult.fromJson(
          await _send('GET', '/career-profile/result/recommendation/$token'));

  // ── Ikigai ───────────────────────────────────────────────────────────────

  /// Unlocks Ikigai (charges 3 tokens once per session) and returns its content.
  Future<IkigaiContent> startIkigai(String token) async =>
      IkigaiContent.fromJson(await _send('POST', '/career-profile/ikigai/start',
          data: {'session_token': token}, receiveTimeout: llmTimeout));

  Future<IkigaiContent> getIkigaiContent(String token) async =>
      IkigaiContent.fromJson(await _send(
          'GET', '/career-profile/ikigai/content/$token',
          receiveTimeout: llmTimeout));

  Future<List<IkigaiDimension>> getDimensions() async {
    final body = await _send('GET', '/career-profile/ikigai/dimensions');
    return _items(body['dimensions']).map(IkigaiDimension.fromJson).toList();
  }

  /// Empty [professionIds] means "Lainnya – Tulis Sendiri".
  Future<DimensionSubmitResult> submitDimension({
    required String token,
    required String dimension,
    required List<int> professionIds,
    required String reasoning,
  }) async =>
      DimensionSubmitResult.fromJson(await _send(
        'POST',
        '/career-profile/ikigai/submit-dimension',
        data: {
          'session_token': token,
          'dimension_name': dimension,
          'selected_profession_ids': professionIds,
          'selection_type': professionIds.isEmpty ? 'not_selected' : 'selected',
          'reasoning_text': reasoning,
        },
        receiveTimeout: llmTimeout,
      ));

  // ── History, tokens, professions (Go) ────────────────────────────────────

  Future<List<HistoryEntry>> getHistory() async {
    final body = await _sendRaw('GET', '/kenali-diri/history');
    return _items(body).map(HistoryEntry.fromJson).toList();
  }

  Future<int> getBalance() async {
    final data = _map((await _send('GET', '/token/wallet/balance'))['data']);
    final b = data['balance'];
    return b is num ? b.toInt() : 0;
  }

  Future<RedeemResult> redeem(String code) async =>
      RedeemResult.fromJson(_map((await _send('POST', '/vouchers/redeem',
          data: {'code': code.trim()}))['data']));

  Future<List<ProfessionOption>> searchProfessions(String query) async {
    final body = await _send('GET', '/jelajah-profesi/professions',
        query: {'search': query.trim(), 'limit': 20});
    return _items(_map(body['data'])['data'])
        .map(ProfessionOption.fromJson)
        .toList();
  }

  // ── Plumbing ─────────────────────────────────────────────────────────────

  Future<Json> _send(
    String method,
    String path, {
    Object? data,
    Map<String, dynamic>? query,
    Duration? receiveTimeout,
  }) async =>
      _map(await _sendRaw(method, path,
          data: data, query: query, receiveTimeout: receiveTimeout));

  Future<Object?> _sendRaw(
    String method,
    String path, {
    Object? data,
    Map<String, dynamic>? query,
    Duration? receiveTimeout,
  }) async {
    final Response<dynamic> res;
    try {
      res = await _dio.request<dynamic>(
        path,
        data: data,
        queryParameters: query,
        options: Options(
          method: method,
          receiveTimeout: receiveTimeout,
          validateStatus: (_) => true,
        ),
      );
    } on DioException catch (e) {
      if (e.type == DioExceptionType.receiveTimeout) {
        throw const ApiException(
            0, 'Server terlalu lama merespons. Coba lagi sebentar.');
      }
      throw const ApiException(0, connectionErrorMessage);
    }
    final status = res.statusCode ?? 0;
    if (status < 200 || status >= 300) throw apiExceptionFrom(status, res.data);
    return res.data;
  }

  static Json _map(Object? v) =>
      v is Map ? v.cast<String, dynamic>() : <String, dynamic>{};
  static List<Json> _items(Object? v) =>
      v is List ? v.map(_map).toList() : const [];
}
