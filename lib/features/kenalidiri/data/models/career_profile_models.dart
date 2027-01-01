// Models for the Kenali Diri (Tes Profil Karier) API. Field names follow the
// AI service's response schemas; parsing is lenient so a missing optional
// field never crashes a page.

typedef Json = Map<String, dynamic>;

Json _map(Object? v) =>
    v is Map ? v.cast<String, dynamic>() : <String, dynamic>{};
List<dynamic> _list(Object? v) => v is List ? v : const [];
List<String> _strings(Object? v) => _list(v).map((e) => e.toString()).toList();
String _str(Object? v) => v?.toString() ?? '';
String? _strOrNull(Object? v) =>
    v == null || v.toString().isEmpty ? null : v.toString();
int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
int? _intOrNull(Object? v) => v is num ? v.toInt() : int.tryParse('$v');
double _double(Object? v) =>
    v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
Map<String, int> _scores(Object? v) =>
    {for (final e in _map(v).entries) e.key: _int(e.value)};

const riasecLetters = ['R', 'I', 'A', 'S', 'E', 'C'];

const ikigaiDimensionKeys = [
  'what_you_love',
  'what_you_are_good_at',
  'what_the_world_needs',
  'what_you_can_be_paid_for',
];

class StartedSession {
  final String token;
  final String testGoal;
  final String status;
  final List<int> questionIds;
  const StartedSession({
    required this.token,
    required this.testGoal,
    required this.status,
    required this.questionIds,
  });

  factory StartedSession.fromJson(Json j) => StartedSession(
        token: _str(j['session_token']),
        testGoal: _str(j['test_goal']),
        status: _str(j['status']),
        questionIds: _list(j['question_ids']).map(_int).toList(),
      );
}

class SessionState {
  final String token;
  final String testGoal;
  final String status;
  final List<int> questionIds;
  final int? targetProfessionId;
  final bool ikigaiUnlocked;

  /// Ikigai dimension keys already answered, in test order.
  final List<String> ikigaiDimensionsCompleted;
  const SessionState({
    required this.token,
    required this.testGoal,
    required this.status,
    required this.questionIds,
    this.targetProfessionId,
    required this.ikigaiUnlocked,
    this.ikigaiDimensionsCompleted = const [],
  });

  bool get isFitCheck => testGoal == 'FIT_CHECK';

  factory SessionState.fromJson(Json j) => SessionState(
        token: _str(j['session_token']),
        testGoal: _str(j['test_goal']),
        status: _str(j['status']),
        questionIds: _list(j['question_ids']).map(_int).toList(),
        targetProfessionId: _intOrNull(j['target_profession_id']),
        ikigaiUnlocked: j['ikigai_unlocked'] == true,
        ikigaiDimensionsCompleted:
            _list(j['ikigai_dimensions_completed']).map(_str).toList(),
      );
}

class RiasecQuestion {
  final int number;
  final String type;
  final String text;
  const RiasecQuestion(
      {required this.number, required this.type, required this.text});

  factory RiasecQuestion.fromJson(Json j) => RiasecQuestion(
        number: _int(j['number']),
        type: _str(j['riasec_type']),
        text: _str(j['pertanyaan']),
      );
}

/// Result of POST riasec/submit and GET riasec/result/{token}.
class RiasecSubmitResult {
  final String token;
  final String testGoal;
  final String status;
  final Map<String, int> scores;
  final String code;
  final String title;
  final String description;
  final int totalCandidates;
  final String? validityWarning;
  const RiasecSubmitResult({
    required this.token,
    required this.testGoal,
    required this.status,
    required this.scores,
    required this.code,
    required this.title,
    required this.description,
    required this.totalCandidates,
    this.validityWarning,
  });

  bool get isFitCheck => testGoal == 'FIT_CHECK';

  factory RiasecSubmitResult.fromJson(Json j) {
    final info = _map(j['riasec_code_info']);
    return RiasecSubmitResult(
      token: _str(j['session_token']),
      testGoal: _str(j['test_goal']),
      status: _str(j['status']),
      scores: _scores(j['scores']),
      code: _str(info['riasec_code']),
      title: _str(info['riasec_title']),
      description: _str(info['riasec_description']),
      totalCandidates: _int(j['total_candidates']),
      validityWarning: _strOrNull(j['validity_warning']),
    );
  }
}

class RiasecType {
  final String letter;
  final String name;
  const RiasecType(this.letter, this.name);
}

class PersonalityResult {
  final String token;
  final String code;
  final String title;
  final List<RiasecType> topTypes;
  final String about;
  final List<String> strengths;
  final List<String> challenges;
  final List<String> strategies;
  final List<String> interactionStyles;
  final List<String> workEnvironments;
  const PersonalityResult({
    required this.token,
    required this.code,
    required this.title,
    required this.topTypes,
    required this.about,
    required this.strengths,
    required this.challenges,
    required this.strategies,
    required this.interactionStyles,
    required this.workEnvironments,
  });

  factory PersonalityResult.fromJson(Json j) => PersonalityResult(
        token: _str(j['session_token']),
        code: _str(j['riasec_code']),
        title: _str(j['riasec_title']),
        topTypes: _list(j['top_types'])
            .map((t) =>
                RiasecType(_str(_map(t)['letter']), _str(_map(t)['name'])))
            .toList(),
        about: _str(j['about_code']),
        strengths: _strings(j['strengths']),
        challenges: _strings(j['challenges']),
        strategies: _strings(j['strategies']),
        interactionStyles: _strings(j['interaction_styles']),
        workEnvironments: _strings(j['work_environments']),
      );
}

class FitCheckResult {
  final String token;
  final String userCode;
  final String userTitle;
  final int targetId;
  final String targetName;
  final String targetCode;
  final String category; // HIGH / MEDIUM / LOW
  final int stars;
  final String meaning;
  final List<String> reasons;
  final String implication;
  final List<String> nextSteps;
  const FitCheckResult({
    required this.token,
    required this.userCode,
    required this.userTitle,
    required this.targetId,
    required this.targetName,
    required this.targetCode,
    required this.category,
    required this.stars,
    required this.meaning,
    required this.reasons,
    required this.implication,
    required this.nextSteps,
  });

  factory FitCheckResult.fromJson(Json j) {
    final user = _map(j['user_riasec']);
    final target = _map(j['target_profession']);
    final result = _map(j['fit_check_result']);
    final exp = _map(result['explanation']);
    return FitCheckResult(
      token: _str(j['session_token']),
      userCode: _str(user['riasec_code']),
      userTitle: _str(user['riasec_title']),
      targetId: _int(target['profession_id']),
      targetName: _str(target['name']),
      targetCode: _str(target['riasec_code']),
      category: _str(result['match_category']),
      stars: _int(result['match_stars']),
      meaning: _str(exp['meaning']),
      reasons: _strings(exp['reason_points']),
      implication: _str(exp['implication']),
      nextSteps: _strings(exp['next_steps']),
    );
  }
}

class IkigaiCandidate {
  final int professionId;
  final String professionName;
  final int displayOrder;

  /// One sentence per dimension describing this profession, used as the
  /// radio option text. May hold the AI's "tidak tersedia" fallback.
  final Map<String, String> options;
  const IkigaiCandidate({
    required this.professionId,
    required this.professionName,
    required this.displayOrder,
    required this.options,
  });

  factory IkigaiCandidate.fromJson(Json j) {
    final opts = _map(j['dimension_options']).isNotEmpty
        ? _map(j['dimension_options'])
        : _map(j['dimension_content']);
    return IkigaiCandidate(
      professionId: _int(j['profession_id']),
      professionName: _str(j['profession_name']),
      displayOrder: _int(j['display_order']),
      options: {for (final e in opts.entries) e.key: _str(e.value)},
    );
  }
}

class IkigaiContent {
  final String token;
  final String status;
  final List<IkigaiCandidate> candidates;
  const IkigaiContent(
      {required this.token, required this.status, required this.candidates});

  factory IkigaiContent.fromJson(Json j) => IkigaiContent(
        token: _str(j['session_token']),
        status: _str(j['status']),
        candidates: _list(j['candidates_with_content'])
            .map((c) => IkigaiCandidate.fromJson(_map(c)))
            .toList()
          ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder)),
      );
}

class IkigaiDimension {
  final String key;
  final String label;
  final String questionPrompt;
  final String helperSelected;
  final String helperNotSelected;
  final String exampleSelected;
  final String exampleNotSelected;
  final int minChars;
  final int maxChars;
  const IkigaiDimension({
    required this.key,
    required this.label,
    required this.questionPrompt,
    required this.helperSelected,
    required this.helperNotSelected,
    required this.exampleSelected,
    required this.exampleNotSelected,
    required this.minChars,
    required this.maxChars,
  });

  factory IkigaiDimension.fromJson(Json j) => IkigaiDimension(
        key: _str(j['dimension_key']),
        label: _str(j['label_id']).isNotEmpty
            ? _str(j['label_id'])
            : _str(j['label']),
        questionPrompt: _str(j['question_prompt']),
        helperSelected: _str(j['helper_text_selected']),
        helperNotSelected: _str(j['helper_text_not_selected']),
        exampleSelected: _str(j['example_text_selected']),
        exampleNotSelected: _str(j['example_text_not_selected']),
        minChars: _intOrNull(j['min_chars']) ?? 20,
        maxChars: _intOrNull(j['max_chars']) ?? 1000,
      );
}

/// submit-dimension answers either progress or, after the 4th, the scores.
class DimensionSubmitResult {
  final bool completed;
  final List<String> remaining;
  final List<int> topProfessionIds;
  const DimensionSubmitResult({
    required this.completed,
    required this.remaining,
    required this.topProfessionIds,
  });

  factory DimensionSubmitResult.fromJson(Json j) {
    final done =
        j['status'] == 'completed' || j.containsKey('top_2_professions');
    return DimensionSubmitResult(
      completed: done,
      remaining: _strings(j['dimensions_remaining']),
      topProfessionIds: _list(j['top_2_professions'])
          .map((p) => _int(_map(p)['profession_id']))
          .toList(),
    );
  }
}

class RecommendedProfession {
  final int rank;
  final int id;
  final String name;
  final double matchPercentage;
  final String reasoning;
  final double love;
  final double goodAt;
  final double worldNeeds;
  final double paidFor;
  final double total;
  const RecommendedProfession({
    required this.rank,
    required this.id,
    required this.name,
    required this.matchPercentage,
    required this.reasoning,
    required this.love,
    required this.goodAt,
    required this.worldNeeds,
    required this.paidFor,
    required this.total,
  });

  factory RecommendedProfession.fromJson(Json j) {
    final s = _map(j['score_breakdown']);
    return RecommendedProfession(
      rank: _int(j['rank']),
      id: _int(j['profession_id']),
      name: _str(j['profession_name']),
      matchPercentage: _double(j['match_percentage']),
      reasoning: _str(j['match_reasoning']),
      love: _double(s['score_what_you_love']),
      goodAt: _double(s['score_what_you_are_good_at']),
      worldNeeds: _double(s['score_what_the_world_needs']),
      paidFor: _double(s['score_what_you_can_be_paid_for']),
      total: _double(s['total_score'] ?? j['match_percentage']),
    );
  }
}

class RecommendationResult {
  final String token;
  final String riasecCode;
  final String riasecTitle;
  final Map<String, int> scores;
  final int totalCandidates;
  final Map<String, String> ikigaiSummary;
  final List<RecommendedProfession> professions;
  const RecommendationResult({
    required this.token,
    required this.riasecCode,
    required this.riasecTitle,
    required this.scores,
    required this.totalCandidates,
    required this.ikigaiSummary,
    required this.professions,
  });

  factory RecommendationResult.fromJson(Json j) {
    final summary = _map(j['riasec_summary']);
    return RecommendationResult(
      token: _str(j['session_token']),
      riasecCode: _str(summary['riasec_code']),
      riasecTitle: _str(summary['riasec_title']),
      scores: _scores(j['riasec_scores_raw']),
      totalCandidates: _int(summary['total_candidates_found']),
      ikigaiSummary: {
        for (final e in _map(j['ikigai_profile_summary']).entries)
          e.key: _str(e.value),
      },
      professions: _list(j['recommended_professions'])
          .map((p) => RecommendedProfession.fromJson(_map(p)))
          .toList()
        ..sort((a, b) => a.rank.compareTo(b.rank)),
    );
  }
}

class HistoryEntry {
  final int id;
  final String historyStatus; // ongoing / completed / abandoned
  final DateTime startedAt;
  final DateTime? completedAt;
  final String? sessionToken;
  final String? testGoal;
  final String? sessionStatus;
  final String? riasecCode;
  final int? targetProfessionId;
  const HistoryEntry({
    required this.id,
    required this.historyStatus,
    required this.startedAt,
    this.completedAt,
    this.sessionToken,
    this.testGoal,
    this.sessionStatus,
    this.riasecCode,
    this.targetProfessionId,
  });

  factory HistoryEntry.fromJson(Json j) => HistoryEntry(
        id: _int(j['id']),
        historyStatus: _str(j['status']),
        startedAt: DateTime.tryParse(_str(j['started_at']))?.toLocal() ??
            DateTime(1970),
        completedAt: DateTime.tryParse(_str(j['completed_at']))?.toLocal(),
        sessionToken: _strOrNull(j['session_token']),
        testGoal: _strOrNull(j['test_goal']),
        sessionStatus: _strOrNull(j['session_status']),
        riasecCode: _strOrNull(j['riasec_code']),
        targetProfessionId: _intOrNull(j['target_profession_id']),
      );
}

class RedeemResult {
  final String code;
  final int tokensAdded;
  final int balance;
  const RedeemResult(
      {required this.code, required this.tokensAdded, required this.balance});

  factory RedeemResult.fromJson(Json j) => RedeemResult(
        code: _str(j['code']),
        tokensAdded: _int(j['tokens_added']),
        balance: _int(j['balance']),
      );
}

class ProfessionOption {
  final int id;
  final String name;
  final String? category;

  /// Alamat profesi ini di Kamus Karier.
  final String? slug;
  const ProfessionOption(
      {required this.id, required this.name, this.category, this.slug});

  factory ProfessionOption.fromJson(Json j) => ProfessionOption(
        id: _int(j['id']),
        name: _str(j['name']),
        category: _strOrNull(j['sub_category_name']),
        slug: _strOrNull(j['slug']),
      );
}
