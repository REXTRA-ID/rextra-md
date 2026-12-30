import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/date_input_field.dart';
import '../auth/data/auth_service.dart';
import '../auth/presentation/widgets/auth_kit.dart';
import '../auth/presentation/widgets/form_scroll.dart';
import '../umur/age_info.dart';
import '../umur/birth_date_field.dart';
import 'study_choice.dart';
import 'study_profile.dart';

/// Lengkapi Profil: tujuan pengguna, lalu semester (mahasiswa) atau kelas dan
/// jurusan (siswa).
class LengkapiProfilPage extends StatefulWidget {
  const LengkapiProfilPage({super.key, this.auth, this.age, this.next});

  /// Untuk tes; tanpa ini memakai [AuthService] biasa.
  final AuthService? auth;
  final AgeRepository? age;

  /// Tujuan setelah login. Null: dibuka dari app, kembali ke layar asal.
  final String? next;

  @override
  State<LengkapiProfilPage> createState() => _LengkapiProfilPageState();
}

class _LengkapiProfilPageState extends State<LengkapiProfilPage> {
  final _form = GlobalKey<FormState>();
  final _institution = TextEditingController();
  final _smkMajor = TextEditingController();
  late final AuthService _auth = widget.auth ?? AuthService();
  late final AgeRepository _ageRepo = widget.age ?? AgeRepository();

  StudyKind? _kind;
  int? _semester;
  int? _grade;
  String? _smaMajor;
  AgeInfo _age = const AgeInfo();
  DateTime? _born;
  bool _loading = true;
  bool _failed = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _institution.dispose();
    _smkMajor.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    StudyProfile? study;
    try {
      final me = await _auth.me();
      study = StudyProfile.fromMe(me);
      _age = AgeInfo.fromMe(me);
    } catch (_) {
      // ditangani di bawah: study tetap null
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      // Tanpa penanda ini datanya gagal dimuat atau server belum mendukung;
      // form kosong bisa menimpa data yang sudah ada.
      _failed = study?.complete == null;
      if (_failed) return;
      _kind = study!.kind;
      _institution.text = study.institution;
      _semester = study.semester;
      _grade = study.grade;
      if (_kind == StudyKind.smk) _smkMajor.text = study.major;
      if (smaMajors.contains(study.major)) _smaMajor = study.major;
    });
  }

  void _leave([bool saved = false]) {
    if (widget.next != null) {
      context.go(widget.next!);
    } else if (context.canPop()) {
      context.pop(saved);
    } else {
      context.go('/home');
    }
  }

  void _pick(StudyKind kind) => setState(() {
        _kind = kind;
        if (!kind.grades.contains(_grade)) _grade = null;
      });

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!validateAndReveal(_form)) return;
    setState(() => _saving = true);
    try {
      // Lebih dulu: kalau data studi gagal, tanggal yang sama aman dikirim lagi.
      if (_age.access == AiAccess.birthDateRequired) {
        await _ageRepo.save(_born!);
      }
      await _auth.updateStudy(StudyProfile(
        kind: _kind,
        institution: _institution.text.trim(),
        semester: _semester,
        grade: _grade,
        major: _kind == StudyKind.sma ? _smaMajor! : _smkMajor.text.trim(),
      ));
      if (mounted) _leave(true);
    } on BirthDateException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Profil belum tersimpan. Periksa koneksi internetmu, '
              'lalu tekan Simpan lagi.')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AuthAppBar(
            title: 'Lengkapi Profil',
            onBack: widget.next == null && !_saving ? _leave : null),
        body: SafeArea(
          top: false,
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(
                      semanticsLabel: 'Memuat profil'))
              : _failed
                  ? _error()
                  : _content(),
        ),
      );

  Widget _later() => widget.next == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 8),
          child: TextButton(
            onPressed: _saving ? null : _leave,
            style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                foregroundColor: AuthColors.blue,
                textStyle: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.w600)),
            child: const Text('Nanti saja'),
          ),
        );

  Widget _error() => AuthStatusView(
        art: const ExcludeSemantics(
            child: Icon(Icons.cloud_off_rounded,
                size: 72, color: AuthColors.hint)),
        title: 'Profil belum bisa dimuat',
        body: const Text('Periksa koneksi internetmu, lalu coba lagi.'),
        actions: [
          AuthPrimaryButton(label: 'Coba lagi', onPressed: _load),
          _later(),
        ],
      );

  Widget _labeled(String label, Widget field) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [AuthLabel(label), field]),
      );

  static const _inputStyle =
      TextStyle(fontFamily: 'Poppins', fontSize: 14, color: AuthColors.ink);

  Widget _dropdown<T>(
          {required Key key,
          required T? value,
          required List<(T, String)> items,
          required String hint,
          required String error,
          required ValueChanged<T?> onChanged}) =>
      DropdownButtonFormField<T>(
        key: key,
        initialValue: value,
        isExpanded: true,
        menuMaxHeight: 280,
        borderRadius: BorderRadius.circular(10),
        dropdownColor: Colors.white,
        icon: const Icon(Icons.keyboard_arrow_down_rounded,
            color: AuthColors.ink),
        style: _inputStyle,
        decoration: authInputDecoration(hint),
        items: [
          for (final (v, label) in items)
            DropdownMenuItem(value: v, child: Text(label)),
        ],
        onChanged: _saving ? null : onChanged,
        validator: (v) => v == null ? error : null,
      );

  Widget _textField(
          {required String keyName,
          required TextEditingController controller,
          required String hint,
          required String error,
          required int max}) =>
      TextFormField(
        key: Key(keyName),
        controller: controller,
        enabled: !_saving,
        maxLength: max,
        textInputAction: TextInputAction.done,
        textCapitalization: TextCapitalization.words,
        style: _inputStyle,
        decoration: authInputDecoration(hint).copyWith(counterText: ''),
        validator: (v) => (v ?? '').trim().isEmpty ? error : null,
      );

  Widget _content() {
    final kind = _kind;
    return Form(
      key: _form,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
                'Jawabanmu dipakai untuk menyesuaikan Beranda dengan tujuanmu.',
                style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    height: 1.5,
                    color: AuthColors.body)),
            const SizedBox(height: 20),
            StudyChoice<StudyKind>(
              label: 'Mana yang paling sesuai denganmu?',
              value: kind,
              enabled: !_saving,
              error: 'Pilih salah satu',
              options: [
                for (final k in StudyKind.values) (k, k.label, k.goal),
              ],
              onChanged: _pick,
            ),
            if (kind != null) ...[
              _labeled(
                  kind.isStudent ? 'Nama Sekolah' : 'Nama Kampus',
                  _textField(
                      keyName: 'studi-institusi',
                      controller: _institution,
                      hint: kind.isStudent
                          ? 'Masukkan nama sekolah'
                          : 'Masukkan nama kampus',
                      error: kind.isStudent
                          ? 'Nama sekolah wajib diisi'
                          : 'Nama kampus wajib diisi',
                      max: 150)),
              if (!kind.isStudent)
                _labeled(
                    'Semester',
                    _dropdown<int>(
                        key: const Key('studi-semester'),
                        value: _semester,
                        items: [
                          for (var i = 1; i <= maxSemester; i++) (i, '$i'),
                        ],
                        hint: 'Pilih semester',
                        error: 'Pilih semester kamu',
                        onChanged: (v) => _semester = v))
              else ...[
                _labeled(
                    'Kelas',
                    _dropdown<int>(
                        key: Key('studi-kelas-${kind.name}'),
                        value: _grade,
                        items: [for (final g in kind.grades) (g, 'Kelas $g')],
                        hint: 'Pilih kelas',
                        error: 'Pilih kelas kamu',
                        onChanged: (v) => _grade = v)),
                _labeled(
                    'Jurusan',
                    kind == StudyKind.sma
                        ? _dropdown<String>(
                            key: const Key('studi-jurusan-sma'),
                            value: _smaMajor,
                            items: [for (final m in smaMajors) (m, m)],
                            hint: 'Pilih jurusan',
                            error: 'Pilih jurusan kamu',
                            onChanged: (v) => _smaMajor = v)
                        : _textField(
                            keyName: 'studi-jurusan-smk',
                            controller: _smkMajor,
                            hint: 'Contoh: Teknik Komputer dan Jaringan',
                            error: 'Jurusan wajib diisi',
                            max: 100)),
              ],
            ],
            if (_age.access == AiAccess.birthDateRequired) ...[
              BirthDateField(
                  value: _born,
                  enabled: !_saving,
                  onChanged: (v) => setState(() => _born = v)),
              const SizedBox(height: 16),
            ] else if (_age.birthDate != null)
              _labeled(
                  'Tanggal Lahir',
                  Text(
                      '${formatDateInput(_age.birthDate!)} (tidak bisa diganti)',
                      style: _inputStyle)),
            const SizedBox(height: 8),
            AuthPrimaryButton(
                label: 'Simpan', loading: _saving, onPressed: _save),
            _later(),
          ],
        ),
      ),
    );
  }
}
