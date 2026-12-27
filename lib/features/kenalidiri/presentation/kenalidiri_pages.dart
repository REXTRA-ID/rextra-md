import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/presentation/widgets/auth_kit.dart';
import 'kenali_flow.dart';
import 'kenali_hero.dart';

/// ---------------------------------------------------------------------------
/// ASSETS CONSTANTS
/// ---------------------------------------------------------------------------

void _safeBack(BuildContext context, {String fallback = '/home'}) async {
  if (Navigator.of(context).canPop()) {
    Navigator.of(context).pop();
  } else {
    context.go(fallback);
  }
}

/// ============================================================================
/// KENALI DIRI – INFORMASI
/// ============================================================================
class KenaliDiriInfoPage extends ConsumerStatefulWidget {
  const KenaliDiriInfoPage({super.key});

  @override
  ConsumerState<KenaliDiriInfoPage> createState() => _KenaliDiriInfoPageState();
}

class _KenaliDiriInfoPageState extends ConsumerState<KenaliDiriInfoPage> {
  bool expanded = true;
  bool _starting = false; // guards re-entry while the flow is open
  bool _busy = false; // a start request is in flight

  Future<void> _start() async {
    if (_starting) return;
    _starting = true;
    await beginCareerTest(context, ref,
        onBusy: (b) => mounted ? setState(() => _busy = b) : null);
    _starting = false;
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final body =
        kenaliText.copyWith(fontSize: 14, height: 1.6, color: AuthColors.body);
    return Scaffold(
      backgroundColor: kenaliCanvas,
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          KenaliHero(
            onBack: () => _safeBack(context, fallback: '/kenali'),
            gradientHeight: 190,
            children: const [
              KenaliTagline(
                title: 'Kenali potensi diri, temukan karier digital impian',
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: _StatsPanel(items: [
                  ('2', 'Subtest'),
                  ('76', 'Soal'),
                  ('Gratis', 'RIASEC'),
                  ('3', 'Token Ikigai'),
                ]),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _title('Tentang Kenali Diri'),
                const SizedBox(height: 6),
                Text(
                  'Kenali Diri adalah fitur yang memberikan rekomendasi profesi '
                  'di bidang digital secara terpersonalisasi, berbasis '
                  'self-assessment dengan implementasi teori RIASEC oleh '
                  'Holland dan pendekatan Ikigai.',
                  style: body,
                ),
                TextButton(
                  onPressed: () => setState(() => expanded = !expanded),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 40),
                    foregroundColor: AuthColors.blue,
                    textStyle: kenaliText.copyWith(
                        fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  child: Text(expanded ? 'Sembunyikan' : 'Lihat Selengkapnya'),
                ),
                if (expanded) ...[
                  const SizedBox(height: 12),
                  _title('Subtest Kenali Diri'),
                  const SizedBox(height: 10),
                  _SubtestTile(
                    number: 1,
                    title: 'Tes RIASEC',
                    detail: '72 soal pilihan ganda · Gratis',
                    onTap: () => context.push('/kenali/riasec-intro'),
                  ),
                  const SizedBox(height: 10),
                  _SubtestTile(
                    number: 2,
                    title: 'Ikigai',
                    detail: 'Profiling lanjutan · 3 token',
                    onTap: () => context.push('/kenali/ikigai-intro'),
                  ),
                  const SizedBox(height: 24),
                  _title('Tujuan Kenali Diri'),
                  const SizedBox(height: 6),
                  Text(
                    'Riset internal REXTRA menetapkan tiga persona utama '
                    'sesuai kondisi dan kebutuhan persiapan karier mahasiswa.',
                    style: body,
                  ),
                  const SizedBox(height: 24),
                  _title('Langkah Penggunaan'),
                  const SizedBox(height: 12),
                  const _Step(1,
                      'RIASEC gratis. Untuk membuka Ikigai, kamu butuh 3 token.'),
                  const _Step(2, 'Ketuk tombol “Mulai Kenali Diri”.'),
                  const _Step(
                      3, 'Kerjakan semua subtes tanpa keluar aplikasi.'),
                ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: kenaliCardLine)),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: AuthPrimaryButton(
              label: 'Mulai Kenali Diri',
              loading: _busy,
              onPressed: _start,
            ),
          ),
        ),
      ),
    );
  }

  Widget _title(String t) => Semantics(
        header: true,
        child: Text(t,
            style:
                kenaliText.copyWith(fontWeight: FontWeight.w700, fontSize: 17)),
      );
}

/// Ringkasan angka, menumpang di tepi bawah kepala gradasi.
class _StatsPanel extends StatelessWidget {
  const _StatsPanel({required this.items});

  /// (nilai, label) per kolom.
  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    final cells = <Widget>[];
    for (final (i, (value, label)) in items.indexed) {
      if (i > 0) {
        cells.add(Container(width: 1, height: 32, color: kenaliCardLine));
      }
      cells.add(Expanded(child: _MetricItem(value: value, label: label)));
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kenaliCardLine),
        boxShadow: kenaliShadow,
      ),
      child: Row(children: cells),
    );
  }
}

class _MetricItem extends StatelessWidget {
  final String value;
  final String label;
  const _MetricItem({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '$label: $value',
      excludeSemantics: true,
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value,
                style: kenaliText.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 20,
                    color: AuthColors.blue)),
          ),
          const SizedBox(height: 2),
          Text(label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style:
                  kenaliText.copyWith(fontSize: 11.5, color: AuthColors.body)),
        ],
      ),
    );
  }
}

class _SubtestTile extends StatelessWidget {
  const _SubtestTile({
    required this.number,
    required this.title,
    required this.detail,
    required this.onTap,
  });
  final int number;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: kenaliCardLine),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF1FF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text('$number',
                    style: kenaliText.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AuthColors.blue)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: kenaliText.copyWith(
                            fontSize: 15, fontWeight: FontWeight.w700)),
                    Text(detail,
                        style: kenaliText.copyWith(
                            fontSize: 12.5, color: AuthColors.body)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AuthColors.ink),
            ],
          ),
        ),
      ),
    );
  }
}

/// Langkah bernomor (halaman info dan intro subtest).
class _Step extends StatelessWidget {
  const _Step(this.number, this.text);
  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
                color: AuthColors.blue, shape: BoxShape.circle),
            child: Text('$number',
                style: kenaliText.copyWith(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text,
                style: kenaliText.copyWith(
                    fontSize: 14, height: 1.5, color: AuthColors.ink)),
          ),
        ],
      ),
    );
  }
}

/// ============================================================================
/// PERALIHAN – RIASEC INTRO
/// ============================================================================
class RiasecIntroPage extends StatelessWidget {
  const RiasecIntroPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const _IntroScaffold(
      eyebrow: 'Subtest 1',
      title: 'Tes RIASEC',
      tagline: 'Kenali tipe kepribadian kariermu dari minat dan aktivitas '
          'yang kamu sukai.',
      metrics: [('72', 'Soal'), ('6', 'Tahap'), ('Gratis', 'Biaya')],
      description: 'Tes RIASEC membantu kamu mengenali tipe kepribadian karier '
          'berdasarkan minat dan kecenderungan aktivitas. Tes ini '
          'dikembangkan oleh John Holland untuk memetakan kesesuaian antara '
          'kepribadian dan lingkungan kerja. Terdiri dari 72 soal yang '
          'terbagi dalam 6 tahap penilaian sesuai kategori RIASEC.',
      steps: [
        'Baca setiap pernyataan dengan cermat.',
        'Pilih opsi yang paling menggambarkan dirimu (dilihat dari '
            'minat/bakat).',
        'Jawab secara jujur dan spontan agar hasilnya akurat.',
        'Selesaikan semua pertanyaan tanpa keluar dari aplikasi.',
      ],
      resultText:
          'Kombinasi enam tipe kepribadian RIASEC serta rekomendasi profesi '
          'digital yang paling sesuai dengan potensimu. Hasil ini menjadi '
          'dasar untuk langkah selanjutnya dalam perencanaan kariermu.',
    );
  }
}

/// ============================================================================
/// PERALIHAN – IKIGAI INTRO
/// ============================================================================
class IkigaiIntroPage extends StatelessWidget {
  const IkigaiIntroPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const _IntroScaffold(
      eyebrow: 'Subtest 2',
      title: 'Ikigai',
      tagline: 'Satukan minat, keahlian, kebutuhan dunia, dan nilai '
          'profesionalmu.',
      metrics: [('4', 'Dimensi'), ('Isian', 'Jawaban'), ('3 token', 'Biaya')],
      description:
          'Tes Ikigai membantu kamu menemukan keseimbangan antara apa yang '
          'kamu sukai, kuasai, dibutuhkan dunia, dan bernilai secara '
          'profesional. Tes ini memetakan potensi dirimu agar bisa '
          'menentukan arah karier yang bermakna dan sesuai passion di era '
          'digital.',
      steps: [
        'Baca pertanyaan di setiap dimensi dengan cermat.',
        'Pilih aktivitas yang paling sesuai, lalu jelaskan alasannya dengan '
            'kata-katamu sendiri.',
        'Kalau tidak ada yang cocok, ceritakan aktivitas yang sebenarnya '
            'kamu inginkan.',
        'Selesaikan keempat dimensi tanpa keluar dari aplikasi.',
      ],
      resultText:
          'Peta potensi diri Ikigai yang menunjukkan hubungan antara minat, '
          'bakat, dan tujuan karier digitalmu. Hasil ini menjadi panduan '
          'awal untuk menentukan arah dan strategi pengembangan karier '
          'berikutnya.',
    );
  }
}

/// Kerangka intro subtest (RIASEC/Ikigai): kepala gradasi, kartu ringkasan,
/// tentang, langkah bernomor, dan hasil akhir.
class _IntroScaffold extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String tagline;
  final List<(String, String)> metrics;
  final String description;
  final List<String> steps;
  final String resultText;

  const _IntroScaffold({
    required this.eyebrow,
    required this.title,
    required this.tagline,
    required this.metrics,
    required this.description,
    required this.steps,
    required this.resultText,
  });

  @override
  Widget build(BuildContext context) {
    void back() => _safeBack(context, fallback: '/kenali/info');
    Widget heading(String t) => Semantics(
          header: true,
          child: Text(t,
              style: kenaliText.copyWith(
                  fontSize: 17, fontWeight: FontWeight.w700)),
        );
    return Scaffold(
      backgroundColor: kenaliCanvas,
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          KenaliHero(
            onBack: back,
            gradientHeight: 200,
            children: [
              KenaliTagline(eyebrow: eyebrow, title: title, subtitle: tagline),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _StatsPanel(items: metrics),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading('Tentang'),
                const SizedBox(height: 6),
                Text(description,
                    style: kenaliText.copyWith(
                        fontSize: 14, height: 1.6, color: AuthColors.body)),
                const SizedBox(height: 24),
                heading('Langkah Pengerjaan'),
                const SizedBox(height: 12),
                for (final (i, s) in steps.indexed) _Step(i + 1, s),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF1FF),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.insights_rounded,
                          color: AuthColors.blue),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            heading('Hasil Akhir'),
                            const SizedBox(height: 4),
                            Text(resultText,
                                style: kenaliText.copyWith(
                                    fontSize: 13.5,
                                    height: 1.55,
                                    color: AuthColors.ink)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: kenaliCardLine)),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: AuthPrimaryButton(
                label: 'Kembali ke Kenali Diri', onPressed: back),
          ),
        ),
      ),
    );
  }
}
