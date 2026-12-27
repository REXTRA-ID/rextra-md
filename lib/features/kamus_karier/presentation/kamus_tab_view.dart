import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/presentation/widgets/auth_kit.dart';
import '../../portfolio/presentation/portfolio_widgets.dart'
    show PortfolioLoadError;
import '../data/kamus_repository.dart';
import 'kamus_widgets.dart';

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
  int? _categoryId;
  String _query = '';

  List<ProfessionSummary> _items = const [];
  int _page = 0;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _request = 0;
  final Set<int> _liking = {};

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

  void _replace(ProfessionSummary item) => setState(() {
        _items = [
          for (final i in _items) i.id == item.id ? item : i,
        ];
      });

  /// Suka langsung tampil, lalu dikirim ke server; kalau gagal dikembalikan.
  /// Daftar tidak dimuat ulang supaya posisi gulir tetap.
  Future<void> _toggleLike(ProfessionSummary before) async {
    if (_liking.contains(before.id)) return;
    final next = !before.isFavorited;
    HapticFeedback.selectionClick();
    _liking.add(before.id);
    _replace(before.withFavorite(next));
    try {
      await _repo.setFavorite(before.id, next);
    } on Object catch (e) {
      if (!mounted) return;
      _replace(before);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
              e is KamusException ? e.message : 'Gagal menyimpan. Coba lagi.'),
        ));
    } finally {
      _liking.remove(before.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(kamusRevisionProvider, (_, __) => _reload());
    return Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: Colors.white)),
        const Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: 380,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF4F86FF), Color(0xFFA9C4FF), Colors.white],
                stops: [0, 0.55, 1],
              ),
            ),
          ),
        ),
        SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: _reload,
            child: CustomScrollView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(child: _header()),
                ..._body(),
                const SliverToBoxAdapter(child: SizedBox(height: 28)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Semantics(
              header: true,
              child: Text('Kamus Karier Digital',
                  textAlign: TextAlign.center,
                  style: kamusPoppins.copyWith(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _search,
            onChanged: _onSearch,
            textInputAction: TextInputAction.search,
            style: kamusPoppins.copyWith(fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Ketikkan nama profesi digital',
              hintStyle:
                  kamusPoppins.copyWith(fontSize: 14, color: AuthColors.body),
              prefixIcon:
                  const Icon(Icons.search_rounded, color: AuthColors.ink),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AuthColors.line),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide:
                    const BorderSide(color: AuthColors.blue, width: 1.5),
              ),
            ),
          ),
          if (_profile != null) ...[
            const SizedBox(height: 16),
            _FitBanner(code: _profile!.code),
          ],
          if (_categories.isNotEmpty) ...[
            const SizedBox(height: 24),
            _sectionTitle('Kategori'),
            const SizedBox(height: 12),
            SizedBox(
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
            ),
            ..._categoryBanner(),
          ],
          const SizedBox(height: 24),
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
        child: Text(text,
            style: kamusPoppins.copyWith(
                color: kamusNavy, fontSize: 18, fontWeight: FontWeight.w700)),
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
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList.separated(
          itemCount: _items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (_, i) => _ProfessionCard(
            item: _items[i],
            onTap: () => context.push('/kamus-karier/${_items[i].slug}'),
            onLike: () => _toggleLike(_items[i]),
          ),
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
      child: Column(
        children: [
          const Icon(Icons.search_off_rounded,
              size: 44, color: AuthColors.body),
          const SizedBox(height: 12),
          Text(filtered ? 'Profesi tidak ditemukan' : 'Belum ada profesi',
              textAlign: TextAlign.center,
              style: kamusPoppins.copyWith(
                  fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(
              filtered
                  ? 'Coba kata kunci lain atau pilih kategori Semua.'
                  : 'Daftar profesi akan muncul di sini.',
              textAlign: TextAlign.center,
              style: kamusPoppins.copyWith(color: AuthColors.body)),
        ],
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
          color: selected ? const Color(0xFFE6F0FF) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          elevation: selected ? 0 : 1.5,
          shadowColor: const Color(0x33102A5C),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              constraints: const BoxConstraints(minWidth: 96),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: selected ? AuthColors.blue : AuthColors.line,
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

/// Komponen "Card Profesi": foto, nama, label kategori, tombol Lihat
/// Profesi, dan suka. Angka rencana/suka tetap tampil (RFS Kamus Karier).
class _ProfessionCard extends StatelessWidget {
  const _ProfessionCard(
      {required this.item, required this.onTap, required this.onLike});

  final ProfessionSummary item;
  final VoidCallback onTap;
  final VoidCallback onLike;

  @override
  Widget build(BuildContext context) {
    final category = item.mainCategoryName.isNotEmpty
        ? item.mainCategoryName
        : item.subCategoryName;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE9EDF5)),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x14102A5C),
                  blurRadius: 16,
                  offset: Offset(0, 4)),
            ],
            color: Colors.white,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 92,
                  height: 92,
                  child: ProfessionImage(
                      imageUrl: item.imageUrl, category: category),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      container: true,
                      label: '${item.name}, $category, '
                          '${planCountLabel(item.planCount)}, '
                          '${likeCountLabel(item.favoriteCount)}',
                      excludeSemantics: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.name,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: kamusPoppins.copyWith(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  height: 1.3)),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              if (category.isNotEmpty)
                                Flexible(child: _CategoryTag(category)),
                              const SizedBox(width: 8),
                              PlanCount(count: item.planCount, size: 13),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: SizedBox(
                                height: 32,
                                child: FilledButton(
                                  onPressed: onTap,
                                  style: FilledButton.styleFrom(
                                    // Tema aplikasi memberi FilledButton
                                    // lebar minimum tak terbatas.
                                    minimumSize: const Size(0, 32),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    backgroundColor: AuthColors.blue,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14),
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8)),
                                    textStyle: kamusPoppins.copyWith(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600),
                                  ),
                                  child: const Text('Lihat Profesi'),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Semantics(
                          container: true,
                          button: true,
                          toggled: item.isFavorited,
                          label:
                              '${item.isFavorited ? 'Batal menyukai' : 'Sukai'}'
                              ' ${item.name}, '
                              '${likeCountLabel(item.favoriteCount)}',
                          excludeSemantics: true,
                          child: InkWell(
                            onTap: onLike,
                            borderRadius: BorderRadius.circular(20),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                  minHeight: 44, minWidth: 44),
                              child: Center(
                                widthFactor: 1,
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 6),
                                  child: LikeCount(
                                      count: item.favoriteCount,
                                      liked: item.isFavorited,
                                      size: 13),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryTag extends StatelessWidget {
  const _CategoryTag(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AuthColors.blue,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: kamusPoppins.copyWith(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w600)),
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
    final white = kamusPoppins.copyWith(color: Colors.white);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0050E6), Color(0xFF0569B8)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.fact_check_rounded,
                  color: Colors.white, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Cek Kecocokan Profesi',
                    style: white.copyWith(
                        fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            code != null
                ? 'Kode profil karier kamu $code. Buka profesi mana pun lalu '
                    'ketuk Cek Kecocokan.'
                : 'Ikuti Tes Profil Karier untuk melihat seberapa cocok '
                    'profesi dengan minatmu.',
            style: white.copyWith(fontSize: 13.5, height: 1.45),
          ),
          if (code == null) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 44,
              child: FilledButton(
                onPressed: () => context.go('/kenali'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AuthColors.blue,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: Text('Mulai Tes Profil Karier',
                    style: kamusPoppins.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AuthColors.blue)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
