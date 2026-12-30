import 'cv_models.dart';

/// Satu hal yang bisa diperbaiki. [before] dan [suggestion] terisi bila
/// teksnya bisa diganti langsung dari halaman kualitas.
class CvIssue {
  final String text, activityId, title, before, suggestion;
  const CvIssue({
    required this.text,
    this.activityId = '',
    this.title = '',
    this.before = '',
    this.suggestion = '',
  });
  bool get canApply => before.isNotEmpty && suggestion.isNotEmpty;
  factory CvIssue.fromJson(Map j) => CvIssue(
        text: '${j['text'] ?? ''}',
        activityId: '${j['activity_id'] ?? ''}',
        title: '${j['title'] ?? ''}',
        before: '${j['before'] ?? ''}',
        suggestion: '${j['suggestion'] ?? ''}',
      );
}

enum CvStatus { good, improve, unchecked }

class CvCriterion {
  final String key, title, analysis, why;
  final CvStatus status;
  final List<CvIssue> issues;
  const CvCriterion({
    required this.key,
    required this.title,
    required this.status,
    this.analysis = '',
    this.why = '',
    this.issues = const [],
  });
  factory CvCriterion.fromJson(Map j) => CvCriterion(
        key: '${j['key'] ?? ''}',
        title: '${j['title'] ?? ''}',
        status: switch (j['status']) {
          'good' => CvStatus.good,
          'improve' => CvStatus.improve,
          _ => CvStatus.unchecked,
        },
        analysis: '${j['analysis'] ?? ''}',
        why: '${j['why'] ?? ''}',
        issues: [
          for (final i in (j['issues'] as List? ?? const []).whereType<Map>())
            CvIssue.fromJson(i)
        ],
      );
}

/// Kualitas CV per kriteria. Sengaja tanpa angka total: bobotnya belum
/// dikalibrasi dengan HRD.
class CvQuality {
  final List<CvCriterion> criteria;
  final int reviewsLeft;

  /// Jatah penilaian AI seluruhnya, ditentukan server.
  final int reviewLimit;
  final DateTime? reviewedAt;

  /// Bahasa CV. Kosong untuk kegiatan Portofolio.
  final String language;
  const CvQuality(
      {this.criteria = const [],
      this.reviewsLeft = 0,
      this.reviewLimit = 3,
      this.reviewedAt,
      this.language = ''});

  /// Kegiatan ditulis dalam bahasa Indonesia, jadi saran untuk CV Inggris
  /// adalah terjemahan yang hanya bisa dicek sebagian oleh server.
  bool get translated => language == 'en';

  int count(CvStatus s) => criteria.where((c) => c.status == s).length;

  String get headline =>
      '${count(CvStatus.good)} dari ${criteria.length} kriteria sudah baik';

  factory CvQuality.fromJson(Map j) => CvQuality(
        criteria: [
          for (final c in (j['criteria'] as List? ?? const []).whereType<Map>())
            CvCriterion.fromJson(c)
        ],
        reviewsLeft: (j['reviews_left'] as num?)?.toInt() ?? 0,
        reviewLimit: (j['review_limit'] as num?)?.toInt() ?? 3,
        reviewedAt: DateTime.tryParse('${j['reviewed_at'] ?? ''}')?.toLocal(),
        language: '${j['language'] ?? ''}',
      );
}

/// Isi CV dengan [before] diganti [after]: di ringkasan bila [activityId]
/// adalah `summary`, selain itu di poin kegiatan tersebut. null bila teksnya
/// sudah berubah, supaya suntingan pengguna tidak tertimpa.
CvContent? replaceCvText(
    CvContent c, String activityId, String before, String after) {
  final old = before.trim();
  if (activityId == 'summary') {
    return c.summary.trim() == old ? c.copyWith(summary: after) : null;
  }
  final i = c.items.indexWhere((it) =>
      it.activityId == activityId && it.bullets.any((b) => b.trim() == old));
  if (i < 0) return null;
  final bullets = [...c.items[i].bullets];
  bullets[bullets.indexWhere((b) => b.trim() == old)] = after;
  return c.copyWith(
      items: [...c.items]..[i] = c.items[i].copyWith(bullets: bullets));
}
