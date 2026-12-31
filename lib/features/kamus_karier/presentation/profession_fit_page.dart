import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../kenalidiri/presentation/kenali_widgets.dart'
    show KdBullets, KdCard, KdLoading, KdSectionTitle, KdStep, RiasecTile;
import '../../persona/presentation/persona_missions.dart';
import '../../portfolio/presentation/portfolio_widgets.dart'
    show PortfolioLoadError;
import '../data/kamus_repository.dart';
import '../domain/fit_explanation.dart';
import '../../panduan/guide_content.dart';
import '../../panduan/guide_spotlight.dart';

/// Warna tiap kategori: teks gelap di atas latar muda (kontras ≥ 4.5:1).
({Color fg, Color bg, IconData icon}) fitTone(FitLevel level) =>
    switch (level) {
      FitLevel.high => (
          fg: const Color(0xFF0E7A4F),
          bg: const Color(0xFFE6F6EE),
          icon: Icons.verified_rounded
        ),
      FitLevel.medium => (
          fg: const Color(0xFF8A5100),
          bg: const Color(0xFFFFF4DE),
          icon: Icons.tune_rounded
        ),
      FitLevel.low => (
          fg: const Color(0xFFB42318),
          bg: const Color(0xFFFEECEB),
          icon: Icons.explore_rounded
        ),
    };

/// Cek Kecocokan Profesi (RFS Kamus Karier §2.2): kode RIASEC terbaru
/// pengguna dibandingkan dengan kode RIASEC profesi.
class ProfessionFitPage extends ConsumerStatefulWidget {
  const ProfessionFitPage({super.key, required this.slug});

  final String slug;

  @override
  ConsumerState<ProfessionFitPage> createState() => _ProfessionFitPageState();
}

class _ProfessionFitPageState extends ConsumerState<ProfessionFitPage> {
  ProfessionFit? _fit;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final f = await ref.read(kamusRepositoryProvider).fit(widget.slug);
      if (!mounted) return;
      setState(() {
        _fit = f;
        _loading = false;
      });
      if (f.result != null) {
        ref.read(personaMissionsProvider).complete(missionFitCheck);
      }
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is KamusException
            ? e.message
            : 'Kecocokan profesi belum bisa dicek.';
        _loading = false;
      });
    }
  }

  void _back() => context.canPop()
      ? context.pop()
      : context.go('/kamus-karier/${widget.slug}');

  void _plan(String name) => context.push(
      Uri(path: '/rencana-karier/buat', queryParameters: {'posisi': name})
          .toString());

  @override
  Widget build(BuildContext context) {
    final fit = _fit;
    final explanation = fit == null ? null : explainFit(fit);
    return GuideHost(GuideId.kecocokan,
        ready: fit != null && !_loading,
        child: BrandHeroPage(
          title: 'Cek Kecocokan',
          heading: fit?.name ?? 'Seberapa cocok profesi ini untukmu?',
          message: explanation == null ? null : 'Berdasarkan profil kariermu',
          pose: switch (explanation?.level) {
            FitLevel.high => RexiPose.bintang,
            FitLevel.medium => RexiPose.ide,
            _ => RexiPose.cari,
          },
          onBack: _back,
          bottom: explanation == null
              ? null
              : GuideTarget('kecocokan.lanjut',
                  child: _actions(fit!, explanation.level)),
          child: _loading
              ? const KdLoading()
              : _error != null
                  ? PortfolioLoadError(
                      title: 'Belum bisa dicek',
                      message: _error!,
                      onRetry: _load,
                    )
                  : explanation != null
                      ? _ResultView(fit: fit!, e: explanation)
                      : _missing(fit!),
        ));
  }

  /// Hasil belum bisa dihitung: pengguna belum tes, atau profesi belum
  /// punya kode RIASEC.
  Widget _missing(ProfessionFit fit) {
    final needTest = !fit.hasRiasecCode;
    final message = RexiMessage(
      pose: needTest ? RexiPose.menulis : RexiPose.bingung,
      title: needTest
          ? 'Ikuti Tes Profil Karier dulu'
          : 'Kode RIASEC profesi ini belum tersedia',
      message: needTest
          ? 'Kecocokan dihitung dari kode RIASEC hasil Tes Profil '
              'Karier di Kenali Diri. Setelah tes, kamu bisa melihat '
              'seberapa cocok ${fit.name} dengan minatmu.'
          : 'Kecocokan ${fit.name} belum bisa dihitung. Coba cek '
              'profesi lain dulu, ya.',
      action: needTest
          ? AuthPrimaryButton(
              label: 'Mulai Tes Profil Karier',
              onPressed: () => context.go('/kenali'))
          : AuthSecondaryButton(label: 'Kembali ke Profesi', onPressed: _back),
    );
    return needTest ? GuideTarget('kecocokan.tes', child: message) : message;
  }

  /// Satu tombol utama per kategori (RFS §2.2 D), opsi lain sebagai tautan.
  Widget _actions(ProfessionFit fit, FitLevel level) {
    final (String primary, VoidCallback onPrimary, String? secondary) =
        switch (level) {
      FitLevel.high => ('Buat Rencana', () => _plan(fit.name), null),
      FitLevel.medium => (
          'Lihat Rekomendasi',
          () => context.push('/kenali/history'),
          'Tetap Buat Rencana'
        ),
      FitLevel.low => (
          'Cari Alternatif',
          () => context.go('/home?tab=kamus'),
          'Tetap Lanjut'
        ),
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AuthPrimaryButton(label: primary, onPressed: onPrimary),
        if (secondary != null)
          TextButton(
              onPressed: () => _plan(fit.name),
              child: Text(secondary,
                  style: Brand.text(14,
                      color: Brand.blue, weight: FontWeight.w600))),
      ],
    );
  }
}

class _ResultView extends StatelessWidget {
  const _ResultView({required this.fit, required this.e});
  final ProfessionFit fit;
  final FitExplanation e;

  @override
  Widget build(BuildContext context) {
    final tone = fitTone(e.level);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GuideTarget('kecocokan.kode',
            child: Row(
              children: [
                Expanded(
                    child: _CodeCard(
                        caption: 'Profil karier kamu', code: fit.userCode!)),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: ExcludeSemantics(
                    child:
                        Icon(Icons.compare_arrows_rounded, color: Brand.blue),
                  ),
                ),
                Expanded(
                    child: _CodeCard(
                        caption: 'Profesi', code: fit.professionCode!)),
              ],
            )),
        const SizedBox(height: 16),
        GuideTarget('kecocokan.hasil',
            child: BrandCard(
              flat: true,
              color: tone.bg,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(tone.icon, color: tone.fg, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(e.label,
                            style: Brand.title(19, color: tone.fg)),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  _FitStars(level: e.level),
                  const SizedBox(height: 8),
                  Text(e.meaning, style: Brand.text(14, color: Brand.ink)),
                ],
              ),
            )),
        _Block(
          title: 'Kenapa hasilnya begini?',
          children: [
            KdBullets(e.reasons),
            Text(e.summary, style: Brand.text(14)),
          ],
        ),
        _Block(
          title: 'Artinya untukmu',
          children: [
            Text(e.implication, style: Brand.text(14)),
          ],
        ),
        _Block(
          title: 'Langkah selanjutnya',
          children: [
            for (final (i, f) in e.followUps.indexed) KdStep(i + 1, f),
          ],
        ),
        const SizedBox(height: 16),
        Text(
            'Dihitung dari kode RIASEC terbaru hasil Tes Profil Karier dan '
            'kode RIASEC profesi, berdasarkan Teori Holland.',
            style: Brand.text(12)),
      ],
    );
  }
}

/// Kode RIASEC dengan huruf dominan (pertama) ditonjolkan.
class _CodeCard extends StatelessWidget {
  const _CodeCard({required this.caption, required this.code});
  final String caption;
  final String code;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '$caption: kode $code, huruf dominan ${code[0]}',
      excludeSemantics: true,
      child: BrandCard(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
        child: Column(
          children: [
            Text(caption, textAlign: TextAlign.center, style: Brand.text(12)),
            const SizedBox(height: 8),
            // Kode tiga huruf di layar 320 sedikit lebih lebar dari kartu.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (i, l) in code.split('').indexed)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: RiasecTile(l, size: i == 0 ? 46 : 34),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(code, style: Brand.title(17, color: Brand.blue)),
          ],
        ),
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: KdCard(children: [
          KdSectionTitle(title),
          const SizedBox(height: 12),
          ...children,
        ]),
      );
}

/// Komponen "Tingkat Kecocokan": 3 bintang Tinggi, 2 Sedang, 1 Rendah.
class _FitStars extends StatelessWidget {
  const _FitStars({required this.level});
  final FitLevel level;

  @override
  Widget build(BuildContext context) {
    final filled = switch (level) {
      FitLevel.high => 3,
      FitLevel.medium => 2,
      FitLevel.low => 1,
    };
    return Semantics(
      container: true,
      label: 'Tingkat kecocokan $filled dari 3 bintang',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Icon(i < filled ? Icons.star_rounded : Icons.star_border_rounded,
                  size: 22,
                  color:
                      i < filled ? AuthColors.blue : const Color(0xFF9DBBFF)),
          ],
        ),
      ),
    );
  }
}
