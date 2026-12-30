import '../../jejakstudi/domain/education_models.dart';

/// Batas server untuk skill di satu rencana.
const maxPlanSkills = 30;

List<T> _list<T>(Object? raw, T Function(Map) parse) =>
    raw is List ? raw.whereType<Map>().map(parse).toList() : const [];

class ProfessionOption {
  final String name;
  final List<String> skills;
  const ProfessionOption(this.name, this.skills);

  factory ProfessionOption.fromJson(Map json) => ProfessionOption(
      '${json['name'] ?? ''}',
      json['skills'] is List
          ? (json['skills'] as List).whereType<String>().toList()
          : const []);
}

enum SkillStatus {
  /// Disebut di kegiatan Portofolio.
  shown,

  /// Menurut pengguna sendiri, belum ada buktinya.
  claimed,
  missing;

  static SkillStatus parse(Object? v) =>
      values.where((s) => s.name == v).firstOrNull ?? missing;
}

class SkillState {
  final String name;
  final bool required;
  final SkillStatus status;

  /// Kalimat pengguna yang menyebut skill ini, dan kegiatannya.
  final String evidence;
  final String activity;

  const SkillState(this.name,
      {this.required = true,
      this.status = SkillStatus.missing,
      this.evidence = '',
      this.activity = ''});

  factory SkillState.fromJson(Map json) => SkillState('${json['name'] ?? ''}',
      required: json['priority'] != 'dianjurkan',
      status: SkillStatus.parse(json['status']),
      evidence: '${json['evidence'] ?? ''}',
      activity: '${json['activity'] ?? ''}');
}

class PlanTarget {
  final String position;

  /// Kosong bila posisi ini belum ada di Kamus Karier.
  final String profession;
  final List<SkillState> skills;
  const PlanTarget(this.position, this.profession, this.skills);

  factory PlanTarget.fromJson(Map json) => PlanTarget(
      '${json['position'] ?? ''}',
      '${json['profession'] ?? ''}',
      _list(json['skills'], SkillState.fromJson));

  List<SkillState> withStatus(SkillStatus s) =>
      skills.where((k) => k.status == s).toList();
}

class PlanStep {
  /// Kosong untuk langkah yang belum tersimpan.
  final String id;
  final String title;
  final String skill;
  final MonthYear targetMonth;
  final bool done;
  final bool late;

  const PlanStep(
      {this.id = '',
      required this.title,
      this.skill = '',
      required this.targetMonth,
      this.done = false,
      this.late = false});

  factory PlanStep.fromJson(Map json) => PlanStep(
      id: '${json['id'] ?? ''}',
      title: '${json['title'] ?? ''}',
      skill: '${json['skill'] ?? ''}',
      targetMonth: MonthYear.tryParse(json['target_month']) ?? MonthYear.now(),
      done: json['done_at'] != null,
      late: json['late'] == true);

  PlanStep copyWith({String? title, MonthYear? targetMonth, bool? done}) =>
      PlanStep(
          id: id,
          title: title ?? this.title,
          skill: skill,
          targetMonth: targetMonth ?? this.targetMonth,
          done: done ?? this.done,
          late: late);

  Map<String, dynamic> toJson() =>
      {'title': title, 'target_month': targetMonth.toJson(), 'done': done};
}

class RoadmapPeriod {
  final String label;
  final MonthYear start;

  /// Null untuk bagian terakhir, yang tidak punya batas.
  final MonthYear? end;
  final List<PlanStep> steps;
  const RoadmapPeriod(this.label, this.start, this.end, this.steps);

  factory RoadmapPeriod.fromJson(Map json) => RoadmapPeriod(
      '${json['label'] ?? ''}',
      MonthYear.tryParse(json['start']) ?? MonthYear.now(),
      MonthYear.tryParse(json['end']),
      _list(json['steps'], PlanStep.fromJson));

  String get range =>
      end == null ? 'Mulai ${start.label}' : '${start.label} – ${end!.label}';
}

class Roadmap {
  final List<PlanTarget> targets;

  /// `semester`, `kelas`, atau `waktu` (tanpa studi yang sedang ditempuh).
  final String basis;
  final List<PlanStep> earlier;
  final List<RoadmapPeriod> periods;
  final int total;
  final int done;
  final int late;

  const Roadmap(
      {required this.targets,
      required this.basis,
      required this.earlier,
      required this.periods,
      required this.total,
      required this.done,
      required this.late});

  factory Roadmap.fromJson(Map json) => Roadmap(
        targets: _list(json['targets'], PlanTarget.fromJson),
        basis: '${json['basis'] ?? ''}',
        earlier: _list(json['earlier'], PlanStep.fromJson),
        periods: _list(json['periods'], RoadmapPeriod.fromJson),
        total: (json['total'] as num?)?.toInt() ?? 0,
        done: (json['done'] as num?)?.toInt() ?? 0,
        late: (json['late'] as num?)?.toInt() ?? 0,
      );

  /// Skill (huruf kecil) yang sudah punya langkah, dan di bagian mana.
  Map<String, String> get plannedSkills => {
        for (final s in earlier) s.skill.toLowerCase(): 'Sebelumnya',
        for (final p in periods)
          for (final s in p.steps) s.skill.toLowerCase(): p.label,
      };

  /// Skill yang belum ada dan belum punya langkah.
  int get unplannedSkills {
    final planned = plannedSkills;
    return {
      for (final t in targets)
        for (final s in t.withStatus(SkillStatus.missing))
          if (!planned.containsKey(s.name.toLowerCase())) s.name.toLowerCase(),
    }.length;
  }
}
