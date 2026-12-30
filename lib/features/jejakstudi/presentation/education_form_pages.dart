import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand_widgets.dart';
import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../profil_studi/study_profile.dart';
import '../data/education_repository.dart';
import '../domain/education_models.dart';
import 'providers/jejak_studi_provider.dart';
import 'widgets/js_load.dart';
import 'widgets/js_widgets.dart';

String? _required(String v, String msg) => v.trim().isEmpty ? msg : null;

void _afterSave(BuildContext context, {required bool isEdit}) {
  if (isEdit) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Perubahan data pendidikan disimpan.')),
    );
    popOrGo(context, '/jejak-studi');
  } else {
    context.go('/jejak-studi/berhasil?aksi=tambah');
  }
}

void _showSaveError(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(error is EducationException
          ? error.message
          : 'Data belum tersimpan. Coba lagi beberapa saat lagi.')));
}

/// Nama sekolah dan jurusan, dipakai form ditempuh dan diselesaikan.
/// SMA/MA memilih dari daftar; SMK mengetik jurusannya.
List<Widget> _schoolFields({
  required EducationLevel level,
  required TextEditingController school,
  required TextEditingController major,
  required Map<String, String> errors,
  required VoidCallback onChanged,
}) =>
    [
      JsField(
        label: 'Nama Sekolah',
        error: errors['university'],
        child: JsTextField(
          controller: school,
          hint: 'Masukkan nama sekolah',
          hasError: errors.containsKey('university'),
        ),
      ),
      JsField(
        label: 'Jurusan',
        error: errors['program'],
        child: level == EducationLevel.sma
            ? JsSelectField<String>(
                value: major.text.isEmpty ? null : major.text,
                options: {
                  ...smaMajors,
                  if (major.text.isNotEmpty) major.text,
                }.toList(),
                labelOf: (m) => m,
                hint: 'Pilih jurusan',
                hasError: errors.containsKey('program'),
                onChanged: (v) {
                  major.text = v;
                  onChanged();
                },
              )
            : JsTextField(
                controller: major,
                hint: 'Contoh: Teknik Komputer dan Jaringan',
                hasError: errors.containsKey('program'),
              ),
      ),
    ];

/// Tanpa penjurusan disimpan kosong, supaya tidak tercetak di CV.
String _majorFromForm(TextEditingController c) =>
    c.text.trim() == noSmaMajor ? '' : c.text.trim();

String _majorToForm(EducationLevel level, String program) =>
    level == EducationLevel.sma && program.isEmpty ? noSmaMajor : program;

// ---------------------------------------------------------------------------
// Tambah / Edit Studi Ditempuh (Figma 7490:75694, 7739:87056, 7683:70448)
// ---------------------------------------------------------------------------

class OngoingEducationFormPage extends ConsumerStatefulWidget {
  /// Null = tambah baru.
  final String? editId;

  /// Diisi dari tombol "Mulai Studi" di Rencana Pendidikan: form diisi awal
  /// dari rencana itu, dan rencananya berubah menjadi studi yang ditempuh.
  final String? planId;
  const OngoingEducationFormPage({super.key, this.editId, this.planId});

  @override
  ConsumerState<OngoingEducationFormPage> createState() =>
      _OngoingEducationFormPageState();
}

class _OngoingEducationFormPageState
    extends ConsumerState<OngoingEducationFormPage> {
  final _university = TextEditingController();
  final _faculty = TextEditingController();
  final _program = TextEditingController();
  final _semester = TextEditingController();
  final _nextSemester = TextEditingController();
  final _gpa = TextEditingController();
  EducationLevel? _level;
  MonthYear? _start;
  MonthYear? _graduation;
  MonthYear? _semesterStart;
  MonthYear? _nextSemesterStart;
  OngoingEducation? _editing;
  PlannedEducation? _plan;
  int? _grade;
  final _clientId = JejakStudiNotifier.newId();

  bool _initialized = false;
  bool _saving = false;
  Map<String, String> _errors = const {};

  bool get _isEdit => widget.editId != null;
  bool get _isSchool => _level?.isSchool ?? false;

  @override
  void dispose() {
    for (final c in [
      _university,
      _faculty,
      _program,
      _semester,
      _nextSemester,
      _gpa,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _init(EducationData data) {
    _initialized = true;
    final plan = data.planned.where((p) => p.id == widget.planId).firstOrNull;
    if (plan != null) {
      _plan = plan;
      _level = plan.level;
      _university.text = plan.university;
      _program.text = plan.program;
      _start = plan.startDate;
      _graduation = plan.endDate;
      _semester.text = '1';
      _semesterStart = plan.startDate;
      _nextSemester.text = '2';
      return;
    }
    if (!_isEdit) {
      _fillFromProfile();
      return;
    }
    final e = data.ongoing;
    if (e == null || e.id != widget.editId) return;
    _editing = e;
    _level = e.level;
    _university.text = e.university;
    _faculty.text = e.faculty;
    _program.text = _majorToForm(e.level, e.program);
    _start = e.startDate;
    _graduation = e.estimatedGraduation;
    _semester.text = '${e.currentSemester ?? ''}';
    _semesterStart = e.currentSemesterStart;
    _nextSemester.text = '${e.nextSemester ?? ''}';
    _nextSemesterStart = e.nextSemesterStart;
    _gpa.text = e.gpa == null ? '' : formatGpa(e.gpa!);
    _grade = e.grade;
  }

  /// Isian awal dari Lengkapi Profil. Kolom yang sudah diisi tidak ditimpa.
  Future<void> _fillFromProfile() async {
    final StudyProfile p;
    try {
      p = await ref.read(studyProfileProvider.future);
    } catch (_) {
      return; // form tetap bisa diisi sendiri
    }
    if (!mounted || _level != null || _university.text.isNotEmpty) return;
    setState(() {
      _university.text = p.institution;
      switch (p.kind) {
        case StudyKind.sma || StudyKind.smk:
          _level =
              p.kind == StudyKind.sma ? EducationLevel.sma : EducationLevel.smk;
          _program.text = p.major;
          _grade = p.grade;
        case StudyKind.mahasiswa when p.semester != null:
          _semester.text = '${p.semester}';
          _nextSemester.text = '${p.semester! + 1}';
        case _:
          break;
      }
    });
  }

  void _pickLevel(EducationLevel level) => setState(() {
        // Jurusan sekolah dan program studi bukan isian yang sama.
        if (_level != null &&
            _level != level &&
            (_isSchool || level.isSchool)) {
          _program.clear();
        }
        _level = level;
        if (!level.grades.contains(_grade)) _grade = null;
        _errors = const {};
      });

  Map<String, String> _validate() {
    if (_isSchool) {
      final e = <String, String?>{
        'university': _required(_university.text, 'Nama sekolah wajib diisi'),
        'program': _required(_program.text, 'Jurusan wajib diisi'),
        'grade': _grade == null ? 'Kelas saat ini wajib dipilih' : null,
        'start': _start == null ? 'Bulan mulai sekolah wajib diisi' : null,
        'graduation': _graduation == null
            ? 'Estimasi kelulusan wajib diisi'
            : (_start != null && !_graduation!.isAfter(_start!))
                ? 'Estimasi kelulusan harus setelah bulan mulai'
                : null,
      };
      e.removeWhere((_, v) => v == null);
      return e.cast<String, String>();
    }
    final e = <String, String?>{
      'level': _level == null ? 'Jenjang pendidikan wajib dipilih' : null,
      'university':
          _required(_university.text, 'Nama perguruan tinggi wajib diisi'),
      'faculty': _required(_faculty.text, 'Nama fakultas wajib diisi'),
      'program': _required(_program.text, 'Program studi wajib diisi'),
      'start': _start == null ? 'Tanggal mulai perkuliahan wajib diisi' : null,
      'graduation': _graduation == null
          ? 'Estimasi kelulusan wajib diisi'
          : (_start != null && !_graduation!.isAfter(_start!))
              ? 'Estimasi kelulusan harus setelah tanggal mulai'
              : null,
      'semester': _required(_semester.text, 'Semester saat ini wajib diisi') ??
          ((int.tryParse(_semester.text) ?? 0) < 1
              ? 'Semester tidak valid'
              : null),
      'semesterStart': _semesterStart == null
          ? 'Periode mulai semester saat ini wajib diisi'
          : null,
      'nextSemester': _required(
              _nextSemester.text, 'Semester berikutnya wajib diisi') ??
          ((int.tryParse(_nextSemester.text) ?? 0) <=
                  (int.tryParse(_semester.text) ?? 0)
              ? 'Semester berikutnya harus lebih besar dari semester saat ini'
              : null),
      'nextSemesterStart': _nextSemesterStart == null
          ? 'Perkiraan semester berikutnya wajib diisi'
          : (_semesterStart != null &&
                  !_nextSemesterStart!.isAfter(_semesterStart!))
              ? 'Harus setelah semester saat ini dimulai'
              : null,
      'gpa': _gpa.text.trim().isEmpty
          // Belum ada nilai sebelum semester pertama selesai.
          ? _semester.text == '1'
              ? null
              : 'IPK saat ini wajib diisi'
          : parseGpa(_gpa.text) == null
              ? 'Format IPK tidak valid'
              : null,
    };
    e.removeWhere((_, v) => v == null);
    return e.cast<String, String>();
  }

  Future<void> _save() async {
    final errors = _validate();
    setState(() => _errors = errors);
    if (errors.isNotEmpty) return revealFirstError(context);

    final e = OngoingEducation(
      id: _editing?.id ?? '',
      clientId: _editing?.clientId ?? _clientId,
      level: _level!,
      university: _university.text.trim(),
      faculty: _isSchool ? '' : _faculty.text.trim(),
      program: _majorFromForm(_program),
      startDate: _start!,
      estimatedGraduation: _graduation!,
      currentSemester: _isSchool ? null : int.parse(_semester.text),
      currentSemesterStart: _semesterStart,
      nextSemester: _isSchool ? null : int.parse(_nextSemester.text),
      nextSemesterStart: _nextSemesterStart,
      gpa: _isSchool ? null : parseGpa(_gpa.text),
      grade: _isSchool ? _grade : null,
      isFinalSemester: _editing?.isFinalSemester ?? false,
    );
    setState(() => _saving = true);
    try {
      await ref
          .read(jejakStudiProvider.notifier)
          .saveOngoing(e, planId: _plan?.id);
      if (!mounted) return;
      _afterSave(context, isEdit: _isEdit);
    } catch (e) {
      if (mounted) _showSaveError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String get _heading => _isEdit
      ? 'Edit Studi Ditempuh'
      : widget.planId != null
          ? 'Mulai Studi'
          : 'Tambah Studi Ditempuh';

  @override
  Widget build(BuildContext context) {
    const message =
        'Lengkapi data pendidikan untuk mendukung perencanaan karier berbasis semester.';
    final data = ref.watch(jejakStudiProvider).valueOrNull;
    if (data == null) {
      return jsLoadPage(
          heading: _heading, message: message, pose: RexiPose.menulis);
    }
    if (!_initialized) _init(data);

    return JsPage(
      heading: _heading,
      message: message,
      pose: RexiPose.menulis,
      bottom: AuthPrimaryButton(
          label: 'Simpan Data', onPressed: _save, loading: _saving),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          JsField(
            label: 'Jenjang Pendidikan',
            error: _errors['level'],
            child: JsSelectField<EducationLevel>(
              value: _level,
              options: EducationLevel.regular,
              labelOf: (l) => l.label,
              hint: 'Pilih jenjang pendidikan',
              hasError: _errors.containsKey('level'),
              onChanged: _pickLevel,
            ),
          ),
          if (_isSchool)
            ..._schoolForm()
          else ...[
            JsField(
              label: 'Nama Perguruan Tinggi',
              error: _errors['university'],
              child: JsSuggestField(
                controller: _university,
                hint: 'Masukkan nama perguruan tinggi',
                suggestions: kUniversitySuggestions,
                hasError: _errors.containsKey('university'),
              ),
            ),
            JsField(
              label: 'Nama Fakultas',
              error: _errors['faculty'],
              child: JsTextField(
                controller: _faculty,
                hint: 'Masukkan nama fakultas',
                hasError: _errors.containsKey('faculty'),
              ),
            ),
            JsField(
              label: 'Program Studi',
              error: _errors['program'],
              child: JsTextField(
                controller: _program,
                hint: 'Masukkan nama program studi',
                hasError: _errors.containsKey('program'),
              ),
            ),
            const JsSection('Masa studi', top: 14),
            JsField(
              label: 'Tanggal Mulai Perkuliahan',
              error: _errors['start'],
              child: JsMonthField(
                value: _start,
                hint: 'Pilih bulan dan tahun mulai',
                hasError: _errors.containsKey('start'),
                onChanged: (v) => setState(() => _start = v),
              ),
            ),
            JsField(
              label: 'Estimasi Kelulusan',
              error: _errors['graduation'],
              child: JsMonthField(
                value: _graduation,
                hint: 'Pilih bulan dan tahun estimasi lulus',
                hasError: _errors.containsKey('graduation'),
                onChanged: (v) => setState(() => _graduation = v),
              ),
            ),
            const JsSection('Semester', top: 14),
            JsField(
              label: 'Semester Saat Ini',
              error: _errors['semester'],
              child: JsTextField(
                controller: _semester,
                hint: 'Masukkan semester saat ini',
                keyboardType: TextInputType.number,
                inputFormatters: digitsOnly,
                hasError: _errors.containsKey('semester'),
                onChanged: (v) {
                  // Isi otomatis semester berikutnya (masih bisa diubah).
                  final n = int.tryParse(v);
                  if (n != null) _nextSemester.text = '${n + 1}';
                },
              ),
            ),
            JsField(
              label: 'Semester Saat Ini Dimulai',
              error: _errors['semesterStart'],
              child: JsMonthField(
                value: _semesterStart,
                hint: 'Pilih bulan dan tahun dimulai',
                hasError: _errors.containsKey('semesterStart'),
                onChanged: (v) => setState(() => _semesterStart = v),
              ),
            ),
            JsField(
              label: 'Semester Berikutnya',
              error: _errors['nextSemester'],
              child: JsTextField(
                controller: _nextSemester,
                hint: 'Masukkan semester berikutnya',
                keyboardType: TextInputType.number,
                inputFormatters: digitsOnly,
                hasError: _errors.containsKey('nextSemester'),
              ),
            ),
            JsField(
              label: 'Perkiraan Semester Berikutnya Dimulai',
              error: _errors['nextSemesterStart'],
              child: JsMonthField(
                value: _nextSemesterStart,
                hint: 'Pilih bulan dan tahun dimulai',
                hasError: _errors.containsKey('nextSemesterStart'),
                onChanged: (v) => setState(() => _nextSemesterStart = v),
              ),
            ),
            JsField(
              label: 'IPK Saat Ini',
              error: _errors['gpa'],
              helper: 'Kosongkan kalau kamu masih di semester 1',
              child: JsTextField(
                controller: _gpa,
                hint: 'Masukkan IPK Saat ini',
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: gpaInputFormatters,
                hasError: _errors.containsKey('gpa'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _schoolForm() => [
        ..._schoolFields(
          level: _level!,
          school: _university,
          major: _program,
          errors: _errors,
          onChanged: () => setState(() {}),
        ),
        const JsSection('Kelas dan masa studi', top: 14),
        JsField(
          label: 'Kelas Saat Ini',
          error: _errors['grade'],
          child: JsSelectField<int>(
            value: _grade,
            options: _level!.grades,
            labelOf: (g) => 'Kelas $g',
            hint: 'Pilih kelas',
            hasError: _errors.containsKey('grade'),
            onChanged: (v) => setState(() => _grade = v),
          ),
        ),
        JsField(
          label: 'Mulai Sekolah',
          error: _errors['start'],
          helper: 'Bulan kamu masuk kelas 10',
          child: JsMonthField(
            value: _start,
            hint: 'Pilih bulan dan tahun mulai',
            hasError: _errors.containsKey('start'),
            onChanged: (v) => setState(() => _start = v),
          ),
        ),
        JsField(
          label: 'Estimasi Kelulusan',
          error: _errors['graduation'],
          child: JsMonthField(
            value: _graduation,
            hint: 'Pilih bulan dan tahun estimasi lulus',
            hasError: _errors.containsKey('graduation'),
            onChanged: (v) => setState(() => _graduation = v),
          ),
        ),
      ];
}

// ---------------------------------------------------------------------------
// Tambah / Edit Studi Diselesaikan (Figma 7582:74881, 7754:79692,
// 7754:79953, 7582:75355)
// ---------------------------------------------------------------------------

class CompletedEducationFormPage extends ConsumerStatefulWidget {
  /// Null = tambah baru.
  final String? editId;

  /// Diisi dari tombol "Selesaikan Status": form diisi awal dari studi
  /// yang sedang ditempuh, lalu studi itu dihapus setelah disimpan.
  final String? fromOngoingId;

  const CompletedEducationFormPage(
      {super.key, this.editId, this.fromOngoingId});

  @override
  ConsumerState<CompletedEducationFormPage> createState() =>
      _CompletedEducationFormPageState();
}

class _CompletedEducationFormPageState
    extends ConsumerState<CompletedEducationFormPage> {
  final _university = TextEditingController();
  final _faculty = TextEditingController();
  final _program = TextEditingController();
  final _gpa = TextEditingController();
  final _exchangeProgram = TextEditingController();
  final _hostUniversity = TextEditingController();
  final _hostCountry = TextEditingController();
  final _finalScore = TextEditingController();
  CompletedStudyType _type = CompletedStudyType.reguler;
  EducationLevel? _level;
  MonthYear? _start;
  MonthYear? _end;
  int? _totalSemesters;
  CompletedEducation? _editing;
  OngoingEducation? _fromOngoing;

  bool _initialized = false;
  bool _saving = false;
  Map<String, String> _errors = const {};

  bool get _isEdit => widget.editId != null;
  final _clientId = JejakStudiNotifier.newId();
  bool get _isSchool => _level?.isSchool ?? false;
  bool get _isExchange => _type == CompletedStudyType.studentExchange;

  @override
  void dispose() {
    for (final c in [
      _university,
      _faculty,
      _program,
      _gpa,
      _exchangeProgram,
      _hostUniversity,
      _hostCountry,
      _finalScore,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _init(EducationData data) {
    _initialized = true;
    if (_isEdit) {
      final e = data.completed.where((c) => c.id == widget.editId).firstOrNull;
      if (e == null) return;
      _editing = e;
      _type = e.type;
      _level = e.level;
      _university.text = e.university;
      _faculty.text = e.faculty ?? '';
      _program.text = _majorToForm(e.level, e.program);
      _start = e.startDate;
      _end = e.endDate;
      _totalSemesters = e.totalSemesters;
      _gpa.text = e.finalGpa == null ? '' : formatGpa(e.finalGpa!);
      _exchangeProgram.text = e.exchangeProgram ?? '';
      _hostUniversity.text = e.hostUniversity ?? '';
      _hostCountry.text = e.hostCountry ?? '';
      _finalScore.text = e.finalScore ?? '';
      return;
    }
    final o = data.ongoing;
    if (widget.fromOngoingId != null &&
        o != null &&
        o.id == widget.fromOngoingId) {
      _fromOngoing = o;
      _level = o.level;
      _university.text = o.university;
      _faculty.text = o.faculty;
      _program.text = _majorToForm(o.level, o.program);
      _start = o.startDate;
      _end = o.estimatedGraduation;
      _totalSemesters = o.currentSemester;
      _gpa.text = o.gpa == null ? '' : formatGpa(o.gpa!);
    }
  }

  static List<EducationLevel> _levelsFor(CompletedStudyType type) =>
      switch (type) {
        CompletedStudyType.reguler => EducationLevel.regular,
        CompletedStudyType.studentExchange => EducationLevel.college,
        _ => EducationLevel.regular.where((l) => !l.isSchool).toList(),
      };

  void _pickLevel(EducationLevel level) => setState(() {
        if (_level != null &&
            _level != level &&
            (_isSchool || level.isSchool)) {
          _program.clear();
        }
        _level = level;
        _errors = const {};
      });

  Map<String, String> _validate() {
    final dateOrder =
        (_start != null && _end != null && !_end!.isAfter(_start!))
            ? 'Harus setelah bulan mulai'
            : null;
    final e = <String, String?>{
      'level': _level == null ? 'Jenjang pendidikan wajib dipilih' : null,
      'university': _required(
          _university.text,
          _isSchool
              ? 'Nama sekolah wajib diisi'
              : 'Nama perguruan tinggi wajib diisi'),
      'program': _required(_program.text,
          _isSchool ? 'Jurusan wajib diisi' : 'Program studi wajib diisi'),
      'start': _start == null ? 'Bulan mulai wajib diisi' : null,
      'end': _end == null
          ? (_isExchange
              ? 'Bulan selesai program wajib diisi'
              : 'Bulan kelulusan wajib diisi')
          : dateOrder,
    };
    if (_isExchange) {
      e['exchangeProgram'] =
          _required(_exchangeProgram.text, 'Nama program exchange wajib diisi');
      e['hostUniversity'] = _required(
          _hostUniversity.text, 'Perguruan tinggi tujuan wajib diisi');
      e['hostCountry'] =
          _required(_hostCountry.text, 'Negara tujuan wajib diisi');
    } else if (!_isSchool) {
      e['faculty'] = _required(_faculty.text, 'Nama fakultas wajib diisi');
      e['totalSemesters'] =
          _totalSemesters == null ? 'Total semester wajib dipilih' : null;
      e['gpa'] = _gpa.text.trim().isEmpty
          ? 'IPK final wajib diisi'
          : parseGpa(_gpa.text) == null
              ? 'Format IPK tidak valid'
              : null;
    }
    e.removeWhere((_, v) => v == null);
    return e.cast<String, String>();
  }

  Future<void> _save() async {
    final errors = _validate();
    setState(() => _errors = errors);
    if (errors.isNotEmpty) return revealFirstError(context);

    String? opt(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    final e = CompletedEducation(
      id: _editing?.id ?? '',
      clientId: _editing?.clientId ?? _clientId,
      type: _type,
      level: _level!,
      university: _university.text.trim(),
      program: _majorFromForm(_program),
      startDate: _start!,
      endDate: _end!,
      faculty: _isExchange || _isSchool ? null : opt(_faculty),
      totalSemesters: _isExchange || _isSchool ? null : _totalSemesters,
      finalGpa: _isExchange || _isSchool ? null : parseGpa(_gpa.text),
      exchangeProgram: _isExchange ? opt(_exchangeProgram) : null,
      hostUniversity: _isExchange ? opt(_hostUniversity) : null,
      hostCountry: _isExchange ? opt(_hostCountry) : null,
      finalScore: _isExchange || _isSchool ? opt(_finalScore) : null,
    );
    setState(() => _saving = true);
    try {
      await ref
          .read(jejakStudiProvider.notifier)
          .saveCompleted(e, ongoingId: _fromOngoing?.id);
      if (!mounted) return;
      _afterSave(context, isEdit: _isEdit);
    } catch (e) {
      if (mounted) _showSaveError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String get _heading =>
      _isEdit ? 'Edit Studi Diselesaikan' : 'Tambah Studi Diselesaikan';

  @override
  Widget build(BuildContext context) {
    const message =
        'Lengkapi data pendidikan yang sudah lulus sebagai bagian dari riwayat pendidikan.';
    final data = ref.watch(jejakStudiProvider).valueOrNull;
    if (data == null) {
      return jsLoadPage(
          heading: _heading, message: message, pose: RexiPose.menulis);
    }
    if (!_initialized) _init(data);

    return JsPage(
      heading: _heading,
      message: message,
      pose: RexiPose.menulis,
      bottom: AuthPrimaryButton(
          label: 'Simpan Data', onPressed: _save, loading: _saving),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          JsField(
            label: 'Jenis Studi Diselesaikan',
            child: JsSelectField<CompletedStudyType>(
              value: _type,
              options: CompletedStudyType.values,
              labelOf: (t) => t.label,
              hint: 'Pilih jenis studi',
              onChanged: (v) => setState(() {
                _type = v;
                _errors = const {};
                if (!_levelsFor(v).contains(_level)) _level = null;
              }),
            ),
          ),
          JsField(
            label:
                _isExchange ? 'Jenjang Pendidikan Asal' : 'Jenjang Pendidikan',
            error: _errors['level'],
            child: JsSelectField<EducationLevel>(
              value: _level,
              options: _levelsFor(_type),
              labelOf: (l) => l.label,
              hint: 'Pilih jenjang pendidikan',
              hasError: _errors.containsKey('level'),
              onChanged: _pickLevel,
            ),
          ),
          if (_isSchool)
            ..._schoolFields(
              level: _level!,
              school: _university,
              major: _program,
              errors: _errors,
              onChanged: () => setState(() {}),
            )
          else ...[
            JsField(
              label: _isExchange
                  ? 'Nama Perguruan Tinggi Asal'
                  : 'Nama Perguruan Tinggi',
              error: _errors['university'],
              child: JsSuggestField(
                controller: _university,
                hint: _isExchange
                    ? 'Cari dan pilih perguruan tinggi asal'
                    : 'Cari dan pilih perguruan tinggi',
                suggestions: kUniversitySuggestions,
                hasError: _errors.containsKey('university'),
              ),
            ),
            if (!_isExchange)
              JsField(
                label: 'Nama Fakultas',
                error: _errors['faculty'],
                child: JsTextField(
                  controller: _faculty,
                  hint: 'Masukkan nama fakultas',
                  hasError: _errors.containsKey('faculty'),
                ),
              ),
            JsField(
              label: _isExchange ? 'Program Studi Asal' : 'Program Studi',
              error: _errors['program'],
              child: JsTextField(
                controller: _program,
                hint: _isExchange
                    ? 'Masukkan program studi asal'
                    : 'Masukkan nama program studi',
                hasError: _errors.containsKey('program'),
              ),
            ),
          ],
          if (_isExchange) ...[
            const JsSection('Program exchange', top: 14),
            JsField(
              label: 'Nama Program Exchange',
              error: _errors['exchangeProgram'],
              child: JsTextField(
                controller: _exchangeProgram,
                hint: 'Masukkan nama program exchange',
                hasError: _errors.containsKey('exchangeProgram'),
              ),
            ),
            JsField(
              label: 'Perguruan Tinggi Tujuan',
              error: _errors['hostUniversity'],
              child: JsTextField(
                controller: _hostUniversity,
                hint: 'Masukkan perguruan tinggi tujuan',
                hasError: _errors.containsKey('hostUniversity'),
              ),
            ),
            JsField(
              label: 'Negara Tujuan',
              error: _errors['hostCountry'],
              child: JsSuggestField(
                controller: _hostCountry,
                hint: 'Pilih negara tujuan',
                suggestions: kCountrySuggestions,
                hasError: _errors.containsKey('hostCountry'),
              ),
            ),
          ],
          const JsSection('Waktu dan hasil', top: 14),
          JsField(
            label: _isExchange
                ? 'Bulan Mulai Program'
                : _isSchool
                    ? 'Bulan Mulai Sekolah'
                    : 'Bulan Mulai Perkuliahan',
            error: _errors['start'],
            child: JsMonthField(
              value: _start,
              hint: 'Pilih bulan dan tahun mulai',
              hasError: _errors.containsKey('start'),
              onChanged: (v) => setState(() => _start = v),
            ),
          ),
          JsField(
            label: _isExchange
                ? 'Bulan Selesai Program'
                : _isSchool
                    ? 'Bulan Kelulusan'
                    : 'Bulan Kelulusan Perkuliahan',
            error: _errors['end'],
            child: JsMonthField(
              value: _end,
              hint: _isExchange
                  ? 'Pilih bulan dan tahun selesai'
                  : 'Pilih bulan dan tahun kelulusan',
              hasError: _errors.containsKey('end'),
              onChanged: (v) => setState(() => _end = v),
            ),
          ),
          if (_isExchange || _isSchool)
            JsField(
              label: _isSchool ? 'Nilai Akhir' : 'Nilai Akhir Program',
              helper: 'Opsional jika tersedia',
              child: JsTextField(
                controller: _finalScore,
                hint:
                    _isSchool ? 'Contoh: 88,5' : 'Masukkan nilai akhir program',
              ),
            )
          else ...[
            JsField(
              label: 'Total Semester Ditempuh',
              error: _errors['totalSemesters'],
              child: JsSelectField<int>(
                value: _totalSemesters,
                options: List.generate(14, (i) => i + 1),
                labelOf: (n) => '$n',
                hint: 'Pilih total semester',
                hasError: _errors.containsKey('totalSemesters'),
                onChanged: (v) => setState(() => _totalSemesters = v),
              ),
            ),
            JsField(
              label: 'IPK Final',
              error: _errors['gpa'],
              child: JsTextField(
                controller: _gpa,
                hint: 'Masukkan IPK Final',
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: gpaInputFormatters,
                hasError: _errors.containsKey('gpa'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tambah / Edit Rencana Pendidikan (RFS 3.2.3). Belum ada frame Figma, jadi
// memakai pola form di atas.
// ---------------------------------------------------------------------------

class PlannedEducationFormPage extends ConsumerStatefulWidget {
  /// Null = tambah baru.
  final String? editId;
  const PlannedEducationFormPage({super.key, this.editId});

  @override
  ConsumerState<PlannedEducationFormPage> createState() =>
      _PlannedEducationFormPageState();
}

class _PlannedEducationFormPageState
    extends ConsumerState<PlannedEducationFormPage> {
  final _university = TextEditingController();
  final _program = TextEditingController();
  final _clientId = JejakStudiNotifier.newId();
  EducationLevel? _level;
  MonthYear? _start;
  MonthYear? _end;
  PlannedEducation? _editing;

  bool _initialized = false;
  bool _saving = false;
  Map<String, String> _errors = const {};

  bool get _isEdit => widget.editId != null;

  @override
  void dispose() {
    _university.dispose();
    _program.dispose();
    super.dispose();
  }

  void _init(EducationData data) {
    _initialized = true;
    final e = data.planned.where((p) => p.id == widget.editId).firstOrNull;
    if (e == null) return;
    _editing = e;
    _level = e.level;
    _university.text = e.university;
    _program.text = e.program;
    _start = e.startDate;
    _end = e.endDate;
  }

  Future<void> _save() async {
    final errors = {
      if (_level == null) 'level': 'Jenjang tujuan wajib dipilih',
      if (_start == null) 'start': 'Perkiraan mulai wajib diisi',
      if (_end == null)
        'end': 'Perkiraan selesai wajib diisi'
      else if (_start != null && !_end!.isAfter(_start!))
        'end': 'Harus setelah perkiraan mulai',
    };
    setState(() => _errors = errors);
    if (errors.isNotEmpty) return revealFirstError(context);
    setState(() => _saving = true);
    try {
      await ref.read(jejakStudiProvider.notifier).savePlanned(PlannedEducation(
            id: _editing?.id ?? '',
            clientId: _editing?.clientId ?? _clientId,
            level: _level!,
            university: _university.text.trim(),
            program: _program.text.trim(),
            startDate: _start!,
            endDate: _end!,
          ));
      if (!mounted) return;
      _afterSave(context, isEdit: _isEdit);
    } catch (e) {
      if (mounted) _showSaveError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String get _heading =>
      _isEdit ? 'Edit Rencana Pendidikan' : 'Tambah Rencana Pendidikan';

  @override
  Widget build(BuildContext context) {
    const message =
        'Rencana ini tidak tampil di CV sampai studinya kamu mulai.';
    final data = ref.watch(jejakStudiProvider).valueOrNull;
    if (data == null) {
      return jsLoadPage(
          heading: _heading, message: message, pose: RexiPose.menulis);
    }
    if (!_initialized) _init(data);

    return JsPage(
      heading: _heading,
      message: message,
      pose: RexiPose.menulis,
      bottom: AuthPrimaryButton(
          label: 'Simpan Data', onPressed: _save, loading: _saving),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          JsField(
            label: 'Jenjang Tujuan',
            error: _errors['level'],
            child: JsSelectField<EducationLevel>(
              value: _level,
              options: EducationLevel.college,
              labelOf: (l) => l.label,
              hint: 'Pilih jenjang tujuan',
              hasError: _errors.containsKey('level'),
              onChanged: (v) => setState(() => _level = v),
            ),
          ),
          JsField(
            label: 'Perkiraan Mulai',
            error: _errors['start'],
            child: JsMonthField(
              value: _start,
              hint: 'Pilih bulan dan tahun mulai',
              hasError: _errors.containsKey('start'),
              onChanged: (v) => setState(() => _start = v),
            ),
          ),
          JsField(
            label: 'Perkiraan Selesai',
            error: _errors['end'],
            child: JsMonthField(
              value: _end,
              hint: 'Pilih bulan dan tahun selesai',
              hasError: _errors.containsKey('end'),
              onChanged: (v) => setState(() => _end = v),
            ),
          ),
          const JsSection('Tujuan studi', top: 14),
          JsField(
            label: 'Perguruan Tinggi Tujuan',
            helper: 'Opsional',
            child: JsSuggestField(
              controller: _university,
              hint: 'Masukkan nama perguruan tinggi',
              suggestions: kUniversitySuggestions,
            ),
          ),
          JsField(
            label: 'Program Studi Tujuan',
            helper: 'Opsional',
            child: JsTextField(
              controller: _program,
              hint: 'Masukkan nama program studi',
            ),
          ),
        ],
      ),
    );
  }
}
