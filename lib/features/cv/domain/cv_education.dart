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

/// Skill per kelompok, sama dengan batas backend.
const cvMaxSkills = 20;

/// Menambah satu skill. `problem` terisi bila tidak bisa ditambahkan. [tool]
/// menaruh skill yang belum dikenal di kelompok Tools.
({CvSkills? skills, String? problem}) addCvSkill(CvSkills s, String name,
    {bool tool = false}) {
  final v = name.trim();
  if ([...s.hard, ...s.tools, ...s.soft]
      .any((x) => x.toLowerCase() == v.toLowerCase())) {
    return (skills: null, problem: '$v sudah ada di daftar skill.');
  }
  var next = groupSkills([v]);
  if (tool && next.hard.isNotEmpty) next = CvSkills(tools: [v]);
  final out = CvSkills(
      hard: [...s.hard, ...next.hard],
      tools: [...s.tools, ...next.tools],
      soft: [...s.soft, ...next.soft]);
  if ([out.hard, out.tools, out.soft].any((l) => l.length > cvMaxSkills)) {
    return (skills: null, problem: 'Skill maksimal $cvMaxSkills per kelompok.');
  }
  return (skills: out, problem: null);
}
