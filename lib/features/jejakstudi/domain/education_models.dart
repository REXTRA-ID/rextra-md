/// Model data Jejak Studi (Figma Task Flow 4). `fromJson` membaca jawaban
/// server maupun data versi lama yang masih tersimpan di HP.
library;

enum EducationLevel {
  sma('SMA/MA', 'SMA/MA'),
  smk('SMK', 'SMK'),
  d1('Diploma 1', 'D1'),
  d2('Diploma 2', 'D2'),
  d3('Diploma 3', 'D3'),
  d4('Diploma 4', 'D4'),
  s1('Sarjana S1', 'S1'),
  s2('Magister S2', 'S2'),
  s3('Doktor S3', 'S3'),
  profesi('Profesi', 'Profesi'),
  spesialis('Spesialis', 'Spesialis');

  final String label;
  final String short;
  const EducationLevel(this.label, this.short);

  bool get isSchool => this == sma || this == smk;

  /// Kelas yang bisa dipilih; sebagian program SMK berjalan empat tahun.
  List<int> get grades => switch (this) {
        sma => const [10, 11, 12],
        smk => const [10, 11, 12, 13],
        _ => const [],
      };

  /// Pilihan jenjang di form "Studi Ditempuh" & "Studi Diselesaikan Reguler".
  static const regular = [sma, smk, d1, d2, d3, d4, s1, s2, s3];

  /// Asal Student Exchange dan tujuan Rencana Pendidikan.
  static const college = [d1, d2, d3, d4, s1, s2, s3, profesi, spesialis];

  static EducationLevel? fromName(String? name) {
    for (final v in values) {
      if (v.name == name) return v;
    }
    return null;
  }
}

enum CompletedStudyType {
  reguler('Reguler'),
  studentExchange('Student Exchange'),
  jointDegree('Joint Degree'),
  doubleDegree('Double Degree');

  final String label;
  const CompletedStudyType(this.label);

  static CompletedStudyType fromName(String? name) {
    for (final v in values) {
      if (v.name == name) return v;
    }
    return reguler;
  }
}

/// Bulan + tahun (tanpa tanggal), sesuai picker bulan di Figma.
class MonthYear implements Comparable<MonthYear> {
  final int year;
  final int month; // 1-12

  const MonthYear(this.year, this.month);

  factory MonthYear.now() {
    final n = DateTime.now();
    return MonthYear(n.year, n.month);
  }

  static const monthNames = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  static const monthShort = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  String get label => '${monthNames[month - 1]} $year';

  /// Tahun ajaran sekolah, dimulai bulan Juli.
  int get schoolYear => month >= 7 ? year : year - 1;

  static MonthYear? tryParse(Object? raw) {
    if (raw is! String) return null;
    final parts = raw.split('-');
    if (parts.length != 2) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (y == null || m == null || m < 1 || m > 12) return null;
    return MonthYear(y, m);
  }

  String toJson() => '$year-${month.toString().padLeft(2, '0')}';

  bool isAfter(MonthYear other) => compareTo(other) > 0;

  @override
  int compareTo(MonthYear other) =>
      year != other.year ? year - other.year : month - other.month;

  @override
  bool operator ==(Object other) =>
      other is MonthYear && other.year == year && other.month == month;

  @override
  int get hashCode => Object.hash(year, month);
}

String _text(Map raw, String key, [String? oldKey]) =>
    raw[key] as String? ??
    (oldKey == null ? null : raw[oldKey] as String?) ??
    '';

String? _optional(Map raw, String key, [String? oldKey]) {
  final v = _text(raw, key, oldKey);
  return v.isEmpty ? null : v;
}

/// Pendidikan yang sedang ditempuh (maksimal satu, tampil di kartu
/// "Status Pendidikan"). Pendidikan tinggi memakai semester dan IPK;
/// SMA/MA dan SMK memakai [grade].
class OngoingEducation {
  /// Id server; kosong bila belum tersimpan.
  final String id;

  /// Id buatan HP, sama di setiap percobaan simpan supaya tidak tercatat dua
  /// kali.
  final String clientId;
  final EducationLevel level;
  final String university;
  final String faculty;
  final String program;
  final MonthYear startDate;
  final MonthYear estimatedGraduation;
  final int? currentSemester;
  final MonthYear? currentSemesterStart;
  final int? nextSemester;
  final MonthYear? nextSemesterStart;

  /// Null di semester 1 (belum ada nilai) dan untuk sekolah.
  final double? gpa;
  final int? grade;

  /// Diisi lewat modal Konfirmasi Perubahan Semester ("Ya, ini semester
  /// terakhir").
  final bool isFinalSemester;

  const OngoingEducation({
    required this.id,
    this.clientId = '',
    required this.level,
    required this.university,
    this.faculty = '',
    required this.program,
    required this.startDate,
    required this.estimatedGraduation,
    this.currentSemester,
    this.currentSemesterStart,
    this.nextSemester,
    this.nextSemesterStart,
    this.gpa,
    this.grade,
    this.isFinalSemester = false,
  });

  String get title =>
      program.isEmpty ? level.short : '${level.short} - $program';

  /// Semester berikutnya seharusnya sudah mulai -> tampilkan pengingat
  /// "Sepertinya sudah berganti semester".
  bool needsSemesterUpdate(MonthYear now) {
    final next = nextSemesterStart;
    return !isFinalSemester && next != null && !next.isAfter(now);
  }

  /// Tahun ajaran sudah berganti sejak mulai kelas 10, tetapi kelasnya belum.
  bool needsGradeUpdate(MonthYear now) {
    final g = grade;
    return g != null &&
        g < level.grades.last &&
        !needsGraduationUpdate(now) &&
        10 + now.schoolYear - startDate.schoolYear > g;
  }

  /// Semester terakhir (atau sekolah) dan estimasi lulus sudah lewat ->
  /// pengingat untuk menyelesaikan status.
  bool needsGraduationUpdate(MonthYear now) =>
      (isFinalSemester || level.isSchool) && !estimatedGraduation.isAfter(now);

  OngoingEducation copyWith({
    int? currentSemester,
    MonthYear? currentSemesterStart,
    int? nextSemester,
    MonthYear? nextSemesterStart,
    MonthYear? estimatedGraduation,
    double? gpa,
    int? grade,
    bool? isFinalSemester,
  }) {
    return OngoingEducation(
      id: id,
      clientId: clientId,
      level: level,
      university: university,
      faculty: faculty,
      program: program,
      startDate: startDate,
      estimatedGraduation: estimatedGraduation ?? this.estimatedGraduation,
      currentSemester: currentSemester ?? this.currentSemester,
      currentSemesterStart: currentSemesterStart ?? this.currentSemesterStart,
      nextSemester: nextSemester ?? this.nextSemester,
      nextSemesterStart: nextSemesterStart ?? this.nextSemesterStart,
      gpa: gpa ?? this.gpa,
      grade: grade ?? this.grade,
      isFinalSemester: isFinalSemester ?? this.isFinalSemester,
    );
  }

  Map<String, dynamic> toJson() => {
        'client_id': clientId,
        'status': 'ongoing',
        'level': level.name,
        'institution': university,
        'program': program,
        'start_date': startDate.toJson(),
        'end_date': estimatedGraduation.toJson(),
        if (level.isSchool)
          'grade': grade
        else ...{
          'faculty': faculty,
          'current_semester': currentSemester,
          'current_semester_start': currentSemesterStart?.toJson(),
          'next_semester': nextSemester,
          'next_semester_start': nextSemesterStart?.toJson(),
          'gpa': gpa,
          'is_final_semester': isFinalSemester,
        },
      };

  static OngoingEducation? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final level = EducationLevel.fromName(raw['level'] as String?);
    final start = MonthYear.tryParse(raw['start_date']);
    final grad =
        MonthYear.tryParse(raw['end_date'] ?? raw['estimated_graduation']);
    if (level == null || start == null || grad == null) return null;
    return OngoingEducation(
      id: _text(raw, 'id'),
      clientId: _text(raw, 'client_id'),
      level: level,
      university: _text(raw, 'institution', 'university'),
      faculty: _text(raw, 'faculty'),
      program: _text(raw, 'program'),
      startDate: start,
      estimatedGraduation: grad,
      currentSemester: (raw['current_semester'] as num?)?.toInt(),
      currentSemesterStart: MonthYear.tryParse(raw['current_semester_start']),
      nextSemester: (raw['next_semester'] as num?)?.toInt(),
      nextSemesterStart: MonthYear.tryParse(raw['next_semester_start']),
      gpa: (raw['gpa'] as num?)?.toDouble(),
      grade: (raw['grade'] as num?)?.toInt(),
      isFinalSemester: raw['is_final_semester'] == true,
    );
  }
}

/// Pendidikan yang sudah diselesaikan (Riwayat Studi).
///
/// Reguler / Joint / Double Degree memakai field fakultas, total semester
/// & IPK final. Student Exchange memakai field program exchange,
/// perguruan tinggi & negara tujuan, dan nilai akhir opsional. SMA/MA dan
/// SMK hanya memakai nilai akhir opsional.
class CompletedEducation {
  final String id;
  final String clientId;
  final CompletedStudyType type;
  final EducationLevel level;
  final String university;
  final String program;
  final MonthYear startDate;
  final MonthYear endDate;

  // Reguler / Joint / Double Degree
  final String? faculty;
  final int? totalSemesters;
  final double? finalGpa;

  // Student Exchange
  final String? exchangeProgram;
  final String? hostUniversity;
  final String? hostCountry;
  final String? finalScore;

  const CompletedEducation({
    required this.id,
    this.clientId = '',
    required this.type,
    required this.level,
    required this.university,
    required this.program,
    required this.startDate,
    required this.endDate,
    this.faculty,
    this.totalSemesters,
    this.finalGpa,
    this.exchangeProgram,
    this.hostUniversity,
    this.hostCountry,
    this.finalScore,
  });

  bool get isExchange => type == CompletedStudyType.studentExchange;

  /// Judul kartu Riwayat Studi, mis. "D3 - Ilmu Komputer".
  String get title => isExchange
      ? 'Exchange - ${exchangeProgram ?? program}'
      : program.isEmpty
          ? level.short
          : '${level.short} - $program';

  String get subtitle =>
      isExchange ? (hostUniversity ?? university) : university;

  String get yearRange => startDate.year == endDate.year
      ? '${startDate.year}'
      : '${startDate.year}-${endDate.year}';

  Map<String, dynamic> toJson() => {
        'client_id': clientId,
        'status': 'completed',
        'type': type.name,
        'level': level.name,
        'institution': university,
        'program': program,
        'start_date': startDate.toJson(),
        'end_date': endDate.toJson(),
        'faculty': faculty,
        'total_semesters': totalSemesters,
        'gpa': finalGpa,
        'exchange_program': exchangeProgram,
        'host_institution': hostUniversity,
        'host_country': hostCountry,
        'final_score': finalScore,
      };

  static CompletedEducation? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final level = EducationLevel.fromName(raw['level'] as String?);
    final start = MonthYear.tryParse(raw['start_date']);
    final end = MonthYear.tryParse(raw['end_date']);
    if (level == null || start == null || end == null) return null;
    return CompletedEducation(
      id: _text(raw, 'id'),
      clientId: _text(raw, 'client_id'),
      type: CompletedStudyType.fromName(raw['type'] as String?),
      level: level,
      university: _text(raw, 'institution', 'university'),
      program: _text(raw, 'program'),
      startDate: start,
      endDate: end,
      faculty: _optional(raw, 'faculty'),
      totalSemesters: (raw['total_semesters'] as num?)?.toInt(),
      finalGpa: ((raw['gpa'] ?? raw['final_gpa']) as num?)?.toDouble(),
      exchangeProgram: _optional(raw, 'exchange_program'),
      hostUniversity: _optional(raw, 'host_institution', 'host_university'),
      hostCountry: _optional(raw, 'host_country'),
      finalScore: _optional(raw, 'final_score'),
    );
  }
}

/// Rencana Pendidikan: studi yang baru direncanakan. Tidak masuk CV sampai
/// studinya dimulai.
class PlannedEducation {
  final String id;
  final String clientId;
  final EducationLevel level;
  final MonthYear startDate;
  final MonthYear endDate;

  /// Kosong bila belum ditentukan.
  final String university;
  final String program;

  const PlannedEducation({
    required this.id,
    this.clientId = '',
    required this.level,
    required this.startDate,
    required this.endDate,
    this.university = '',
    this.program = '',
  });

  String get title =>
      program.isEmpty ? level.label : '${level.short} - $program';

  Map<String, dynamic> toJson() => {
        'client_id': clientId,
        'status': 'planned',
        'level': level.name,
        'institution': university,
        'program': program,
        'start_date': startDate.toJson(),
        'end_date': endDate.toJson(),
      };

  static PlannedEducation? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final level = EducationLevel.fromName(raw['level'] as String?);
    final start = MonthYear.tryParse(raw['start_date']);
    final end = MonthYear.tryParse(raw['end_date']);
    if (level == null || start == null || end == null) return null;
    return PlannedEducation(
      id: _text(raw, 'id'),
      clientId: _text(raw, 'client_id'),
      level: level,
      startDate: start,
      endDate: end,
      university: _text(raw, 'institution'),
      program: _text(raw, 'program'),
    );
  }
}

/// Data versi lama yang masih di HP karena belum diterima server.
class LocalEducation {
  final String title;

  /// Alasan server menolaknya; null bila belum sempat terkirim.
  final String? problem;
  const LocalEducation(this.title, [this.problem]);
}

class EducationData {
  final OngoingEducation? ongoing;
  final List<CompletedEducation> completed;
  final List<PlannedEducation> planned;
  final List<LocalEducation> local;

  const EducationData({
    this.ongoing,
    this.completed = const [],
    this.planned = const [],
    this.local = const [],
  });

  bool get isEmpty => ongoing == null && completed.isEmpty;

  EducationData withLocal(List<LocalEducation> local) => EducationData(
      ongoing: ongoing, completed: completed, planned: planned, local: local);

  factory EducationData.fromJson(Object? raw) {
    if (raw is! Map) return const EducationData();
    List<T> list<T extends Object>(String key, T? Function(Object?) parse) =>
        switch (raw[key]) {
          final List l => l.map(parse).whereType<T>().toList(),
          _ => const [],
        };
    return EducationData(
      ongoing: OngoingEducation.fromJson(raw['ongoing']),
      completed: list('completed', CompletedEducation.fromJson),
      planned: list('planned', PlannedEducation.fromJson),
    );
  }
}

/// Parse IPK "3,75" / "3.75" -> 3.75. Null kalau bukan angka 0-4.
double? parseGpa(String raw) {
  final v = double.tryParse(raw.trim().replaceAll(',', '.'));
  if (v == null || v < 0 || v > 4) return null;
  return v;
}

String formatGpa(double v) => v.toStringAsFixed(2);
