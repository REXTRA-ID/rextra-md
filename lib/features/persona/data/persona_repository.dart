import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../domain/persona_models.dart';

/// Persona milik user beserta progres misi wajibnya, sesuai respons
/// `GET /persona` di backend.
class PersonaStatus {
  final PersonaType type;
  final int completedMissions;
  final int totalMissions;

  /// Status selesai tiap misi berdasarkan `key` dari backend.
  final Map<String, bool> missionStatus;

  const PersonaStatus({
    required this.type,
    required this.completedMissions,
    required this.totalMissions,
    this.missionStatus = const {},
  });

  bool get isComplete =>
      totalMissions > 0 && completedMissions >= totalMissions;
}

/// Menyimpan & mengambil hasil asesmen persona dari backend, supaya user
/// tidak perlu mengulang asesmen setiap kali login ulang.
class PersonaRepository {
  PersonaRepository({Dio? dio}) : _dio = dio ?? ApiClient.dio;

  final Dio _dio;

  /// Ambil persona milik user yang sedang login.
  /// Null artinya user belum pernah menyelesaikan asesmen persona.
  Future<PersonaStatus?> getPersona() async {
    final res = await _dio.get('/persona');
    if (res.statusCode != 200) return null;

    final body = res.data;
    if (body is! Map || body['data'] is! Map) return null;
    final data = body['data'] as Map;

    final type = _parseType(data['persona_type'] as String?);
    if (type == null) return null;

    final missionStatus = <String, bool>{};
    final missionsRaw = data['missions'];
    if (missionsRaw is List) {
      for (final m in missionsRaw) {
        if (m is Map && m['key'] is String) {
          missionStatus[m['key'] as String] = m['is_completed'] == true;
        }
      }
    }

    // Daftar misi per persona mengikuti Figma (bisa beda jumlah dengan
    // backend), jadi progres dihitung dari daftar itu, bukan dari
    // `progress` backend.
    return PersonaStatus(
      type: type,
      completedMissions: completedMissionCount(type, missionStatus),
      totalMissions: missionsFor(type).length,
      missionStatus: missionStatus,
    );
  }

  /// Tandai satu misi wajib sebagai selesai di backend.
  /// [missionKey] harus salah satu key misi statis, mis. "career_recommendation_tried".
  Future<void> completeMission(String missionKey) async {
    await _dio.put('/persona/mission/complete', data: {
      'mission_key': missionKey,
    });
  }

  /// Simpan jawaban asesmen ke backend; backend menentukan tipe persona
  /// dari tiga jawaban Ya/Tidak. Jika persona sudah ada, backend menolak
  /// (409) dan itu tidak dianggap error di sini.
  Future<void> createPersona(PersonaAnswers answers) async {
    await _dio.post('/persona/create', data: {
      'has_career_goal': answers.hasCareerGoal,
      'building_portofolio': answers.buildingPortfolio,
      'in_recruitment_process': answers.inRecruitmentProcess,
      'career_aspirations': answers.cleanAspirations,
    });
  }

  PersonaType? _parseType(String? raw) {
    switch (raw) {
      case 'pathfinder':
        return PersonaType.pathfinder;
      case 'builder':
        return PersonaType.builder;
      case 'achiever':
        return PersonaType.achiever;
      default:
        return null;
    }
  }
}
