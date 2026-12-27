import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/presentation/widgets/auth_kit.dart';
import 'kenali_flow.dart';
import 'kenali_hero.dart';

/// ---------------------------------------------------------------------------
/// ASSETS CONSTANTS
/// ---------------------------------------------------------------------------
const _assetBannerRiasec = 'assets/images/riasec.png';
const _assetBannerIkigai = 'assets/images/ikigai.png';
const _assetIconLangkah = 'assets/images/icon_langkah.png';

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
                child: _StatsPanel(),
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

/// Ringkasan angka Kenali Diri, menumpang di tepi bawah kepala gradasi.
class _StatsPanel extends StatelessWidget {
  const _StatsPanel();

  @override
  Widget build(BuildContext context) {
    Widget divider() => Container(width: 1, height: 32, color: kenaliCardLine);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kenaliCardLine),
        boxShadow: kenaliShadow,
      ),
      child: Row(
        children: [
          const Expanded(child: _MetricItem(value: '2', label: 'Subtest')),
          divider(),
          const Expanded(child: _MetricItem(value: '76', label: 'Soal')),
          divider(),
          const Expanded(child: _MetricItem(value: 'Gratis', label: 'RIASEC')),
          divider(),
          const Expanded(child: _MetricItem(value: '3', label: 'Token Ikigai')),
        ],
      ),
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

/// Langkah bernomor di halaman info.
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
      onNext: () => _safeBack(context, fallback: '/kenali/info'),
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
      onNext: () => _safeBack(context, fallback: '/kenali/info'),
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
        leading: IconButton(
            onPressed: () => _safeBack(context, fallback: '/kenali'),
            icon: const Icon(Icons.arrow_back_ios_new)),
        title: Image.asset('assets/images/rextra.png', height: 22),
        centerTitle: true,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        children: [
          Text(title,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontWeight: FontWeight.w900, fontSize: 22)),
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
          const _Bullet(
              'Pilih opsi yang paling menggambarkan dirimu (dilihat dari minat/bakat).'),
          const _Bullet('Jawab secara jujur dan spontan agar hasilnya akurat.'),
          const _Bullet(
              'Selesaikan semua pertanyaan tanpa keluar dari aplikasi.'),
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
          child:
              ElevatedButton(onPressed: onNext, child: const Text('Kembali')),
        ),
      ),
    );
  }

  Widget _title(String t) => Text(t,
      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20));
}
