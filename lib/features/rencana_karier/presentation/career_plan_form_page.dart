import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../../core/utils/nav_utils.dart';
import '../../../core/widgets/select_fields.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../auth/presentation/widgets/form_scroll.dart';
import '../../home/data/home_repository.dart';
import '../../jejakstudi/presentation/providers/jejak_studi_provider.dart';
import '../../jejakstudi/presentation/widgets/js_widgets.dart';
import '../../kenalidiri/presentation/kenali_widgets.dart';
import '../../persona/presentation/persona_missions.dart';
import '../data/career_plan_repository.dart';
import '../domain/roadmap_models.dart';
import 'career_plan_options.dart';
import 'rencana_karier_page.dart';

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

  /// Kosong bila Kamus Karier tidak bisa dimuat; daftar umum tetap ada.
  List<ProfessionOption> professions = [];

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
    final options = ref
        .read(careerPlanRepositoryProvider)
        .options()
        .catchError((_) => <ProfessionOption>[]);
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
        final study = _prefillStudy();
        final summary = await ref.read(homeRepositoryProvider).load();
        if (nameC.text.isEmpty) nameC.text = summary.name ?? '';
        await study;
      }
    } catch (e) {
      loadError = careerPlanError(e);
    }
    professions = await options;
    if (mounted) setState(() => loading = false);
  }

  /// Isian awal dari studi yang sedang ditempuh di Jejak Studi.
  Future<void> _prefillStudy() async {
    try {
      final e = (await ref.read(educationRepositoryProvider).load()).ongoing;
      if (e == null) return;
      final short = e.level.name.toUpperCase();
      if (careerPlanLevels.contains(short)) level = short;
      year = e.estimatedGraduation.year;
      programC.text = e.program;
    } catch (_) {
      // Tanpa Jejak Studi, isiannya diketik sendiri.
    }
  }

  List<String> get _skillOptions => mergeOptions([
        for (final p in professions)
          if (positions.contains(p.name)) ...p.skills,
      ], skillOptions);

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
    if (!validateAndReveal(_formKey)) return;
    setState(() => saving = true);
    final repo = ref.read(careerPlanRepositoryProvider);
    final missions = ref.read(personaMissionsProvider);
    try {
      if (isEdit) {
        await repo.update(widget.planId!, _input);
        if (!mounted) return;
        ref.invalidate(careerPlansProvider);
        _toast('Rencana karier disimpan');
        popOrGo(context, '/rencana-karier/${widget.planId}');
      } else {
        final plan = await repo.create(_input);
        missions.complete(missionCareerPlan);
        if (!mounted) return;
        ref.invalidate(careerPlansProvider);
        context.go('/rencana-karier/berhasil?id=${plan.id}');
      }
    } catch (e) {
      if (mounted) _toast(careerPlanError(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => JsDialog(
        title: 'Hapus rencana ini?',
        children: [
          Text(
              'Rencana beserta semua langkah roadmapnya terhapus dan tidak bisa '
              'dikembalikan.',
              style: Brand.text(14)),
          const SizedBox(height: 18),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: jsDangerStyle,
              child: const Text('Hapus')),
          const SizedBox(height: 10),
          AuthSecondaryButton(
              label: 'Batal', onPressed: () => Navigator.pop(ctx, false)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => saving = true);
    try {
      await ref.read(careerPlanRepositoryProvider).delete(widget.planId!);
      if (!mounted) return;
      ref.invalidate(careerPlansProvider);
      _toast('Rencana karier dihapus');
      context.go('/rencana-karier');
    } catch (e) {
      if (mounted) {
        _toast(careerPlanError(e));
        setState(() => saving = false);
      }
    }
  }

  Widget _gap() => const SizedBox(height: 16);

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(top: 28, bottom: 14),
        child: KdSectionTitle(title),
      );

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
            style: selectValueStyle,
            decoration: authInputDecoration(hint).copyWith(counterText: ''),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? requiredMsg : null,
          ),
        ],
      );

  Widget _multi(String label, String key, List<String> options,
          List<String> value, String hint, ValueChanged<List<String>> onChanged,
          {String? requiredMessage, int maxItems = 10}) =>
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
            maxItems: maxItems,
            onChanged: onChanged,
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final failed = loadError != null && isEdit;
    return BrandHeroPage(
      title: 'Rencana Karier',
      heading: isEdit ? 'Ubah Rencana' : 'Buat Rencana',
      message: isEdit
          ? 'Sesuaikan tujuan dan skill di rencana ini.'
          : 'Tentukan posisi yang kamu tuju, lalu kami bandingkan skillnya.',
      pose: RexiPose.menulis,
      onBack: () => popOrGo(context,
          isEdit ? '/rencana-karier/${widget.planId}' : '/rencana-karier'),
      child: loading
          ? const CareerPlanLoading()
          : failed
              ? CareerPlanLoadError(
                  title: 'Rencana ini belum bisa dimuat',
                  message: loadError!,
                  onRetry: () {
                    setState(() {
                      loading = true;
                      loadError = null;
                    });
                    _load();
                  })
              : Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const KdSectionTitle('Tentang kamu'),
                      const SizedBox(height: 14),
                      _text('Nama', 'name', nameC, 'Masukkan nama anda',
                          'Nama wajib diisi'),
                      _gap(),
                      _text(
                          'Program Studi atau Jurusan',
                          'study_program',
                          programC,
                          'Contoh: Sistem Informasi, IPA, RPL',
                          'Program studi atau jurusan wajib diisi'),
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
                      _section('Tujuan karier'),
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
                          mergeOptions(professions.map((p) => p.name),
                              targetPositionOptions),
                          positions,
                          'Pilih posisi yang dituju',
                          (v) => setState(() => positions = v),
                          requiredMessage: 'Pilih minimal satu target posisi'),
                      _section('Skill dan industri'),
                      _multi(
                          'Skill yang Sudah Kamu Kuasai',
                          'skills',
                          _skillOptions,
                          skills,
                          'Pilih skill yang sudah kamu kuasai',
                          (v) => skills = v,
                          maxItems: maxPlanSkills),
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
                            minimumSize: const Size(48, 48),
                            textStyle: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
    );
  }
}
