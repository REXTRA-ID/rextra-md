/// Pilihan isian Rencana Karier. Posisi dan skill dari Kamus Karier tampil
/// lebih dulu, lalu daftar umum di bawah ini. Nilai lain (mis. profesi dari
/// Kenali Diri) tetap bisa tersimpan.
const careerPlanLevels = ['SMA', 'SMK', 'D3', 'D4', 'S1', 'S2', 'S3'];

List<int> graduationYears([DateTime? now]) {
  final y = (now ?? DateTime.now()).year;
  return [for (var i = y - 3; i <= y + 6; i++) i];
}

const careerFieldOptions = [
  'Teknologi',
  'Data & Analitik',
  'Desain & Kreatif',
  'Bisnis',
  'Pemasaran Digital',
  'Pendidikan',
];

const targetPositionOptions = [
  'UI/UX Designer',
  'Data Analyst',
  'Data Scientist',
  'Software Engineer',
  'Frontend Developer',
  'Backend Developer',
  'Mobile Developer',
  'Machine Learning Engineer',
  'Cloud Engineer',
  'Cyber Security Analyst',
  'QA Engineer',
  'Product Manager',
  'Project Manager',
  'Business Analyst',
  'Digital Marketer',
];

const skillOptions = [
  'SQL',
  'HTML & CSS',
  'JavaScript',
  'Python',
  'Java',
  'Kotlin',
  'Flutter',
  'Figma',
  'Microsoft Excel',
  'Analisis Data',
  'Machine Learning',
  'Manajemen Proyek',
  'Public Speaking',
  'Copywriting',
];

const industryOptions = [
  'Startup',
  'Pemerintahan',
  'Akademik',
  'BUMN',
  'Perbankan & Keuangan',
  'E-commerce',
  'Konsultan',
  'Kesehatan',
  'Media & Kreatif',
];

/// Menggabungkan daftar tanpa pilihan kembar (huruf besar/kecil diabaikan).
List<String> mergeOptions(Iterable<String> first, Iterable<String> then) {
  final seen = <String>{};
  return [
    for (final v in [...first, ...then])
      if (seen.add(v.toLowerCase())) v,
  ];
}
