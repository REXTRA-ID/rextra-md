import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';

enum SemesterStatus {
  completed('Sudah Selesai'),
  ongoing('Belum Selesai'),
  planned('Dalam Rencana');

  const SemesterStatus(this.label);
  final String label;

  static SemesterStatus parse(Object? v) =>
      SemesterStatus.values.where((s) => s.name == v).firstOrNull ??
      SemesterStatus.ongoing;
}

String _date(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime? _parseDate(Object? v) => v is String ? DateTime.tryParse(v) : null;

class ActivityInput {
  final String name;
  final String category;
  final bool isFinished;
  final DateTime startDate;
  final DateTime? endDate;
  final String role;
  final String activities;
  final String outcomes;

  /// Opsional, dipakai CV Generator.
  final String organization;
  final String location;
  final String proofLink;

  const ActivityInput({
    required this.name,
    required this.category,
    required this.isFinished,
    required this.startDate,
    this.endDate,
    required this.role,
    this.activities = '',
    this.outcomes = '',
    this.organization = '',
    this.location = '',
    this.proofLink = '',
  });

  ActivityInput copyWith({String? activities, String? outcomes}) =>
      ActivityInput(
        name: name,
        category: category,
        isFinished: isFinished,
        startDate: startDate,
        endDate: endDate,
        role: role,
        activities: activities ?? this.activities,
        outcomes: outcomes ?? this.outcomes,
        organization: organization,
        location: location,
        proofLink: proofLink,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'category': category,
        'is_finished': isFinished,
        'start_date': _date(startDate),
        'end_date': endDate == null ? '' : _date(endDate!),
        'role': role,
        'activities': activities,
        'outcomes': outcomes,
        'organization': organization,
        'location': location,
        'proof_link': proofLink,
      };
}

class PortfolioActivity extends ActivityInput {
  final String id;
  final String semesterId;

  const PortfolioActivity({
    required this.id,
    required this.semesterId,
    required super.name,
    required super.category,
    required super.isFinished,
    required super.startDate,
    super.endDate,
    required super.role,
    super.activities,
    super.outcomes,
    super.organization,
    super.location,
    super.proofLink,
  });

  /// Selesai hanya kalau ditandai selesai dan tanggal selesainya sudah
  /// lewat atau hari ini. Data lama yang ditandai selesai padahal tanggal
  /// selesainya masih di depan dianggap masih berjalan.
  bool isDoneOn(DateTime now) {
    if (!isFinished) return false;
    final end = endDate;
    if (end == null) return true;
    final today = DateTime(now.year, now.month, now.day);
    return !DateTime(end.year, end.month, end.day).isAfter(today);
  }

  bool get isDone => isDoneOn(DateTime.now());

  factory PortfolioActivity.fromJson(Map j) => PortfolioActivity(
        id: j['id'] as String,
        semesterId: '${j['semester_id']}',
        name: '${j['name'] ?? ''}',
        category: '${j['category'] ?? ''}',
        isFinished: j['is_finished'] == true,
        startDate: _parseDate(j['start_date']) ?? DateTime(1970),
        endDate: _parseDate(j['end_date']),
        role: '${j['role'] ?? ''}',
        activities: '${j['activities'] ?? ''}',
        outcomes: '${j['outcomes'] ?? ''}',
        organization: '${j['organization'] ?? ''}',
        location: '${j['location'] ?? ''}',
        proofLink: '${j['proof_link'] ?? ''}',
      );
}

class PortfolioSemester {
  final String id;
  final int semester;
  final SemesterStatus status;
  final int activityCount;
  final List<PortfolioActivity> activities;

  const PortfolioSemester({
    required this.id,
    required this.semester,
    required this.status,
    required this.activityCount,
    this.activities = const [],
  });

  factory PortfolioSemester.fromJson(Map j) => PortfolioSemester(
        id: j['id'] as String,
        semester: (j['semester'] as num).toInt(),
        status: SemesterStatus.parse(j['status']),
        activityCount: (j['activity_count'] as num?)?.toInt() ?? 0,
        activities: j['activities'] is List
            ? (j['activities'] as List)
                .whereType<Map>()
                .map(PortfolioActivity.fromJson)
                .toList()
            : const [],
      );
}

class PortfolioException implements Exception {
  final String message;
  const PortfolioException(this.message);
  @override
  String toString() => message;
}

class PortfolioRepository {
  PortfolioRepository({Dio? dio}) : _dio = dio ?? ApiClient.dio;
  final Dio _dio;

  static const _base = '/portfolio';

  Object? _data(Response res, String fallback) {
    final body = res.data;
    final ok =
        (res.statusCode ?? 0) < 400 && body is Map && body['success'] != false;
    if (!ok) {
      final detail = body is Map ? (body['error'] ?? body['message']) : null;
      throw PortfolioException(
          detail is String && detail.isNotEmpty ? detail : fallback);
    }
    return body['data'];
  }

  Future<List<String>> categories() async {
    final d =
        _data(await _dio.get('$_base/categories'), 'Gagal memuat kategori');
    return d is List ? d.whereType<String>().toList() : const [];
  }

  /// Jumlah semua kegiatan Portofolio pengguna (untuk misi Portofolio).
  Future<int> activityTotal() async => totalActivities(await semesters());

  Future<List<PortfolioSemester>> semesters() async {
    final d =
        _data(await _dio.get('$_base/semesters'), 'Gagal memuat portofolio');
    return d is List
        ? d.whereType<Map>().map(PortfolioSemester.fromJson).toList()
        : const [];
  }

  Future<PortfolioSemester> semester(String id) async =>
      PortfolioSemester.fromJson(_data(await _dio.get('$_base/semesters/$id'),
          'Portofolio tidak ditemukan') as Map);

  Future<PortfolioSemester> createSemester(
          int semester, SemesterStatus status) async =>
      PortfolioSemester.fromJson(_data(
          await _dio.post('$_base/semesters',
              data: {'semester': semester, 'status': status.name}),
          'Gagal menyimpan portofolio') as Map);

  Future<PortfolioSemester> updateSemester(
          String id, int semester, SemesterStatus status) async =>
      PortfolioSemester.fromJson(_data(
          await _dio.put('$_base/semesters/$id',
              data: {'semester': semester, 'status': status.name}),
          'Gagal menyimpan portofolio') as Map);

  Future<void> deleteSemester(String id) async => _data(
      await _dio.delete('$_base/semesters/$id'), 'Gagal menghapus portofolio');

  Future<PortfolioActivity> createActivity(
          String semesterId, ActivityInput input) async =>
      PortfolioActivity.fromJson(_data(
          await _dio.post('$_base/semesters/$semesterId/activities',
              data: input.toJson()),
          'Gagal menyimpan kegiatan') as Map);

  Future<PortfolioActivity> activity(String id) async =>
      PortfolioActivity.fromJson(_data(await _dio.get('$_base/activities/$id'),
          'Kegiatan tidak ditemukan') as Map);

  Future<PortfolioActivity> updateActivity(
          String id, ActivityInput input) async =>
      PortfolioActivity.fromJson(_data(
          await _dio.put('$_base/activities/$id', data: input.toJson()),
          'Gagal menyimpan kegiatan') as Map);

  Future<void> deleteActivity(String id) async => _data(
      await _dio.delete('$_base/activities/$id'), 'Gagal menghapus kegiatan');
}

final portfolioRepositoryProvider =
    Provider<PortfolioRepository>((_) => PortfolioRepository());

/// Naik setiap kali portofolio berubah, supaya halaman daftar yang masih ada
/// di tumpukan navigasi memuat ulang datanya.
final portfolioRevisionProvider = StateProvider<int>((_) => 0);

void markPortfolioChanged(WidgetRef ref) =>
    ref.read(portfolioRevisionProvider.notifier).state++;

int totalActivities(List<PortfolioSemester> list) =>
    list.fold(0, (n, s) => n + s.activityCount);
