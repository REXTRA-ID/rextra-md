import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../../core/utils/rupiah.dart';
import '../../club/data/club_repository.dart';
import '../../club/presentation/membership_widgets.dart';
import '../../persona/domain/persona_models.dart';
import '../data/home_repository.dart';

/// Kepala Beranda: sapaan, nama, poin, dan Rexi di atas gradasi merek. Ikut
/// tergulir bersama isi; Rexi turun lebih lambat di belakang lembar.
class HomeHero extends StatelessWidget {
  const HomeHero({
    super.key,
    required this.summary,
    required this.loading,
    required this.scroll,
    required this.onPoints,
  });
  final HomeSummary summary;
  final bool loading;
  final ValueNotifier<double> scroll;
  final VoidCallback onPoints;

  @override
  Widget build(BuildContext context) {
    final roomy = brandRoomy(context);
    final still = MediaQuery.disableAnimationsOf(context);
    return Stack(
      key: const Key('home-header'),
      clipBehavior: Clip.hardEdge,
      children: [
        Positioned.fill(
            child: BrandBackdrop(
                alignment: Alignment.bottomCenter, wideText: !roomy)),
        if (roomy)
          Positioned(
            right: -10,
            bottom: 4,
            child: ValueListenableBuilder<double>(
              valueListenable: scroll,
              builder: (_, y, child) => Transform.translate(
                  offset: Offset(0, still ? 0 : y.clamp(0, 260) * 0.22),
                  child: child),
              child: const Reveal(
                  order: 2, child: Rexi(RexiPose.sapa, height: 186)),
            ),
          ),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 64),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      const BrandLogo(),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: summary.poin == null
                              ? const SizedBox.shrink()
                              : _PointsPill(
                                  points: summary.poin!, onTap: onPoints),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                ConstrainedBox(
                  constraints: BoxConstraints(
                      minHeight: roomy ? 104 : 0,
                      maxWidth: roomy
                          ? MediaQuery.sizeOf(context).width * 0.52
                          : double.infinity),
                  child: Reveal(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${greetingAt(DateTime.now())},',
                            style: Brand.text(15, color: Colors.white)),
                        const SizedBox(height: 2),
                        _FittedName(
                            summary.name ?? (loading ? '' : 'Sobat Rextra')),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Lengkung awal lembar isi, menutup kaki Rexi.
        const Positioned(
          left: 0,
          right: 0,
          bottom: -1,
          height: Brand.sheetRadius,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Brand.canvas,
              borderRadius: BorderRadius.vertical(
                  top: Radius.circular(Brand.sheetRadius)),
            ),
          ),
        ),
      ],
    );
  }
}

/// Nama di kepala: mengecil bila perlu supaya kata panjang tidak terpotong di
/// tengah.
class _FittedName extends StatelessWidget {
  const _FittedName(this.name);
  final String name;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final scaler = MediaQuery.textScalerOf(context);
        double widest(double size) => name.split(' ').fold(0, (w, word) {
              final p = TextPainter(
                  text: TextSpan(text: word, style: Brand.title(size)),
                  textScaler: scaler,
                  textDirection: TextDirection.ltr)
                ..layout();
              final width = p.width;
              p.dispose();
              return width > w ? width : w;
            });
        var size = 28.0;
        while (size > 20 && widest(size) > box.maxWidth) {
          size -= 2;
        }
        return Text(name,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: Brand.title(size, color: Colors.white));
      });
}

class _PointsPill extends StatelessWidget {
  const _PointsPill({required this.points, required this.onTap});
  final int points;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: '${thousands(points)} poin. Buka Hadiah',
        excludeSemantics: true,
        onTap: onTap,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(99),
          // Area ketuk 48, pilnya sendiri lebih pendek.
          child: Center(
            widthFactor: 1,
            child: Container(
              padding: const EdgeInsets.fromLTRB(8, 5, 12, 5),
              decoration: BoxDecoration(
                  color: const Color(0x59070874),
                  borderRadius: BorderRadius.circular(99)),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Image.asset('assets/images/brand/koin.webp',
                      width: 18, height: 18),
                  const SizedBox(width: 6),
                  Text('${thousands(points)} poin',
                      style: Brand.text(13,
                          color: Colors.white, weight: FontWeight.w600)),
                ]),
              ),
            ),
          ),
        ),
      );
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

class HomeProfileCard extends StatelessWidget {
  const HomeProfileCard({
    super.key,
    required this.persona,
    required this.onTap,
    this.membership,
    this.photo,
    this.tokens,
  });
  final MembershipStatus? membership;

  /// Saldo Token Rextra; null (belum atau gagal dimuat) tidak ditampilkan.
  final int? tokens;
  final Uint8List? photo;
  final PersonaType? persona;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final badge = persona == null ? null : _personaBadge(persona!);
    // Kartu berlatar warna paket membership dengan teks putih (kontras
    // ≥4,5:1 di semua paket); kartu putih berbingkai netral bila belum ada.
    final onPlan = membership != null;
    final frame = onPlan
        ? planStyle(membership!.planName).bar
        : const [Brand.line, Brand.line];
    final fg = onPlan ? Colors.white : Brand.ink;
    final sub = onPlan ? Colors.white : Brand.body;
    return Container(
      key: const Key('profile-card-frame'),
      padding: EdgeInsets.all(onPlan ? 0 : 1),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Brand.cardRadius),
        boxShadow: Brand.shadow,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: frame,
        ),
      ),
      child: Material(
        color: onPlan ? Colors.transparent : Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
                onPlan ? Brand.cardRadius : Brand.cardRadius - 1)),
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
                    child: MembershipAvatar(status: membership, photo: photo),
                  )
                else
                  MembershipAvatar(status: membership, photo: photo),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Profil kamu',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: fg)),
                      if (badge != null ||
                          membership != null ||
                          tokens != null) ...[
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
                                  Flexible(
                                      child: Text(badge.label,
                                          style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                              color: sub))),
                                ],
                              ),
                            if (membership != null)
                              MembershipPlanTag(
                                  status: membership!, color: sub),
                            if (tokens != null)
                              Row(
                                key: const Key('home-tokens'),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const TokenIcon(size: 16),
                                  const SizedBox(width: 4),
                                  Flexible(
                                      child: Text(
                                          '${thousands(tokens!)} Token Rextra',
                                          style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: sub))),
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

class HomeSearch extends StatelessWidget {
  const HomeSearch({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Cari kegiatan',
        excludeSemantics: true,
        onTap: onTap,
        child: BrandCard(
          key: const Key('home-search'),
          onTap: onTap,
          radius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              const Icon(Icons.search_rounded, color: Brand.blue, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Cari magang, lomba, atau kursus',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Brand.text(14)),
              ),
            ],
          ),
        ),
      );
}

typedef HomeMenuEntry = ({String label, String image, VoidCallback onTap});

/// Empat menu Beranda: sebaris, atau dua kolom di layar sempit dan teks besar
/// supaya labelnya tetap utuh.
class HomeMenu extends StatelessWidget {
  const HomeMenu({super.key, required this.items});
  final List<HomeMenuEntry> items;

  @override
  Widget build(BuildContext context) {
    if (brandRoomy(context)) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final e in items) Expanded(child: _tile(e)),
        ]),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(children: [
        for (var i = 0; i < items.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _tile(items[i])),
            const SizedBox(width: 12),
            Expanded(child: _tile(items[i + 1])),
          ]),
        ],
      ]),
    );
  }

  Widget _tile(HomeMenuEntry e) => Semantics(
        button: true,
        label: e.label,
        excludeSemantics: true,
        onTap: e.onTap,
        child: Pressable(
          child: InkWell(
            onTap: e.onTap,
            borderRadius: BorderRadius.circular(22),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
              child: Column(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: Brand.shadow,
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Colors.white, Color(0xFFDDEBFF)],
                      ),
                    ),
                    child: Image.asset(e.image),
                  ),
                  const SizedBox(height: 8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(e.label,
                        style: Brand.text(13,
                            color: Brand.ink, weight: FontWeight.w500)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

/// Ajakan ke katalog kegiatan. Sengaja terang supaya kartu tujuan di atasnya
/// tetap satu-satunya ajakan utama.
class ExploreBanner extends StatelessWidget {
  const ExploreBanner({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final roomy = brandRoomy(context);
    return Semantics(
      button: true,
      label: 'REXTRA Eksplorasi. Temukan magang, lomba, dan pelatihan '
          'untukmu. Lihat kegiatan',
      excludeSemantics: true,
      onTap: onTap,
      child: BrandCard(
        key: const Key('home-eksplorasi-banner'),
        onTap: onTap,
        flat: true,
        radius: 26,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Brand.ice, Color(0xFFCFE4FF)],
        ),
        padding: const EdgeInsets.fromLTRB(20, 18, 12, 18),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('REXTRA Eksplorasi', style: Brand.title(17)),
                  const SizedBox(height: 4),
                  Text('Temukan magang, lomba, dan pelatihan untukmu.',
                      style: Brand.text(13)),
                  const SizedBox(height: 10),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Flexible(
                      child: Text('Lihat kegiatan',
                          style: Brand.text(14,
                              color: const Color(0xFF0046CC),
                              weight: FontWeight.w600)),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.arrow_forward_rounded,
                        size: 18, color: Color(0xFF0046CC)),
                  ]),
                ],
              ),
            ),
            if (roomy) ...[
              const SizedBox(width: 8),
              const Rexi(RexiPose.peta, height: 104),
            ],
          ],
        ),
      ),
    );
  }
}
