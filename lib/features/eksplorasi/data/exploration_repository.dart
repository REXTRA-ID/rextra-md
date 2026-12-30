import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../portfolio/data/portfolio_repository.dart';
import 'catalog_models.dart';

/// Status kegiatan di Pantau Kegiatan.
enum ActivityStatus {
  planned('Direncanakan'),
  ongoing('Berjalan'),
  done('Selesai'),
  failed('Tidak lolos'),
  canceled('Dibatalkan');

  const ActivityStatus(this.label);
  final String label;

  /// Masih perlu dipantau: belum selesai dan belum berhenti.
  bool get isActive => this == planned || this == ongoing;

  static ActivityStatus parse(Object? v) =>
      ActivityStatus.values.where((s) => s.name == v).firstOrNull ??
      ActivityStatus.planned;
}

/// Status satu tahap seleksi.
enum StageStatus {
  waiting('Menunggu'),
  passed('Lolos'),
  failed('Tidak lolos');

  const StageStatus(this.label);
  final String label;

  static StageStatus parse(Object? v) =>
      StageStatus.values.where((s) => s.name == v).firstOrNull ??
      StageStatus.waiting;
}

String _date(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime? _parseDate(Object? v) => v is String ? DateTime.tryParse(v) : null;

/// Jenis kegiatan (daftar RFS Eksplorasi) dari server.
class ExplorationType {
  final String name;
  final String group;
  final bool hasSelection;

  /// Usulan kategori saat kegiatan disimpan ke Portofolio; null bila
  /// pengguna perlu memilih sendiri.
  final String? portfolioCategory;

  const ExplorationType({
    required this.name,
    required this.group,
    required this.hasSelection,
    this.portfolioCategory,
  });

  factory ExplorationType.fromJson(Map j) => ExplorationType(
        name: '${j['name'] ?? ''}',
        group: '${j['group'] ?? ''}',
        hasSelection: j['has_selection'] == true,
        portfolioCategory: j['portfolio_category'] as String?,
      );
}

class ExplorationStage {
  final String name;
  final DateTime? date;
  final StageStatus status;

  const ExplorationStage({required this.name, this.date, required this.status});

  factory ExplorationStage.fromJson(Map j) => ExplorationStage(
        name: '${j['name'] ?? ''}',
        date: _parseDate(j['date']),
        status: StageStatus.parse(j['status']),
      );

  ExplorationStage copyWith(
          {String? name,
          DateTime? date,
          bool clearDate = false,
          StageStatus? status}) =>
      ExplorationStage(
        name: name ?? this.name,
        date: clearDate ? null : (date ?? this.date),
        status: status ?? this.status,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'date': date == null ? '' : _date(date!),
        'status': status.name,
      };
}

/// Isian kegiatan. [stages] null berarti tahapan tidak diubah (dan untuk
/// kegiatan baru berseleksi: server mengisi tahapan usulan).
class ExplorationInput {
  final String name;
  final String type;
  final String organizer;
  final bool hasSelection;
  final ActivityStatus status;
  final DateTime? startDate;
  final DateTime? endDate;
  final String link;
  final String notes;
  final List<ExplorationStage>? stages;

  /// Item Jelajah Kegiatan asal kegiatan ini; hanya dikirim saat membuat.
  final String? catalogItemId;

  const ExplorationInput({
    required this.name,
    required this.type,
    this.organizer = '',
    this.hasSelection = false,
    required this.status,
    this.startDate,
    this.endDate,
    this.link = '',
    this.notes = '',
    this.stages,
    this.catalogItemId,
  });

  ExplorationInput copyWithStages(List<ExplorationStage>? stages) =>
      ExplorationInput(
        name: name,
        type: type,
        organizer: organizer,
        hasSelection: hasSelection,
        status: status,
        startDate: startDate,
        endDate: endDate,
        link: link,
        notes: notes,
        stages: stages,
      );

  ExplorationInput copyWithStatus(ActivityStatus status) => ExplorationInput(
        name: name,
        type: type,
        organizer: organizer,
        hasSelection: hasSelection,
        status: status,
        startDate: startDate,
        endDate: endDate,
        link: link,
        notes: notes,
        stages: stages,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'type': type,
        'organizer': organizer,
        'has_selection': hasSelection,
        'status': status.name,
        'start_date': startDate == null ? '' : _date(startDate!),
        'end_date': endDate == null ? '' : _date(endDate!),
        'link': link,
        'notes': notes,
        if (stages != null) 'stages': [for (final s in stages!) s.toJson()],
        if (catalogItemId != null) 'catalog_item_id': catalogItemId,
      };
}

class ExplorationActivity extends ExplorationInput {
  final String id;
  final String? portfolioActivityId;

  const ExplorationActivity({
    required this.id,
    required super.name,
    required super.type,
    super.organizer,
    super.hasSelection,
    required super.status,
    super.startDate,
    super.endDate,
    super.link,
    super.notes,
    List<ExplorationStage> stages = const [],
    this.portfolioActivityId,
  }) : super(stages: stages);

  @override
  List<ExplorationStage> get stages => super.stages ?? const [];

  factory ExplorationActivity.fromJson(Map j) => ExplorationActivity(
        id: j['id'] as String,
        name: '${j['name'] ?? ''}',
        type: '${j['type'] ?? ''}',
        organizer: '${j['organizer'] ?? ''}',
        hasSelection: j['has_selection'] == true,
        status: ActivityStatus.parse(j['status']),
        startDate: _parseDate(j['start_date']),
        endDate: _parseDate(j['end_date']),
        link: '${j['link'] ?? ''}',
        notes: '${j['notes'] ?? ''}',
        stages: j['stages'] is List
            ? (j['stages'] as List)
                .whereType<Map>()
                .map(ExplorationStage.fromJson)
                .toList()
            : const [],
        portfolioActivityId: j['portfolio_activity_id'] as String?,
      );
}

/// Satu tenggat: tahap yang masih menunggu, bertanggal mulai hari ini.
class Deadline {
  final ExplorationActivity activity;
  final ExplorationStage stage;
  final int daysLeft;
  const Deadline(this.activity, this.stage, this.daysLeft);
}

/// Tahap menunggu bertanggal hari ini atau nanti, dari kegiatan yang masih
/// aktif, urut dari yang paling dekat.
List<Deadline> upcomingDeadlines(
    List<ExplorationActivity> activities, DateTime today) {
  final day = DateTime(today.year, today.month, today.day);
  final out = <Deadline>[];
  for (final a in activities.where((a) => a.status.isActive)) {
    for (final s in a.stages) {
      final d = s.date;
      if (s.status != StageStatus.waiting || d == null) continue;
      final left = DateTime(d.year, d.month, d.day).difference(day).inDays;
      if (left >= 0) out.add(Deadline(a, s, left));
    }
  }
  out.sort((x, y) => x.daysLeft.compareTo(y.daysLeft));
  return out;
}

/// Satu tahap bertanggal di Kalender.
typedef DatedStage = ({ExplorationActivity activity, ExplorationStage stage});

/// Tahap bertanggal dari kegiatan yang masih aktif, dikelompokkan per hari
/// (urut tanggal). Tahap yang sudah lewat atau sudah ada hasilnya tetap ikut,
/// supaya hari-hari sebelumnya tidak tampak kosong.
Map<DateTime, List<DatedStage>> stagesByDay(
    List<ExplorationActivity> activities) {
  final out = <DateTime, List<DatedStage>>{};
  for (final a in activities.where((a) => a.status.isActive)) {
    for (final s in a.stages) {
      final d = s.date;
      if (d == null) continue;
      out
          .putIfAbsent(DateTime(d.year, d.month, d.day), () => [])
          .add((activity: a, stage: s));
    }
  }
  final days = out.keys.toList()..sort();
  return {for (final d in days) d: out[d]!};
}

String deadlineLabel(int daysLeft) => switch (daysLeft) {
      0 => 'Hari ini',
      1 => 'Besok',
      _ => '$daysLeft hari lagi',
    };

class ExplorationException implements Exception {
  final String message;
  final int? statusCode;
  const ExplorationException(this.message, [this.statusCode]);
  @override
  String toString() => message;
}

class ExplorationRepository {
  ExplorationRepository({Dio? dio}) : _dio = dio ?? ApiClient.dio;
  final Dio _dio;

  static const _base = '/exploration';

  Object? _data(Response res, String fallback) {
    final body = res.data;
    final ok =
        (res.statusCode ?? 0) < 400 && body is Map && body['success'] != false;
    if (!ok) {
      final detail = body is Map ? (body['error'] ?? body['message']) : null;
      throw ExplorationException(
          detail is String && detail.isNotEmpty ? detail : fallback,
          res.statusCode);
    }
    return body['data'];
  }

  Future<List<ExplorationType>> types() async {
    final d =
        _data(await _dio.get('$_base/types'), 'Jenis kegiatan gagal dimuat');
    return d is List
        ? d.whereType<Map>().map(ExplorationType.fromJson).toList()
        : const [];
  }

  Future<List<ExplorationActivity>> activities() async {
    final d =
        _data(await _dio.get('$_base/activities'), 'Kegiatan gagal dimuat');
    return d is List
        ? d.whereType<Map>().map(ExplorationActivity.fromJson).toList()
        : const [];
  }

  Future<ExplorationActivity> activity(String id) async =>
      ExplorationActivity.fromJson(_data(
          await _dio.get('$_base/activities/$id'),
          'Kegiatan tidak ditemukan') as Map);

  Future<ExplorationActivity> create(ExplorationInput input) async =>
      ExplorationActivity.fromJson(_data(
          await _dio.post('$_base/activities', data: input.toJson()),
          'Kegiatan gagal disimpan') as Map);

  Future<ExplorationActivity> update(String id, ExplorationInput input) async =>
      ExplorationActivity.fromJson(_data(
          await _dio.put('$_base/activities/$id', data: input.toJson()),
          'Kegiatan gagal disimpan') as Map);

  Future<void> delete(String id) async => _data(
      await _dio.delete('$_base/activities/$id'), 'Kegiatan gagal dihapus');

  Future<CatalogFilters> catalogFilters() async {
    final d = _data(await _dio.get('$_base/catalog/filters'),
        'Filter katalog gagal dimuat');
    return d is Map ? CatalogFilters.fromJson(d) : const CatalogFilters();
  }

  Future<CatalogPage> catalog(CatalogQuery q, {int page = 1}) async {
    final d = _data(
        await _dio.get('$_base/catalog', queryParameters: q.toParams(page)),
        'Katalog gagal dimuat');
    return d is Map ? CatalogPage.fromJson(d) : const CatalogPage([], 1, false);
  }

  Future<CatalogItem> catalogItem(String id) async => CatalogItem.fromJson(
      _data(await _dio.get('$_base/catalog/$id'), 'Kegiatan tidak ditemukan')
          as Map);

  Future<CatalogRecommendations> recommendations() async {
    final d = _data(
        await _dio.get('$_base/recommendations'), 'Rekomendasi gagal dimuat');
    return CatalogRecommendations.fromJson(d is Map ? d : const {});
  }

  /// Menyimpan kegiatan yang sudah selesai sebagai item Portofolio.
  Future<PortfolioActivity> saveToPortfolio(
          String id, String semesterId, ActivityInput input) async =>
      PortfolioActivity.fromJson(_data(
          await _dio.post('$_base/activities/$id/portfolio',
              data: {'semester_id': semesterId, ...input.toJson()}),
          'Gagal menyimpan ke Portofolio') as Map);
}

final explorationRepositoryProvider =
    Provider<ExplorationRepository>((_) => ExplorationRepository());

/// Naik setiap kali kegiatan berubah, supaya daftar memuat ulang.
final explorationRevisionProvider = StateProvider<int>((_) => 0);

void markExplorationChanged(WidgetRef ref) =>
    ref.read(explorationRevisionProvider.notifier).state++;
