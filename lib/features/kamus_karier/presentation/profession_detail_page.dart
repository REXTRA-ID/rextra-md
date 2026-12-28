import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/presentation/widgets/auth_kit.dart';
import '../../persona/presentation/persona_missions.dart';
import '../../portfolio/presentation/portfolio_widgets.dart'
    show PortfolioLoadError;
import '../data/kamus_repository.dart';
import 'kamus_widgets.dart';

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

  void _back() =>
      context.canPop() ? context.pop() : context.go('/home?tab=kamus');

  @override
  Widget build(BuildContext context) {
    final d = _detail;
    return Scaffold(
      backgroundColor: Colors.white,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : d == null
              ? SafeArea(child: _errorView())
              : _content(d),
      bottomNavigationBar: d == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: AuthPrimaryButton(
                label: 'Tambah ke Rencana Karier',
                onPressed: () => context.push(Uri(
                    path: '/rencana-karier/buat',
                    queryParameters: {'posisi': d.name}).toString()),
              ),
            ),
    );
  }

  Widget _errorView() {
    final notFound = _error == 'Profesi tidak ditemukan.';
    return Stack(
      children: [
        if (notFound)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.search_off_rounded,
                      size: 44, color: AuthColors.body),
                  const SizedBox(height: 12),
                  Text('Profesi tidak ditemukan.',
                      textAlign: TextAlign.center,
                      style: kamusPoppins.copyWith(
                          fontSize: 16, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Text('Profesi ini mungkin sudah dihapus dari Kamus Karier.',
                      textAlign: TextAlign.center,
                      style: kamusPoppins.copyWith(color: AuthColors.body)),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: () => context.go('/home?tab=kamus'),
                    child: const Text('Kembali ke Kamus Karier'),
                  ),
                ],
              ),
            ),
          )
        else
          PortfolioLoadError(
            title: 'Detail belum bisa ditampilkan',
            message: _error ?? '',
            onRetry: _load,
          ),
        Positioned(left: 16, top: 12, child: _BackButton(onTap: _back)),
      ],
    );
  }

  Widget _content(ProfessionDetail d) {
    final category =
        d.mainCategoryName.isNotEmpty ? d.mainCategoryName : d.subCategoryName;
    final top = MediaQuery.paddingOf(context).top;
    // Satu Stack (bukan dua sliver): viewport menggambar sliver pertama
    // paling atas, jadi lembar putih harus satu lapis dengan fotonya.
    return SingleChildScrollView(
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
          Padding(
            padding: EdgeInsets.only(top: 232 + top),
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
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
                              : Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: AuthColors.blue,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(category,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: kamusPoppins.copyWith(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600)),
                                ),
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
                    child: Text(d.name,
                        style: kamusPoppins.copyWith(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            height: 1.25)),
                  ),
                  const SizedBox(height: 16),
                  _FitEntry(
                      onTap: () =>
                          context.push('/kamus-karier/${d.slug}/kecocokan')),
                  const SizedBox(height: 16),
                  _Tabs(
                      selected: _tab,
                      onSelect: (i) => setState(() => _tab = i)),
                  ..._tabContent(d),
                ],
              ),
            ),
          ),
          Positioned(left: 16, top: top + 12, child: _BackButton(onTap: _back)),
        ],
      ),
    );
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
            _Section('Relevansi dengan RIASEC',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (d.riasecCode != null)
                      Row(children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F0FF),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(d.riasecCode!,
                              style: kamusPoppins.copyWith(
                                  color: AuthColors.blue,
                                  fontWeight: FontWeight.w700)),
                        ),
                        if (d.riasecTitle != null) ...[
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(d.riasecTitle!,
                                style: kamusPoppins.copyWith(
                                    fontSize: 14, fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ]),
                    if (riasec != null) ...[
                      const SizedBox(height: 8),
                      _Body(riasec),
                    ],
                  ],
                )),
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
                      _CareerStep(step: c, last: i == d.careerPaths.length - 1),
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
          child: Text('Data bagian ini belum tersedia.',
              style: kamusPoppins.copyWith(color: AuthColors.body)),
        )
      else
        ...sections,
      const SizedBox(height: 8),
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
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AuthColors.line)),
      ),
      child: Row(
        children: [
          for (final (i, (label, icon)) in _items.indexed)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == selected,
                child: InkWell(
                  onTap: () => onSelect(i),
                  child: Container(
                    height: 46,
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                            color: i == selected
                                ? AuthColors.blue
                                : Colors.transparent,
                            width: 2),
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon,
                              size: 18,
                              color: i == selected
                                  ? AuthColors.blue
                                  : AuthColors.body),
                          const SizedBox(width: 6),
                          Text(label,
                              style: kamusPoppins.copyWith(
                                  fontSize: 13.5,
                                  fontWeight: i == selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: i == selected
                                      ? AuthColors.blue
                                      : AuthColors.body)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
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
    final style = kamusPoppins.copyWith(
        fontSize: 14, height: 1.6, color: AuthColors.body);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AuthColors.line),
      ),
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
            Row(children: [
              const Icon(Icons.article_outlined,
                  size: 20, color: AuthColors.ink),
              const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text('Tentang Profesi',
                      style: kamusPoppins.copyWith(
                          fontSize: 15, fontWeight: FontWeight.w600)),
                ),
              ),
            ]),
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
      child: Material(
        color: const Color(0xFFEEF4FF),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                      color: AuthColors.blue, shape: BoxShape.circle),
                  child: const Icon(Icons.fact_check_rounded,
                      color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Cek Kecocokan',
                          style: kamusPoppins.copyWith(
                              fontSize: 15, fontWeight: FontWeight.w700)),
                      Text('berdasarkan profil karier',
                          style: kamusPoppins.copyWith(
                              fontSize: 13, color: AuthColors.body)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AuthColors.blue),
              ],
            ),
          ),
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
      color: AuthColors.blue,
      borderRadius: BorderRadius.circular(12),
      child: IconButton(
        tooltip: 'Kembali',
        onPressed: onTap,
        icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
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
          child,
        ],
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(text,
      style: kamusPoppins.copyWith(
          fontSize: 14, color: AuthColors.body, height: 1.6));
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
              color: const Color(0xFFF2F5FB),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE1E7F5)),
            ),
            child: Text(t,
                style: kamusPoppins.copyWith(
                    fontSize: 13, fontWeight: FontWeight.w500)),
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
  const _CareerStep({required this.step, required this.last});
  final CareerPathStep step;
  final bool last;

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
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(children: [
            Container(
              width: 12,
              height: 12,
              margin: const EdgeInsets.only(top: 4),
              decoration: const BoxDecoration(
                  color: AuthColors.blue, shape: BoxShape.circle),
            ),
            if (!last)
              const Expanded(
                child: VerticalDivider(
                    width: 12, thickness: 2, color: Color(0xFFC9D8FF)),
              ),
          ]),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(step.title,
                      style: kamusPoppins.copyWith(
                          fontSize: 14, fontWeight: FontWeight.w600)),
                  if (meta.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(meta,
                        style: kamusPoppins.copyWith(
                            fontSize: 13, color: AuthColors.body)),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
