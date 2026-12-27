import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/home_repository.dart';
import 'profile_tab_view.dart';

const _blue = Color(0xFF0057FF);
const _ink = Color(0xFF1B1B1F);
const _muted = Color(0xFF8A8A92);

/// Beranda sesuai desain REXTRA NEW 2025, hanya bagian yang sudah punya
/// data dan fitur nyata: kartu profil (nama + poin), menu Kenali Diri, dan
/// navigasi bawah. Pencarian kegiatan, level, menu Eksplorasi/Kalender/
/// Hadiah, banner promo dan Kegiatan Terkini menunggu fiturnya.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  late int navIndex = widget.initialTab;
  HomeSummary _summary = const HomeSummary();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final summary = await ref.read(homeRepositoryProvider).load();
    if (!mounted) return;
    setState(() {
      _summary = summary;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        titleSpacing: 16,
        title: Semantics(
          label: 'REXTRA',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset('assets/images/logo_icon.png',
                  height: 24, excludeFromSemantics: true),
              const SizedBox(width: 6),
              Image.asset('assets/images/rextra.png',
                  height: 18, excludeFromSemantics: true),
            ],
          ),
        ),
        actions: const [
          // Notifikasi belum ada fiturnya: ikon saja, tidak bisa diketuk.
          Padding(
            padding: EdgeInsets.only(right: 18),
            child: ExcludeSemantics(
              child: Icon(Icons.notifications_rounded,
                  color: Color(0xFFC4C4CC), size: 26),
            ),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: Color(0xFFE6E8EC)),
        ),
      ),
      body: navIndex == 4
          ? const ProfileTabView()
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 20, 14, 24),
                children: [
                  _ProfileCard(
                    summary: _summary,
                    loading: _loading,
                    onTap: () => setState(() => navIndex = 4),
                  ),
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: _MenuItem(
                      label: 'Kenali Diri',
                      image: 'assets/images/design2025/menu_kenali_diri.png',
                      onTap: () => context.go('/kenali'),
                    ),
                  ),
                ],
              ),
            ),
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          indicatorColor: Colors.transparent,
          iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
              color: s.contains(WidgetState.selected)
                  ? _blue
                  : const Color(0xFFB5B5BD))),
          labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: s.contains(WidgetState.selected) ? _blue : _muted)),
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Color(0xFFE6E8EC))),
          ),
          child: NavigationBar(
            height: 68,
            selectedIndex: navIndex,
            onDestinationSelected: (i) => setState(() => navIndex = i),
            destinations: const [
              NavigationDestination(
                  icon: Icon(Icons.home_rounded), label: 'Beranda'),
              NavigationDestination(
                  icon: Icon(Icons.folder_rounded), label: 'Portofolio'),
              NavigationDestination(
                  icon: Icon(Icons.search_rounded), label: 'Cari'),
              NavigationDestination(
                  icon: Icon(Icons.show_chart_rounded), label: 'Kegiatan'),
              NavigationDestination(
                  icon: Icon(Icons.person_rounded), label: 'Profil'),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard(
      {required this.summary, required this.loading, required this.onTap});
  final HomeSummary summary;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = summary.name ?? (loading ? '' : 'Sobat Rextra');
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFCFCFD4)),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: const Color(0xFFE9EEF8),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Icon(Icons.person_rounded,
                    color: Color(0xFF8A9BB8), size: 30),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: _ink)),
                    if (summary.poin != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Image.asset('assets/images/rextra_koin.png',
                              width: 16,
                              height: 16,
                              excludeFromSemantics: true),
                          const SizedBox(width: 6),
                          Text('${summary.poin} poin',
                              style: const TextStyle(
                                  fontSize: 13, color: Color(0xFF3A3A40))),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: _ink, size: 26),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem(
      {required this.label, required this.image, required this.onTap});
  final String label;
  final String image;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 86,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              Image.asset(image,
                  width: 60, height: 60, excludeFromSemantics: true),
              const SizedBox(height: 8),
              Text(label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: _ink)),
            ],
          ),
        ),
      ),
    );
  }
}
