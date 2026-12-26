import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/models/career_profile_models.dart';
import '../kenalidiri_controller.dart';
import 'kenali_widgets.dart';

const _months = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli',
  'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

String _date(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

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
    final items = state.history
        .where((e) => historyTabOf(e) == tab)
        .where((e) => _category == null || _category == _categoryCareer)
        .toList()
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: kdAppBar(context, 'KENALI DIRI'),
      body: Column(
        children: [
          Image.asset(
            'assets/images/kenali_diri/BannerKenaliDiri(1).png',
            width: double.infinity,
            height: 150,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
          TabBar(
            controller: _tabs,
            labelColor: kdBlue,
            unselectedLabelColor: kdMuted,
            indicatorColor: kdBlue,
            indicatorWeight: 3,
            labelStyle: const TextStyle(fontWeight: FontWeight.w800),
            tabs: const [
              Tab(text: 'Selesai'),
              Tab(text: 'Berlangsung'),
              Tab(text: 'Dibatalkan'),
            ],
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref.read(kenaliDiriProvider.notifier).load(),
              child: _list(state, items, tab),
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(KenaliDiriState state, List<HistoryEntry> items, HistoryTabType tab) {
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
                border: Border.all(color: kdBlue, width: 1.5),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _category ?? 'Filter Kategori',
                    style: const TextStyle(
                        color: kdBlue, fontWeight: FontWeight.w800, fontSize: 14),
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
              child: _HistoryCard(item: e, onTap: () => _open(e)),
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
    return Column(
      children: [
        Image.asset('assets/images/kenali_diri/Group48098852.png',
            height: 200, excludeFromSemantics: true),
        const SizedBox(height: 16),
        Text(title,
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 22, fontWeight: FontWeight.w900, color: kdInk)),
        const SizedBox(height: 10),
        const Text(
          'Belum ada riwayat tes. Mulai Tes Profil Karier untuk melihat hasilmu di sini.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, height: 1.5, color: kdBody),
        ),
        const SizedBox(height: 16),
        KdButton(
          label: 'Mulai Tes Profil Karier',
          onPressed: () => context.push('/kenali/info'),
        ),
      ],
    );
  }
}

class _HistoryCard extends StatelessWidget {
  final HistoryEntry item;
  final VoidCallback onTap;
  const _HistoryCard({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final chip = historyChip(item);
    final cancelled = historyTabOf(item) == HistoryTabType.dibatalkan;
    final done = historyTabOf(item) == HistoryTabType.selesai;
    final chipColor = cancelled
        ? kdMuted
        : done
            ? kdBlue
            : const Color(0xFF0E6178);
    final code = item.riasecCode ?? '';
    final card = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kdLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Tes Profil Karier',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: kdInk)),
                    Text(
                      item.testGoal == 'FIT_CHECK'
                          ? 'Kecocokan Profesi'
                          : 'Rekomendasi Profesi',
                      style: const TextStyle(fontSize: 14, color: kdBody),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: chipColor,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(chip,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 12)),
              ),
            ],
          ),
          if (code.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Text('Kode RIASEC ',
                    style: TextStyle(fontSize: 14, color: kdBody)),
                Text(code,
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: kdBlue,
                        letterSpacing: 2)),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.calendar_month, color: kdBlue, size: 20),
              const SizedBox(width: 6),
              Text(_date(item.startedAt),
                  style: const TextStyle(fontSize: 14, color: kdBody)),
              const Spacer(),
              if (!cancelled)
                const Icon(Icons.chevron_right, color: kdMuted),
            ],
          ),
        ],
      ),
    );
    if (cancelled) {
      return Semantics(
        label: 'Tes dibatalkan, tidak bisa dibuka',
        child: card,
      );
    }
    return Semantics(
      button: true,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: card,
        ),
      ),
    );
  }
}
