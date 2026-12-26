import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../data/models/career_profile_models.dart';
import '../kenalidiri_controller.dart';

class KenaliDiriHistoryPage extends ConsumerStatefulWidget {
  const KenaliDiriHistoryPage({super.key});

  @override
  ConsumerState<KenaliDiriHistoryPage> createState() => _KenaliDiriHistoryPageState();
}

class _KenaliDiriHistoryPageState extends ConsumerState<KenaliDiriHistoryPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  HistoryTabType get currentTab {
    switch (_tabController.index) {
      case 0:
        return HistoryTabType.selesai;
      case 1:
        return HistoryTabType.berlangsung;
      case 2:
        return HistoryTabType.dibatalkan;
      default:
        return HistoryTabType.selesai;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(kenaliDiriProvider);

    final filtered =
        state.history.where((e) => historyTabOf(e) == currentTab).toList();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'KENALI DIRI',
          style: TextStyle(
            color: Color(0xFF1E63F6),
            fontSize: 24,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      body: Column(
        children: [
          Image.asset(
            'assets/images/kenali_diri/BannerKenaliDiri(1).png',
            width: double.infinity,
            height: 180,
            fit: BoxFit.cover,
          ),
          TabBar(
            controller: _tabController,
            labelColor: const Color(0xFF1450E3),
            unselectedLabelColor: const Color(0xFFB6B6B6),
            indicatorColor: const Color(0xFF1450E3),
            indicatorWeight: 3,
            labelStyle: const TextStyle(fontWeight: FontWeight.w800),
            tabs: const [
              Tab(text: 'Selesai'),
              Tab(text: 'Berlangsung'),
              Tab(text: 'Dibatalkan'),
            ],
          ),
          Expanded(
            child: filtered.isEmpty
                ? _EmptyHistoryState(tab: currentTab)
                : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              children: [
                ...filtered.map((e) => Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: _HistoryCard(item: e),
                )),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyHistoryState extends StatelessWidget {
  final HistoryTabType tab;

  const _EmptyHistoryState({required this.tab});

  @override
  Widget build(BuildContext context) {
    String title;
    switch (tab) {
      case HistoryTabType.selesai:
        title = 'Asesmen Selesai Tidak\nDitemukan';
        break;
      case HistoryTabType.berlangsung:
        title = 'Asesmen Berlangsung Tidak\nDitemukan';
        break;
      case HistoryTabType.dibatalkan:
        title = 'Asesmen Dibatalkan Tidak\nDitemukan';
        break;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 20),
      children: [
        Image.asset(
          'assets/images/kenali_diri/Group48098852.png',
          height: 260,
        ),
        const SizedBox(height: 22),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 16),
        const Text(
          'Tes Profil Karier yang kamu mulai akan muncul di sini.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16, height: 1.5),
        ),
      ],
    );
  }
}

class _HistoryCard extends StatelessWidget {
  final HistoryEntry item;

  const _HistoryCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final d = item.startedAt;
    final date = '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/${d.year}';
    final label = switch (historyTabOf(item)) {
      HistoryTabType.selesai => 'Selesai',
      HistoryTabType.berlangsung => 'Berlangsung',
      HistoryTabType.dibatalkan => 'Dibatalkan',
    };
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFD1D5DB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Tes Profil Karier',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFF1450E3),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          if (item.riasecCode != null) ...[
            const SizedBox(height: 10),
            Text('Kode RIASEC: ${item.riasecCode}',
                style: const TextStyle(fontSize: 16)),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.calendar_month,
                  color: Color(0xFF1450E3), size: 20),
              const SizedBox(width: 6),
              Text(date, style: const TextStyle(fontSize: 15)),
            ],
          ),
        ],
      ),
    );
  }
}
