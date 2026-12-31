import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../club/data/club_repository.dart';
import '../../eksplorasi/presentation/eksplorasi_page.dart';
import '../../kamus_karier/presentation/kamus_tab_view.dart';
import '../../foto_profil/profile_photo.dart';
import '../../persona/presentation/providers/persona_provider.dart';
import '../../portfolio/presentation/portfolio_tab_view.dart';
import '../../profil_studi/goal_card.dart';
import '../data/home_repository.dart';
import 'home_hero.dart';
import 'home_nav_bar.dart';
import 'latest_catalog.dart';
import 'profile_tab_view.dart';
import '../../panduan/guide_pages.dart';
import '../../panduan/guide_spotlight.dart';
import '../../panduan/guide_content.dart';
import '../../club/data/checkout_repository.dart';
import '../../../core/live/live_updates.dart';

export 'home_nav_bar.dart';

const _art = 'assets/images/brand';

/// Tab Beranda dari `/home?tab=…`: `portofolio`, `kamus` (Cari), `kegiatan`,
/// atau `profile`.
int homeTabOf(String? tab) => switch (tab) {
      'profile' => 4,
      'kegiatan' => 3,
      'portofolio' => 1,
      'kamus' => 2,
      _ => 0,
    };

/// Beranda (arah desain di DESIGN.md). Nama, persona, poin dan Kegiatan
/// Terkini berasal dari server; menu Eksplorasi pindah ke tab Kegiatan.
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
  final _scroll = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _load();
    if (ref.read(personaProvider).finalPersona == null) {
      ref.read(personaProvider.notifier).fetchExistingPersona();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool _wasCurrent = true;

  /// Halaman ini tetap hidup di bawah halaman lain, jadi saldonya diambil
  /// ulang setiap kembali: token bisa baru saja terpakai atau dibeli.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    if (current && !_wasCurrent) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.invalidate(tokenBalanceProvider);
      });
    }
    _wasCurrent = current;
  }

  Future<void> _refresh() {
    ref.invalidate(tokenBalanceProvider);
    return _load();
  }

  void _goTab(int i) {
    _scroll.value = 0;
    setState(() => navIndex = i);
  }

  Future<void> _load() async {
    final summary = await ref.read(homeRepositoryProvider).load();
    if (!mounted) return;
    setState(() {
      _summary = summary;
      _loading = false;
    });
  }

  Future<void> _openGoal(String route) async {
    // Kamus Karier adalah tab di halaman ini, bukan halaman terpisah.
    if (route == '/home?tab=kamus') {
      _goTab(2);
      return;
    }
    final saved = await context.push<bool>(route);
    if (saved == true && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    // Tetap dipantau di semua tab, supaya Profil dan Beranda sama angkanya.
    final tokens = ref.watch(tokenBalanceProvider).valueOrNull;
    ref.listen(liveBalanceProvider, (_, next) {
      if (next != null && next != tokens) ref.invalidate(tokenBalanceProvider);
    });
    ref.listen(homeTabRequestProvider, (_, tab) {
      if (tab == null) return;
      ref.read(homeTabRequestProvider.notifier).state = null;
      _goTab(tab);
    });
    return PopScope(
        // Back HP dari tab lain ke Beranda dulu, bukan keluar aplikasi.
        canPop: navIndex == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _goTab(0);
        },
        child: GuideHost(GuideId.beranda,
            ready: navIndex == 0 && !_loading,
            child: Scaffold(
              backgroundColor: Brand.canvas,
              body: Stack(children: [
                Positioned.fill(
                    child: switch (navIndex) {
                  1 => const BrandTabPage(
                      title: 'Portofolio',
                      subtitle: 'Dari kegiatan menjadi CV.',
                      pose: RexiPose.dokumen,
                      child: PortfolioTabView(),
                    ),
                  2 => const KamusTabView(),
                  3 => const BrandTabPage(
                      title: 'Pantau Kegiatan',
                      subtitle: 'Tenggat dan hasil seleksimu.',
                      pose: RexiPose.peta,
                      child: EksplorasiPage(embedded: true),
                    ),
                  4 => BrandTabPage(
                      title: 'Profil',
                      subtitle: 'Akun, paket, dan data studimu.',
                      pose: RexiPose.ide,
                      child: ProfileTabView(onStudyChanged: _load),
                    ),
                  _ => _home(context, tokens),
                }),
                // Isi memudar sebelum navigasi, bukan terpotong garis.
                // Tab Kegiatan punya tombol tetap di sana.
                if (navIndex != 3)
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 20,
                    child: IgnorePointer(
                        child: DecoratedBox(
                            decoration: BoxDecoration(
                                gradient: LinearGradient(
                                    begin: Alignment.bottomCenter,
                                    end: Alignment.topCenter,
                                    colors: [
                          Brand.canvas,
                          Color(0x00F2F7FF)
                        ])))),
                  ),
              ]),
              bottomNavigationBar: GuideTarget('beranda.navigasi',
                  child: HomeNavBar(
                    key: const Key('home-navbar'),
                    selectedIndex: navIndex,
                    onSelected: _goTab,
                  )),
            )));
  }

  Widget _home(BuildContext context, int? tokens) {
    final top = MediaQuery.paddingOf(context).top;
    const side = EdgeInsets.symmetric(horizontal: 20);
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.depth == 0) _scroll.value = n.metrics.pixels;
        return false;
      },
      child: Stack(children: [
        RefreshIndicator(
          onRefresh: _refresh,
          edgeOffset: top,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HomeHero(
                  summary: _summary,
                  loading: _loading,
                  scroll: _scroll,
                  onPoints: () => context.push('/hadiah'),
                ),
                Reveal(
                  order: 1,
                  child: Padding(
                    padding: side,
                    child: HomeSearch(
                        onTap: () =>
                            context.push('/eksplorasi/jelajah?cari=1')),
                  ),
                ),
                const SizedBox(height: 14),
                Reveal(
                  order: 2,
                  child: Padding(
                    padding: side,
                    child: GuideTarget('beranda.profil',
                        child: HomeProfileCard(
                          membership:
                              ref.watch(membershipStatusProvider).valueOrNull,
                          photo: ref.watch(profilePhotoProvider).photo,
                          persona: ref.watch(personaProvider).finalPersona,
                          tokens: tokens,
                          onTap: () => _goTab(4),
                        )),
                  ),
                ),
                const SizedBox(height: 20),
                Reveal(
                  order: 3,
                  child: GuideTarget('beranda.menu',
                      child: HomeMenu(items: [
                        (
                          label: 'Kenali Diri',
                          image: '$_art/ikon_kenali.webp',
                          onTap: () => context.push('/kenali')
                        ),
                        (
                          label: 'Eksplorasi',
                          image: '$_art/ikon_eksplorasi.webp',
                          // Sama dengan tab Kegiatan di navbar, bukan halaman
                          // kedua.
                          onTap: () => _goTab(3)
                        ),
                        (
                          label: 'Kalender',
                          image: '$_art/ikon_kalender.webp',
                          onTap: () => context.push('/kalender')
                        ),
                        (
                          label: 'Hadiah',
                          image: '$_art/koin.webp',
                          onTap: () => context.push('/hadiah')
                        ),
                      ])),
                ),
                if (_summary.study.complete != null)
                  Reveal(
                    order: 4,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                      child: GoalCard(study: _summary.study, onOpen: _openGoal),
                    ),
                  ),
                const SizedBox(height: 28),
                const Reveal(order: 5, child: LatestCatalog()),
                const SizedBox(height: 24),
                Reveal(
                  order: 6,
                  child: Padding(
                    padding: side,
                    child: ExploreBanner(
                        onTap: () => context.push('/eksplorasi/jelajah')),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Setelah kepala biru tergulir, area jam diberi latar terang supaya
        // isi tidak bertumpuk dengan ikon sistem.
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: top,
          child: IgnorePointer(
            child: ValueListenableBuilder<double>(
              valueListenable: _scroll,
              builder: (_, y, __) {
                final past = y > 190;
                return AnnotatedRegion<SystemUiOverlayStyle>(
                  value: past
                      ? SystemUiOverlayStyle.dark
                      : SystemUiOverlayStyle.light,
                  child: ColoredBox(
                      color: past ? Brand.canvas : Colors.transparent,
                      child: const SizedBox.expand()),
                );
              },
            ),
          ),
        ),
      ]),
    );
  }
}
