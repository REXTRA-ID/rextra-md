import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../../core/widgets/option_chip.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../portfolio/presentation/portfolio_widgets.dart';
import '../data/catalog_models.dart';
import '../data/exploration_repository.dart';

/// Eksplorasi > Jelajah Kegiatan: katalog kegiatan dari tim REXTRA, dicari
/// dan disaring dengan label RFS yang berlaku untuk tiap jenis kegiatan.
class JelajahPage extends ConsumerStatefulWidget {
  const JelajahPage({super.key, this.focusSearch = false});

  /// Dari kolom cari Beranda: kolom cari langsung aktif begitu katalog
  /// termuat, kecuali katalognya kosong (keyboard hanya menutupi arahannya).
  final bool focusSearch;

  @override
  ConsumerState<JelajahPage> createState() => _JelajahPageState();
}

class _JelajahPageState extends ConsumerState<JelajahPage> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  late bool _focusPending = widget.focusSearch;
  CatalogFilters _filters = const CatalogFilters();
  CatalogQuery _q = const CatalogQuery();
  List<CatalogItem> _items = const [];
  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;

  /// Naik di setiap muat ulang; jawaban dari permintaan lama dibuang.
  int _request = 0;

  ExplorationRepository get _repo => ref.read(explorationRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _loadFilters() {
    _repo.catalogFilters().then((f) {
      if (mounted) setState(() => _filters = f);
    }, onError: (_) {
      // Tanpa filter, katalog tetap bisa dicari; dicoba lagi saat memuat.
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_filters.types.isEmpty) _loadFilters();
    final request = ++_request;
    setState(() {
      _loading = true;
      _loadingMore = false;
      _error = null;
    });
    try {
      final p = await _repo.catalog(_q);
      if (!mounted || request != _request) return;
      setState(() {
        _items = p.items;
        _page = 1;
        _hasMore = p.hasMore;
        _loading = false;
      });
      if (_focusPending) {
        _focusPending = false;
        if (p.items.isNotEmpty) _searchFocus.requestFocus();
      }
    } catch (e) {
      if (mounted && request == _request) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  Future<void> _more() async {
    final request = _request;
    setState(() => _loadingMore = true);
    try {
      final p = await _repo.catalog(_q, page: _page + 1);
      if (!mounted || request != _request) return;
      setState(() {
        _items = [..._items, ...p.items];
        _page = p.page;
        _hasMore = p.hasMore;
      });
    } catch (e) {
      if (mounted && request == _request) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal memuat lagi: $e')));
      }
    }
    if (mounted && request == _request) setState(() => _loadingMore = false);
  }

  /// Kata di kolom cari selalu ikut, walau belum dikirim dengan tombol cari.
  void _apply(CatalogQuery q) {
    _q = q.copyWith(search: _search.text).sanitized(_filters);
    _load();
  }

  void _clear() {
    _search.clear();
    _apply(const CatalogQuery());
  }

  Future<void> _openFilter() async {
    final q = await showModalBottomSheet<CatalogQuery>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _FilterSheet(filters: _filters, query: _q),
    );
    if (q != null) _apply(q);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(explorationRevisionProvider, (_, __) => _load());
    final count = _q.filterCount;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AuthAppBar(
          title: 'Jelajah Kegiatan',
          onBack: () => popOrGo(context, '/eksplorasi')),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: TextField(
                key: const Key('catalog-search'),
                controller: _search,
                focusNode: _searchFocus,
                textInputAction: TextInputAction.search,
                onSubmitted: (v) => _apply(_q.copyWith(search: v)),
                style: poppins.copyWith(fontSize: 14),
                decoration:
                    authInputDecoration('Cari kegiatan atau penyelenggara')
                        .copyWith(
                            prefixIcon: const Icon(Icons.search_rounded,
                                color: AuthColors.hint)),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
              child: Row(
                children: [
                  OptionChip(
                    key: const Key('catalog-filter'),
                    label: count == 0 ? 'Filter' : 'Filter ($count)',
                    selected: count > 0,
                    onSelected: _openFilter,
                  ),
                  const SizedBox(width: 8),
                  OptionChip(
                    key: const Key('group-all'),
                    label: 'Semua',
                    selected: _q.group == null,
                    onSelected: () => _apply(_q.copyWith(group: () => null)),
                  ),
                  for (final g in _filters.groups) ...[
                    const SizedBox(width: 8),
                    OptionChip(
                      key: Key('group-$g'),
                      label: g,
                      selected: _q.group == g,
                      onSelected: () => _apply(_q.copyWith(group: () => g)),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return PortfolioLoadError(
          title: 'Katalog belum bisa dimuat',
          message: '$_error',
          onRetry: _load);
    }
    if (_items.isEmpty) {
      return _q.isEmpty
          ? _Empty(
              icon: Icons.travel_explore_rounded,
              title: 'Katalog kegiatan belum tersedia',
              message: 'Tim REXTRA sedang menyiapkan daftar kursus, lomba, '
                  'magang, dan kegiatan lainnya. Sementara itu, kamu bisa '
                  'mencatat kegiatan yang kamu temukan sendiri di Pantau '
                  'Kegiatan.',
              action: 'Catat kegiatan sendiri',
              onAction: () => context.push('/eksplorasi/tambah'),
            )
          : _Empty(
              icon: Icons.filter_alt_off_rounded,
              title: 'Tidak ada kegiatan yang cocok',
              message: 'Coba kata kunci lain atau longgarkan filternya.',
              action: 'Hapus filter',
              onAction: _clear,
            );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          for (final it in _items)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _CatalogCard(
                  item: it,
                  onTap: () => context.push('/eksplorasi/jelajah/${it.id}')),
            ),
          if (_hasMore)
            Center(
              child: _loadingMore
                  ? const Padding(
                      padding: EdgeInsets.all(8),
                      child: CircularProgressIndicator())
                  : PortfolioOutlineButton(
                      icon: Icons.expand_more_rounded,
                      label: 'Muat lebih banyak',
                      onPressed: _more),
            ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(
      {required this.icon,
      required this.title,
      required this.message,
      required this.action,
      required this.onAction});
  final IconData icon;
  final String title;
  final String message;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(28, 40, 28, 24),
        children: [
          Icon(icon, size: 56, color: AuthColors.hint),
          const SizedBox(height: 12),
          Text(title,
              textAlign: TextAlign.center,
              style:
                  poppins.copyWith(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(message,
              textAlign: TextAlign.center,
              style: poppins.copyWith(
                  fontSize: 14, height: 1.5, color: AuthColors.body)),
          const SizedBox(height: 20),
          Center(
            child: PortfolioOutlineButton(
                icon: Icons.arrow_forward_rounded,
                label: action,
                onPressed: onAction),
          ),
        ],
      );
}

/// Label kecil abu-abu pada kartu dan detail.
class CatalogPill extends StatelessWidget {
  const CatalogPill(this.text, {super.key, this.color, this.background});
  final String text;
  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: background ?? const Color(0xFFF1F4F9),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(text,
            style: poppins.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: color ?? AuthColors.body)),
      );
}

class _CatalogCard extends StatelessWidget {
  const _CatalogCard({required this.item, required this.onTap});
  final CatalogItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = item.deadline;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE3E6EB)),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  CatalogPill(item.type,
                      color: AuthColors.blue,
                      background: const Color(0xFFE8F0FF)),
                  if (item.trackedActivityId != null)
                    const CatalogPill('Sudah dipantau',
                        color: Color(0xFF17803D),
                        background: Color(0xFFE7F6EC)),
                ],
              ),
              const SizedBox(height: 8),
              Text(item.title,
                  style: poppins.copyWith(
                      fontSize: 16, fontWeight: FontWeight.w700)),
              if (item.organizer.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(item.organizer,
                    style:
                        poppins.copyWith(fontSize: 13, color: AuthColors.body)),
              ],
              if (item.chips.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [for (final c in item.chips) CatalogPill(c)],
                ),
              ],
              if (d != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.event_rounded,
                        size: 16, color: AuthColors.body),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('Daftar sampai ${formatDateId(d)}',
                          style: poppins.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AuthColors.ink)),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.filters, required this.query});
  final CatalogFilters filters;
  final CatalogQuery query;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late CatalogQuery _d = widget.query;

  void _set(CatalogQuery q) => setState(() => _d = q.sanitized(widget.filters));

  void _label(String key, String? value) {
    final labels = Map<String, String>.from(_d.labels);
    if (value == null || labels[key] == value) {
      labels.remove(key);
    } else {
      labels[key] = value;
    }
    _set(_d.copyWith(labels: labels));
  }

  Widget _section(String title, List<Widget> chips) => Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: poppins.copyWith(
                    fontSize: 14, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: chips),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final f = widget.filters;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              children: [
                Text('Filter kegiatan',
                    style: poppins.copyWith(
                        fontSize: 18, fontWeight: FontWeight.w700)),
                _section('Jenis Kegiatan', [
                  OptionChip(
                      key: const Key('jf-type-all'),
                      label: 'Semua jenis',
                      selected: _d.type == null,
                      onSelected: () => _set(_d.copyWith(type: () => null))),
                  for (final t in f.typesIn(_d.group))
                    OptionChip(
                        key: Key('jf-type-${t.name}'),
                        label: t.name,
                        selected: _d.type == t.name,
                        onSelected: () =>
                            _set(_d.copyWith(type: () => t.name))),
                ]),
                for (final l in f.labelsFor(_d.type))
                  if (l.key == 'city')
                    if (_d.cityApplies && f.cities.isNotEmpty)
                      _section(l.title, [
                        OptionChip(
                            key: const Key('jf-city-all'),
                            label: 'Semua lokasi',
                            selected: _d.labels['city'] == null,
                            onSelected: () => _label('city', null)),
                        for (final c in f.cities)
                          OptionChip(
                              key: Key('jf-city-$c'),
                              label: c,
                              selected: _d.labels['city'] == c,
                              onSelected: () => _label('city', c)),
                      ])
                    else
                      const SizedBox.shrink()
                  else
                    _section(l.title, [
                      for (final o in l.options)
                        OptionChip(
                            key: Key('jf-${l.key}-${o.value}'),
                            label: o.label,
                            selected: _d.labels[l.key] == o.value,
                            onSelected: () => _label(l.key, o.value)),
                    ]),
              ],
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Row(
              children: [
                TextButton(
                  onPressed: () =>
                      _set(CatalogQuery(group: _d.group, search: _d.search)),
                  style: TextButton.styleFrom(
                      foregroundColor: AuthColors.body,
                      minimumSize: const Size(0, 48)),
                  child: const Text('Atur ulang'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AuthPrimaryButton(
                      label: 'Terapkan',
                      onPressed: () => Navigator.of(context).pop(_d)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
