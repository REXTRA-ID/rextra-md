import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/data/auth_service.dart';
import '../../../persona/data/persona_repository.dart';
import '../../../persona/presentation/persona_missions.dart';
import '../../../profil_studi/study_profile.dart';
import '../../data/education_repository.dart';
import '../../domain/education_models.dart';

const educationMissionKey = 'education_saved';

final educationRepositoryProvider =
    Provider<EducationRepository>((_) => EducationRepository());

/// Sama dengan [personaRepositoryProvider]; nama lama dipertahankan.
final jejakPersonaRepositoryProvider = personaRepositoryProvider;

/// Data studi dari Lengkapi Profil, untuk isian awal form.
final studyProfileProvider = FutureProvider.autoDispose<StudyProfile>(
    (_) async => StudyProfile.fromMe(await AuthService().me()));

/// Dibuang saat tidak ada halaman yang memakainya, supaya data satu akun tidak
/// terbawa ke akun berikutnya dan perubahan dari HP lain ikut termuat.
final jejakStudiProvider =
    AsyncNotifierProvider.autoDispose<JejakStudiNotifier, EducationData>(
        JejakStudiNotifier.new);

class JejakStudiNotifier extends AutoDisposeAsyncNotifier<EducationData> {
  EducationRepository get _repo => ref.read(educationRepositoryProvider);

  @override
  Future<EducationData> build() => _repo.load();

  static String newId() => DateTime.now().microsecondsSinceEpoch.toString();

  Future<void> saveOngoing(OngoingEducation e, {String? planId}) =>
      _change(() => _repo.saveOngoing(e, planId: planId), mission: true);

  Future<void> saveCompleted(CompletedEducation e, {String? ongoingId}) =>
      _change(() => _repo.saveCompleted(e, ongoingId: ongoingId),
          mission: true);

  /// Rencana belum termasuk riwayat, jadi tidak menyelesaikan misi.
  Future<void> savePlanned(PlannedEducation e) =>
      _change(() => _repo.savePlanned(e));

  Future<void> delete(String id) => _change(() => _repo.delete(id));

  Future<void> discardLocal() => _change(_repo.discardLocal);

  /// Tetap berjalan sampai selesai walau halamannya sudah ditutup.
  Future<void> _change(Future<void> Function() write,
      {bool mission = false}) async {
    final link = ref.keepAlive();
    try {
      await write();
      await _reload();
      if (mission) await _completeMission();
    } finally {
      link.close();
    }
  }

  /// Datanya sudah tersimpan; bila gagal dimuat ulang, halaman menampilkan
  /// tombol coba lagi, bukan pesan gagal menyimpan.
  Future<void> _reload() async => state = await AsyncValue.guard(_repo.load);

  /// Misi wajib "Simpan Data Pendidikan" selesai begitu ada data
  /// pendidikan yang tersimpan. Kalau gagal (mis. offline), dicoba lagi saat
  /// simpan berikutnya.
  Future<void> _completeMission() =>
      ref.read(personaMissionsProvider).complete(educationMissionKey);
}
