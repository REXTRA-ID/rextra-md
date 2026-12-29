import '../../jejakstudi/domain/education_models.dart';
import 'cv_models.dart';

String _gpa(double? v, String language) {
  if (v == null || v <= 0) return '';
  final text = v.toStringAsFixed(2);
  return language == 'id' ? text.replaceAll('.', ',') : text;
}

/// Salinan Jejak Studi untuk CV: studi yang sedang ditempuh dulu, lalu
/// riwayat studi dari yang terbaru. Data ini disimpan di draf CV karena
/// Jejak Studi baru ada di perangkat.
List<CvEducation> cvEducationFrom(EducationData data, String language) {
  final completed = [...data.completed]
    ..sort((a, b) => b.endDate.compareTo(a.endDate));
  return [
    if (data.ongoing case final o?)
      CvEducation(
        level: o.level.short,
        institution: o.university,
        program: o.program,
        start: o.startDate.toJson(),
        end: o.estimatedGraduation.toJson(),
        ongoing: true,
        gpa: _gpa(o.gpa, language),
      ),
    for (final c in completed)
      CvEducation(
        level: c.isExchange ? 'Exchange' : c.level.short,
        institution:
            c.isExchange ? (c.hostUniversity ?? c.university) : c.university,
        program: c.isExchange ? (c.exchangeProgram ?? c.program) : c.program,
        start: c.startDate.toJson(),
        end: c.endDate.toJson(),
        gpa: _gpa(c.finalGpa, language),
      ),
  ].take(5).toList();
}

/// Skill pilihan Rencana Karier dikelompokkan untuk CV.
const _toolSkills = {'Figma', 'Microsoft Excel', 'Flutter'};
const _softSkills = {'Public Speaking'};

CvSkills groupSkills(Iterable<String> picked) => CvSkills(
      hard: [
        for (final s in picked)
          if (!_toolSkills.contains(s) && !_softSkills.contains(s)) s
      ],
      tools: [
        for (final s in picked)
          if (_toolSkills.contains(s)) s
      ],
      soft: [
        for (final s in picked)
          if (_softSkills.contains(s)) s
      ],
    );
