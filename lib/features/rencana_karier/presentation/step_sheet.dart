import 'package:flutter/material.dart';

import '../../auth/presentation/widgets/auth_kit.dart';
import '../../jejakstudi/domain/education_models.dart';
import '../../jejakstudi/presentation/widgets/js_widgets.dart';
import '../data/career_plan_repository.dart';
import '../domain/roadmap_models.dart';

/// Tambah atau ubah satu langkah. Hasilnya true bila ada yang tersimpan.
Future<bool> showStepSheet(
  BuildContext context, {
  required PlanStep step,
  required Future<void> Function(PlanStep) onSave,
  Future<void> Function()? onDelete,
}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) =>
          _StepSheet(step: step, onSave: onSave, onDelete: onDelete),
    ) ??
    false;

class _StepSheet extends StatefulWidget {
  const _StepSheet({required this.step, required this.onSave, this.onDelete});
  final PlanStep step;
  final Future<void> Function(PlanStep) onSave;
  final Future<void> Function()? onDelete;

  @override
  State<_StepSheet> createState() => _StepSheetState();
}

class _StepSheetState extends State<_StepSheet> {
  late final _title = TextEditingController(text: widget.step.title);
  late MonthYear _month = widget.step.targetMonth;
  bool _busy = false;
  bool _confirmDelete = false;
  String? _titleError;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() write) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await write();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = careerPlanError(e);
        });
      }
    }
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _titleError = 'Tulis langkahnya dulu');
      return;
    }
    _run(() =>
        widget.onSave(widget.step.copyWith(title: title, targetMonth: _month)));
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.step.id.isEmpty;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
          20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(isNew ? 'Tambah Langkah' : 'Ubah Langkah',
              style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AuthColors.ink)),
          const SizedBox(height: 16),
          const AuthLabel('Yang mau kamu selesaikan'),
          TextField(
            key: const Key('step-title'),
            controller: _title,
            enabled: !_busy,
            maxLength: 120,
            minLines: 1,
            maxLines: 3,
            style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
            decoration: authInputDecoration('Contoh: Ikut proyek magang')
                .copyWith(counterText: '', errorText: _titleError),
            onChanged: (_) {
              if (_titleError != null) setState(() => _titleError = null);
            },
          ),
          const SizedBox(height: 16),
          const AuthLabel('Target selesai'),
          JsMonthField(
            value: _month,
            hint: 'Pilih bulan',
            enabled: !_busy,
            onChanged: (v) => setState(() => _month = v),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!,
                style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    color: AuthColors.error)),
          ],
          const SizedBox(height: 20),
          AuthPrimaryButton(
              label: 'Simpan Langkah', loading: _busy, onPressed: _save),
          if (widget.onDelete != null) ...[
            const SizedBox(height: 4),
            TextButton(
              onPressed: _busy
                  ? null
                  : _confirmDelete
                      ? () => _run(widget.onDelete!)
                      : () => setState(() => _confirmDelete = true),
              style: TextButton.styleFrom(
                foregroundColor: AuthColors.error,
                minimumSize: const Size.fromHeight(48),
                textStyle: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.w600),
              ),
              child: Text(
                  _confirmDelete ? 'Ya, hapus langkah ini' : 'Hapus Langkah'),
            ),
          ],
        ],
      ),
    );
  }
}
