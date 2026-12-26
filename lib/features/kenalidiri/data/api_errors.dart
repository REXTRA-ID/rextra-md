/// Errors from the Kenali Diri API, already in words the app can show.
abstract class KenaliError implements Exception {
  final String message;
  const KenaliError(this.message);

  @override
  String toString() => message;
}

/// Any other non-2xx answer; [status] 0 means no answer (offline, timeout).
class ApiException extends KenaliError {
  final int status;
  const ApiException(this.status, super.message);
}

/// 402 insufficient_tokens: unlocking Ikigai needs [required] tokens.
class InsufficientTokenException extends ApiException {
  final int balance;
  final int required;
  const InsufficientTokenException(String message,
      {required this.balance, required this.required})
      : super(402, message);
}

/// 402 ikigai_locked: Ikigai content or answers before it was unlocked.
class IkigaiLockedException extends ApiException {
  const IkigaiLockedException(String message) : super(402, message);
}

/// 409: another career-profile test is still open ([status] is its session status).
class ActiveSessionException extends KenaliError {
  final String token;
  final String testGoal;
  final String status;
  const ActiveSessionException(
    super.message, {
    required this.token,
    required this.testGoal,
    required this.status,
  });
}

/// 403 persona_required / education_required.
class GateException extends ApiException {
  final String code;
  const GateException(this.code, String message) : super(403, message);
}

const connectionErrorMessage = 'Tidak dapat terhubung ke server';
const genericErrorMessage = 'Terjadi kesalahan. Coba lagi sebentar.';

/// Builds the right exception from a non-2xx response body (Go's envelope:
/// {success, message, error, error_code, data}).
KenaliError apiExceptionFrom(int status, Object? body) {
  final map = body is Map ? body : const {};
  final data = map['data'] is Map ? map['data'] as Map : const {};
  final code = (map['error'] ?? data['error'] ?? '').toString();
  var message = (map['message'] ?? '').toString();
  if (message.isEmpty) message = genericErrorMessage;

  if (status == 402 && code == 'insufficient_tokens') {
    return InsufficientTokenException(
      message,
      balance: _int(data['balance']),
      required: _int(data['required'], 3),
    );
  }
  if (status == 402 && code == 'ikigai_locked') {
    return IkigaiLockedException(message);
  }
  if (status == 409 && data['active_session_token'] != null) {
    return ActiveSessionException(
      message,
      token: data['active_session_token'].toString(),
      testGoal: (data['active_session_test_goal'] ?? '').toString(),
      status: (data['active_session_status'] ?? '').toString(),
    );
  }
  if (status == 403 &&
      (code == 'persona_required' || code == 'education_required')) {
    return GateException(code, message);
  }
  return ApiException(status, message);
}

int _int(Object? v, [int fallback = 0]) =>
    v is num ? v.toInt() : int.tryParse('$v') ?? fallback;
