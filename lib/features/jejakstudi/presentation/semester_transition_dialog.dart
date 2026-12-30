import 'package:flutter/material.dart';

import '../../../core/brand/brand.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../kenalidiri/presentation/kenali_widgets.dart';
import '../domain/education_models.dart';
import 'widgets/js_widgets.dart';

/// Modal "Konfirmasi Perubahan Semester" (Figma 7490:75141 Sudah,
/// 7490:72122 Belum, + varian validasi 7754:82459 / 7754:83134).
///
/// Pop dengan [OngoingEducation] yang sudah diperbarui, atau null kalau
/// dibatalkan.
class SemesterTransitionDialog extends StatefulWidget {
  final OngoingEducation education;
  const SemesterTransitionDialog({super.key, required this.education});

  @override
  State<SemesterTransitionDialog> createState() =>
      _SemesterTransitionDialogState();
}

class _SemesterTransitionDialogState extends State<SemesterTransitionDialog> {
  bool _entered = true; // Sudah / Belum
  bool _isFinal = false;
  MonthYear? _semesterEnd;
  MonthYear? _graduation;
  MonthYear? _nextStart;
  final _gpa = TextEditingController();
  Map<String, String> _errors = const {};

  OngoingEducation get _e => widget.education;

  @override
  void initState() {
    super.initState();
    _graduation = _e.estimatedGraduation;
  }

  @override
  void dispose() {
    _gpa.dispose();
    super.dispose();
  }

  void _submit() {
    final errors = <String, String>{};
    if (_entered) {
      if (_semesterEnd == null) {
        errors['semesterEnd'] = 'Bulan akhir semester wajib diisi';
      } else if (!_semesterEnd!.isAfter(_e.nextSemesterStart!)) {
        errors['semesterEnd'] = 'Harus setelah semester ini dimulai';
      }
      if (_gpa.text.trim().isEmpty) {
        errors['gpa'] = 'IPK wajib diisi';
      } else if (parseGpa(_gpa.text) == null) {
        errors['gpa'] = 'Format IPK tidak valid';
      }
      if (_isFinal && _graduation == null) {
        errors['graduation'] = 'Estimasi bulan kelulusan wajib diisi';
      }
    } else if (_nextStart == null) {
      errors['nextStart'] = 'Perkiraan bulan pergantian semester wajib diisi';
    } else if (!_nextStart!.isAfter(_e.currentSemesterStart!)) {
      errors['nextStart'] = 'Harus setelah semester saat ini dimulai';
    }
    setState(() => _errors = errors);
    if (errors.isNotEmpty) return revealFirstError(context);

    final OngoingEducation updated;
    if (_entered) {
      // Semester berikutnya sekarang jadi semester berjalan.
      final current = _e.nextSemester!;
      updated = _e.copyWith(
        currentSemester: current,
        currentSemesterStart: _e.nextSemesterStart,
        nextSemester: current + 1,
        nextSemesterStart: _semesterEnd,
        gpa: parseGpa(_gpa.text),
        isFinalSemester: _isFinal,
        estimatedGraduation: _isFinal ? _graduation : null,
      );
    } else {
      updated = _e.copyWith(nextSemesterStart: _nextStart);
    }
    Navigator.of(context).pop(updated);
  }

  @override
  Widget build(BuildContext context) {
    return JsDialog(
      title: 'Konfirmasi Perubahan Semester',
      children: [
        Text('Apakah saat ini sudah memasuki semester berikutnya?',
            style: Brand.text(14)),
        const SizedBox(height: 12),
        _choice('Sudah', _entered, () => _setEntered(true)),
        _choice('Belum', !_entered, () => _setEntered(false)),
        const SizedBox(height: 14),
        if (_entered) ..._enteredFields() else ..._notYetFields(),
        const SizedBox(height: 4),
        AuthPrimaryButton(
            label: _entered ? 'Perbarui Status' : 'Simpan Perkiraan',
            onPressed: _submit),
        const SizedBox(height: 10),
        AuthSecondaryButton(
            label: 'Batal', onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }

  void _setEntered(bool v) => setState(() {
        _entered = v;
        _errors = const {};
      });

  Widget _choice(String label, bool selected, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: KdOption(title: label, selected: selected, onTap: onTap),
      );

  List<Widget> _enteredFields() => [
        JsField(
          label: 'Semester ini diperkirakan berakhir pada bulan apa?',
          error: _errors['semesterEnd'],
          child: JsMonthField(
            value: _semesterEnd,
            hint: 'Pilih bulan dan tahun',
            hasError: _errors.containsKey('semesterEnd'),
            onChanged: (v) => setState(() => _semesterEnd = v),
          ),
        ),
        JsField(
          label: 'IPK hingga Semester ${_e.currentSemester}',
          error: _errors['gpa'],
          child: JsTextField(
            controller: _gpa,
            hint: 'Masukkan IPK sampai semester ini',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: gpaInputFormatters,
            hasError: _errors.containsKey('gpa'),
          ),
        ),
        Text('Apakah semester yang sekarang aktif merupakan semester terakhir?',
            style: Brand.text(14)),
        const SizedBox(height: 12),
        _choice('Ya, ini semester terakhir', _isFinal,
            () => setState(() => _isFinal = true)),
        _choice('Tidak, masih lanjut ke semester berikutnya', !_isFinal,
            () => setState(() => _isFinal = false)),
        const SizedBox(height: 12),
        if (_isFinal)
          JsField(
            label: 'Estimasi bulan kelulusan',
            error: _errors['graduation'],
            child: JsMonthField(
              value: _graduation,
              hint: 'Pilih bulan dan tahun kelulusan',
              hasError: _errors.containsKey('graduation'),
              onChanged: (v) => setState(() => _graduation = v),
            ),
          ),
      ];

  List<Widget> _notYetFields() => [
        JsField(
          label: 'Perkiraan bulan pergantian semester',
          error: _errors['nextStart'],
          child: JsMonthField(
            value: _nextStart,
            hint: 'Pilih bulan dan tahun',
            hasError: _errors.containsKey('nextStart'),
            onChanged: (v) => setState(() => _nextStart = v),
          ),
        ),
      ];
}

/// Perbarui kelas untuk SMA/MA dan SMK. Pop dengan data yang diperbarui, atau
/// null kalau dibatalkan.
class GradeUpdateDialog extends StatefulWidget {
  final OngoingEducation education;
  const GradeUpdateDialog({super.key, required this.education});

  @override
  State<GradeUpdateDialog> createState() => _GradeUpdateDialogState();
}

class _GradeUpdateDialogState extends State<GradeUpdateDialog> {
  late int? _grade = widget.education.grade;

  @override
  Widget build(BuildContext context) {
    return JsDialog(
      title: 'Perbarui Kelas',
      children: [
        JsField(
          label: 'Kelas saat ini',
          child: JsSelectField<int>(
            value: _grade,
            options: widget.education.level.grades,
            labelOf: (g) => 'Kelas $g',
            hint: 'Pilih kelas',
            onChanged: (v) => setState(() => _grade = v),
          ),
        ),
        AuthPrimaryButton(
          label: 'Simpan Kelas',
          onPressed: () => Navigator.of(context)
              .pop(widget.education.copyWith(grade: _grade)),
        ),
        const SizedBox(height: 10),
        AuthSecondaryButton(
            label: 'Batal', onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }
}
