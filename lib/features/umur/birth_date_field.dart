import 'package:flutter/material.dart';

import '../../core/widgets/date_input_field.dart';
import '../auth/presentation/widgets/auth_kit.dart';
import 'age_info.dart';

/// Isian tanggal lahir. Umur hasil hitungannya ditampilkan supaya salah pilih
/// tahun terlihat sebelum disimpan, karena tanggal ini tidak bisa diganti.
class BirthDateField extends StatelessWidget {
  const BirthDateField(
      {super.key,
      required this.value,
      required this.onChanged,
      this.enabled = true});
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final age = value == null ? '' : 'Umurmu ${ageOn(value!, now)} tahun. ';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      DateInputField(
        fieldKey: const Key('tanggal-lahir'),
        label: 'Tanggal Lahir',
        value: value,
        // Batas yang sama dengan server: umur 13 sampai 100 tahun.
        firstDate: DateTime(now.year - 100, now.month, now.day),
        lastDate: DateTime(now.year - minAge, now.month, now.day),
        initialDate: DateTime(now.year - aiMinAge),
        pickYearFirst: true,
        enabled: enabled,
        onChanged: onChanged,
        validator: (_) => value == null ? 'Tanggal lahir wajib diisi' : null,
      ),
      const SizedBox(height: 6),
      Semantics(
        liveRegion: value != null,
        child: Text(
            // Batas umurnya sengaja tidak disebut di sini, supaya tidak
            // memancing isian yang tidak benar.
            '${age}Dipakai untuk menentukan fitur yang bisa kamu buka. '
            'Pastikan benar, karena tidak bisa kamu ganti sendiri setelah '
            'disimpan.',
            style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                height: 1.5,
                color: AuthColors.body)),
      ),
    ]);
  }
}
