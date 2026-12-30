import 'package:flutter/material.dart';

import '../../features/auth/presentation/widgets/auth_kit.dart';
import '../brand/brand.dart';

/// `10-01-2024`, format isian tanggal di desain.
String formatDateInput(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';

/// Isian tanggal dd-mm-yyyy yang membuka pemilih tanggal. Kunci untuk test
/// ada di [fieldKey] (bagian yang diketuk).
class DateInputField extends StatelessWidget {
  const DateInputField({
    super.key,
    required this.fieldKey,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.validator,
    required this.enabled,
    this.firstDate,
    this.lastDate,
    this.initialDate,
    this.pickYearFirst = false,
    this.onClear,
  });

  final Key fieldKey;
  final String label;
  final DateTime? value;
  final DateTime? firstDate;

  /// Batas akhir pilihan; tanpa ini sampai akhir tahun ke-6 dari sekarang.
  final DateTime? lastDate;

  /// Tanggal yang terbuka saat belum ada isian; tanpa ini hari ini.
  final DateTime? initialDate;

  /// Untuk tanggal jauh di masa lalu: mulai dari daftar tahun, dan tanpa
  /// ketik manual karena urutan bulan/hari di sana mudah tertukar.
  final bool pickYearFirst;
  final bool enabled;
  final ValueChanged<DateTime> onChanged;
  final VoidCallback? onClear;
  final FormFieldValidator<DateTime> validator;

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final first = firstDate ?? DateTime(now.year - 15);
    var last = lastDate ?? DateTime(now.year + 6, 12, 31);
    if (last.isBefore(first)) last = first;
    var initial = value ?? initialDate ?? now;
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      helpText: label,
      initialDatePickerMode:
          pickYearFirst ? DatePickerMode.year : DatePickerMode.day,
      initialEntryMode: pickYearFirst
          ? DatePickerEntryMode.calendarOnly
          : DatePickerEntryMode.calendar,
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
            borderRadius: BorderRadius.circular(Brand.fieldRadius),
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
