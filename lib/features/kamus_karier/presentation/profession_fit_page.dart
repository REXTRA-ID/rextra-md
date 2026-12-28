import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/presentation/widgets/auth_kit.dart';
import '../../persona/presentation/persona_missions.dart';
import '../../portfolio/presentation/portfolio_widgets.dart'
    show PortfolioLoadError;
import '../data/kamus_repository.dart';
import '../domain/fit_explanation.dart';
import 'kamus_widgets.dart';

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
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AuthAppBar(title: 'Cek Kecocokan', onBack: _back),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? PortfolioLoadError(
                  title: 'Belum bisa dicek',
                  message: _error!,
                  onRetry: _load,
                )
              : explanation != null
                  ? _ResultView(fit: fit!, e: explanation)
                  : _missing(fit!),
      bottomNavigationBar:
          explanation == null ? null : _actions(fit!, explanation.level),
    );
  }

  /// Hasil belum bisa dihitung: pengguna belum tes, atau profesi belum
  /// punya kode RIASEC.
  Widget _missing(ProfessionFit fit) {
    final needTest = !fit.hasRiasecCode;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(needTest ? Icons.psychology_alt_rounded : Icons.info_outline,
                size: 48, color: AuthColors.blue),
            const SizedBox(height: 12),
            Text(
                needTest
                    ? 'Ikuti Tes Profil Karier dulu'
                    : 'Kode RIASEC profesi ini belum tersedia',
                textAlign: TextAlign.center,
                style: kamusPoppins.copyWith(
                    fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(
                needTest
                    ? 'Kecocokan dihitung dari kode RIASEC hasil Tes Profil '
                        'Karier di Kenali Diri. Setelah tes, kamu bisa melihat '
                        'seberapa cocok ${fit.name} dengan minatmu.'
                    : 'Kecocokan ${fit.name} belum bisa dihitung. Coba cek '
                        'profesi lain dulu, ya.',
                textAlign: TextAlign.center,
                style:
                    kamusPoppins.copyWith(color: AuthColors.body, height: 1.5)),
            const SizedBox(height: 20),
            if (needTest)
              AuthPrimaryButton(
                  label: 'Mulai Tes Profil Karier',
                  onPressed: () => context.go('/kenali'))
            else
              OutlinedButton(
                  onPressed: _back, child: const Text('Kembali ke Profesi')),
          ],
        ),
      ),
    );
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
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AuthPrimaryButton(label: primary, onPressed: onPrimary),
          if (secondary != null)
            TextButton(
                onPressed: () => _plan(fit.name),
                child: Text(secondary,
                    style: kamusPoppins.copyWith(
                        color: AuthColors.blue, fontWeight: FontWeight.w600))),
        ],
      ),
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      children: [
        Text(fit.name,
            style: kamusPoppins.copyWith(
                fontSize: 22, fontWeight: FontWeight.w700, height: 1.25)),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
                child: _CodeCard(
                    caption: 'Profil karier kamu', code: fit.userCode!)),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: ExcludeSemantics(
                child:
                    Icon(Icons.compare_arrows_rounded, color: AuthColors.body),
              ),
            ),
            Expanded(
                child:
                    _CodeCard(caption: 'Profesi', code: fit.professionCode!)),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: tone.bg,
            borderRadius: BorderRadius.circular(16),
          ),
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
                        style: kamusPoppins.copyWith(
                            color: tone.fg,
                            fontSize: 18,
                            fontWeight: FontWeight.w700)),
                  ),
                ),
              ]),
              const SizedBox(height: 8),
              _FitStars(level: e.level),
              const SizedBox(height: 8),
              Text(e.meaning,
                  style: kamusPoppins.copyWith(
                      color: AuthColors.ink, fontSize: 14, height: 1.5)),
            ],
          ),
        ),
        _Block(
          title: 'Kenapa hasilnya begini?',
          children: [
            for (final r in e.reasons) _Point(r),
            const SizedBox(height: 6),
            Text(e.summary,
                style: kamusPoppins.copyWith(
                    color: AuthColors.body, fontSize: 14, height: 1.6)),
          ],
        ),
        _Block(
          title: 'Artinya untukmu',
          children: [
            Text(e.implication,
                style: kamusPoppins.copyWith(
                    color: AuthColors.body, fontSize: 14, height: 1.6)),
          ],
        ),
        _Block(
          title: 'Langkah selanjutnya',
          children: [
            for (final (i, f) in e.followUps.indexed)
              _Point(f, marker: '${i + 1}.'),
          ],
        ),
        const SizedBox(height: 16),
        Text(
            'Dihitung dari kode RIASEC terbaru hasil Tes Profil Karier dan '
            'kode RIASEC profesi, berdasarkan Teori Holland.',
            style: kamusPoppins.copyWith(
                color: AuthColors.body, fontSize: 12, height: 1.5)),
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
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF5F8FF),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFDCE6FB)),
        ),
        child: Column(
          children: [
            Text(caption,
                textAlign: TextAlign.center,
                style: kamusPoppins.copyWith(
                    fontSize: 12, color: AuthColors.body)),
            const SizedBox(height: 8),
            // Kode tiga huruf di layar 320 sedikit lebih lebar dari kartu.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (i, l) in code.split('').indexed)
                    Container(
                      width: 34,
                      height: 34,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == 0 ? AuthColors.blue : Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: i == 0
                                ? AuthColors.blue
                                : const Color(0xFFC9D8FF)),
                      ),
                      child: Text(l,
                          style: kamusPoppins.copyWith(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: i == 0 ? Colors.white : AuthColors.blue)),
                    ),
                ],
              ),
            ),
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
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(title,
                style: kamusPoppins.copyWith(
                    fontSize: 16, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point(this.text, {this.marker});
  final String text;
  final String? marker;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 20,
            child: marker == null
                ? const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: CircleAvatar(
                        radius: 3, backgroundColor: AuthColors.blue),
                  )
                : Text(marker!,
                    style: kamusPoppins.copyWith(
                        fontSize: 14,
                        color: AuthColors.blue,
                        fontWeight: FontWeight.w600)),
          ),
          Expanded(
            child: Text(text,
                style: kamusPoppins.copyWith(
                    fontSize: 14, color: AuthColors.ink, height: 1.5)),
          ),
        ],
      ),
    );
  }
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
