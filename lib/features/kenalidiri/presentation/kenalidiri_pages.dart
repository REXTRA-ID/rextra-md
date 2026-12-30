import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_ribbon.dart';
import '../../../core/brand/brand_widgets.dart';
import 'kenali_flow.dart';
import 'kenali_widgets.dart';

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
    final body = Brand.text(14);
    return BrandHeroPage(
      title: 'Tes Profil Karier',
      heading: 'Kenali potensi diri, temukan karier digital impian',
      pose: RexiPose.peta,
      onBack: () => _safeBack(context, fallback: '/kenali'),
      bottom: KdButton(
        label: 'Mulai Kenali Diri',
        busy: _busy,
        onPressed: _start,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _StatsPanel(items: [
            ('2', 'Subtest'),
            ('76', 'Soal'),
            ('Gratis', 'RIASEC'),
            ('3', 'Token Ikigai'),
          ]),
          const SizedBox(height: 26),
          const KdSectionTitle('Tentang Kenali Diri'),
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
              minimumSize: const Size(0, 44),
              foregroundColor: Brand.blue,
              textStyle: Brand.text(14, weight: FontWeight.w600),
            ),
            child: Text(expanded ? 'Sembunyikan' : 'Lihat Selengkapnya'),
          ),
          if (expanded) ...[
            const SizedBox(height: 10),
            const KdSectionTitle('Subtest Kenali Diri'),
            const SizedBox(height: 4),
            RibbonStop(
              number: 1,
              done: false,
              first: true,
              child: _SubtestTile(
                title: 'Tes RIASEC',
                detail: '72 soal pilihan ganda · Gratis',
                onTap: () => context.push('/kenali/riasec-intro'),
              ),
            ),
            RibbonStop(
              number: 2,
              done: false,
              last: true,
              child: _SubtestTile(
                title: 'Ikigai',
                detail: 'Profiling lanjutan · 3 token',
                onTap: () => context.push('/kenali/ikigai-intro'),
              ),
            ),
            const SizedBox(height: 14),
            const KdSectionTitle('Tujuan Kenali Diri'),
            const SizedBox(height: 6),
            Text(
              'Riset internal REXTRA menetapkan tiga persona utama '
              'sesuai kondisi dan kebutuhan persiapan karier mahasiswa.',
              style: body,
            ),
            const SizedBox(height: 26),
            const KdSectionTitle('Langkah Penggunaan'),
            const SizedBox(height: 14),
            const KdStep(
                1, 'RIASEC gratis. Untuk membuka Ikigai, kamu butuh 3 token.'),
            const KdStep(2, 'Ketuk tombol “Mulai Kenali Diri”.'),
            const KdStep(3, 'Kerjakan semua subtes tanpa keluar aplikasi.'),
          ],
        ],
      ),
    );
  }
}

/// Ringkasan angka di atas isi halaman.
class _StatsPanel extends StatelessWidget {
  const _StatsPanel({required this.items});

  /// (nilai, label) per kolom.
  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    if (!brandRoomy(context)) {
      // Layar sempit atau teks besar: dua kolom supaya label tidak patah.
      return BrandCard(
        padding: const EdgeInsets.fromLTRB(8, 18, 8, 6),
        child: LayoutBuilder(
          builder: (_, box) => Wrap(
            runSpacing: 12,
            children: [
              for (final (value, label) in items)
                SizedBox(
                    width: box.maxWidth / 2,
                    child: _MetricItem(value: value, label: label)),
            ],
          ),
        ),
      );
    }
    final cells = <Widget>[];
    for (final (i, (value, label)) in items.indexed) {
      if (i > 0) {
        cells.add(Container(width: 1, height: 32, color: Brand.line));
      }
      cells.add(Expanded(child: _MetricItem(value: value, label: label)));
    }
    return BrandCard(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 18),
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
            child: Text(value, style: Brand.title(20, color: Brand.blue)),
          ),
          const SizedBox(height: 2),
          Text(label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Brand.text(11.5)),
        ],
      ),
    );
  }
}

class _SubtestTile extends StatelessWidget {
  const _SubtestTile({
    required this.title,
    required this.detail,
    required this.onTap,
  });
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: BrandCard(
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: Brand.text(15,
                          color: Brand.ink, weight: FontWeight.w600)),
                  Text(detail, style: Brand.text(12.5)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Brand.blue),
          ],
        ),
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
      pose: RexiPose.cari,
      riasec: true,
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
      pose: RexiPose.ide,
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

/// Kerangka intro subtest (RIASEC/Ikigai): kepala biru, kartu ringkasan,
/// tentang, langkah bernomor, dan hasil akhir.
class _IntroScaffold extends StatelessWidget {
  final String eyebrow;
  final RexiPose pose;

  /// Tampilkan enam ubin huruf RIASEC.
  final bool riasec;
  final String title;
  final String tagline;
  final List<(String, String)> metrics;
  final String description;
  final List<String> steps;
  final String resultText;

  const _IntroScaffold({
    required this.eyebrow,
    required this.pose,
    this.riasec = false,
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
    return BrandHeroPage(
      title: eyebrow,
      heading: title,
      message: tagline,
      pose: pose,
      onBack: back,
      bottom: KdButton(label: 'Kembali ke Kenali Diri', onPressed: back),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _StatsPanel(items: metrics),
          if (riasec) ...[const SizedBox(height: 22), const RiasecTileRow()],
          const SizedBox(height: 26),
          const KdSectionTitle('Tentang'),
          const SizedBox(height: 6),
          Text(description, style: Brand.text(14)),
          const SizedBox(height: 26),
          const KdSectionTitle('Langkah Pengerjaan'),
          const SizedBox(height: 14),
          for (final (i, s) in steps.indexed) KdStep(i + 1, s),
          const SizedBox(height: 10),
          KdNote(
              icon: Icons.insights_rounded,
              title: 'Hasil Akhir',
              text: resultText),
        ],
      ),
    );
  }
}
