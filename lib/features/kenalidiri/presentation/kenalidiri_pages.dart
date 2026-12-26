import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';



/// ---------------------------------------------------------------------------
/// ASSETS CONSTANTS
/// ---------------------------------------------------------------------------
const _assetBgKenaliDiri = 'assets/images/bg_kenalidiri.png';
const _assetBannerRiasec = 'assets/images/riasec.png';
const _assetBannerIkigai = 'assets/images/ikigai.png';
const _assetIconLangkah = 'assets/images/icon_langkah.png';

/// Label skala (0..4)
const List<String> kScaleLabels = [
  'Tidak pernah',
  'Jarang',
  'Kadang-kadang',
  'Sering',
  'Sangat sering',
];

/// Ikon wajah (0..4) — aman kalau asset belum ada (pakai emoji fallback)
const List<String> kFaceAssets = [
  'assets/images/face1.png',
  'assets/images/face2.png',
  'assets/images/face3.png',
  'assets/images/face4.png',
  'assets/images/face5.png',
];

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
class KenaliDiriInfoPage extends StatefulWidget {
  const KenaliDiriInfoPage({super.key});

  @override
  State<KenaliDiriInfoPage> createState() => _KenaliDiriInfoPageState();
}

class _KenaliDiriInfoPageState extends State<KenaliDiriInfoPage> {
  bool expanded = true;

  // ukuran elemen pinned
  static const double _bannerH        = 166;  // tinggi banner
  static const double _statsOverlap   = 30;    // 0 = persis di bawah banner, >0 sedikit overlap
  static const double _statsHeightEst = 100;  // estimasi tinggi kartu (untuk padding konten)
  static const double _sidePad        = 16;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => _safeBack(context, fallback: '/kenali'),
          icon: const Icon(Icons.arrow_back_ios_new),
        ),
        title: Image.asset('assets/images/rextra.png', height: 22),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.white,
      ),
      body: Stack(
        children: [
          // -------------------- KONTEN SCROLLABLE --------------------
          ListView(
            padding: EdgeInsets.only(
              // MULAI di bawah kartu statistik (bukan banner)
              top: (_bannerH - _statsOverlap) + _statsHeightEst + 12,
              bottom: 120,
              left: 20,
              right: 20,
            ),
            children: [
              _title('Tentang Kenali Diri'),
              const SizedBox(height: 6),
              const Text(
                'Kenali Diri adalah fitur yang memberikan rekomendasi profesi di bidang digital '
                    'secara terpersonalisasi, berbasis self-assessment dengan implementasi teori '
                    'RIASEC oleh Holland dan pendekatan Ikigai.',
              ),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => setState(() => expanded = !expanded),
                child: Text(
                  expanded ? 'Sembunyikan' : 'Lihat Selengkapnya',
                  style: const TextStyle(color: Color(0xFF2E6BFF), fontWeight: FontWeight.w700),
                ),
              ),
              if (expanded) ...[
                const SizedBox(height: 18),
                _title('Subtest Kenali Diri'),
                const SizedBox(height: 6),
                const Text(
                  'Kenali Diri terdiri atas 2 subtest, dimulai dari tes RIASEC terdiri dari 72 soal berbentuk '
                      'pilihan ganda, serta profiling lanjutan dengan Ikigai.',
                ),
                const SizedBox(height: 18),
                _title('Tujuan Kenali Diri'),
                const SizedBox(height: 6),
                const Text(
                  'Riset internal REXTRA menetapkan tiga persona utama sesuai kondisi dan kebutuhan '
                      'persiapan karier mahasiswa.',
                ),
                const SizedBox(height: 18),
                _title('Langkah Penggunaan'),
                const SizedBox(height: 8),
                const _Bullet('Pastikan kamu sudah punya kode akses.'),
                const _Bullet('Klik tombol “Mulai Kenali Diri”.'),
                const _Bullet('Kerjakan semua subtes tanpa keluar aplikasi.'),
              ],
            ],
          ),

          // -------------------- PINNED LAYER (BANNER + STATS) --------------------
          IgnorePointer( // supaya tidak menghalangi scroll
            ignoring: true,
            child: SizedBox(
              // beri ruang cukup agar kartu tidak terpotong
              height: _bannerH + _statsHeightEst + 40,
              width: double.infinity,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // banner
                  Positioned.fill(
                    top: 0,
                    bottom: null,
                    child: SizedBox(
                      height: _bannerH,
                      child: Image.asset(_assetBgKenaliDiri, fit: BoxFit.cover),
                    ),
                  ),
                  // kartu statistik: di-set berada sedikit di bawah banner
                  Positioned(
                    top: _bannerH - _statsOverlap,
                    left: _sidePad,
                    right: _sidePad,
                    child: _StatsPanel(), // tidak diberi height fixed
                  ),
                ],
              ),
            ),
          ),
        ],
      ),

      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: ElevatedButton(
              onPressed: () => context.go('/kenali'),
              child: const Text('Mulai Kenali Diri'),
            ),
        ),
      ),
    );
  }


  Widget _title(String t) => Text(
    t,
    style: const TextStyle(
      fontWeight: FontWeight.w900,
      fontSize: 20,
      color: Color(0xFF102542),
    ),
  );
}

/// Stats panel (dipakai sebagai pinned di atas)
class _StatsPanel extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(color: Color(0x22000000), blurRadius: 10, offset: Offset(0, 3)),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: const [
          _MetricItem(value: '2', label: 'Subtest'),
          _MetricItem(value: '77', label: 'Soal'),
          _MetricItem(value: '15', label: 'Menit'),
          _MetricItem(value: '20', label: 'Point'),
        ],
      ),
    );
  }
}

class _MetricItem extends StatelessWidget {
  final String value; final String label;
  const _MetricItem({required this.value, required this.label});
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 22,
              color: Color(0xFF2E6BFF),
            )),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class _Bullet extends StatelessWidget {
  final String text;
  const _Bullet(this.text);
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Image.asset(_assetIconLangkah, width: 18, height: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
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
    return _IntroScaffold(
      title: 'Subtest 1 Kenali Diri',
      bannerAsset: _assetBannerRiasec,
      description:
      'Tes RIASEC membantu kamu mengenali tipe kepribadian karier berdasarkan minat dan kecenderungan aktivitas. '
          'Tes ini dikembangkan oleh John Holland untuk memetakan kesesuaian antara kepribadian dan lingkungan kerja. '
          'Terdiri dari 72 soal yang terbagi dalam 6 tahap penilaian sesuai kategori RIASEC.',
      resultText:
      'Setelah menyelesaikan tes, kamu akan mendapatkan hasil berupa kombinasi enam tipe kepribadian RIASEC serta '
          'rekomendasi profesi digital yang paling sesuai dengan potensimu. Hasil ini menjadi dasar untuk langkah '
          'selanjutnya dalam perencanaan kariermu.',
      onNext: () => context.go('/kenali'),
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
    return _IntroScaffold(
      title: 'Subtest 2 Ikigai',
      bannerAsset: _assetBannerIkigai,
      description:
      'Tes IKIGAI membantu kamu menemukan keseimbangan antara apa yang kamu sukai, kuasai, dibutuhkan dunia, dan '
          'bernilai secara profesional. Tes ini memetakan potensi dirimu agar bisa menentukan arah karier yang bermakna '
          'dan sesuai passion di era digital.',
      resultText:
      'Setelah menyelesaikan tes, kamu akan mendapatkan hasil berupa peta potensi diri IKIGAI yang menunjukkan '
          'hubungan antara minat, bakat, dan tujuan karier digitalmu. Hasil ini menjadi panduan awal untuk menentukan '
          'arah dan strategi pengembangan karier berikutnya.',
      onNext: () => context.go('/kenali'),
    );
  }
}

/// Kerangka intro (riasec/ikigai)
class _IntroScaffold extends StatelessWidget {
  final String title;
  final String bannerAsset;
  final String description;
  final String resultText;
  final VoidCallback onNext;

  const _IntroScaffold({
    required this.title,
    required this.bannerAsset,
    required this.description,
    required this.resultText,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(onPressed: () => _safeBack(context, fallback: '/kenali'), icon: const Icon(Icons.arrow_back_ios_new)),
        title: Image.asset('assets/images/rextra.png', height: 22),
        centerTitle: true,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        children: [
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 22)),
          const SizedBox(height: 10),
          AspectRatio(
            aspectRatio: 392 / 169,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset(bannerAsset, fit: BoxFit.cover),
            ),
          ),
          const SizedBox(height: 14),
          _title('Tentang'),
          const SizedBox(height: 8),
          Text(description, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 14),
          _title('Langkah Pengerjaan'),
          const _Bullet('Baca setiap pernyataan dengan cermat.'),
          const _Bullet('Pilih opsi yang paling menggambarkan dirimu (dilihat dari minat/bakat).'),
          const _Bullet('Jawab secara jujur dan spontan agar hasilnya akurat.'),
          const _Bullet('Selesaikan semua pertanyaan tanpa keluar dari aplikasi.'),
          const SizedBox(height: 14),
          _title('Hasil Akhir'),
          const SizedBox(height: 6),
          Text(resultText, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 100),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: ElevatedButton(onPressed: onNext, child: const Text('Lanjutkan')),
        ),
      ),
    );
  }

  Widget _title(String t) => Text(t, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20));
}
