import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/brand/brand.dart';
import '../../core/brand/brand_widgets.dart';
import '../../core/utils/nav_utils.dart';
import '../auth/presentation/widgets/brand_sky.dart';
import '../persona/domain/persona_models.dart';
import '../persona/presentation/persona_missions.dart' show personaName;
import '../persona/presentation/providers/persona_provider.dart';
import 'guide_content.dart';
import 'guide_store.dart';

/// Permintaan pindah tab Beranda dari halaman di atasnya; diambil HomePage.
final homeTabRequestProvider = StateProvider<int?>((_) => null);

/// Gambaran singkat sesudah "Kenalin, aku Rexi". Dari Panduan Rexi
/// ([replay]) selesainya kembali ke daftar, bukan ke tes persona.
class GuideIntroPage extends ConsumerWidget {
  const GuideIntroPage({super.key, this.replay = false});
  final bool replay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void done() {
      ref.read(guideStoreProvider).mark(const [introSeenId]);
      replay
          ? popOrGo(context, '/profil/panduan')
          : context.pushReplacement('/persona/intro');
    }

    return GuideSlidesPage(
      slides: introSlides,
      onBack: () =>
          popOrGo(context, replay ? '/profil/panduan' : '/persona/welcome'),
      onSkip: done,
      action: replay ? 'Selesai' : 'Mulai',
      onAction: done,
    );
  }
}

/// Yang baru terbuka sesudah naik ke [to].
class GuideUpgradePage extends StatelessWidget {
  const GuideUpgradePage({super.key, required this.to});
  final PersonaType to;

  @override
  Widget build(BuildContext context) {
    final guide = upgradeGuide(to)!;
    void leave() => popOrGo(context, '/home');
    return GuideSlidesPage(
      eyebrow: 'Kamu sekarang ${personaName(to)}',
      slides: guide.slides,
      onBack: leave,
      onSkip: leave,
      action: guide.action,
      onAction: () => context.pushReplacement(guide.route),
      link: 'Lihat Misi Baru',
      onLink: () => context.go('/persona/result'),
    );
  }
}

/// Rexi di langit biru, digeser atau dengan tombol. Tidak bergeser sendiri.
class GuideSlidesPage extends StatefulWidget {
  const GuideSlidesPage({
    super.key,
    required this.slides,
    required this.onBack,
    required this.onSkip,
    required this.action,
    required this.onAction,
    this.eyebrow,
    this.link,
    this.onLink,
  });
  final List<GuideSlide> slides;
  final VoidCallback onBack;
  final VoidCallback onSkip;

  /// Tombol di layar terakhir.
  final String action;
  final VoidCallback onAction;
  final String? eyebrow;
  final String? link;
  final VoidCallback? onLink;

  @override
  State<GuideSlidesPage> createState() => _GuideSlidesPageState();
}

class _GuideSlidesPageState extends State<GuideSlidesPage> {
  final _pages = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(_index + 1);
    } else {
      _pages.nextPage(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic);
    }
  }

  static final _white = TextButton.styleFrom(
      foregroundColor: Colors.white,
      minimumSize: const Size(48, 48),
      textStyle: Brand.text(14, weight: FontWeight.w600));

  @override
  Widget build(BuildContext context) {
    final last = _index == widget.slides.length - 1;
    final roomy = brandRoomy(context);
    return Scaffold(
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Stack(children: [
          Positioned.fill(
              child: BrandSky(
                  textTop: roomy ? 0.5 : 0.3,
                  textBottom: 0.97,
                  lowerLoop: false)),
          SafeArea(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(children: [
                  IconButton(
                    tooltip: 'Kembali',
                    onPressed: widget.onBack,
                    icon: const Icon(Icons.arrow_back_ios_new_rounded,
                        size: 20, color: Colors.white),
                  ),
                  const Spacer(),
                  if (!last)
                    TextButton(
                        onPressed: widget.onSkip,
                        style: _white,
                        child: const Text('Lewati')),
                ]),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  itemCount: widget.slides.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (_, i) => _slide(widget.slides[i], roomy),
                ),
              ),
              Semantics(
                label: 'Halaman ${_index + 1} dari ${widget.slides.length}',
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < widget.slides.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == _index ? 28 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: i == _index
                              ? Colors.white
                              : const Color(0x80FFFFFF),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                child: Pressable(
                  child: ElevatedButton(
                    onPressed: last ? widget.onAction : _next,
                    style: ElevatedButton.styleFrom(
                      elevation: 0,
                      backgroundColor: Colors.white,
                      foregroundColor: Brand.blue,
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(Brand.buttonRadius)),
                      textStyle: Brand.text(15, weight: FontWeight.w600),
                    ),
                    child: Text(last ? widget.action : 'Lanjut',
                        textAlign: TextAlign.center),
                  ),
                ),
              ),
              // Tempatnya selalu ada, supaya tombol tidak melompat.
              if (widget.link != null)
                Visibility(
                  visible: last,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: TextButton(
                      onPressed: widget.onLink,
                      style: _white,
                      child: Text(widget.link!)),
                ),
              const SizedBox(height: 16),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _slide(GuideSlide s, bool roomy) => LayoutBuilder(
        builder: (_, box) => SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(children: [
            SizedBox(
              height: box.maxHeight * (roomy ? 0.56 : 0.36),
              child: Center(
                  child: Rexi(s.pose,
                      height: box.maxHeight * (roomy ? 0.42 : 0.28))),
            ),
            if (widget.eyebrow != null) ...[
              Text(widget.eyebrow!,
                  textAlign: TextAlign.center,
                  style: Brand.text(14,
                      color: Colors.white, weight: FontWeight.w600)),
              const SizedBox(height: 6),
            ],
            Semantics(
              header: true,
              child: Text(s.title,
                  textAlign: TextAlign.center,
                  style: Brand.title(22, color: Colors.white)),
            ),
            const SizedBox(height: 12),
            Text(s.body,
                textAlign: TextAlign.center,
                style:
                    Brand.text(14, color: Colors.white).copyWith(height: 1.6)),
            const SizedBox(height: 16),
          ]),
        ),
      );
}

/// Satu baris di daftar Panduan Rexi.
class _Entry {
  const _Entry(this.icon, this.title, this.subtitle,
      {this.guides = const [], this.route, this.tab, this.locked});
  final IconData icon;
  final String title;
  final String subtitle;

  /// Panduan sorotan yang ditampilkan lagi.
  final List<GuideId> guides;

  /// Halaman yang dibuka, atau [tab] di Beranda.
  final String? route;
  final int? tab;

  /// Syarat bila belum terbuka.
  final String? locked;
}

/// Daftar semua panduan, dari Profil.
class GuideListPage extends ConsumerWidget {
  const GuideListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final persona = ref.watch(personaProvider).finalPersona;
    final builder =
        persona == PersonaType.builder || persona == PersonaType.achiever;
    final achiever = persona == PersonaType.achiever;
    final groups = <(String, List<_Entry>)>[
      (
        'Mulai',
        const [
          _Entry(Icons.waving_hand_outlined, 'Mengenal REXTRA',
              'Tiga tahap persona dan cara naik tahap',
              route: '/persona/perkenalan?ulang=1'),
          _Entry(Icons.home_outlined, 'Beranda', 'Menu utama dan navigasi',
              guides: [GuideId.beranda], tab: 0),
        ]
      ),
      (
        'Fitur',
        [
          const _Entry(Icons.school_outlined, 'Jejak Studi',
              'Pendidikan sekarang, riwayat, dan rencana',
              guides: [GuideId.jejakStudi], route: '/jejak-studi'),
          const _Entry(Icons.psychology_outlined, 'Kenali Diri',
              'RIASEC, Ikigai, dan hasil tes',
              guides: [GuideId.kenaliDiri], route: '/kenali'),
          const _Entry(Icons.search_rounded, 'Kamus Karier',
              'Mencari profesi dan membuka detailnya',
              guides: [GuideId.kamus, GuideId.profesi, GuideId.kecocokan],
              tab: 2),
          const _Entry(Icons.flag_outlined, 'Rencana Karier',
              'Menyusun tujuan dan langkah',
              guides: [GuideId.rencana, GuideId.roadmap],
              route: '/rencana-karier'),
          const _Entry(Icons.folder_outlined, 'Portofolio',
              'Mencatat dan membagikan pengalaman',
              guides: [GuideId.portofolio], tab: 1),
          const _Entry(Icons.insights_outlined, 'Pantau Kegiatan',
              'Mencari dan mencatat kegiatan',
              guides: [GuideId.kegiatan], tab: 3),
          const _Entry(Icons.calendar_month_outlined, 'Kalender',
              'Melihat tenggat kegiatanmu',
              guides: [GuideId.kalender], route: '/kalender'),
          _Entry(Icons.description_outlined, 'CV Generator',
              'Membuat draf CV dari datamu',
              guides: const [GuideId.cv, GuideId.cvBuat, GuideId.cvEdit],
              route: '/cv',
              locked: achiever ? null : 'Terbuka saat kamu menjadi Achiever'),
        ]
      ),
      (
        'Paket dan token',
        const [
          _Entry(Icons.workspace_premium_outlined, 'Memilih paket',
              'Durasi dan isi paket Rextra Club',
              guides: [GuideId.paket], route: '/club/plans'),
          _Entry(Icons.toll_outlined, 'Membeli token',
              'Kegunaan token dan cara membelinya',
              guides: [GuideId.token], route: '/token'),
          _Entry(Icons.payments_outlined, 'Ringkasan dan pembayaran',
              'Metode bayar, total, dan status'),
        ]
      ),
      (
        'Naik persona',
        [
          _Entry(Icons.stairs_outlined, 'Yang terbuka untuk Builder',
              'Uji Kecocokan Profesi dan target berikutnya',
              route: '/persona/naik/builder',
              locked: builder ? null : 'Terbuka saat kamu menjadi Builder'),
          _Entry(Icons.emoji_events_outlined, 'Yang terbuka untuk Achiever',
              'CV Generator dan persiapan melamar',
              route: '/persona/naik/achiever',
              locked: achiever ? null : 'Terbuka saat kamu menjadi Achiever'),
        ]
      ),
    ];

    return BrandHeroPage(
      title: 'Panduan Rexi',
      heading: 'Mau dengar cerita yang mana?',
      message: 'Pilih satu, kita jalan ke halamannya.',
      pose: RexiPose.sapa,
      onBack: () => popOrGo(context, '/home?tab=profile'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (title, entries) in groups) ...[
            Semantics(header: true, child: Text(title, style: Brand.title(16))),
            const SizedBox(height: 10),
            BrandCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                for (final (i, e) in entries.indexed) ...[
                  if (i > 0)
                    const Divider(height: 1, indent: 72, color: Brand.line),
                  _EntryRow(e, onTap: () => _open(context, ref, e)),
                ],
              ]),
            ),
            const SizedBox(height: 24),
          ],
          TextButton(
            onPressed: () => _showAll(context, ref),
            style: TextButton.styleFrom(
                foregroundColor: Brand.blue,
                minimumSize: const Size(48, 48),
                textStyle: Brand.text(14, weight: FontWeight.w600)),
            child: const Text('Tampilkan semua lagi'),
          ),
        ],
      ),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref, _Entry e) async {
    if (e.guides.isEmpty && e.route == null) {
      return _showPayment(context);
    }
    final store = ref.read(guideStoreProvider);
    await store.load();
    store.forget([
      for (final g in e.guides)
        for (final s in guideSteps[g]!) s.id
    ]).ignore();
    if (!context.mounted) return;
    final tab = e.tab;
    if (tab == null) {
      context.push(e.route!);
    } else if (context.canPop()) {
      ref.read(homeTabRequestProvider.notifier).state = tab;
      context.pop();
    } else {
      context.go(
          '/home?tab=${const ['', 'portofolio', 'kamus', 'kegiatan'][tab]}');
    }
  }

  Future<void> _showAll(BuildContext context, WidgetRef ref) async {
    final store = ref.read(guideStoreProvider);
    await store.load();
    store.forgetAll().ignore();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
          content: Text('Oke! Aku muncul lagi saat kamu membuka tiap '
              'halaman.')));
  }

  /// Halamannya hanya ada saat sedang membeli, jadi isinya dibaca di sini.
  void _showPayment(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.white,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        builder: (_) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                    header: true,
                    child: Text('Ringkasan dan pembayaran',
                        style: Brand.title(18))),
                const SizedBox(height: 4),
                Text('Setelah memilih paket atau token:',
                    style: Brand.text(14)),
                for (final (i, s) in [
                  ...guideSteps[GuideId.ringkasan]!,
                  ...guideSteps[GuideId.pembayaran]!
                ].indexed)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${i + 1}.',
                            style: Brand.title(15, color: Brand.blue)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.title, style: Brand.title(15)),
                              const SizedBox(height: 2),
                              Text(_offPage(s), style: Brand.text(14)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      );

  /// Di luar halamannya, tombol yang dimaksud harus disebut namanya.
  static String _offPage(GuideStep s) => s.id == 'pembayaran.cek'
      ? 'Kalau statusnya belum berubah, tekan "Cek status pembayaran".'
      : s.body;
}

class _EntryRow extends StatelessWidget {
  const _EntryRow(this.entry, {required this.onTap});
  final _Entry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final locked = entry.locked != null;
    return MergeSemantics(
      child: Semantics(
        button: !locked,
        enabled: !locked,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(Brand.cardRadius),
            onTap: locked ? null : onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                BrandIconTile(icon: entry.icon),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(entry.title,
                          style: Brand.text(15,
                              color: Brand.ink, weight: FontWeight.w600)),
                      Text(entry.locked ?? entry.subtitle,
                          style: Brand.text(13)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                    locked
                        ? Icons.lock_outline_rounded
                        : Icons.chevron_right_rounded,
                    size: locked ? 20 : 24,
                    color: locked ? Brand.body : Brand.blue),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
