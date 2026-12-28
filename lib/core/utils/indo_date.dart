const _months = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', //
  'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

/// Nama bulan dalam bahasa Indonesia, `month` 1–12.
String indoMonth(int month) => _months[month - 1];

/// Tanggal dalam bahasa Indonesia: "28 Desember 2026".
String indoDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';
