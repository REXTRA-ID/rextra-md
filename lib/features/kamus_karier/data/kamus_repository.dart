import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';

class KamusException implements Exception {
  const KamusException(this.message);
  final String message;
  @override
  String toString() => message;
}

class KamusCategory {
  const KamusCategory(
      {required this.id, required this.code, required this.name});
  final int id;
  final String code;
  final String name;

  factory KamusCategory.fromJson(Map j) => KamusCategory(
      id: _int(j['id']),
      code: '${j['code'] ?? ''}',
      name: '${j['name'] ?? ''}');
}

/// Satu kartu di daftar Kamus Karier. [planCount] = jumlah mahasiswa yang
/// memasukkan profesi ini ke Rencana Karier, [favoriteCount] = jumlah yang
/// menyukainya.
class ProfessionSummary {
  const ProfessionSummary({
    required this.id,
    required this.slug,
    required this.name,
    this.imageUrl,
    this.mainCategoryName = '',
    this.subCategoryName = '',
    this.isFavorited = false,
    this.planCount = 0,
    this.favoriteCount = 0,
  });

  final int id;
  final String slug;
  final String name;
  final String? imageUrl;
  final String mainCategoryName;
  final String subCategoryName;
  final bool isFavorited;
  final int planCount;
  final int favoriteCount;

  factory ProfessionSummary.fromJson(Map j) => ProfessionSummary(
        id: _int(j['id']),
        slug: '${j['slug'] ?? ''}',
        name: '${j['name'] ?? ''}',
        imageUrl: _str(j['image_url']),
        mainCategoryName: '${j['main_category_name'] ?? ''}',
        subCategoryName: '${j['sub_category_name'] ?? ''}',
        isFavorited: j['is_favorited'] == true,
        planCount: _int(j['plan_count']),
        favoriteCount: _int(j['favorite_count']),
      );

  ProfessionSummary withFavorite(bool favorited) => ProfessionSummary(
        id: id,
        slug: slug,
        name: name,
        imageUrl: imageUrl,
        mainCategoryName: mainCategoryName,
        subCategoryName: subCategoryName,
        isFavorited: favorited,
        planCount: planCount,
        favoriteCount: (favoriteCount +
                (favorited == isFavorited ? 0 : (favorited ? 1 : -1)))
            .clamp(0, 1 << 31),
      );
}

class ProfessionPage {
  const ProfessionPage(
      {required this.items, required this.page, required this.totalPages});
  final List<ProfessionSummary> items;
  final int page;
  final int totalPages;
  bool get hasMore => page < totalPages;
}

class CareerPathStep {
  const CareerPathStep(
      {required this.title,
      this.experienceRange = '',
      this.salaryMin,
      this.salaryMax});
  final String title;
  final String experienceRange;
  final int? salaryMin;
  final int? salaryMax;
}

class ProfessionDetail {
  const ProfessionDetail({
    required this.id,
    required this.slug,
    required this.name,
    this.imageUrl,
    this.about,
    this.riasecDescription,
    this.riasecCode,
    this.riasecTitle,
    this.mainCategoryName = '',
    this.subCategoryName = '',
    this.isFavorited = false,
    this.planCount = 0,
    this.favoriteCount = 0,
    this.activities = const [],
    this.mainSkills = const [],
    this.supportSkills = const [],
    this.tools = const [],
    this.careerPaths = const [],
    this.marketInsights = const [],
    this.studyPrograms = const [],
  });

  final int id;
  final String slug;
  final String name;
  final String? imageUrl;
  final String? about;
  final String? riasecDescription;
  final String? riasecCode;
  final String? riasecTitle;
  final String mainCategoryName;
  final String subCategoryName;
  final bool isFavorited;
  final int planCount;
  final int favoriteCount;
  final List<String> activities;
  final List<String> mainSkills;
  final List<String> supportSkills;
  final List<String> tools;
  final List<CareerPathStep> careerPaths;
  final List<String> marketInsights;
  final List<String> studyPrograms;

  ProfessionDetail withFavorite(bool favorited) => ProfessionDetail(
        id: id,
        slug: slug,
        name: name,
        imageUrl: imageUrl,
        about: about,
        riasecDescription: riasecDescription,
        riasecCode: riasecCode,
        riasecTitle: riasecTitle,
        mainCategoryName: mainCategoryName,
        subCategoryName: subCategoryName,
        isFavorited: favorited,
        planCount: planCount,
        favoriteCount: (favoriteCount +
                (favorited == isFavorited ? 0 : (favorited ? 1 : -1)))
            .clamp(0, 1 << 31),
        activities: activities,
        mainSkills: mainSkills,
        supportSkills: supportSkills,
        tools: tools,
        careerPaths: careerPaths,
        marketInsights: marketInsights,
        studyPrograms: studyPrograms,
      );

  factory ProfessionDetail.fromJson(Map j) {
    List<Map> list(String k) => (j[k] is List ? j[k] as List : const [])
        .whereType<Map>()
        .toList()
      ..sort((a, b) => _int(a['sort_order']).compareTo(_int(b['sort_order'])));
    final skills = list('skills');
    bool isMain(Map s) => '${s['priority']}'.toLowerCase() == 'wajib';
    final riasec = j['riasec_code'] is Map ? j['riasec_code'] as Map : null;
    final main =
        j['main_category'] is Map ? j['main_category'] as Map : const {};
    final sub = j['sub_category'] is Map ? j['sub_category'] as Map : const {};
    return ProfessionDetail(
      id: _int(j['id']),
      slug: '${j['slug'] ?? ''}',
      name: '${j['name'] ?? ''}',
      imageUrl: _str(j['image_url']),
      about: _str(j['about_description']),
      riasecDescription: _str(j['riasec_description']),
      riasecCode: _str(riasec?['riasec_code']),
      riasecTitle: _str(riasec?['riasec_title']),
      mainCategoryName: '${main['name'] ?? ''}',
      subCategoryName: '${sub['name'] ?? ''}',
      isFavorited: j['is_favorited'] == true,
      planCount: _int(j['plan_count']),
      favoriteCount: _int(j['favorite_count']),
      activities: _texts(list('activities'), 'description'),
      mainSkills: _texts(skills.where(isMain), 'skill_name'),
      supportSkills: _texts(skills.where((s) => !isMain(s)), 'skill_name'),
      tools: _texts(list('tools'), 'tool_name'),
      careerPaths: [
        for (final c in list('career_paths'))
          if (_str(c['title']) case final title?)
            CareerPathStep(
              title: title,
              experienceRange: '${c['experience_range'] ?? ''}',
              salaryMin: c['salary_min'] is num
                  ? (c['salary_min'] as num).toInt()
                  : null,
              salaryMax: c['salary_max'] is num
                  ? (c['salary_max'] as num).toInt()
                  : null,
            ),
      ],
      marketInsights: _texts(list('market_insights'), 'description'),
      studyPrograms: _texts(list('study_programs'), 'study_program_name'),
    );
  }
}

enum FitLevel { high, medium, low }

/// Aturan RFS yang menentukan [FitLevel] (lihat backend `riasec_fit.go`).
enum FitCondition {
  identical,
  sameComposition,
  sameDominant,
  adjacentDominant,
  dominantFar,
  compositionDiffers,
}

class FitResult {
  const FitResult({
    required this.level,
    required this.condition,
    required this.userDominant,
    required this.professionDominant,
    required this.dominantDistance,
    this.userOnly = const [],
    this.professionOnly = const [],
  });

  final FitLevel level;
  final FitCondition condition;
  final String userDominant;
  final String professionDominant;
  final int dominantDistance;
  final List<String> userOnly;
  final List<String> professionOnly;

  static FitResult? fromJson(Object? j) {
    if (j is! Map) return null;
    final level = switch (j['level']) {
      'high' => FitLevel.high,
      'medium' => FitLevel.medium,
      'low' => FitLevel.low,
      _ => null,
    };
    final cond = switch (j['condition']) {
      'identical' => FitCondition.identical,
      'same_composition' => FitCondition.sameComposition,
      'same_dominant' => FitCondition.sameDominant,
      'adjacent_dominant' => FitCondition.adjacentDominant,
      'dominant_far' => FitCondition.dominantFar,
      'composition_differs' => FitCondition.compositionDiffers,
      _ => null,
    };
    if (level == null || cond == null) return null;
    List<String> letters(Object? v) =>
        v is List ? v.whereType<String>().toList() : const [];
    return FitResult(
      level: level,
      condition: cond,
      userDominant: '${j['user_dominant'] ?? ''}',
      professionDominant: '${j['profession_dominant'] ?? ''}',
      dominantDistance: _int(j['dominant_distance']),
      userOnly: letters(j['user_only']),
      professionOnly: letters(j['profession_only']),
    );
  }
}

/// Hasil Cek Kecocokan Profesi. [result] kosong selama kode RIASEC
/// pengguna atau profesi belum ada.
class ProfessionFit {
  const ProfessionFit({
    required this.slug,
    required this.name,
    required this.hasRiasecCode,
    this.userCode,
    this.professionCode,
    this.result,
  });

  final String slug;
  final String name;
  final bool hasRiasecCode;
  final String? userCode;
  final String? professionCode;
  final FitResult? result;

  factory ProfessionFit.fromJson(Map j) => ProfessionFit(
        slug: '${j['profession_slug'] ?? ''}',
        name: '${j['profession_name'] ?? ''}',
        hasRiasecCode: j['has_riasec_code'] == true,
        userCode: _str(j['user_code']),
        professionCode: _str(j['profession_code']),
        result: FitResult.fromJson(j['result']),
      );
}

List<String> _texts(Iterable<Map> items, String key) =>
    [for (final m in items) _str(m[key])].whereType<String>().toList();

int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

String? _str(Object? v) {
  final s = v is String ? v.trim() : null;
  return s == null || s.isEmpty ? null : s;
}

class KamusRepository {
  KamusRepository({Dio? dio}) : _dio = dio ?? ApiClient.dio;
  final Dio _dio;

  static const pageSize = 20;
  static const _base = '/jelajah-profesi';

  Object? _data(Response res, String fallback, {String? notFound}) {
    final body = res.data;
    final status = res.statusCode ?? 0;
    if (status < 400 && body is Map && body['success'] != false) {
      return body['data'];
    }
    if (status == 404 && notFound != null) throw KamusException(notFound);
    throw KamusException(fallback);
  }

  Future<List<KamusCategory>> categories() async {
    final d = _data(
        await _dio.get('$_base/categories'), 'Kategori belum bisa dimuat.');
    final items = d is Map ? d['data'] : d;
    return items is List
        ? items.whereType<Map>().map(KamusCategory.fromJson).toList()
        : const [];
  }

  Future<ProfessionPage> professions(
      {String search = '', int? categoryId, int page = 1}) async {
    final q = <String, dynamic>{'page': page, 'limit': pageSize};
    if (search.trim().isNotEmpty) q['search'] = search.trim();
    if (categoryId != null) q['main_category_id'] = categoryId;
    final d = _data(await _dio.get('$_base/professions', queryParameters: q),
        'Daftar profesi belum bisa dimuat.');
    final m = d is Map ? d : const {};
    final pag = m['pagination'] is Map ? m['pagination'] as Map : const {};
    return ProfessionPage(
      items: (m['data'] is List ? m['data'] as List : const [])
          .whereType<Map>()
          .map(ProfessionSummary.fromJson)
          .toList(),
      page: _int(pag['current_page'] ?? page),
      totalPages: _int(pag['total_pages'] ?? page),
    );
  }

  Future<ProfessionDetail> detail(String slug) async {
    final d = _data(await _dio.get('$_base/professions/$slug'),
        'Detail profesi belum bisa dimuat.',
        notFound: 'Profesi tidak ditemukan.');
    if (d is! Map) {
      throw const KamusException('Detail profesi belum bisa dimuat.');
    }
    return ProfessionDetail.fromJson(d);
  }

  /// Kode RIASEC terbaru pengguna dari Tes Profil Karier, atau null kalau
  /// belum pernah tes.
  Future<String?> riasecProfile() async {
    final d = _data(await _dio.get('$_base/riasec-profile'),
        'Profil karier belum bisa dimuat.');
    return d is Map && d['has_riasec_code'] == true
        ? _str(d['riasec_code'])
        : null;
  }

  Future<ProfessionFit> fit(String slug) async {
    final d = _data(await _dio.get('$_base/professions/$slug/fit'),
        'Kecocokan profesi belum bisa dicek.',
        notFound: 'Profesi tidak ditemukan.');
    if (d is! Map) {
      throw const KamusException('Kecocokan profesi belum bisa dicek.');
    }
    return ProfessionFit.fromJson(d);
  }

  /// Menyukai atau batal menyukai profesi. Menyukai profesi yang sudah
  /// disukai (409) dianggap berhasil, karena hasil akhirnya sama.
  Future<void> setFavorite(int professionId, bool favorite) async {
    if (favorite) {
      final res = await _dio
          .post('$_base/favorites', data: {'profession_id': professionId});
      if (res.statusCode == 409) return;
      _data(res, 'Gagal menyukai profesi. Coba lagi.');
    } else {
      _data(await _dio.delete('$_base/favorites/$professionId'),
          'Gagal membatalkan suka. Coba lagi.');
    }
  }
}

final kamusRepositoryProvider =
    Provider<KamusRepository>((_) => KamusRepository());

/// Naik setiap kali status suka profesi berubah, supaya daftar yang masih ada
/// di tumpukan navigasi ikut memperbarui angkanya.
final kamusRevisionProvider = StateProvider<int>((_) => 0);
