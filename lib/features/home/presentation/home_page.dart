import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/home_repository.dart';
import '../../club/data/club_repository.dart';
import '../../club/presentation/membership_widgets.dart';
import '../../eksplorasi/presentation/eksplorasi_page.dart';
import '../../kamus_karier/presentation/kamus_tab_view.dart';
import '../../portfolio/presentation/portfolio_tab_view.dart';
import '../../persona/domain/persona_models.dart';
import '../../persona/presentation/providers/persona_provider.dart';
import 'profile_tab_view.dart';

const _blue = Color(0xFF0057FF);
const _ink = Color(0xFF1B1B1F);
const _muted = Color(0xFF6B6B74);
const _line = Color(0xFFE4E7EE);
const _art = 'assets/images/design2025';

/// Gradasi biru → cyan versi muda dari warna merek (#015DFC → #20D4E2), dipakai
/// di app bar dan kepala Beranda supaya keduanya menyambung tanpa garis.
const _homeTint = LinearGradient(
  begin: Alignment.centerLeft,
  end: Alignment.centerRight,
  colors: [Color(0xFFC2D8FF), Color(0xFFBDF0F5)],
);

/// Bayangan lembut yang dipakai bersama kartu-kartu Beranda.
const _softShadow = [
  BoxShadow(color: Color(0x14102A5C), blurRadius: 18, offset: Offset(0, 6)),
];

/// Beranda sesuai desain REXTRA NEW 2025. Nama, persona dan poin berasal
/// dari server; menu Eksplorasi membuka Pantau Kegiatan. Pencarian,
/// Kalender, banner dan Kegiatan Terkini sudah tampil tetapi fiturnya belum
/// ada, jadi memberi tahu "segera hadir" dan tidak menampilkan data contoh.
/// Tab Beranda dari `/home?tab=…`: `kamus` (Cari), `kegiatan`, atau
/// `profile`.
int homeTabOf(String? tab) => switch (tab) {
      'profile' => 4,
      'kegiatan' => 3,
      'kamus' => 2,
      _ => 0,
    };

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
    if (ref.read(personaProvider).finalPersona == null) {
      ref.read(personaProvider.notifier).fetchExistingPersona();
    }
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
    final persona = ref.watch(personaProvider).finalPersona;
    return Scaffold(
      backgroundColor: Colors.white,
      // Tab Cari (Kamus Karier) punya kepala bergradasi sendiri.
      appBar: navIndex == 2
          ? null
          : AppBar(
              automaticallyImplyLeading: false,
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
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
              // Kepala putih bergaris bawah di semua tab, termasuk Beranda,
              // agar logo REXTRA tetap terbaca di atas gradasi.
              bottom: const PreferredSize(
                preferredSize: Size.fromHeight(1),
                child:
                    Divider(height: 1, thickness: 1, color: Color(0xFFE6E8EC)),
              ),
            ),
      body: navIndex == 4
          ? const ProfileTabView()
          : navIndex == 3
              ? const EksplorasiPage(embedded: true)
              : navIndex == 1
                  ? const PortfolioTabView()
                  : navIndex == 2
                      ? const KamusTabView()
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView(
                            padding: const EdgeInsets.only(bottom: 28),
                            children: [
                              _HomeHeader(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16),
                                    child: _SearchBar(
                                        onTap: () => context.push(
                                            '/eksplorasi/jelajah?cari=1')),
                                  ),
                                  const SizedBox(height: 16),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16),
                                    child: _ProfileCard(
                                      membership: ref
                                          .watch(membershipStatusProvider)
                                          .valueOrNull,
                                      summary: _summary,
                                      persona: persona,
                                      loading: _loading,
                                      onTap: () => setState(() => navIndex = 4),
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8),
                                    child: Row(
                                      children: [
                                        _MenuItem(
                                          label: 'Kenali Diri',
                                          image: '$_art/menu_kenali_diri.png',
                                          onTap: () => context.push('/kenali'),
                                        ),
                                        _MenuItem(
                                          label: 'Eksplorasi',
                                          image: '$_art/menu_eksplorasi.png',
                                          onTap: () =>
                                              context.push('/eksplorasi'),
                                        ),
                                        _MenuItem(
                                          label: 'Kalender',
                                          image: '$_art/menu_kalender.png',
                                          onTap: () =>
                                              context.push('/kalender'),
                                        ),
                                        _MenuItem(
                                          label: 'Hadiah',
                                          image: '$_art/menu_hadiah.png',
                                          onTap: () => context.push('/hadiah'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 24),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                child: _ExplorasiBanner(
                                    onTap: () =>
                                        context.push('/eksplorasi/jelajah')),
                              ),
                              const SizedBox(height: 28),
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 16),
                                child: Text('Kegiatan Terkini',
                                    style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                        color: _ink)),
                              ),
                              const SizedBox(height: 4),
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 16),
                                child: Text(
                                    'Magang, lomba, dan pelatihan dari mitra REXTRA '
                                    'akan muncul di sini.',
                                    style: TextStyle(
                                        fontSize: 13,
                                        height: 1.4,
                                        color: _muted)),
                              ),
                              const SizedBox(height: 12),
                              const _UpcomingActivities(),
                            ],
                          ),
                        ),
      bottomNavigationBar: HomeNavBar(
        key: const Key('home-navbar'),
        selectedIndex: navIndex,
        onSelected: (i) => setState(() => navIndex = i),
      ),
    );
  }
}

/// Kepala Beranda: gradasi yang sama dengan app bar (jadi menyambung tanpa
/// garis), dua lingkaran transparan sebagai aksen, lalu memudar ke putih
/// tepat sebelum banner.
class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      key: const Key('home-header'),
      decoration: const BoxDecoration(gradient: _homeTint),
      child: Stack(
        children: [
          const Positioned(right: -60, top: -40, child: _Glow(size: 200)),
          const Positioned(left: -50, top: 120, child: _Glow(size: 140)),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00FFFFFF), Color(0x00FFFFFF), Colors.white],
                  stops: [0, 0.55, 1],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 20, bottom: 8),
            child: Column(children: children),
          ),
        ],
      ),
    );
  }
}

/// Lingkaran putih tembus pandang untuk aksen di kepala Beranda.
class _Glow extends StatelessWidget {
  const _Glow({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [
            Colors.white.withValues(alpha: 0.55),
            Colors.white.withValues(alpha: 0),
          ]),
        ),
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Cari kegiatan',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        key: const Key('home-search'),
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: _line),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: const SizedBox(
            height: 48,
            child: Row(
              children: [
                SizedBox(width: 14),
                Icon(Icons.search_rounded, color: _ink, size: 22),
                SizedBox(width: 10),
                Expanded(
                  child: Text('Ketikkan nama kegiatan disini',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 14, color: _muted)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Label dan ikon tiap persona di kartu profil.
({String label, IconData icon, Color color}) _personaBadge(PersonaType t) =>
    switch (t) {
      PersonaType.pathfinder => (
          label: 'Pathfinder',
          icon: Icons.explore_rounded,
          color: const Color(0xFF0B8F6A),
        ),
      PersonaType.builder => (
          label: 'Builder',
          icon: Icons.construction_rounded,
          color: const Color(0xFFE0730B),
        ),
      PersonaType.achiever => (
          label: 'Achiever',
          icon: Icons.emoji_events_rounded,
          color: const Color(0xFFC9A100),
        ),
    };

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.summary,
    required this.persona,
    required this.loading,
    required this.onTap,
    this.membership,
  });
  final HomeSummary summary;
  final MembershipStatus? membership;
  final PersonaType? persona;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = summary.name ?? (loading ? '' : 'Sobat Rextra');
    final badge = persona == null ? null : _personaBadge(persona!);
    // Kartu berlatar warna paket membership dengan teks putih (kontras
    // ≥4,5:1 di semua paket); kartu putih berbingkai netral bila belum ada.
    final onPlan = membership != null;
    final frame =
        onPlan ? planStyle(membership!.planName).bar : const [_line, _line];
    final fg = onPlan ? Colors.white : _ink;
    final sub = onPlan ? Colors.white : const Color(0xFF3A3A40);
    return Container(
      key: const Key('profile-card-frame'),
      padding: EdgeInsets.all(onPlan ? 0 : 1),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: _softShadow,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: frame,
        ),
      ),
      child: Material(
        color: onPlan ? Colors.transparent : Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(onPlan ? 16 : 15)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
            child: Row(
              children: [
                if (onPlan)
                  // Cincin putih supaya bingkai paket tetap terlihat di latar
                  // yang warnanya sama.
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(15)),
                    child: MembershipAvatar(status: membership),
                  )
                else
                  MembershipAvatar(status: membership),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: fg)),
                      if (badge != null ||
                          membership != null ||
                          summary.poin != null) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 14,
                          runSpacing: 4,
                          children: [
                            if (badge != null)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(badge.icon,
                                      size: 16,
                                      color: onPlan ? sub : badge.color),
                                  const SizedBox(width: 4),
                                  Text(badge.label,
                                      style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                          color: sub)),
                                ],
                              ),
                            if (membership != null)
                              MembershipPlanTag(
                                  status: membership!, color: sub),
                            if (summary.poin != null)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Image.asset('assets/images/rextra_koin.png',
                                      width: 16,
                                      height: 16,
                                      excludeFromSemantics: true),
                                  const SizedBox(width: 4),
                                  Text('${summary.poin} poin',
                                      style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                          color: sub)),
                                ],
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: fg, size: 26),
              ],
            ),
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
    return Expanded(
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                DecoratedBox(
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: _softShadow,
                  ),
                  child: Image.asset(image,
                      width: 62, height: 62, excludeFromSemantics: true),
                ),
                const SizedBox(height: 8),
                Text(label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: _ink)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ExplorasiBanner extends StatelessWidget {
  const _ExplorasiBanner({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'REXTRA Eksplorasi. Temukan magang, lomba, dan pelatihan '
          'untukmu. Lihat kegiatan',
      excludeSemantics: true,
      onTap: onTap,
      child: DecoratedBox(
        key: const Key('home-eksplorasi-banner'),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [
            BoxShadow(
                color: Color(0x33004A9F), blurRadius: 20, offset: Offset(0, 8)),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Material(
            child: Ink(
              height: 140,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF0B6FC6), Color(0xFF004A8F)],
                ),
              ),
              child: InkWell(
                onTap: onTap,
                child: Stack(
                  children: [
                    Positioned(
                      right: 0,
                      top: 0,
                      bottom: 0,
                      // Tepi kiri ilustrasi dipudarkan agar menyatu
                      // dengan gradasi banner.
                      child: ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (r) => const LinearGradient(
                          colors: [Colors.transparent, Colors.white],
                          stops: [0, 0.35],
                        ).createShader(r),
                        child: Image.asset('$_art/banner_explorer.png',
                            fit: BoxFit.fitHeight, excludeFromSemantics: true),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 18, 0, 18),
                      child: FractionallySizedBox(
                        widthFactor: 0.66,
                        alignment: Alignment.centerLeft,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text('REXTRA EKSPLORASI',
                                  maxLines: 1,
                                  style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.3,
                                      color: Colors.white)),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                                'Temukan magang, lomba, dan pelatihan '
                                'untukmu.',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 12.5,
                                    height: 1.35,
                                    color: Color(0xFFE3F0FF))),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFC2410C),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text('LIHAT KEGIATAN',
                                  style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.4,
                                      color: Colors.white)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Kerangka kartu kegiatan: menunjukkan bentuk Kegiatan Terkini tanpa
/// mengarang acara. Diganti data nyata saat fitur kegiatan siap.
class _UpcomingActivities extends StatelessWidget {
  const _UpcomingActivities();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 196,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: 2,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) => _ActivityPlaceholder(first: i == 0),
      ),
    );
  }
}

class _ActivityPlaceholder extends StatelessWidget {
  const _ActivityPlaceholder({required this.first});
  final bool first;

  @override
  Widget build(BuildContext context) {
    Widget bar(double w, double h) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: const Color(0xFFEDF0F5),
            borderRadius: BorderRadius.circular(6),
          ),
        );
    return Container(
      width: 260,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _line),
        boxShadow: _softShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 108,
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFE6F0FF), Color(0xFFDDF7F9)],
              ),
            ),
            child: Stack(
              children: [
                const Center(
                  child: Icon(Icons.event_available_rounded,
                      size: 40, color: Color(0xFF8DB3E8)),
                ),
                if (first)
                  Positioned(
                    left: 10,
                    top: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _blue,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text('Segera hadir',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Colors.white)),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                bar(96, 10),
                const SizedBox(height: 10),
                bar(196, 14),
                const SizedBox(height: 8),
                bar(140, 14),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

typedef _NavItem = ({IconData icon, IconData activeIcon, String label});

const List<_NavItem> _navItems = [
  (icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: 'Beranda'),
  (
    icon: Icons.folder_outlined,
    activeIcon: Icons.folder_rounded,
    label: 'Portofolio'
  ),
  (icon: Icons.search_rounded, activeIcon: Icons.search_rounded, label: 'Cari'),
  (
    icon: Icons.insights_outlined,
    activeIcon: Icons.insights_rounded,
    label: 'Kegiatan'
  ),
  (
    icon: Icons.person_outline_rounded,
    activeIcon: Icons.person_rounded,
    label: 'Profil'
  ),
];

/// Navigasi bawah Beranda: bar putih bersudut bulat dengan bayangan lembut.
/// Tab aktif memakai ikon terisi di dalam pil biru muda yang bergeser halus
/// antar tab.
class HomeNavBar extends StatelessWidget {
  const HomeNavBar(
      {super.key, required this.selectedIndex, required this.onSelected});

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: [
          BoxShadow(
              color: Color(0x14102A5C), blurRadius: 24, offset: Offset(0, -6)),
          BoxShadow(
              color: Color(0x0A102A5C), blurRadius: 4, offset: Offset(0, -1)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          child: Row(
            children: [
              for (final (i, item) in _navItems.indexed)
                Expanded(
                  child: _NavButton(
                    item: item,
                    selected: i == selectedIndex,
                    onTap: () {
                      if (i == selectedIndex) return;
                      HapticFeedback.selectionClick();
                      onSelected(i);
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton(
      {required this.item, required this.selected, required this.onTap});
  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;

  static const _duration = Duration(milliseconds: 260);

  @override
  Widget build(BuildContext context) {
    final color = selected ? _blue : const Color(0xFF6B7280);
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        splashColor: _blue.withValues(alpha: 0.08),
        highlightColor: Colors.transparent,
        child: SizedBox(
          height: 58,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: _duration,
                curve: Curves.easeOutCubic,
                width: selected ? 56 : 40,
                height: 30,
                decoration: BoxDecoration(
                  color:
                      selected ? const Color(0xFFE8F0FF) : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: AnimatedScale(
                  duration: _duration,
                  curve: Curves.easeOutBack,
                  scale: selected ? 1.08 : 1,
                  child: Icon(selected ? item.activeIcon : item.icon,
                      size: 23, color: color),
                ),
              ),
              const SizedBox(height: 4),
              AnimatedDefaultTextStyle(
                duration: _duration,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 11.5,
                  height: 1.2,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: color,
                ),
                child: Text(item.label,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
