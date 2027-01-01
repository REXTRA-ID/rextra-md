import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../jejakstudi/presentation/providers/jejak_studi_provider.dart'
    show educationMissionKey;
import '../persona/domain/persona_models.dart';
import '../persona/presentation/providers/persona_provider.dart';
import 'data/career_profile_api.dart';

/// What the Kenali Diri home shows before the tests.
enum KenaliGate { needsPersona, needsEducation, open }

enum AssessmentBadgeType { wajib, disarankan, penguat }

enum HistoryTabType { selesai, berlangsung, dibatalkan }

@immutable
class KenaliDiriState {
  final PersonaType? persona;
  final bool educationDone;

  /// Null until the wallet has been read once.
  final int? balance;
  final List<HistoryEntry> history;
  final bool loading;
  final String? error;

  const KenaliDiriState({
    this.persona,
    this.educationDone = false,
    this.balance,
    this.history = const [],
    this.loading = false,
    this.error,
  });

  KenaliGate get gate {
    if (persona == null) return KenaliGate.needsPersona;
    if (!educationDone) return KenaliGate.needsEducation;
    return KenaliGate.open;
  }

  /// RFS: the career-profile test is required for Pathfinder and
  /// recommended for Builder and Achiever.
  AssessmentBadgeType get careerProfileBadge =>
      persona == PersonaType.pathfinder
          ? AssessmentBadgeType.wajib
          : AssessmentBadgeType.disarankan;

  KenaliDiriState copyWith({
    PersonaType? persona,
    bool? educationDone,
    int? balance,
    List<HistoryEntry>? history,
    bool? loading,
    String? error,
    bool clearError = false,
  }) {
    return KenaliDiriState(
      persona: persona ?? this.persona,
      educationDone: educationDone ?? this.educationDone,
      balance: balance ?? this.balance,
      history: history ?? this.history,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final kenaliDiriProvider =
    StateNotifierProvider<KenaliDiriController, KenaliDiriState>((ref) {
  final controller = KenaliDiriController(
    ref.watch(careerProfileApiProvider),
    ref.read(personaProvider),
  );
  ref.listen<PersonaState>(personaProvider, (_, next) {
    controller.syncPersona(next);
  });
  return controller;
});

/// Membuang data akun yang masih ada di memori, supaya tidak terlihat oleh
/// akun yang masuk berikutnya di perangkat yang sama.
void forgetAccount(WidgetRef ref) {
  ref.invalidate(personaProvider);
  ref.invalidate(kenaliDiriProvider);
}

/// The history tab an entry belongs to, from its session status when known
/// (else its history status).
HistoryTabType historyTabOf(HistoryEntry e) =>
    switch (e.sessionStatus ?? e.historyStatus) {
      'completed' => HistoryTabType.selesai,
      'cancelled' || 'abandoned' => HistoryTabType.dibatalkan,
      _ => HistoryTabType.berlangsung,
    };

/// Tes dengan hasil RIASEC (bukan yang dibatalkan), terbaru dulu. Urutan ini
/// yang menentukan "Tes ke-N" dan "Terbaru".
List<HistoryEntry> testResults(List<HistoryEntry> history) => history
    .where((e) =>
        (e.riasecCode ?? '').isNotEmpty &&
        historyTabOf(e) != HistoryTabType.dibatalkan)
    .toList()
  ..sort((a, b) {
    final byDate = b.startedAt.compareTo(a.startedAt);
    return byDate != 0 ? byDate : b.id.compareTo(a.id);
  });

/// Nomor tes per id riwayat; hasil pertama bernomor 1.
Map<int, int> testNumbers(List<HistoryEntry> history) {
  final results = testResults(history);
  return {
    for (final (i, e) in results.indexed) e.id: results.length - i,
  };
}

const _months = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

String historyDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// Chip text on a history card.
String historyChip(HistoryEntry e) {
  final recommendation = e.testGoal != 'FIT_CHECK';
  switch (e.sessionStatus ?? e.historyStatus) {
    case 'completed':
      return 'Selesai';
    case 'cancelled':
    case 'abandoned':
      return 'Dibatalkan';
    case 'riasec_completed':
      return recommendation
          ? 'RIASEC selesai · Ikigai belum dibuka'
          : 'Selesai';
    case 'ikigai_ongoing':
      return 'Ikigai berlangsung';
  }
  return 'Berlangsung';
}

/// The page a career-profile session continues on, or null when it is over
/// without a result (cancelled).
String? routeForSession(String status, String testGoal, String token) {
  final fitCheck = testGoal == 'FIT_CHECK';
  switch (status) {
    case 'riasec_ongoing':
      return '/kenali/riasec/$token';
    case 'riasec_completed':
      return fitCheck
          ? '/kenali/result/fit-check/$token'
          : '/kenali/result/personality/$token';
    case 'ikigai_ongoing':
      return '/kenali/ikigai/$token';
    case 'completed':
      return fitCheck
          ? '/kenali/result/fit-check/$token'
          : '/kenali/result/recommendation/$token';
  }
  return null;
}

String redeemSuccessMessage(RedeemResult r) =>
    '+${r.tokensAdded} token masuk. Saldo sekarang ${r.balance}.';

class KenaliDiriController extends StateNotifier<KenaliDiriState> {
  KenaliDiriController(this._api, PersonaState persona)
      : super(_fromPersona(const KenaliDiriState(), persona));

  final CareerProfileApi _api;

  static KenaliDiriState _fromPersona(KenaliDiriState s, PersonaState p) =>
      KenaliDiriState(
        persona: p.finalPersona,
        educationDone: p.missionStatus[educationMissionKey] == true,
        balance: s.balance,
        history: s.history,
        loading: s.loading,
        error: s.error,
      );

  void syncPersona(PersonaState next) {
    state = _fromPersona(state, next);
  }

  /// Reads the token balance and the test history.
  Future<void> load() async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final results = await Future.wait<Object>([
        _api.getBalance(),
        _api.getHistory(),
      ]);
      if (!mounted) return;
      state = state.copyWith(
        balance: results[0] as int,
        history: results[1] as List<HistoryEntry>,
        loading: false,
      );
    } on KenaliError catch (e) {
      if (!mounted) return;
      state = state.copyWith(loading: false, error: e.message);
    }
  }

  /// Redeems an access code. Throws [KenaliError] with a message ready to
  /// show under the field.
  Future<RedeemResult> redeem(String code) async {
    try {
      final r = await _api.redeem(code);
      if (mounted) state = state.copyWith(balance: r.balance);
      return r;
    } on ApiException catch (e) {
      throw switch (e.status) {
        404 => const ApiException(404, 'Kode akses tidak ditemukan.'),
        409 => const ApiException(409, 'Kode akses sudah dipakai.'),
        _ => e,
      };
    }
  }

  /// Reads the balance again after a live signal that it is now [signal]. The
  /// signal can lag behind, so its number is never shown. Quiet on failure:
  /// the balance on screen stays.
  Future<void> balanceChanged(int signal) async {
    if (signal == state.balance) return;
    try {
      final balance = await _api.getBalance();
      if (mounted) state = state.copyWith(balance: balance);
    } on KenaliError {
      // The next signal or page load tries again.
    }
  }

  /// Sets the balance after a charge reported by the server (Ikigai unlock).
  void setBalance(int balance) {
    state = state.copyWith(balance: balance);
  }
}

extension AssessmentBadgeTypeX on AssessmentBadgeType {
  String get label {
    switch (this) {
      case AssessmentBadgeType.wajib:
        return 'WAJIB';
      case AssessmentBadgeType.disarankan:
        return 'DISARANKAN';
      case AssessmentBadgeType.penguat:
        return 'PENGUAT';
    }
  }

  Color get color {
    switch (this) {
      case AssessmentBadgeType.wajib:
        return const Color(0xFFE85050);
      case AssessmentBadgeType.disarankan:
        return const Color(0xFF1450E3);
      case AssessmentBadgeType.penguat:
        return const Color(0xFF1FB9B2);
    }
  }
}
