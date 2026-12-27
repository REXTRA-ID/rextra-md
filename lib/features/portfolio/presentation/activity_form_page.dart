import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../../core/widgets/select_fields.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../data/portfolio_repository.dart';
import 'portfolio_widgets.dart';

/// Tambah kegiatan ke semester ([semesterId]) atau ubah kegiatan
/// ([activityId]).
class ActivityFormPage extends ConsumerStatefulWidget {
  const ActivityFormPage({super.key, this.semesterId, this.activityId})
      : assert((semesterId == null) != (activityId == null));

  final String? semesterId;
  final String? activityId;

  @override
  ConsumerState<ActivityFormPage> createState() => _ActivityFormPageState();
}

class _ActivityFormPageState extends ConsumerState<ActivityFormPage> {
  final _formKey = GlobalKey<FormState>();
  final nameC = TextEditingController();
  final roleC = TextEditingController();
  final activitiesC = TextEditingController();
  final outcomesC = TextEditingController();

  List<String> categories = const [];
  String? category;
  bool finished = true;
  DateTime? start;
  DateTime? end;

  bool loading = true;
  bool saving = false;
  String? loadError;

  bool get isEdit => widget.activityId != null;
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
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      loadError = null;
    });
    try {
      final cats = await _repo.categories();
      if (isEdit) {
        final a = await _repo.activity(widget.activityId!);
        nameC.text = a.name;
        roleC.text = a.role;
        activitiesC.text = a.activities;
        outcomesC.text = a.outcomes;
        category = a.category;
        finished = a.isDone;
        start = a.startDate;
        end = a.endDate;
      }
      categories = [
        ...cats,
        if (category != null && !cats.contains(category)) category!,
      ];
    } catch (e) {
      loadError = e.toString();
    }
    if (mounted) setState(() => loading = false);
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
      );

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => saving = true);
    try {
      if (isEdit) {
        await _repo.updateActivity(widget.activityId!, _input);
        if (!mounted) return;
        markPortfolioChanged(ref);
        showSavedToast(context);
        popOrGo(context, '/portofolio/kegiatan/${widget.activityId}');
      } else {
        final a = await _repo.createActivity(widget.semesterId!, _input);
        if (!mounted) return;
        markPortfolioChanged(ref);
        showSavedToast(context);
        context.pushReplacement('/portofolio/kegiatan/${a.id}');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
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
      backgroundColor: Colors.white,
      appBar: AuthAppBar(
        title: isEdit ? 'Edit Kegiatan' : 'Tambah Kegiatan',
        onBack: () => popOrGo(
            context,
            isEdit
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
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                      children: [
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
                              child: _DateField(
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
                              child: _DateField(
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

/// Isian tanggal dd-mm-yyyy yang membuka pemilih tanggal.
class _DateField extends StatelessWidget {
  const _DateField({
    required this.fieldKey,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.validator,
    required this.enabled,
    this.firstDate,
    this.lastDate,
    this.onClear,
  });

  final Key fieldKey;
  final String label;
  final DateTime? value;
  final DateTime? firstDate;

  /// Batas akhir pilihan; tanpa ini sampai akhir tahun ke-6 dari sekarang.
  final DateTime? lastDate;
  final bool enabled;
  final ValueChanged<DateTime> onChanged;
  final VoidCallback? onClear;
  final FormFieldValidator<DateTime> validator;

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final first = firstDate ?? DateTime(now.year - 15);
    var last = lastDate ?? DateTime(now.year + 6, 12, 31);
    if (last.isBefore(first)) last = first;
    var initial = value ?? now;
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      helpText: label,
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AuthLabel(label),
        FormField<DateTime>(
          validator: validator,
          builder: (state) => InkWell(
            key: fieldKey,
            onTap: enabled ? () => _pick(context) : null,
            borderRadius: BorderRadius.circular(10),
            child: InputDecorator(
              isEmpty: value == null,
              decoration: authInputDecoration(
                'dd-mm-yyyy',
                suffixIcon: onClear == null
                    ? null
                    : IconButton(
                        tooltip: 'Kosongkan tanggal',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: enabled ? onClear : null,
                      ),
              ).copyWith(
                errorText: state.errorText,
                errorMaxLines: 2,
                hintMaxLines: 1,
                suffixIconConstraints:
                    const BoxConstraints(minWidth: 36, minHeight: 36),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value == null ? '' : formatDateInput(value!),
                    maxLines: 1,
                    style:
                        const TextStyle(fontFamily: 'Poppins', fontSize: 14)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
