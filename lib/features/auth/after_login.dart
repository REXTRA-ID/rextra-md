import '../persona/presentation/providers/persona_provider.dart';
import '../profil_studi/study_profile.dart';
import '../umur/age_info.dart';
import 'data/auth_service.dart';

/// Tujuan setelah masuk. Umur didahulukan karena server menutup yang lain
/// sebelum itu beres. Lalu: tes persona kalau belum punya, selain itu Beranda,
/// lewat Lengkapi Profil kalau data studinya belum lengkap. Gagal memeriksa
/// tidak boleh menahan login.
Future<String> afterLoginPath(AuthService auth, PersonaNotifier persona) async {
  Map<String, dynamic>? me;
  try {
    me = await auth.me();
  } catch (_) {
    // dianggap tidak ada yang kurang
  }
  if (AgeInfo.fromMe(me).access.blocked) return '/umur';
  final next = await persona.fetchExistingPersona() != null
      ? '/home'
      : '/persona/welcome';
  return StudyProfile.fromMe(me ?? const {}).complete == false
      ? Uri(path: '/profil/lengkapi', queryParameters: {'next': next})
          .toString()
      : next;
}
