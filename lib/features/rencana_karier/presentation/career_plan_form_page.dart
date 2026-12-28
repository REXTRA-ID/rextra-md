import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../../core/widgets/select_fields.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../home/data/home_repository.dart';
import '../../persona/presentation/persona_missions.dart';
import '../data/career_plan_repository.dart';
import 'career_plan_options.dart';

/// Buat Rencana (tanpa [planId]) atau lihat/ubah/hapus Rencana Karier.
class CareerPlanFormPage extends ConsumerStatefulWidget {
  const CareerPlanFormPage({super.key, this.planId, this.initialPosition});

  final String? planId;

  /// Profesi dari Kenali Diri, langsung dipilih sebagai target posisi.
  final String? initialPosition;

  @override
  ConsumerState<CareerPlanFormPage> createState() => _CareerPlanFormPageState();
}

class _CareerPlanFormPageState extends ConsumerState<CareerPlanFormPage> {
  final _formKey = GlobalKey<FormState>();
  final nameC = TextEditingController();
  final programC = TextEditingController();

  String? level;
  int? year;
  GoalTerm? term;
  List<String> fields = [];
  List<String> positions = [];
  List<String> skills = [];
  List<String> industries = [];

  bool loading = true;
  bool saving = false;
  String? loadError;

  bool get isEdit => widget.planId != null;

  @override
  void initState() {
    super.initState();
    final p = widget.initialPosition?.trim();
    if (p != null && p.isNotEmpty) positions = [p];
    _load();
  }

  @override
  void dispose() {
    nameC.dispose();
    programC.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      if (isEdit) {
        final plan =
            await ref.read(careerPlanRepositoryProvider).get(widget.planId!);
        nameC.text = plan.name;
        programC.text = plan.studyProgram;
        level = careerPlanLevels.contains(plan.level) ? plan.level : null;
        year = plan.graduationYear;
        term = plan.goalTerm;
        fields = [...plan.careerFields];
        positions = [...plan.targetPositions];
        skills = [...plan.skills];
        industries = [...plan.industries];
      } else {
        final summary = await ref.read(homeRepositoryProvider).load();
        if (nameC.text.isEmpty) nameC.text = summary.name ?? '';
      }
    } catch (e) {
      loadError = e.toString();
    }
    if (mounted) setState(() => loading = false);
  }

  CareerPlanInput get _input => CareerPlanInput(
        name: nameC.text.trim(),
        studyProgram: programC.text.trim(),
        level: level!,
        graduationYear: year!,
        goalTerm: term!,
        careerFields: fields,
        targetPositions: positions,
        skills: skills,
        industries: industries,
      );

  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => saving = true);
    final repo = ref.read(careerPlanRepositoryProvider);
    final missions = ref.read(personaMissionsProvider);
    try {
      if (isEdit) {
        await repo.update(widget.planId!, _input);
        if (!mounted) return;
        _toast('Rencana karier disimpan');
        context.go('/rencana-karier');
      } else {
        final plan = await repo.create(_input);
        missions.complete(missionCareerPlan);
        if (!mounted) return;
        context.go('/rencana-karier/berhasil?id=${plan.id}');
      }
    } catch (e) {
      if (mounted) _toast('Gagal menyimpan: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus rencana ini?'),
        content:
            const Text('Rencana karier yang dihapus tidak bisa dikembalikan.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AuthColors.error),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => saving = true);
    try {
      await ref.read(careerPlanRepositoryProvider).delete(widget.planId!);
      if (!mounted) return;
      _toast('Rencana karier dihapus');
      context.go('/rencana-karier');
    } catch (e) {
      if (mounted) {
        _toast('Gagal menghapus: $e');
        setState(() => saving = false);
      }
    }
  }

  Widget _gap() => const SizedBox(height: 16);

  Widget _text(String label, String key, TextEditingController c, String hint,
          String requiredMsg) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AuthLabel(label),
          TextFormField(
            key: Key('plan-$key'),
            controller: c,
            enabled: !saving,
            maxLength: 100,
            textInputAction: TextInputAction.next,
            style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
            decoration: authInputDecoration(hint).copyWith(counterText: ''),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? requiredMsg : null,
          ),
        ],
      );

  Widget _multi(String label, String key, List<String> options,
          List<String> value, String hint, ValueChanged<List<String>> onChanged,
          {String? requiredMessage}) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AuthLabel(label),
          ChipMultiSelectField(
            fieldKey: Key('plan-$key'),
            options: options,
            hint: hint,
            initialValue: value,
            enabled: !saving,
            requiredMessage: requiredMessage,
            onChanged: onChanged,
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final title = isEdit ? 'Rencana Karier' : 'Buat Rencana';
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AuthAppBar(
        title: title,
        onBack: () => popOrGo(context, '/rencana-karier'),
      ),
      body: SafeArea(
        top: false,
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : loadError != null && isEdit
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('Rencana tidak bisa dimuat: $loadError',
                          textAlign: TextAlign.center),
                    ),
                  )
                : Form(
                    key: _formKey,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                      children: [
                        _text('Nama', 'name', nameC, 'Masukkan nama anda',
                            'Nama wajib diisi'),
                        _gap(),
                        _text(
                            'Program Studi',
                            'study_program',
                            programC,
                            'Masukkan program studi',
                            'Program studi wajib diisi'),
                        _gap(),
                        const AuthLabel('Jenjang'),
                        InlineSelectField<String>(
                          fieldKey: const Key('plan-level'),
                          options: careerPlanLevels,
                          labelOf: (v) => v,
                          hint: 'Pilih jenjang',
                          initialValue: level,
                          enabled: !saving,
                          requiredMessage: 'Pilih jenjang',
                          onChanged: (v) => level = v,
                        ),
                        _gap(),
                        const AuthLabel('Tahun Kelulusan'),
                        InlineSelectField<int>(
                          fieldKey: const Key('plan-year'),
                          options: {
                            ...graduationYears(),
                            if (year != null) year!,
                          }.toList()
                            ..sort(),
                          labelOf: (v) => '$v',
                          hint: 'Pilih tahun kelulusan',
                          initialValue: year,
                          enabled: !saving,
                          requiredMessage: 'Pilih tahun kelulusan',
                          onChanged: (v) => year = v,
                        ),
                        _gap(),
                        const AuthLabel('Jenis Tujuan'),
                        InlineSelectField<GoalTerm>(
                          fieldKey: const Key('plan-term'),
                          options: GoalTerm.values,
                          labelOf: (v) => v.label,
                          hint: 'Pilih jangka waktu tujuan',
                          initialValue: term,
                          enabled: !saving,
                          requiredMessage: 'Pilih jenis tujuan',
                          onChanged: (v) => term = v,
                        ),
                        _gap(),
                        _multi(
                            'Bidang Karier',
                            'career_fields',
                            careerFieldOptions,
                            fields,
                            'Pilih bidang karier',
                            (v) => fields = v),
                        _gap(),
                        _multi(
                            'Target Posisi',
                            'target_positions',
                            targetPositionOptions,
                            positions,
                            'Pilih posisi yang dituju',
                            (v) => positions = v,
                            requiredMessage:
                                'Pilih minimal satu target posisi'),
                        _gap(),
                        _multi(
                            'Skill',
                            'skills',
                            skillOptions,
                            skills,
                            'Pilih skill yang dimiliki/ingin dikuasai',
                            (v) => skills = v),
                        _gap(),
                        _multi(
                            'Industri yang Dituju',
                            'industries',
                            industryOptions,
                            industries,
                            'Pilih industri',
                            (v) => industries = v),
                        const SizedBox(height: 28),
                        AuthPrimaryButton(
                          label: 'Simpan Rencana',
                          loading: saving,
                          onPressed: _save,
                        ),
                        if (isEdit) ...[
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: saving ? null : _delete,
                            icon: const Icon(Icons.delete_outline_rounded,
                                size: 20),
                            label: const Text('Hapus Rencana'),
                            style: TextButton.styleFrom(
                              foregroundColor: AuthColors.error,
                              minimumSize: const Size.fromHeight(48),
                              textStyle: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
      ),
    );
  }
}
