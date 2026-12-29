import 'dart:math';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', //
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// "29 Des 2026".
String cvDate(DateTime? d) =>
    d == null ? '' : '${d.day} ${_months[d.month - 1]} ${d.year}';

/// "2025-01" → "Jan 2025".
String cvMonth(String v) {
  final p = v.split('-');
  final m = p.length == 2 ? int.tryParse(p[1]) : null;
  if (m == null || m < 1 || m > 12) return v;
  return '${_months[m - 1]} ${p[0]}';
}

String cvLanguageLabel(String code) => code == 'en' ? 'Inggris' : 'Indonesia';

const cvSectionLabels = {
  'experience': 'Pengalaman',
  'project': 'Proyek',
  'organization': 'Organisasi',
  'certification': 'Sertifikasi & Pelatihan',
};

/// UUID v4 untuk request_id: satu per ketukan "Buat Draf", dipakai ulang
/// saat mencoba lagi.
String newRequestId([Random? random]) {
  final r = random ?? Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  String hex(int from, int to) => [
        for (final x in b.sublist(from, to)) x.toRadixString(16).padLeft(2, '0')
      ].join();
  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
}
