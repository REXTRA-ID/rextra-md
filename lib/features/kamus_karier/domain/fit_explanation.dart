import '../data/kamus_repository.dart';

/// Penjelasan hasil Cek Kecocokan Profesi, mengikuti format RFS Kamus Karier
/// §2.2 C (label + arti, alasan rule-based, implikasi) dan §2.2 D (tindak
/// lanjut per kategori).
class FitExplanation {
  const FitExplanation({
    required this.level,
    required this.label,
    required this.meaning,
    required this.reasons,
    required this.summary,
    required this.implication,
    required this.followUps,
  });

  final FitLevel level;
  final String label;
  final String meaning;
  final List<String> reasons;
  final String summary;
  final String implication;
  final List<String> followUps;
}

/// Fokus aktivitas tiap huruf RIASEC (Teori Holland), untuk menjelaskan
/// perbedaan minat dominan.
const riasecFocus = {
  'R': 'aktivitas praktis dan teknis (hands-on)',
  'I': 'aktivitas analitis dan eksploratif',
  'A': 'aktivitas kreatif dan ekspresif',
  'S': 'aktivitas membantu dan mengembangkan orang lain',
  'E': 'aktivitas persuasif dan kepemimpinan',
  'C': 'aktivitas terstruktur dan teliti',
};

String _letters(String code) => code.split('').join(', ');
String _join(List<String> l) => l.join(', ');

FitExplanation? explainFit(ProfessionFit fit) {
  final r = fit.result;
  final u = fit.userCode;
  final p = fit.professionCode;
  if (r == null || u == null || p == null) return null;
  final name = fit.name;
  final ud = r.userDominant, pd = r.professionDominant;
  final head = 'Profil karier kamu berkode $u dan profesi $name';

  switch (r.level) {
    case FitLevel.high:
      final identical = r.condition == FitCondition.identical;
      return FitExplanation(
        level: r.level,
        label: 'Kecocokan Tinggi',
        meaning: 'Profesi ini menunjukkan kesesuaian yang kuat karena minat '
            'dominan dan minat pendukungmu selaras dengan karakter profesi.',
        reasons: [
          'Huruf dominan sama ($ud).',
          identical
              ? 'Komposisi huruf sama (${_letters(u)}).'
              : 'Komposisi huruf sama (${_letters(u)}); urutan huruf kedua '
                  'dan ketiga tidak diperhitungkan.',
        ],
        summary: identical
            ? '$head juga berkode $p. Kode yang identik menunjukkan minat '
                'dominan dan minat pendukungmu selaras dengan karakter profesi '
                'ini.'
            : '$head berkode $p. Huruf dominan sama ($ud) dan komposisi '
                'hurufnya juga sama (${_letters(u)}), jadi keselarasan minat '
                'utama dan pendukung tetap kuat walaupun urutan hurufnya '
                'berbeda.',
        implication: 'Profesi ini layak diprioritaskan sebagai tujuan '
            'pengembangan karena indikasi kecocokannya paling kuat.',
        followUps: const [
          'Memperkuat pengetahuan dasar bidang yang relevan.',
          'Mengembangkan kompetensi inti yang dibutuhkan profesi.',
          'Membangun pengalaman praktis lewat proyek, magang, atau '
              'portofolio.',
        ],
      );

    case FitLevel.medium:
      final String summary;
      final List<String> reasons;
      final List<String> focus;
      if (r.condition == FitCondition.sameDominant) {
        reasons = ['Huruf dominan sama ($ud).', 'Komposisi huruf berbeda.'];
        final uo = r.userOnly, po = r.professionOnly;
        final diff = switch ((uo.isEmpty, po.isEmpty)) {
          (false, false) =>
            '${_join(uo)} ada di profil karier kamu, sedangkan ${_join(po)} '
                'ada di profesi',
          (true, false) => 'profesi ini juga menonjolkan ${_join(po)} yang '
              'tidak ada di profil karier kamu',
          _ => 'profil karier kamu juga punya ${_join(uo)} yang tidak '
              'ditonjolkan profesi ini',
        };
        focus = po.isNotEmpty ? po : uo;
        summary = '$head berkode $p. Huruf dominan pada kedua kode sama, '
            'yaitu $ud, tetapi minat pendukungnya berbeda: $diff. Profesi ini '
            'masih sejalan dengan minat utamamu, tetapi perlu adaptasi pada '
            'tugas dan lingkungan kerja yang lebih menonjolkan '
            '${_join(focus)}.';
      } else {
        reasons = [
          'Komposisi huruf sama (${_letters(u)}).',
          'Huruf dominan berbeda tetapi bertetangga pada heksagon RIASEC '
              '($ud dan $pd).',
        ];
        focus = [pd];
        summary = '$head berkode $p. Komposisi huruf kedua kode sama, tetapi '
            'huruf dominannya berbeda ($ud pada profil karier kamu dan $pd '
            'pada profesi). Karena $ud dan $pd bertetangga pada heksagon '
            'RIASEC, keduanya masih tergolong dekat, tetapi tetap perlu '
            'penyesuaian pola kerja dan preferensi tugas.';
      }
      return FitExplanation(
        level: r.level,
        label: 'Kecocokan Sedang',
        meaning: 'Profesi ini masih relevan dengan profil kariermu, tetapi ada '
            'perbedaan pada minat dominan atau minat pendukung sehingga perlu '
            'adaptasi.',
        reasons: reasons,
        summary: summary,
        implication: 'Profesi ini tetap bisa kamu pertimbangkan dan tekuni, '
            'dengan menyiapkan strategi adaptasi pada aspek yang kurang '
            'selaras.',
        followUps: [
          'Meninjau rekomendasi profesi yang lebih selaras di Kenali Diri.',
          'Menjadikan huruf RIASEC yang berbeda (${_join(focus)}) sebagai '
              'fokus adaptasi.',
          'Menyusun rencana penguatan pada aspek yang paling sering muncul '
              'dalam tugas profesi.',
        ],
      );

    case FitLevel.low:
      final far = r.condition == FitCondition.dominantFar;
      final uf = riasecFocus[ud] ?? 'minat $ud';
      final pf = riasecFocus[pd] ?? 'minat $pd';
      return FitExplanation(
        level: r.level,
        label: 'Kecocokan Rendah',
        meaning: 'Profesi ini kurang selaras dengan profil kariermu karena '
            'minat utamamu berbeda dari karakter utama profesi.',
        reasons: far
            ? [
                'Huruf dominan berbeda ($ud dan $pd) dan tidak bertetangga '
                    'pada heksagon RIASEC.',
              ]
            : [
                'Huruf dominan berbeda ($ud dan $pd).',
                'Komposisi huruf tidak sama.',
              ],
        summary: '$head berkode $p. Minat dominan profil karier kamu berfokus '
            'pada $uf ($ud), sedangkan profesi ini lebih menonjolkan $pf '
            '($pd). Perbedaan fokus aktivitas ini membuat profesi tersebut '
            'cenderung kurang selaras dengan preferensi kerja utamamu.',
        implication: 'Kecocokan Rendah bukan larangan. Profesi ini tetap bisa '
            'ditekuni, tetapi biasanya butuh usaha adaptasi lebih besar dan '
            'pertimbangan yang lebih matang.',
        followUps: [
          'Memprioritaskan eksplorasi profesi yang lebih selaras dengan kode '
              'profil kariermu ($u).',
          'Meninjau kembali alasan memilih profesi ini dan kesiapan adaptasi '
              'terhadap tuntutan aktivitas utamanya.',
          'Kalau tetap memilihnya, menyiapkan strategi adaptasi yang lebih '
              'intens dan rencana penguatan yang terukur.',
        ],
      );
  }
}
