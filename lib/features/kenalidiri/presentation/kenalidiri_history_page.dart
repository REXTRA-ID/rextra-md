import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../../core/utils/nav_utils.dart';
import '../data/models/career_profile_models.dart';
import '../kenalidiri_controller.dart';
import 'kenali_widgets.dart';

/// Only one test category exists so far (Figma "Filter Kategori").
const _categoryCareer = 'Tes Profil Karier';

class KenaliDiriHistoryPage extends ConsumerStatefulWidget {
  const KenaliDiriHistoryPage({super.key});

  @override
  ConsumerState<KenaliDiriHistoryPage> createState() =>
      _KenaliDiriHistoryPageState();
}

class _KenaliDiriHistoryPageState extends ConsumerState<KenaliDiriHistoryPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this)
    ..addListener(() {
      if (mounted) setState(() {});
    });
  String? _category;

  static const _tabTypes = [
    HistoryTabType.selesai,
    HistoryTabType.berlangsung,
    HistoryTabType.dibatalkan,
  ];

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(kenaliDiriProvider.notifier).load());
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _open(HistoryEntry e) {
    final token = e.sessionToken;
    final status = e.sessionStatus;
    if (token == null || status == null) return;
    final route = routeForSession(status, e.testGoal ?? '', token);
    if (route != null) context.push(route);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(kenaliDiriProvider);
    final tab = _tabTypes[_tabs.index];
    final numbers = testNumbers(state.history);
    final items = state.history
        .where((e) => historyTabOf(e) == tab)
        .where((e) => _category == null || _category == _categoryCareer)
        .toList()
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));

    return Scaffold(
      body: BrandTabPage(
        title: 'Riwayat Asesmen',
        subtitle: 'Hasil tes dan rekomendasi profesimu',
        pose: RexiPose.daftar,
        onBack: () => popOrGo(context, '/kenali'),
        child: Column(children: [
          const SizedBox(height: 8),
          TabBar(
            controller: _tabs,
            // Teks besar: tab digeser, bukan dipotong.
            isScrollable: !brandRoomy(context),
            tabAlignment: brandRoomy(context) ? null : TabAlignment.start,
            labelColor: kdBlue,
            unselectedLabelColor: kdBody,
            indicatorColor: kdBlue,
            indicatorWeight: 3,
            dividerColor: Brand.line,
            labelStyle: Brand.text(14, weight: FontWeight.w600),
            unselectedLabelStyle: Brand.text(14),
            tabs: const [
              Tab(text: 'Selesai'),
              Tab(text: 'Berlangsung'),
              Tab(text: 'Dibatalkan'),
            ],
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref.read(kenaliDiriProvider.notifier).load(),
              child: _list(state, items, tab, numbers),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _list(KenaliDiriState state, List<HistoryEntry> items,
      HistoryTabType tab, Map<int, int> numbers) {
    if (state.loading && state.history.isEmpty) return const KdLoading();
    if (state.error != null && state.history.isEmpty) {
      return KdErrorView(
        message: 'Riwayat belum bisa dimuat.',
        onRetry: () => ref.read(kenaliDiriProvider.notifier).load(),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: PopupMenuButton<String?>(
            tooltip: 'Filter kategori',
            onSelected: (v) => setState(() => _category = v),
            itemBuilder: (_) => const [
              PopupMenuItem<String?>(value: null, child: Text('Semua')),
              PopupMenuItem<String?>(
                  value: _categoryCareer, child: Text(_categoryCareer)),
            ],
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Brand.tint,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _category ?? 'Filter Kategori',
                    style: Brand.text(13.5,
                        color: Brand.blue, weight: FontWeight.w600),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.keyboard_arrow_down, color: kdBlue),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          _Empty(tab: tab)
        else
          for (final e in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _HistoryCard(
                  item: e,
                  number: numbers[e.id],
                  latest: numbers[e.id] == numbers.length,
                  onTap: () => _open(e)),
            ),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  final HistoryTabType tab;
  const _Empty({required this.tab});

  @override
  Widget build(BuildContext context) {
    final title = switch (tab) {
      HistoryTabType.selesai => 'Asesmen Selesai Tidak Ditemukan',
      HistoryTabType.berlangsung => 'Asesmen Berlangsung Tidak Ditemukan',
      HistoryTabType.dibatalkan => 'Asesmen Dibatalkan Tidak Ditemukan',
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: RexiMessage(
        pose: RexiPose.kosong,
        title: title,
        message:
            'Belum ada riwayat tes. Mulai Tes Profil Karier untuk melihat hasilmu di sini.',
        action: KdButton(
          label: 'Mulai Tes Profil Karier',
          onPressed: () => context.push('/kenali/info'),
        ),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  final HistoryEntry item;

  /// Urutan tes yang punya hasil; null bila belum ada hasilnya.
  final int? number;
  final bool latest;
  final VoidCallback onTap;
  const _HistoryCard(
      {required this.item,
      required this.number,
      required this.latest,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final chip = historyChip(item);
    final cancelled = historyTabOf(item) == HistoryTabType.dibatalkan;
    final done = historyTabOf(item) == HistoryTabType.selesai;
    final (chipFg, chipBg) = cancelled
        ? (kdBody, Brand.canvas)
        : done
            ? (const Color(0xFF0E7A4F), const Color(0xFFE6F6EE))
            : (const Color(0xFF8A5100), const Color(0xFFFFF4DE));
    final code = item.riasecCode ?? '';
    final card = BrandCard(
      onTap: cancelled ? null : onTap,
      flat: cancelled,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              KdPill(chip, fg: chipFg, bg: chipBg),
              KdPill(item.testGoal == 'FIT_CHECK'
                  ? 'Kecocokan Profesi'
                  : 'Rekomendasi Profesi'),
              if (number != null) KdPill('Tes ke-$number'),
              if (number != null && latest)
                const KdPill('Terbaru', fg: Colors.white, bg: Brand.blue),
            ],
          ),
          const SizedBox(height: 10),
          Text('Tes Profil Karier', style: Brand.title(17)),
          if (code.isNotEmpty) ...[
            const SizedBox(height: 10),
            Semantics(
              label: 'Kode RIASEC $code',
              excludeSemantics: true,
              child: Row(
                children: [
                  for (final l in code.split(''))
                    Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: RiasecTile(l, size: 36)),
                  const SizedBox(width: 6),
                  Text(code, style: Brand.title(16, color: Brand.blue)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.calendar_month_rounded,
                  color: Brand.blue, size: 18),
              const SizedBox(width: 6),
              Expanded(
                  child:
                      Text(historyDate(item.startedAt), style: Brand.text(13))),
              if (!cancelled)
                const Icon(Icons.chevron_right_rounded, color: Brand.blue),
            ],
          ),
        ],
      ),
    );
    return Semantics(
      button: !cancelled,
      label: cancelled ? 'Tes dibatalkan, tidak bisa dibuka' : null,
      child: card,
    );
  }
}
