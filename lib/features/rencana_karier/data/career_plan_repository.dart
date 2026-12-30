import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/roadmap_models.dart';

enum GoalTerm {
  short('Jangka Pendek (0–1 tahun)'),
  medium('Jangka Menengah (1–3 tahun)'),
  long('Jangka Panjang (3+ tahun)');

  const GoalTerm(this.label);
  final String label;

  static GoalTerm? parse(Object? v) =>
      GoalTerm.values.where((t) => t.name == v).firstOrNull;
}

/// Isian formulir Rencana Karier (dikirim saat buat/ubah).
class CareerPlanInput {
  final String name;
  final String studyProgram;
  final String level;
  final int graduationYear;
  final GoalTerm goalTerm;
  final List<String> careerFields;
  final List<String> targetPositions;
  final List<String> skills;
  final List<String> industries;

  const CareerPlanInput({
    required this.name,
    required this.studyProgram,
    required this.level,
    required this.graduationYear,
    required this.goalTerm,
    required this.careerFields,
    required this.targetPositions,
    required this.skills,
    required this.industries,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'study_program': studyProgram,
        'level': level,
        'graduation_year': graduationYear,
        'goal_term': goalTerm.name,
        'career_fields': careerFields,
        'target_positions': targetPositions,
        'skills': skills,
        'industries': industries,
      };

  CareerPlanInput withSkills(List<String> skills) => CareerPlanInput(
        name: name,
        studyProgram: studyProgram,
        level: level,
        graduationYear: graduationYear,
        goalTerm: goalTerm,
        careerFields: careerFields,
        targetPositions: targetPositions,
        skills: skills,
        industries: industries,
      );
}

/// Rencana Karier yang tersimpan di server.
class CareerPlan extends CareerPlanInput {
  final String id;
  final DateTime? updatedAt;

  const CareerPlan({
    required this.id,
    this.updatedAt,
    required super.name,
    required super.studyProgram,
    required super.level,
    required super.graduationYear,
    required super.goalTerm,
    required super.careerFields,
    required super.targetPositions,
    required super.skills,
    required super.industries,
  });

  /// Judul kartu: posisi tujuan pertama.
  String get title => targetPositions.isEmpty ? name : targetPositions.first;

  static List<String> _list(Object? v) =>
      v is List ? v.whereType<String>().toList() : const [];

  factory CareerPlan.fromJson(Map json) => CareerPlan(
        id: json['id'] as String,
        updatedAt: DateTime.tryParse('${json['updated_at']}'),
        name: '${json['name'] ?? ''}',
        studyProgram: '${json['study_program'] ?? ''}',
        level: '${json['level'] ?? ''}',
        graduationYear: (json['graduation_year'] as num?)?.toInt() ?? 0,
        goalTerm: GoalTerm.parse(json['goal_term']) ?? GoalTerm.medium,
        careerFields: _list(json['career_fields']),
        targetPositions: _list(json['target_positions']),
        skills: _list(json['skills']),
        industries: _list(json['industries']),
      );
}

class CareerPlanException implements Exception {
  final String message;
  const CareerPlanException(this.message);
  @override
  String toString() => message;
}

class CareerPlanRepository {
  CareerPlanRepository({Dio? dio}) : _dio = dio ?? ApiClient.dio;
  final Dio _dio;

  static const _base = '/career-plans';

  Object? _data(Response res, String fallback) {
    final body = res.data;
    final ok =
        (res.statusCode ?? 0) < 400 && body is Map && body['success'] != false;
    if (!ok) {
      final detail = body is Map ? (body['error'] ?? body['message']) : null;
      throw CareerPlanException(
          detail is String && detail.isNotEmpty ? detail : fallback);
    }
    return body['data'];
  }

  Future<List<CareerPlan>> list() async {
    final data = _data(await _dio.get(_base), 'Gagal memuat rencana karier');
    return data is List
        ? data.whereType<Map>().map(CareerPlan.fromJson).toList()
        : const [];
  }

  Future<CareerPlan> get(String id) async => CareerPlan.fromJson(
      _data(await _dio.get('$_base/$id'), 'Rencana tidak ditemukan') as Map);

  Future<CareerPlan> create(CareerPlanInput input) async =>
      CareerPlan.fromJson(_data(await _dio.post(_base, data: input.toJson()),
          'Gagal menyimpan rencana') as Map);

  Future<CareerPlan> update(String id, CareerPlanInput input) async =>
      CareerPlan.fromJson(_data(
          await _dio.put('$_base/$id', data: input.toJson()),
          'Gagal menyimpan rencana') as Map);

  Future<void> delete(String id) async =>
      _data(await _dio.delete('$_base/$id'), 'Gagal menghapus rencana');

  /// Profesi di Kamus Karier beserta skill yang dibutuhkan.
  Future<List<ProfessionOption>> options() async {
    final data =
        _data(await _dio.get('$_base/options'), 'Gagal memuat pilihan posisi');
    return data is List
        ? data.whereType<Map>().map(ProfessionOption.fromJson).toList()
        : const [];
  }

  Future<Roadmap> roadmap(String id) async => Roadmap.fromJson(
      _data(await _dio.get('$_base/$id/roadmap'), 'Gagal memuat roadmap')
          as Map);

  /// Membuat langkah dari skill yang belum ada; jawabannya jumlah langkah baru.
  Future<int> suggestSteps(String id) async {
    final data = _data(
        await _dio.post('$_base/$id/steps/suggest'), 'Gagal menyusun langkah');
    return data is Map ? (data['created'] as num?)?.toInt() ?? 0 : 0;
  }

  /// Tanpa [PlanStep.id] langkahnya dibuat baru.
  Future<void> saveStep(String id, PlanStep step) async => _data(
      step.id.isEmpty
          ? await _dio.post('$_base/$id/steps', data: step.toJson())
          : await _dio.put('$_base/$id/steps/${step.id}', data: step.toJson()),
      'Gagal menyimpan langkah');

  Future<void> deleteStep(String id, String stepId) async => _data(
      await _dio.delete('$_base/$id/steps/$stepId'), 'Gagal menghapus langkah');
}

final careerPlanRepositoryProvider =
    Provider<CareerPlanRepository>((_) => CareerPlanRepository());

/// Daftar rencana pengguna. Dimuat ulang (invalidate) setelah rencana dibuat,
/// diubah, atau dihapus.
final careerPlansProvider = FutureProvider.autoDispose<List<CareerPlan>>(
    (ref) => ref.watch(careerPlanRepositoryProvider).list());

/// Pesan yang aman ditampilkan ke pengguna.
String careerPlanError(Object e) => e is CareerPlanException
    ? e.message
    : 'Tidak terhubung ke server. Periksa koneksi internetmu, lalu coba lagi.';
