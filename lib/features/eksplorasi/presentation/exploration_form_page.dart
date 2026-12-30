import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../../core/widgets/date_input_field.dart';
import '../../../core/widgets/select_fields.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../auth/presentation/widgets/form_scroll.dart';
import '../../portfolio/presentation/portfolio_widgets.dart';
import '../data/exploration_repository.dart';
import 'eksplorasi_widgets.dart';

/// Batas tahap per kegiatan; sama dengan backend.
const maxStages = 10;

/// Tambah kegiatan baru, atau ubah kegiatan ([activityId]).
class ExplorationFormPage extends ConsumerStatefulWidget {
  const ExplorationFormPage({super.key, this.activityId, this.catalogItemId});
  final String? activityId;

  /// Kegiatan baru dari Jelajah Kegiatan: isian diisi dari item katalog.
  final String? catalogItemId;

  @override
  ConsumerState<ExplorationFormPage> createState() =>
      _ExplorationFormPageState();
}

class _StageRow {
  _StageRow(ExplorationStage s)
      : name = TextEditingController(text: s.name),
        date = s.date,
        status = s.status;
  final TextEditingController name;
  DateTime? date;
  StageStatus status;
}

class _ExplorationFormPageState extends ConsumerState<ExplorationFormPage> {
  final _formKey = GlobalKey<FormState>();
  final nameC = TextEditingController();
  final organizerC = TextEditingController();
  final linkC = TextEditingController();
  final notesC = TextEditingController();

  List<ExplorationType> types = const [];
  String? type;
  ActivityStatus status = ActivityStatus.planned;
  bool hasSelection = false;
  DateTime? start;
  DateTime? end;
  final List<_StageRow> stages = [];

  bool loading = true;
  bool saving = false;
  String? loadError;

  bool get isEdit => widget.activityId != null;
  ExplorationRepository get _repo => ref.read(explorationRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [nameC, organizerC, linkC, notesC]) {
      c.dispose();
    }
    for (final s in stages) {
      s.name.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      loadError = null;
    });
    try {
      types = await _repo.types();
      final fromCatalog = widget.catalogItemId;
      if (!isEdit && fromCatalog != null) {
        final it = await _repo.catalogItem(fromCatalog);
        nameC.text = it.title;
        organizerC.text = it.organizer;
        linkC.text = it.link;
        if (types.any((t) => t.name == it.type)) type = it.type;
        hasSelection = it.hasSelection;
        start = it.startDate;
        end = it.endDate;
      }
      if (isEdit) {
        final a = await _repo.activity(widget.activityId!);
        nameC.text = a.name;
        organizerC.text = a.organizer;
        linkC.text = a.link;
        notesC.text = a.notes;
        type = a.type;
        status = a.status;
        hasSelection = a.hasSelection;
        start = a.startDate;
        end = a.endDate;
        stages
          ..clear()
          ..addAll(a.stages.map(_StageRow.new));
      }
    } catch (e) {
      loadError = e.toString();
    }
    if (mounted) setState(() => loading = false);
  }

  void _pickType(String name) {
    setState(() {
      type = name;
      // Usulan dari jenisnya; pengguna tetap bisa mengubah.
      hasSelection = types.firstWhere((t) => t.name == name).hasSelection;
    });
  }

  ExplorationInput get _input => ExplorationInput(
        name: nameC.text.trim(),
        type: type!,
        organizer: organizerC.text.trim(),
        hasSelection: hasSelection,
        status: status,
        startDate: start,
        endDate: end,
        link: linkC.text.trim(),
        notes: notesC.text.trim(),
        catalogItemId: isEdit ? null : widget.catalogItemId,
        // Kegiatan baru: tahapan usulan diisi server. Saat mengubah,
        // tahapan dikirim hanya bila kegiatannya berseleksi.
        stages: isEdit && hasSelection
            ? [
                for (final s in stages)
                  ExplorationStage(
                      name: s.name.text.trim(), date: s.date, status: s.status),
              ]
            : null,
      );

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!validateAndReveal(_formKey)) return;
    setState(() => saving = true);
    try {
      final saved = isEdit
          ? await _repo.update(widget.activityId!, _input)
          : await _repo.create(_input);
      if (!mounted) return;
      markExplorationChanged(ref);
      showSavedToast(context);
      if (isEdit) {
        popOrGo(context, '/eksplorasi/${saved.id}');
      } else {
        context.pushReplacement('/eksplorasi/${saved.id}');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
    }
  }

  static String? _linkError(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return null;
    final u = Uri.tryParse(t);
    final ok = u != null &&
        (u.scheme == 'http' || u.scheme == 'https') &&
        u.host.isNotEmpty;
    return ok ? null : 'Awali dengan https://, contoh https://contoh.com';
  }

  Widget _gap() => const SizedBox(height: 16);

  Widget _text(String label, String key, TextEditingController c, String hint,
      {String? requiredMsg,
      int maxLength = 150,
      bool multiline = false,
      TextInputType? keyboard,
      FormFieldValidator<String>? validator}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AuthLabel(label),
        TextFormField(
          key: Key('exploration-$key'),
          controller: c,
          enabled: !saving,
          maxLength: maxLength,
          minLines: multiline ? 3 : 1,
          maxLines: multiline ? 6 : 1,
          keyboardType: keyboard,
          textInputAction:
              multiline ? TextInputAction.newline : TextInputAction.next,
          style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
          decoration: authInputDecoration(hint)
              .copyWith(counterText: multiline ? null : ''),
          validator: validator ??
              (requiredMsg == null
                  ? null
                  : (v) =>
                      (v == null || v.trim().isEmpty) ? requiredMsg : null),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AuthAppBar(
        title: isEdit ? 'Ubah Kegiatan' : 'Tambah Kegiatan',
        onBack: () => popOrGo(context,
            isEdit ? '/eksplorasi/${widget.activityId}' : '/eksplorasi'),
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
                        const AuthLabel('Jenis Kegiatan'),
                        InlineSelectField<String>(
                          fieldKey: const Key('exploration-type'),
                          options: [for (final t in types) t.name],
                          labelOf: (v) => v,
                          hint: 'Pilih jenis kegiatan',
                          initialValue: type,
                          enabled: !saving,
                          requiredMessage: 'Pilih jenis kegiatan',
                          onChanged: _pickType,
                        ),
                        _gap(),
                        _text('Nama Kegiatan', 'name', nameC,
                            'Contoh: Magang Data Analyst',
                            requiredMsg: 'Nama kegiatan wajib diisi'),
                        _gap(),
                        _text('Penyelenggara (opsional)', 'organizer',
                            organizerC, 'Contoh: nama perusahaan atau panitia',
                            maxLength: 100),
                        _gap(),
                        const AuthLabel('Status'),
                        InlineSelectField<ActivityStatus>(
                          fieldKey: const Key('exploration-status'),
                          options: ActivityStatus.values,
                          labelOf: (v) => v.label,
                          hint: 'Pilih status',
                          initialValue: status,
                          enabled: !saving,
                          onChanged: (v) => setState(() => status = v),
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile.adaptive(
                          key: const Key('exploration-selection'),
                          contentPadding: EdgeInsets.zero,
                          value: hasSelection,
                          onChanged: saving
                              ? null
                              : (v) => setState(() => hasSelection = v),
                          title: Text('Ada tahap seleksi',
                              style: poppins.copyWith(
                                  fontSize: 14, fontWeight: FontWeight.w600)),
                          subtitle: Text(
                              'Untuk magang, lomba, atau program yang '
                              'menyeleksi peserta.',
                              style: poppins.copyWith(
                                  fontSize: 13, color: AuthColors.body)),
                        ),
                        if (hasSelection && !isEdit)
                          Text(
                              'Tahap seleksi yang umum langsung ditambahkan. '
                              'Kamu bisa mengubah dan memberi tanggal setelah '
                              'kegiatan disimpan.',
                              style: poppins.copyWith(
                                  fontSize: 13,
                                  height: 1.5,
                                  color: AuthColors.body)),
                        _gap(),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: DateInputField(
                                fieldKey: const Key('exploration-start'),
                                label: 'Mulai (opsional)',
                                value: start,
                                enabled: !saving,
                                onChanged: (d) => setState(() => start = d),
                                onClear: start == null
                                    ? null
                                    : () => setState(() => start = null),
                                validator: (_) => null,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: DateInputField(
                                fieldKey: const Key('exploration-end'),
                                label: 'Selesai (opsional)',
                                value: end,
                                enabled: !saving,
                                firstDate: start,
                                onChanged: (d) => setState(() => end = d),
                                onClear: end == null
                                    ? null
                                    : () => setState(() => end = null),
                                validator: (_) => end != null &&
                                        start != null &&
                                        end!.isBefore(start!)
                                    ? 'Sebelum tanggal mulai'
                                    : null,
                              ),
                            ),
                          ],
                        ),
                        _gap(),
                        _text('Tautan (opsional)', 'link', linkC, 'https://',
                            maxLength: 300,
                            keyboard: TextInputType.url,
                            validator: _linkError),
                        _gap(),
                        _text('Catatan (opsional)', 'notes', notesC,
                            'Persyaratan, berkas yang perlu disiapkan, dsb.',
                            maxLength: 1000, multiline: true),
                        if (hasSelection && isEdit) _stageEditor(),
                        const SizedBox(height: 24),
                        AuthPrimaryButton(
                            label: 'Simpan', loading: saving, onPressed: _save),
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _stageEditor() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text('Tahap seleksi',
            style: poppins.copyWith(fontSize: 14, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        if (stages.isEmpty)
          Text('Belum ada tahap.',
              style: poppins.copyWith(fontSize: 13, color: AuthColors.body)),
        for (var i = 0; i < stages.length; i++) _stageRow(i),
        if (stages.length < maxStages)
          PortfolioOutlineButton(
            key: const Key('exploration-add-stage'),
            icon: Icons.add_rounded,
            label: 'Tambah tahap',
            onPressed: saving
                ? null
                : () => setState(() => stages.add(_StageRow(
                    const ExplorationStage(
                        name: '', status: StageStatus.waiting)))),
          )
        else
          Text('Maksimal $maxStages tahap.',
              style: poppins.copyWith(fontSize: 13, color: AuthColors.body)),
      ],
    );
  }

  Widget _stageRow(int i) {
    final s = stages[i];
    return Container(
      key: Key('stage-$i'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE3E6EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Tahap ${i + 1}',
                  style: poppins.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AuthColors.body)),
              const Spacer(),
              IconButton(
                tooltip: 'Hapus tahap ${i + 1}',
                icon: const Icon(Icons.delete_outline_rounded),
                color: AuthColors.error,
                onPressed: saving
                    ? null
                    : () => setState(() => stages.removeAt(i).name.dispose()),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  key: Key('stage-$i-name'),
                  controller: s.name,
                  enabled: !saving,
                  maxLength: 60,
                  style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                  decoration: authInputDecoration('Nama tahap')
                      .copyWith(counterText: ''),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Nama tahap wajib diisi'
                      : null,
                ),
                const SizedBox(height: 10),
                DateInputField(
                  fieldKey: Key('stage-$i-date'),
                  label: 'Tanggal (opsional)',
                  value: s.date,
                  enabled: !saving,
                  onChanged: (d) => setState(() => s.date = d),
                  onClear: s.date == null
                      ? null
                      : () => setState(() => s.date = null),
                  validator: (_) => null,
                ),
                const SizedBox(height: 10),
                const AuthLabel('Hasil'),
                Wrap(
                  key: Key('stage-$i-status'),
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final st in StageStatus.values)
                      OptionChip(
                        label: st.label,
                        selected: s.status == st,
                        onSelected:
                            saving ? null : () => setState(() => s.status = st),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
