/// Teks AI dari setiap hasil, untuk ikut di laporan. Tulisan pengguna sendiri
/// tidak disertakan.
library;

import '../cv/domain/cv_job.dart';
import '../cv/domain/cv_models.dart';
import '../cv/domain/cv_quality.dart';
import '../cv/domain/cv_tailor.dart';
import '../kenalidiri/data/career_profile_api.dart';

String _lines(Iterable<String> parts) =>
    parts.map((p) => p.trim()).where((p) => p.isNotEmpty).join('\n');

String recommendationReportText(RecommendationResult r) => _lines([
      for (final p in r.professions)
        if (p.reasoning.isNotEmpty) '${p.name}: ${p.reasoning}',
      ...r.ikigaiSummary.values,
    ]);

String draftReportText(CvContent c) => _lines([
      c.summarySuggestion,
      for (final i in c.items) ...i.suggestion,
    ]);

String qualityReportText(CvQuality q) => _lines([
      for (final c in q.criteria)
        for (final i in c.issues) ...[i.text, i.suggestion],
    ]);

String jobReportText(CvJobFit f) => _lines([
      f.title,
      for (final r in f.requirements) r.label,
    ]);

String tailorReportText(CvJob job) =>
    _lines([for (final c in job.changes) c.after]);
