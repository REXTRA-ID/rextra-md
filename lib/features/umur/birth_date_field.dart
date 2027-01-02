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
      this.enabled = true,
      this.adultsOnly = false});
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final bool enabled;

  /// Menolak umur di bawah [minAge] sebelum apa pun dikirim (pendaftaran).
  final bool adultsOnly;

  String? _problem(DateTime now) {
    final born = value;
    if (born == null) return 'Tanggal lahir wajib diisi';
    if (adultsOnly && ageOn(born, now) < minAge) {
      return 'REXTRA untuk usia $minAge tahun ke atas';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final age = value == null ? '' : 'Umurmu ${ageOn(value!, now)} tahun. ';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      DateInputField(
        fieldKey: const Key('tanggal-lahir'),
        label: 'Tanggal Lahir',
        value: value,
        // Umur di bawah batas tetap bisa dipilih: kalau tidak, orang memilih
        // tahun lain yang tidak benar. Di luar 5 sampai 100 tahun, seperti di
        // server, dianggap salah pilih.
        firstDate: DateTime(now.year - 100, now.month, now.day),
        lastDate: DateTime(now.year - 5, now.month, now.day),
        initialDate: DateTime(now.year - minAge),
        pickYearFirst: true,
        enabled: enabled,
        onChanged: onChanged,
        validator: (_) => _problem(now),
      ),
      const SizedBox(height: 6),
      Semantics(
        liveRegion: value != null,
        child: Text(
            // Batas umurnya sengaja tidak disebut di sini, supaya tidak
            // memancing isian yang tidak benar.
            '${age}Dipakai untuk memeriksa syarat umur REXTRA. '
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
