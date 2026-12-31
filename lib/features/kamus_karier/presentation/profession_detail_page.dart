import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_ribbon.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../kenalidiri/presentation/kenali_widgets.dart'
    show KdCodeRow, KdPill, KdSectionTitle;
import '../../persona/presentation/persona_missions.dart';
import '../../portfolio/presentation/portfolio_widgets.dart'
    show PortfolioLoadError;
import '../data/kamus_repository.dart';
import 'kamus_widgets.dart';
import '../../panduan/guide_content.dart';
import '../../panduan/guide_spotlight.dart';

/// Detail satu profesi di Kamus Karier. Bagian yang datanya belum ada di
/// server tidak ditampilkan, supaya tidak ada teks contoh.
class ProfessionDetailPage extends ConsumerStatefulWidget {
  const ProfessionDetailPage({super.key, required this.slug});

  final String slug;

  @override
  ConsumerState<ProfessionDetailPage> createState() =>
      _ProfessionDetailPageState();
}

class _ProfessionDetailPageState extends ConsumerState<ProfessionDetailPage> {
  ProfessionDetail? _detail;
  String? _error;
  bool _loading = true;
  bool _savingLike = false;
  int _tab = 0;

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
      final d = await ref.read(kamusRepositoryProvider).detail(widget.slug);
      if (!mounted) return;
      setState(() {
        _detail = d;
        _loading = false;
      });
      // Misi Jelajah Profesi: selesai begitu satu profesi dijelajahi.
      ref.read(personaMissionsProvider).complete(missionCareerDictionary);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is KamusException
            ? e.message
            : 'Detail profesi belum bisa dimuat.';
        _loading = false;
      });
    }
  }

  /// Suka langsung tampil, lalu dikirim ke server; kalau gagal dikembalikan.
  Future<void> _toggleLike() async {
    final before = _detail;
    if (before == null || _savingLike) return;
    final next = !before.isFavorited;
    HapticFeedback.selectionClick();
    setState(() {
      _detail = before.withFavorite(next);
      _savingLike = true;
    });
    try {
      await ref.read(kamusRepositoryProvider).setFavorite(before.id, next);
      ref.read(kamusRevisionProvider.notifier).state++;
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _detail = before);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
              e is KamusException ? e.message : 'Gagal menyimpan. Coba lagi.'),
        ));
    } finally {
      if (mounted) setState(() => _savingLike = false);
    }
  }

  void _openFit(ProfessionDetail d) =>
      context.push('/kamus-karier/${d.slug}/kecocokan');

  void _back() =>
      context.canPop() ? context.pop() : context.go('/home?tab=kamus');

  @override
  Widget build(BuildContext context) {
    final d = _detail;
    return GuideHost(GuideId.profesi,
        ready: d != null && !_loading,
        child: Scaffold(
          appBar: d == null || _loading
              ? BrandAppBar(title: 'Detail Profesi', onBack: _back)
              : null,
          body: _loading
              ? const Center(child: CircularProgressIndicator())
              : d == null
                  ? _errorView()
                  : _content(d),
          bottomNavigationBar: d == null
              ? null
              : SafeArea(
                  minimum: const EdgeInsets.fromLTRB(24, 10, 24, 16),
                  child: GuideTarget('profesi.rencana',
                      child: AuthPrimaryButton(
                        label: 'Tambah ke Rencana Karier',
                        onPressed: () => context.push(Uri(
                            path: '/rencana-karier/buat',
                            queryParameters: {'posisi': d.name}).toString()),
                      )),
                ),
        ));
  }

  Widget _errorView() {
    final notFound = _error == 'Profesi tidak ditemukan.';
    return notFound
        ? Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: RexiMessage(
                pose: RexiPose.kosong,
                title: 'Profesi tidak ditemukan.',
                message: 'Profesi ini mungkin sudah dihapus dari Kamus Karier.',
                action: AuthSecondaryButton(
                  label: 'Kembali ke Kamus Karier',
                  onPressed: () => context.go('/home?tab=kamus'),
                ),
              ),
            ),
          )
        : PortfolioLoadError(
            title: 'Detail belum bisa ditampilkan',
            message: _error ?? '',
            onRetry: _load,
          );
  }

  Widget _content(ProfessionDetail d) {
    final category =
        d.mainCategoryName.isNotEmpty ? d.mainCategoryName : d.subCategoryName;
    final top = MediaQuery.paddingOf(context).top;
    // Satu Stack (bukan dua sliver): viewport menggambar sliver pertama
    // paling atas, jadi lembar putih harus satu lapis dengan fotonya.
    return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: SingleChildScrollView(
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 260 + top,
                child: ProfessionImage(
                    imageUrl: d.imageUrl,
                    category: category,
                    iconSize: 72,
                    hero: true),
              ),
              // Jam dan baterai tetap terbaca di atas foto yang terang.
              if (d.imageUrl != null)
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: top + 72,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xCC0046E6), Color(0x000046E6)],
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: EdgeInsets.only(top: 232 + top),
                child: Container(
                  decoration: const BoxDecoration(
                    color: Brand.canvas,
                    borderRadius: BorderRadius.vertical(
                        top: Radius.circular(Brand.sheetRadius)),
                  ),
                  constraints: BoxConstraints(
                      minHeight: MediaQuery.sizeOf(context).height - 300 - top),
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: category.isEmpty
                                  ? const SizedBox.shrink()
                                  : KdPill(category),
                            ),
                          ),
                          PlanCount(count: d.planCount, size: 15),
                          const SizedBox(width: 6),
                          _LikeButton(
                            detail: d,
                            busy: _savingLike,
                            onTap: _toggleLike,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Semantics(
                        header: true,
                        child: Text(d.name, style: Brand.title(24)),
                      ),
                      const SizedBox(height: 16),
                      GuideTarget('profesi.kecocokan',
                          onTap: () => _openFit(d),
                          child: _FitEntry(onTap: () => _openFit(d))),
                      const SizedBox(height: 16),
                      _Tabs(
                          selected: _tab,
                          onSelect: (i) => setState(() => _tab = i)),
                      GuideTarget('profesi.isi',
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: _tabContent(d))),
                    ],
                  ),
                ),
              ),
              Positioned(
                  left: 16, top: top + 8, child: _BackButton(onTap: _back)),
            ],
          ),
        ));
  }

  /// Isi tab: Profil (tentang, tugas, RIASEC), Kualifikasi (keahlian,
  /// program studi), Prospek (jalur karier, pasar kerja).
  List<Widget> _tabContent(ProfessionDetail d) {
    final about = d.about;
    final riasec = d.riasecDescription;
    final sections = switch (_tab) {
      0 => [
          if (about != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: _AboutCard(text: about),
            ),
          if (d.activities.isNotEmpty)
            _Section('Tugas & Tanggung Jawab', child: _Bullets(d.activities)),
          if (d.riasecCode != null || riasec != null)
            GuideTarget('profesi.riasec',
                child: _Section('Relevansi dengan RIASEC',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (d.riasecCode != null)
                          KdCodeRow(
                              code: d.riasecCode!, title: d.riasecTitle ?? ''),
                        if (riasec != null) ...[
                          const SizedBox(height: 8),
                          _Body(riasec),
                        ],
                      ],
                    ))),
        ],
      1 => [
          if (d.mainSkills.isNotEmpty)
            _Section('Keahlian Utama yang Dibutuhkan',
                child: _Chips(d.mainSkills)),
          if (d.supportSkills.isNotEmpty || d.tools.isNotEmpty)
            _Section('Keahlian Pendukung yang Dibutuhkan',
                child: _Chips([...d.supportSkills, ...d.tools])),
          if (d.studyPrograms.isNotEmpty)
            _Section('Program Studi yang Relevan',
                child: _Chips(d.studyPrograms)),
        ],
      _ => [
          if (d.careerPaths.isNotEmpty)
            _Section('Karier & Jalur Karier',
                child: Column(
                  children: [
                    for (final (i, c) in d.careerPaths.indexed)
                      RibbonStop(
                        number: i + 1,
                        done: false,
                        first: i == 0,
                        last: i == d.careerPaths.length - 1,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 24),
                          child: _CareerStep(step: c),
                        ),
                      ),
                  ],
                )),
          if (d.marketInsights.isNotEmpty)
            _Section('Wawasan Pasar Kerja', child: _Bullets(d.marketInsights)),
        ],
    };
    return [
      if (sections.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 24),
          child: Text('Data bagian ini belum tersedia.', style: Brand.text(14)),
        )
      else
        ...sections,
      const SizedBox(height: 24),
    ];
  }
}

/// Komponen "Tab Menu": Profil, Kualifikasi, Prospek.
class _Tabs extends StatelessWidget {
  const _Tabs({required this.selected, required this.onSelect});
  final int selected;
  final ValueChanged<int> onSelect;

  static const _items = [
    ('Profil', Icons.person_outline_rounded),
    ('Kualifikasi', Icons.fact_check_outlined),
    ('Prospek', Icons.trending_up_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(Brand.buttonRadius),
        boxShadow: Brand.shadow,
      ),
      child: Row(
        children: [
          for (final (i, (label, icon)) in _items.indexed)
            Expanded(
                child: GuideTarget('profesi.tab_${label.toLowerCase()}',
                    onTap: () => onSelect(i),
                    child: _segment(context, i, label, icon))),
        ],
      ),
    );
  }

  Widget _segment(BuildContext context, int i, String label, IconData icon) {
    final on = i == selected;
    final radius = BorderRadius.circular(14);
    return Semantics(
      button: true,
      selected: on,
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: on ? Brand.blue : Brand.blue.withValues(alpha: 0),
          borderRadius: radius,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: () => onSelect(i),
            child: SizedBox(
              height: 44,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Teks besar: ikon mengalah supaya label tetap terbaca.
                      if (brandRoomy(context)) ...[
                        Icon(icon,
                            size: 18, color: on ? Colors.white : Brand.body),
                        const SizedBox(width: 6),
                      ],
                      Text(label,
                          style: Brand.text(13.5,
                              color: on ? Colors.white : Brand.body,
                              weight: on ? FontWeight.w600 : FontWeight.w500)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Komponen "Card" Tentang Profesi: ringkas 4 baris, bisa dibuka.
class _AboutCard extends StatefulWidget {
  const _AboutCard({required this.text});
  final String text;

  @override
  State<_AboutCard> createState() => _AboutCardState();
}

class _AboutCardState extends State<_AboutCard> {
  static const _lines = 4;
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final style = Brand.text(14);
    return BrandCard(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
      child: LayoutBuilder(builder: (context, box) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          maxLines: _lines,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: box.maxWidth);
        final long = painter.didExceedMaxLines;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const KdSectionTitle('Tentang Profesi'),
            const SizedBox(height: 8),
            Text(widget.text,
                style: style,
                maxLines: _open ? null : _lines,
                overflow: _open ? null : TextOverflow.ellipsis),
            if (long)
              TextButton(
                onPressed: () => setState(() => _open = !_open),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 40),
                  foregroundColor: AuthColors.blue,
                  textStyle: kamusPoppins.copyWith(
                      fontSize: 13, fontWeight: FontWeight.w500),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                    child: Text(
                        _open ? 'Lihat Lebih Sedikit' : 'Lihat Selengkapnya'),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                      _open
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 18),
                ]),
              )
            else
              const SizedBox(height: 8),
          ],
        );
      }),
    );
  }
}

/// Pintu masuk Cek Kecocokan di bagian atas detail profesi (RFS §2.2,
/// trigger 2).
class _FitEntry extends StatelessWidget {
  const _FitEntry({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Cek Kecocokan, berdasarkan profil karier',
      excludeSemantics: true,
      child: BrandCard(
        onTap: onTap,
        gradient: Brand.pill,
        child: Row(
          children: [
            const Icon(Icons.fact_check_rounded, color: Colors.white, size: 26),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Cek Kecocokan',
                      style: Brand.text(15,
                          color: Colors.white, weight: FontWeight.w600)),
                  Text('berdasarkan profil karier',
                      style: Brand.text(13, color: Colors.white)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.white),
          ],
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: 'Kembali',
        onPressed: onTap,
        icon: const Icon(Icons.arrow_back_ios_new_rounded,
            size: 20, color: Brand.blue),
      ),
    );
  }
}

class _LikeButton extends StatelessWidget {
  const _LikeButton(
      {required this.detail, required this.busy, required this.onTap});
  final ProfessionDetail detail;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final liked = detail.isFavorited;
    return Semantics(
      button: true,
      toggled: liked,
      label: '${liked ? 'Batal menyukai profesi ini' : 'Sukai profesi ini'}, '
          '${likeCountLabel(detail.favoriteCount)}',
      excludeSemantics: true,
      child: InkWell(
        onTap: busy ? null : onTap,
        borderRadius: BorderRadius.circular(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Center(
              widthFactor: 1,
              child: AnimatedScale(
                scale: liked ? 1.06 : 1,
                duration: const Duration(milliseconds: 160),
                child: LikeCount(
                    count: detail.favoriteCount, liked: liked, size: 15),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, {required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: BrandCard(
        padding: const EdgeInsets.all(18),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              KdSectionTitle(title),
              const SizedBox(height: 12),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: Brand.text(14));
}

class _Bullets extends StatelessWidget {
  const _Bullets(this.items);
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final t in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 9, right: 10),
                  child:
                      CircleAvatar(radius: 3, backgroundColor: AuthColors.blue),
                ),
                Expanded(child: _Body(t)),
              ],
            ),
          ),
      ],
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips(this.items);
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final t in items)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Brand.tint,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(t,
                style:
                    Brand.text(13, color: Brand.ink, weight: FontWeight.w500)),
          ),
      ],
    );
  }
}

/// Rupiah ringkas: 6000000 → "Rp6 jt", 6500000 → "Rp6,5 jt".
String formatSalary(int v) {
  if (v >= 1000000) {
    final jt = v / 1000000;
    final s = jt == jt.roundToDouble()
        ? jt.toStringAsFixed(0)
        : jt.toStringAsFixed(1).replaceAll('.', ',');
    return 'Rp$s jt';
  }
  final s = v
      .toString()
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  return 'Rp$s';
}

class _CareerStep extends StatelessWidget {
  const _CareerStep({required this.step});
  final CareerPathStep step;

  @override
  Widget build(BuildContext context) {
    final min = step.salaryMin, max = step.salaryMax;
    final salary = switch ((min, max)) {
      (final a?, final b?) => '${formatSalary(a)} – ${formatSalary(b)}',
      (final a?, null) => 'Mulai ${formatSalary(a)}',
      (null, final b?) => 'Hingga ${formatSalary(b)}',
      _ => null,
    };
    final meta = [
      if (step.experienceRange.isNotEmpty) step.experienceRange,
      if (salary != null) '$salary/bulan',
    ].join(' · ');
    return SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(step.title,
              style:
                  Brand.text(14.5, color: Brand.ink, weight: FontWeight.w600)),
          if (meta.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(meta, style: Brand.text(13)),
          ],
        ],
      ),
    );
  }
}
