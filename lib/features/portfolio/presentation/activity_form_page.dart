import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../../core/utils/web_link.dart';
import '../../../core/widgets/date_input_field.dart';
import '../../../core/widgets/select_fields.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../auth/presentation/widgets/form_scroll.dart';
import '../../eksplorasi/data/exploration_repository.dart';
import '../../persona/presentation/persona_missions.dart';
import '../data/portfolio_repository.dart';
import 'activity_skills.dart';
import 'portfolio_widgets.dart';

/// Tambah kegiatan ke semester ([semesterId]), ubah kegiatan
/// ([activityId]), atau simpan kegiatan Eksplorasi yang sudah selesai
/// ([explorationId]): isiannya terisi dari kegiatan itu dan pengguna memilih
/// semesternya.
class ActivityFormPage extends ConsumerStatefulWidget {
  const ActivityFormPage(
      {super.key, this.semesterId, this.activityId, this.explorationId})
      : assert((semesterId != null ? 1 : 0) +
                (activityId != null ? 1 : 0) +
                (explorationId != null ? 1 : 0) ==
            1);

  final String? semesterId;
  final String? activityId;
  final String? explorationId;

  @override
  ConsumerState<ActivityFormPage> createState() => _ActivityFormPageState();
}

class _ActivityFormPageState extends ConsumerState<ActivityFormPage> {
  final _formKey = GlobalKey<FormState>();
  final nameC = TextEditingController();
  final roleC = TextEditingController();
  final activitiesC = TextEditingController();
  final outcomesC = TextEditingController();
  final organizationC = TextEditingController();
  final locationC = TextEditingController();
  final proofC = TextEditingController();

  List<String> skills = const [];
  List<String> skillOptions = const [];
  List<String> categories = const [];
  String? category;
  bool finished = true;
  DateTime? start;
  DateTime? end;

  bool loading = true;
  bool saving = false;
  String? loadError;

  /// Untuk kegiatan dari Eksplorasi: semester tujuan.
  List<PortfolioSemester> semesters = const [];
  PortfolioSemester? semester;

  bool get isEdit => widget.activityId != null;
  bool get fromExploration => widget.explorationId != null;
  PortfolioRepository get _repo => ref.read(portfolioRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    nameC.dispose();
    roleC.dispose();
    activitiesC.dispose();
    outcomesC.dispose();
    organizationC.dispose();
    locationC.dispose();
    proofC.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      loadError = null;
    });
    try {
      final options = _repo.skillOptions().catchError((_) => const <String>[]);
      final cats = await _repo.categories();
      skillOptions = await options;
      if (isEdit) {
        final a = await _repo.activity(widget.activityId!);
        nameC.text = a.name;
        roleC.text = a.role;
        activitiesC.text = a.activities;
        outcomesC.text = a.outcomes;
        organizationC.text = a.organization;
        locationC.text = a.location;
        proofC.text = a.proofLink;
        skills = a.skills;
        category = a.category;
        finished = a.isDone;
        start = a.startDate;
        end = a.endDate;
      }
      if (fromExploration) await _prefillFromExploration(cats);
      categories = [
        ...cats,
        if (category != null && !cats.contains(category)) category!,
      ];
    } catch (e) {
      loadError = e.toString();
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _prefillFromExploration(List<String> cats) async {
    final explore = ref.read(explorationRepositoryProvider);
    final a = await explore.activity(widget.explorationId!);
    final types = await explore.types();
    semesters = await _repo.semesters();
    nameC.text = a.name;
    // Tautan Eksplorasi bisa berupa halaman pendaftaran, jadi tidak
    // dianggap tautan bukti.
    organizationC.text = a.organizer;
    final suggested =
        types.where((t) => t.name == a.type).firstOrNull?.portfolioCategory;
    category = suggested != null && cats.contains(suggested) ? suggested : null;
    finished = true;
    start = a.startDate;
    // Kegiatan yang sudah selesai berakhir paling lambat hari ini.
    final e = a.endDate;
    end = e != null && !e.isAfter(_today()) ? e : null;
  }

  Future<void> _addSemester() async {
    final created =
        await context.push<PortfolioSemester>('/portofolio/tambah?kembali=1');
    if (created == null || !mounted) return;
    final list = await _repo.semesters();
    if (!mounted) return;
    setState(() {
      semesters = list;
      semester = list.where((s) => s.id == created.id).firstOrNull;
    });
  }

  ActivityInput get _input => ActivityInput(
        name: nameC.text.trim(),
        category: category!,
        isFinished: finished,
        startDate: start!,
        endDate: end,
        role: roleC.text.trim(),
        activities: activitiesC.text.trim(),
        outcomes: outcomesC.text.trim(),
        organization: organizationC.text.trim(),
        location: locationC.text.trim(),
        proofLink: normalizeWebLink(proofC.text) ?? '',
        skills: skills,
      );

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!validateAndReveal(_formKey)) return;
    setState(() => saving = true);
    // Dibaca sebelum await: halaman ini diganti setelah simpan.
    final missions = ref.read(personaMissionsProvider);
    final repo = _repo;
    void recordPortfolio() =>
        missions.completePortfolio(repo.activityTotal).ignore();
    try {
      if (fromExploration) {
        final a = await ref
            .read(explorationRepositoryProvider)
            .saveToPortfolio(widget.explorationId!, semester!.id, _input);
        recordPortfolio();
        if (!mounted) return;
        markPortfolioChanged(ref);
        markExplorationChanged(ref);
        showSavedToast(context, 'Tersimpan di Portofolio');
        context.pushReplacement('/portofolio/kegiatan/${a.id}');
      } else if (isEdit) {
        await _repo.updateActivity(widget.activityId!, _input);
        if (!mounted) return;
        markPortfolioChanged(ref);
        showSavedToast(context);
        popOrGo(context, '/portofolio/kegiatan/${widget.activityId}');
      } else {
        final a = await _repo.createActivity(widget.semesterId!, _input);
        recordPortfolio();
        if (!mounted) return;
        markPortfolioChanged(ref);
        showSavedToast(context);
        context.pushReplacement('/portofolio/kegiatan/${a.id}');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => saving = false);
      final text = e is ExplorationException && e.statusCode == 409
          ? 'Kegiatan ini sudah tersimpan di Portofolio.'
          : 'Gagal menyimpan: $e';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  Widget _gap() => const SizedBox(height: 16);

  Widget _text(String label, String key, TextEditingController c, String hint,
      {String? requiredMsg, int maxLength = 150, bool multiline = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AuthLabel(label),
        TextFormField(
          key: Key('activity-$key'),
          controller: c,
          enabled: !saving,
          maxLength: maxLength,
          minLines: multiline ? 3 : 1,
          maxLines: multiline ? 6 : 1,
          textInputAction:
              multiline ? TextInputAction.newline : TextInputAction.next,
          style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
          decoration: authInputDecoration(hint)
              .copyWith(counterText: multiline ? null : ''),
          validator: requiredMsg == null
              ? null
              : (v) => (v == null || v.trim().isEmpty) ? requiredMsg : null,
        ),
      ],
    );
  }

  List<Widget> _cvFields() => [
        Text('Untuk CV (opsional)',
            style: poppins.copyWith(fontSize: 15, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(
            'HRD memeriksa nama organisasi dan bukti kegiatan. Isian ini '
            'dipakai CV Generator REXTRA.',
            style: poppins.copyWith(fontSize: 13, color: AuthColors.body)),
        _gap(),
        _text('Organisasi / Penyelenggara', 'organization', organizationC,
            'Contoh: PT Telkom Indonesia, BEM UGM'),
        _gap(),
        _text('Lokasi', 'location', locationC, 'Contoh: Jakarta atau Daring',
            maxLength: 100),
        _gap(),
        const AuthLabel('Tautan Bukti'),
        TextFormField(
          key: const Key('activity-proof'),
          controller: proofC,
          enabled: !saving,
          maxLength: 500,
          keyboardType: TextInputType.url,
          autocorrect: false,
          style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
          decoration:
              authInputDecoration('Sertifikat, repositori, atau dokumentasi')
                  .copyWith(counterText: ''),
          onChanged: (_) => setState(() {}),
          validator: (v) => normalizeWebLink(v ?? '') == null
              ? 'Tautan tidak valid. Contoh: drive.google.com/... atau github.com/nama'
              : null,
        ),
        if (isSharedDocLink(proofC.text)) ...[
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline_rounded,
                  size: 16, color: AuthColors.blue),
              const SizedBox(width: 6),
              Expanded(
                child: Text(sharedDocReminder,
                    style: poppins.copyWith(
                        fontSize: 12, color: AuthColors.body, height: 1.4)),
              ),
            ],
          ),
        ],
      ];

  List<Widget> _semesterField() => [
        const AuthLabel('Semester Portofolio'),
        if (semesters.isEmpty) ...[
          Text('Belum ada semester di Portofolio. Tambahkan dulu.',
              style: poppins.copyWith(fontSize: 13, color: AuthColors.body)),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: PortfolioOutlineButton(
              key: const Key('activity-add-semester'),
              icon: Icons.add_rounded,
              label: 'Tambah semester',
              onPressed: saving ? null : _addSemester,
            ),
          ),
          // Tanpa semester tidak bisa disimpan.
          FormField<PortfolioSemester>(
            validator: (_) =>
                semester == null ? 'Tambahkan semester dulu' : null,
            builder: (state) => state.hasError
                ? Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(state.errorText!,
                        style: poppins.copyWith(
                            fontSize: 12, color: AuthColors.error)),
                  )
                : const SizedBox.shrink(),
          ),
        ] else
          InlineSelectField<PortfolioSemester>(
            key: ValueKey('semesters-${semesters.length}'),
            fieldKey: const Key('activity-semester'),
            options: semesters,
            labelOf: (s) => 'Semester ${s.semester}',
            hint: 'Pilih semester',
            initialValue: semester,
            enabled: !saving,
            requiredMessage: 'Pilih semester',
            onChanged: (v) => semester = v,
          ),
      ];

  Widget _finishedRadio(bool value, String label, String key) {
    return Expanded(
      child: InkWell(
        key: Key('activity-finished-$key'),
        onTap: saving ? null : () => setState(() => finished = value),
        borderRadius: BorderRadius.circular(8),
        child: Row(
          children: [
            Radio<bool>(value: value, activeColor: AuthColors.blue),
            Text(label, style: poppins.copyWith(fontSize: 14)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AuthAppBar(
        title: fromExploration
            ? 'Simpan ke Portofolio'
            : isEdit
                ? 'Edit Kegiatan'
                : 'Tambah Kegiatan',
        onBack: () => popOrGo(
            context,
            fromExploration
                ? '/eksplorasi/${widget.explorationId}'
                : isEdit
                    ? '/portofolio/kegiatan/${widget.activityId}'
                    : '/portofolio/semester/${widget.semesterId}'),
      ),
      body: SafeArea(
        top: false,
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : loadError != null
                ? PortfolioLoadError(
                    title: 'Formulir belum bisa dimuat',
                    message: loadError!,
                    onRetry: _load,
                  )
                : Form(
                    key: _formKey,
                    child: FormScroll(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                      children: [
                        if (fromExploration) ...[
                          ..._semesterField(),
                          _gap(),
                        ],
                        const AuthLabel('Kategori Kegiatan'),
                        InlineSelectField<String>(
                          fieldKey: const Key('activity-category'),
                          options: categories,
                          labelOf: (v) => v,
                          hint: 'Pilih kategori kegiatan',
                          initialValue: category,
                          enabled: !saving,
                          requiredMessage: 'Pilih kategori kegiatan',
                          onChanged: (v) => category = v,
                        ),
                        _gap(),
                        _text('Nama Kegiatan', 'name', nameC,
                            'Masukkan nama kegiatan',
                            requiredMsg: 'Nama kegiatan wajib diisi'),
                        _gap(),
                        const AuthLabel('Apakah kegiatan sudah selesai?'),
                        RadioGroup<bool>(
                          groupValue: finished,
                          onChanged: (v) {
                            if (!saving && v != null) {
                              setState(() => finished = v);
                            }
                          },
                          child: Row(children: [
                            _finishedRadio(true, 'Sudah', 'yes'),
                            _finishedRadio(false, 'Belum', 'no'),
                          ]),
                        ),
                        _gap(),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: DateInputField(
                                fieldKey: const Key('activity-start'),
                                label: 'Tanggal Mulai',
                                value: start,
                                enabled: !saving,
                                onChanged: (d) => setState(() => start = d),
                                validator: (_) =>
                                    start == null ? 'Isi tanggal mulai' : null,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: DateInputField(
                                fieldKey: const Key('activity-end'),
                                label: finished
                                    ? 'Tanggal Selesai'
                                    : 'Selesai (opsional)',
                                value: end,
                                enabled: !saving,
                                firstDate: start,
                                // Kegiatan yang sudah selesai berakhir paling
                                // lambat hari ini.
                                lastDate: finished ? _today() : null,
                                onChanged: (d) => setState(() => end = d),
                                onClear: end == null || finished
                                    ? null
                                    : () => setState(() => end = null),
                                validator: (_) {
                                  if (finished && end == null) {
                                    return 'Isi tanggal selesai';
                                  }
                                  if (end != null &&
                                      start != null &&
                                      end!.isBefore(start!)) {
                                    return 'Sebelum tanggal mulai';
                                  }
                                  if (finished &&
                                      end != null &&
                                      end!.isAfter(_today())) {
                                    return 'Belum lewat, pilih "Belum"';
                                  }
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                        _gap(),
                        _text('Peran dalam Kegiatan', 'role', roleC,
                            'Contoh: Ketua, Staf, Peserta',
                            requiredMsg: 'Peran wajib diisi', maxLength: 100),
                        _gap(),
                        _text('Aktivitas dalam Kegiatan', 'activities',
                            activitiesC, 'Jelaskan aktivitas kamu',
                            maxLength: 1000, multiline: true),
                        _gap(),
                        _text('Luaran dalam Kegiatan', 'outcomes', outcomesC,
                            'Jelaskan luaran yang diperoleh',
                            maxLength: 1000, multiline: true),
                        _gap(),
                        ActivitySkillField(
                          options: skillOptions,
                          initialValue: skills,
                          enabled: !saving,
                          sources: [nameC, roleC, activitiesC, outcomesC],
                          detect: _repo.detectSkills,
                          onChanged: (v) => skills = v,
                        ),
                        const SizedBox(height: 8),
                        const Divider(height: 24, color: Color(0xFFE3E6EB)),
                        ..._cvFields(),
                        const SizedBox(height: 24),
                        AuthPrimaryButton(
                            label: 'Simpan', loading: saving, onPressed: _save),
                      ],
                    ),
                  ),
      ),
    );
  }
}
