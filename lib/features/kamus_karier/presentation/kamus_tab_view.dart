import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../portfolio/presentation/portfolio_widgets.dart'
    show PortfolioLoadError;
import '../data/kamus_repository.dart';
import 'kamus_widgets.dart';
import '../../panduan/guide_content.dart';
import '../../panduan/guide_spotlight.dart';

/// Tab Cari di Beranda: Kamus Karier Digital. Cari profesi, saring per
/// kategori, lalu buka detailnya.
class KamusTabView extends ConsumerStatefulWidget {
  const KamusTabView({super.key});

  @override
  ConsumerState<KamusTabView> createState() => _KamusTabViewState();
}

class _KamusTabViewState extends ConsumerState<KamusTabView> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;

  List<KamusCategory> _categories = const [];
  bool _categoriesDone = false;
  int? _categoryId;
  String _query = '';

  List<ProfessionSummary> _items = const [];
  int _page = 0;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _request = 0;

  /// Hasil `riasec-profile`: null selama dimuat atau saat gagal (banner
  /// disembunyikan); `(code: null)` berarti belum ikut Tes Profil Karier.
  ({String? code})? _profile;

  KamusRepository get _repo => ref.read(kamusRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_maybeLoadMore);
    _loadCategories();
    _loadProfile();
    _reload();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    try {
      final cats = await _repo.categories();
      if (mounted) setState(() => _categories = cats);
    } on Object {
      // Tanpa kategori daftar profesi tetap bisa dipakai lewat pencarian.
    } finally {
      if (mounted) setState(() => _categoriesDone = true);
    }
  }

  Future<void> _loadProfile() async {
    try {
      final code = await _repo.riasecProfile();
      if (mounted) setState(() => _profile = (code: code));
    } on Object {
      // Banner Cek Kecocokan hanya pelengkap; daftar profesi tetap jalan.
    }
  }

  /// Memuat halaman pertama untuk filter saat ini. Respons dari permintaan
  /// lama diabaikan supaya hasil ketikan sebelumnya tidak menimpa hasil baru.
  Future<void> _reload() async {
    final id = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page =
          await _repo.professions(search: _query, categoryId: _categoryId);
      if (!mounted || id != _request) return;
      setState(() {
        _items = page.items;
        _page = page.page;
        _hasMore = page.hasMore;
        _loading = false;
      });
    } on Object catch (e) {
      if (!mounted || id != _request) return;
      setState(() {
        _error = e is KamusException
            ? e.message
            : 'Daftar profesi belum bisa dimuat.';
        _loading = false;
      });
    }
  }

  void _maybeLoadMore() {
    if (_hasMore &&
        !_loadingMore &&
        !_loading &&
        _scroll.position.extentAfter < 400) {
      _loadMore();
    }
  }

  Future<void> _loadMore() async {
    final id = _request;
    setState(() => _loadingMore = true);
    try {
      final page = await _repo.professions(
          search: _query, categoryId: _categoryId, page: _page + 1);
      if (!mounted || id != _request) return;
      setState(() {
        _items = [..._items, ...page.items];
        _page = page.page;
        _hasMore = page.hasMore;
      });
    } on Object {
      // Halaman berikutnya dicoba lagi saat pengguna menggulir lagi.
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _onSearch(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (text.trim() == _query) return;
      _query = text.trim();
      _reload();
    });
  }

  void _pickCategory(int? id) {
    if (id == _categoryId) return;
    setState(() => _categoryId = id);
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(kamusRevisionProvider, (_, __) => _reload());
    return GuideHost(GuideId.kamus,
        ready: !_loading && _error == null && _categoriesDone,
        child: BrandTabPage(
          title: 'Kamus Karier Digital',
          subtitle: 'Kenali profesi incaranmu.',
          pose: RexiPose.cari,
          below: GuideTarget('kamus.cari', child: _searchField()),
          child: RefreshIndicator(
            onRefresh: _reload,
            child: CustomScrollView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(child: _header()),
                ..._body(),
                const SliverToBoxAdapter(child: SizedBox(height: 32)),
              ],
            ),
          ),
        ));
  }

  Widget _searchField() => TextField(
        controller: _search,
        onChanged: _onSearch,
        textInputAction: TextInputAction.search,
        style: kamusPoppins.copyWith(fontSize: 14),
        decoration: InputDecoration(
          hintText: 'Ketikkan nama profesi digital',
          hintStyle: Brand.text(14),
          prefixIcon: const Icon(Icons.search_rounded, color: Brand.blue),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: const BorderSide(color: Brand.turquoise, width: 2),
          ),
        ),
      );

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_profile != null) ...[
            _FitBanner(code: _profile!.code),
            const SizedBox(height: 24),
          ],
          if (_categories.isNotEmpty) ...[
            _sectionTitle('Kategori'),
            const SizedBox(height: 12),
            GuideTarget('kamus.kategori',
                child: SizedBox(
                  height: 104,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    children: [
                      _CategoryChip(
                        label: 'Semua',
                        art: null,
                        selected: _categoryId == null,
                        onTap: () => _pickCategory(null),
                      ),
                      for (final c in _categories)
                        _CategoryChip(
                          label: c.name,
                          art: kamusCategoryArt(c.code),
                          icon: kamusCategoryIcon(c.code),
                          selected: _categoryId == c.id,
                          onTap: () => _pickCategory(c.id),
                        ),
                    ],
                  ),
                )),
            ..._categoryBanner(),
            const SizedBox(height: 24),
          ],
          _sectionTitle('Profesi'),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  /// Banner "Jelajah Profesi" kategori yang dipilih (teks ada di gambar,
  /// jadi dibacakan lewat label).
  List<Widget> _categoryBanner() {
    final c = _categories.where((c) => c.id == _categoryId).firstOrNull;
    final banner = c == null ? null : kamusCategoryBanner(c.code);
    if (c == null || banner == null) return const [];
    return [
      const SizedBox(height: 16),
      Semantics(
        image: true,
        label: 'Jelajah Profesi kategori ${c.name}',
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: AspectRatio(
            aspectRatio: 786 / 300,
            child: Image.asset(banner,
                fit: BoxFit.cover, excludeFromSemantics: true),
          ),
        ),
      ),
    ];
  }

  Widget _sectionTitle(String text) => Semantics(
        header: true,
        child: Text(text, style: Brand.title(18)),
      );

  List<Widget> _body() {
    if (_loading) {
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: 48),
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
      ];
    }
    if (_error != null) {
      return [
        SliverToBoxAdapter(
          child: PortfolioLoadError(
            title: 'Profesi belum bisa ditampilkan',
            message: _error!,
            onRetry: _reload,
          ),
        ),
      ];
    }
    if (_items.isEmpty) {
      return [SliverToBoxAdapter(child: _empty())];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        sliver: SliverList.separated(
          itemCount: _items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (_, i) {
            void open() => context.push('/kamus-karier/${_items[i].slug}');
            final card = _ProfessionCard(item: _items[i], onTap: open);
            return i == 0
                ? GuideTarget('kamus.profesi', onTap: open, child: card)
                : card;
          },
        ),
      ),
      if (_loadingMore)
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: 16),
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
    ];
  }

  Widget _empty() {
    final filtered = _query.isNotEmpty || _categoryId != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 0),
      child: RexiMessage(
        pose: RexiPose.kosong,
        title: filtered ? 'Profesi tidak ditemukan' : 'Belum ada profesi',
        message: filtered
            ? 'Coba kata kunci lain atau pilih kategori Semua.'
            : 'Daftar profesi akan muncul di sini.',
      ),
    );
  }
}

/// Komponen "Card Kategori Profesi Digital": ilustrasi kategori di atas
/// nama; terpilih berlatar biru muda dengan garis biru.
class _CategoryChip extends StatelessWidget {
  const _CategoryChip(
      {required this.label,
      required this.art,
      this.icon = Icons.apps_rounded,
      required this.selected,
      required this.onTap});

  final String label;
  final String? art;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final a = art;
    return Padding(
      padding: const EdgeInsets.only(right: 10, bottom: 4),
      child: Semantics(
        button: true,
        selected: selected,
        label: 'Kategori $label',
        excludeSemantics: true,
        child: Material(
          color: selected ? Brand.tint : Colors.white,
          borderRadius: BorderRadius.circular(20),
          elevation: selected ? 0 : 1.5,
          shadowColor: const Color(0x33102A5C),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              constraints: const BoxConstraints(minWidth: 96),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: selected ? AuthColors.blue : Brand.line,
                    width: selected ? 1.5 : 1),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: a == null
                          ? DecoratedBox(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFF015DFC),
                                    Color(0xFF20D4E2)
                                  ],
                                ),
                              ),
                              child: Icon(icon, color: Colors.white, size: 24),
                            )
                          : Image.asset(a, fit: BoxFit.cover),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(label,
                      style: kamusPoppins.copyWith(
                          color: selected ? AuthColors.blue : AuthColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfessionCard extends StatelessWidget {
  const _ProfessionCard({required this.item, required this.onTap});

  final ProfessionSummary item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final category = item.mainCategoryName.isNotEmpty
        ? item.mainCategoryName
        : item.subCategoryName;
    // Seperti desain, angka ada di kanan; di layar sempit pindah ke bawah
    // kategori supaya nama profesi tetap punya ruang.
    final narrow = brandWidth(context) < 380;
    final counts = Row(mainAxisSize: MainAxisSize.min, children: [
      PlanCount(count: item.planCount),
      const SizedBox(width: 10),
      LikeCount(count: item.favoriteCount, liked: item.isFavorited),
    ]);
    return Semantics(
      button: true,
      label: '${item.name}, $category, ${planCountLabel(item.planCount)}, '
          '${likeCountLabel(item.favoriteCount)}',
      excludeSemantics: true,
      child: BrandCard(
        onTap: onTap,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                width: 84,
                height: 76,
                child: ProfessionImage(
                    imageUrl: item.imageUrl, category: category),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.name,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: kamusPoppins.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          height: 1.3)),
                  const SizedBox(height: 4),
                  Text(category,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: kamusPoppins.copyWith(
                          fontSize: 13, color: AuthColors.body)),
                  if (narrow) ...[
                    const SizedBox(height: 6),
                    counts,
                  ],
                ],
              ),
            ),
            if (!narrow) ...[const SizedBox(width: 8), counts],
          ],
        ),
      ),
    );
  }
}

/// Ajakan Cek Kecocokan di daftar Kamus (RFS Cek Kecocokan, trigger 1).
class _FitBanner extends StatelessWidget {
  const _FitBanner({required this.code});

  /// Kode RIASEC terakhir pengguna; null kalau belum ikut tes.
  final String? code;

  @override
  Widget build(BuildContext context) {
    final code = this.code;
    return BrandCard(
      flat: true,
      color: Brand.ice,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Row(
        children: [
          if (brandRoomy(context)) ...[
            const Rexi(RexiPose.ide, height: 84),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Cek Kecocokan Profesi', style: Brand.title(16)),
                const SizedBox(height: 4),
                Text(
                    code != null
                        ? 'Kode profil karier kamu $code. Buka profesi mana '
                            'pun lalu ketuk Cek Kecocokan.'
                        : 'Ikuti Tes Profil Karier untuk melihat seberapa '
                            'cocok profesi dengan minatmu.',
                    style: Brand.text(13)),
                if (code == null) ...[
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => context.go('/kenali'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Brand.blue,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 10),
                      shape: const StadiumBorder(),
                    ),
                    child: Text('Mulai Tes Profil Karier',
                        textAlign: TextAlign.center,
                        style: Brand.text(13,
                            color: Colors.white, weight: FontWeight.w600)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
