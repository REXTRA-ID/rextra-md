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

List<String> _strings(Object? v) =>
    v is List ? v.whereType<String>().toList() : const [];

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

  /// Tag skill yang dipilih pengguna.
  final List<String> skills;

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
    this.skills = const [],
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
        skills: skills,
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
        'skills': skills,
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
    super.skills,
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
        skills: _strings(j['skills']),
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

/// Skill yang terlihat di Portofolio.
class PortfolioSkill {
  final String name;
  final List<({String id, String name})> activities;

  /// Target posisi di Rencana Karier yang membutuhkannya.
  final List<String> neededFor;
  const PortfolioSkill(this.name, this.activities, this.neededFor);

  factory PortfolioSkill.fromJson(Map j) => PortfolioSkill(
      '${j['name'] ?? ''}',
      [
        if (j['activities'] is List)
          for (final a in (j['activities'] as List).whereType<Map>())
            (id: '${a['id']}', name: '${a['name'] ?? ''}'),
      ],
      _strings(j['needed_for']));
}

/// Yang dipilih pengguna untuk profil publiknya.
class PublicProfile {
  final bool enabled;
  final String headline;
  final bool showEducation;
  final bool showLinks;
  final bool showProof;
  final Set<String> activityIds;

  /// Kosong sebelum pernah dibagikan.
  final String url;
  final List<PublicActivity> activities;

  const PublicProfile(
      {this.enabled = false,
      this.headline = '',
      this.showEducation = true,
      this.showLinks = true,
      this.showProof = false,
      this.activityIds = const {},
      this.url = '',
      this.activities = const []});

  factory PublicProfile.fromJson(Map j) => PublicProfile(
          enabled: j['enabled'] == true,
          headline: '${j['headline'] ?? ''}',
          showEducation: j['show_education'] == true,
          showLinks: j['show_links'] == true,
          showProof: j['show_proof'] == true,
          activityIds: _strings(j['activity_ids']).toSet(),
          url: '${j['url'] ?? ''}',
          activities: [
            if (j['activities'] is List)
              for (final a in (j['activities'] as List).whereType<Map>())
                PublicActivity(
                    '${a['id']}',
                    '${a['name'] ?? ''}',
                    '${a['role'] ?? ''} · ${a['period'] ?? ''}',
                    a['has_proof'] == true),
          ]);

  PublicProfile copyWith(
          {bool? enabled,
          String? headline,
          bool? showEducation,
          bool? showLinks,
          bool? showProof,
          Set<String>? activityIds}) =>
      PublicProfile(
          enabled: enabled ?? this.enabled,
          headline: headline ?? this.headline,
          showEducation: showEducation ?? this.showEducation,
          showLinks: showLinks ?? this.showLinks,
          showProof: showProof ?? this.showProof,
          activityIds: activityIds ?? this.activityIds,
          url: url,
          activities: activities);

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'headline': headline,
        'show_education': showEducation,
        'show_links': showLinks,
        'show_proof': showProof,
        'activity_ids': activityIds.toList(),
      };
}

class PublicActivity {
  final String id;
  final String name;
  final String detail;
  final bool hasProof;
  const PublicActivity(this.id, this.name, this.detail, this.hasProof);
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

  /// Skill di seluruh Portofolio, yang dibutuhkan target karier lebih dulu.
  Future<List<PortfolioSkill>> skills() async {
    final d = _data(await _dio.get('$_base/skills'), 'Gagal memuat skill');
    return d is List
        ? d.whereType<Map>().map(PortfolioSkill.fromJson).toList()
        : const [];
  }

  /// Nama skill dan alat yang dikenal Kamus Karier.
  Future<List<String>> skillOptions() async => _strings(_data(
      await _dio.get('$_base/skills/options'), 'Gagal memuat pilihan skill'));

  /// Skill yang disebut di sebuah teks, sebagai saran tag.
  Future<List<String>> detectSkills(String text) async => _strings(_data(
      await _dio.post('$_base/skills/detect', data: {'text': text}),
      'Gagal membaca skill'));

  Future<PublicProfile> publicProfile() async => PublicProfile.fromJson(
      _data(await _dio.get('$_base/public'), 'Gagal memuat profil publik')
          as Map);

  Future<PublicProfile> savePublicProfile(PublicProfile p) async =>
      PublicProfile.fromJson(_data(
          await _dio.put('$_base/public', data: p.toJson()),
          'Gagal menyimpan profil publik') as Map);

  /// Tautan lama berhenti berlaku.
  Future<PublicProfile> newPublicLink() async => PublicProfile.fromJson(
      _data(await _dio.post('$_base/public/new-link'), 'Gagal mengganti tautan')
          as Map);
}

/// Pesan yang aman ditampilkan ke pengguna.
String portfolioError(Object e) => e is PortfolioException
    ? e.message
    : 'Tidak terhubung ke server. Periksa koneksi internetmu, lalu coba lagi.';

/// Null bila belum termuat atau gagal: tampilannya cukup tidak muncul.
final portfolioSkillsProvider =
    FutureProvider.autoDispose<List<PortfolioSkill>>((ref) {
  ref.watch(portfolioRevisionProvider);
  return ref.watch(portfolioRepositoryProvider).skills();
});

final portfolioRepositoryProvider =
    Provider<PortfolioRepository>((_) => PortfolioRepository());

/// Naik setiap kali portofolio berubah, supaya halaman daftar yang masih ada
/// di tumpukan navigasi memuat ulang datanya.
final portfolioRevisionProvider = StateProvider<int>((_) => 0);

void markPortfolioChanged(WidgetRef ref) =>
    ref.read(portfolioRevisionProvider.notifier).state++;

int totalActivities(List<PortfolioSemester> list) =>
    list.fold(0, (n, s) => n + s.activityCount);
