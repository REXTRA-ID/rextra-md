import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'brand.dart';

/// Ada ruang untuk Rexi di samping teks. Di layar sempit atau teks besar,
/// ruang untuk teks lebih penting.
bool brandRoomy(BuildContext context) => brandWidth(context) >= 310;

/// Lebar layar dalam ukuran huruf normal: teks yang diperbesar mengurangi
/// ruang sama seperti layar yang lebih sempit.
double brandWidth(BuildContext context) =>
    MediaQuery.sizeOf(context).width /
    math.max(1, MediaQuery.textScalerOf(context).scale(1));

/// Pose Rexi yang dipakai aplikasi (assets/images/rexi).
enum RexiPose {
  sapa(0.988),
  ide(1.093),
  wisuda(0.902),
  tangga(1.014),
  laptop(1.188),
  peta(1.238),
  cari(1.038),
  kosong(1.557),
  bingung(0.926),
  menulis(1.036),
  dokumen(1.167),
  wajah(0.861),
  surat(1.073),
  terverifikasi(0.967),
  gagal(0.692),
  galat(0.925),
  aman(1.161),
  kunci(1.330),
  daftar(1.036),
  potensi(0.944),
  bintang(1.366),
  terhapus(1.027),
  tipeR(0.981),
  tipeI(1.060),
  tipeA(0.981),
  tipeS(0.979),
  tipeE(0.983),
  tipeC(1.090);

  const RexiPose(this.ratio);

  /// Lebar dibanding tinggi, supaya tempatnya sudah pas sebelum gambar dimuat.
  final double ratio;

  /// Medali punya papan nama di bawah, jadi tidak boleh tertutup lembar isi.
  bool get isMedal => name.startsWith('tipe');

  /// Medali GSM untuk satu huruf RIASEC, null bila hurufnya tidak dikenal.
  static RexiPose? riasec(String letter) =>
      values.where((p) => p.name == 'tipe$letter').firstOrNull;
}

/// Maskot. Hiasan, jadi tidak dibacakan pembaca layar. Melompat kecil saat
/// diketuk, dan tidak pernah bergerak terus-menerus.
class Rexi extends StatefulWidget {
  const Rexi(this.pose, {super.key, required this.height});
  final RexiPose pose;
  final double height;

  @override
  State<Rexi> createState() => _RexiState();
}

class _RexiState extends State<Rexi> with SingleTickerProviderStateMixin {
  late final _hop = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void dispose() {
    _hop.dispose();
    super.dispose();
  }

  void _jump() {
    if (MediaQuery.disableAnimationsOf(context)) return;
    _hop.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: GestureDetector(
        onTap: _jump,
        child: AnimatedBuilder(
          animation: _hop,
          builder: (_, child) {
            final t = _hop.value;
            return Transform.translate(
              offset: Offset(0, -math.sin(t * math.pi) * widget.height * 0.08),
              child: Transform.rotate(
                  angle: math.sin(t * math.pi * 2) * 0.05, child: child),
            );
          },
          child: Image.asset('assets/images/rexi/${widget.pose.name}.webp',
              width: widget.height * widget.pose.ratio,
              height: widget.height,
              fit: BoxFit.contain),
        ),
      ),
    );
  }
}

/// Muncul sekali dengan memudar dan naik sedikit. [order] memberi jeda
/// berurutan memakai satu animasi, jadi tidak ada timer yang tertinggal.
class Reveal extends StatelessWidget {
  const Reveal({super.key, this.order = 0, required this.child});
  final int order;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return Opacity(opacity: 1, child: child);
    }
    const run = 260;
    final wait = 45 * order.clamp(0, 6).toInt();
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: run + wait),
      curve: Interval(wait / (run + wait), 1, curve: Curves.easeOutCubic),
      builder: (_, v, child) => Opacity(
        opacity: v,
        child:
            Transform.translate(offset: Offset(0, 14 * (1 - v)), child: child),
      ),
      child: child,
    );
  }
}

/// Mengecil sedikit selama ditekan. Ketukannya tetap milik [child].
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child});
  final Widget child;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => _set(true),
        onPointerUp: (_) => _set(false),
        onPointerCancel: (_) => _set(false),
        child: AnimatedScale(
          scale: _down && !MediaQuery.disableAnimationsOf(context) ? 0.97 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      );
}

/// Kartu putih merek. Dengan [onTap] seluruh kartu bisa ditekan.
class BrandCard extends StatelessWidget {
  const BrandCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.color = Colors.white,
    this.gradient,
    this.radius = Brand.cardRadius,
    this.flat = false,
  });
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Gradient? gradient;
  final double radius;

  /// Tanpa bayangan, untuk kartu berwarna di dalam halaman.
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    final card = DecoratedBox(
      decoration: BoxDecoration(
          borderRadius: r,
          color: gradient == null ? color : null,
          gradient: gradient,
          boxShadow: flat ? null : Brand.shadow),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: r,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
    return onTap == null ? card : Pressable(child: card);
  }
}

/// Wadah ikon di dalam kartu.
class BrandIconTile extends StatelessWidget {
  const BrandIconTile({super.key, this.icon, this.child, this.size = 44});
  final IconData? icon;
  final Widget? child;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: Brand.tint,
            borderRadius: BorderRadius.circular(size * 0.32)),
        child: child ?? Icon(icon, size: size * 0.52, color: Brand.blue),
      );
}

/// Rexi, judul, penjelasan, dan aksi untuk keadaan kosong atau gagal.
class RexiMessage extends StatelessWidget {
  const RexiMessage({
    super.key,
    required this.pose,
    required this.title,
    required this.message,
    this.action,
  });
  final RexiPose pose;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Rexi(pose, height: 140),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: Brand.title(18)),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center, style: Brand.text(14)),
          if (action != null) ...[const SizedBox(height: 20), action!],
        ],
      );
}

/// Gradasi biru dengan supergraphic GSM. Gradasi dilukis lebih dulu supaya
/// tidak pernah kosong selama gambar dimuat.
class BrandBackdrop extends StatelessWidget {
  const BrandBackdrop(
      {super.key,
      this.alignment = Alignment.topCenter,
      this.wideText = false,
      this.glow = false});
  final Alignment alignment;

  /// Teks memenuhi lebar kepala, jadi sisi kanan ikut digelapkan.
  final bool wideText;

  /// Cahaya di kanan atas, bila teksnya hanya di kiri.
  final bool glow;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: DecoratedBox(
          decoration: const BoxDecoration(gradient: Brand.bar),
          child: Stack(fit: StackFit.expand, children: [
            Image.asset('assets/images/brand/latar.webp',
                fit: BoxFit.cover, alignment: alignment),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    const Color(0xE60046E6),
                    Color(wideText ? 0xD90050F0 : 0xD90052F5),
                    Color(wideText ? 0xE60057F0 : 0x0011A9EE),
                  ],
                  stops: const [0, 0.55, 1],
                ),
              ),
            ),
            // Cahaya biru muda di kanan atas, jauh dari teks kiri.
            if (glow)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(1, -0.55),
                    radius: 0.52,
                    colors: [Color(0xCC20B8F0), Color(0x0020B8F0)],
                  ),
                ),
              ),
          ]),
        ),
      );
}

/// App bar semua halaman: gradasi merek, lalu lengkung lembar terang yang
/// menyambung ke isi. Tanpa [title] yang tampil logo REXTRA.
class BrandAppBar extends StatelessWidget implements PreferredSizeWidget {
  const BrandAppBar({
    super.key,
    this.title,
    this.onBack,
    this.backIcon = Icons.arrow_back_ios_new_rounded,
    this.backTooltip = 'Kembali',
    this.sheet = true,
  });

  final String? title;
  final VoidCallback? onBack;
  final IconData backIcon;
  final String backTooltip;

  /// Matikan di halaman yang punya gambar latar sendiri.
  final bool sheet;

  static const _curve = 22.0;

  @override
  Size get preferredSize =>
      Size.fromHeight(kToolbarHeight + (sheet ? _curve : 0));

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: Brand.blue,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      automaticallyImplyLeading: false,
      flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(gradient: Brand.bar),
          child: SizedBox.expand()),
      leading: onBack == null
          ? null
          : IconButton(
              tooltip: backTooltip,
              icon: Icon(backIcon, size: 20, color: Colors.white),
              onPressed: onBack,
            ),
      title: title != null
          ? FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(title!, style: Brand.title(18, color: Colors.white)),
            )
          : const BrandLogo(),
      bottom: sheet
          ? PreferredSize(
              preferredSize: const Size.fromHeight(_curve),
              child: Container(
                height: _curve,
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(_curve)),
                ),
              ),
            )
          : null,
    );
  }
}

/// Logo putih untuk latar biru.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.height = 18});
  final double height;

  @override
  Widget build(BuildContext context) =>
      Image.asset('assets/images/design2025/rextra_white.png',
          height: height, semanticLabel: 'REXTRA');
}

/// Halaman tab utama: kepala biru yang tetap di tempat, lalu isi di atas
/// lembar terang.
class BrandTabPage extends StatelessWidget {
  const BrandTabPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.pose,
    required this.child,
    this.below,
    this.onBack,
  });
  final String title;
  final String subtitle;
  final RexiPose pose;
  final Widget child;

  /// Isian yang ikut menempel di kepala, misalnya pencarian.
  final Widget? below;

  /// Untuk halaman yang dibuka dari halaman lain, bukan tab.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final roomy = brandRoomy(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Stack(children: [
        Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 320,
            child:
                BrandBackdrop(wideText: !roomy || below != null, glow: roomy)),
        SafeArea(
          bottom: false,
          child: Column(children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                  minHeight: roomy ? 116 : 0, minWidth: double.infinity),
              child: Stack(
                  alignment: Alignment.centerLeft,
                  clipBehavior: Clip.none,
                  children: [
                    if (roomy)
                      Positioned(
                        right: 12,
                        bottom: below == null ? -14 : -4,
                        child: Reveal(order: 1, child: Rexi(pose, height: 118)),
                      ),
                    if (onBack != null)
                      Positioned(
                          left: 4, top: 6, child: _WhiteBack(onTap: onBack!)),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                          20, onBack == null ? 16 : 56, roomy ? 164 : 20, 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(title,
                                style: Brand.title(22, color: Colors.white)),
                          ),
                          if (roomy) ...[
                            const SizedBox(height: 4),
                            Text(subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Brand.text(13, color: Colors.white)),
                          ],
                        ],
                      ),
                    ),
                  ]),
            ),
            if (below != null)
              Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                  child: below),
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(Brand.sheetRadius)),
                child: ColoredBox(
                    color: Brand.canvas, child: Reveal(child: child)),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Halaman dengan kepala biru yang ikut tergulir: judul dan Rexi di atas,
/// isi di lembar terang yang menutup sisa layar. Isinya dibangun
/// utuh (bukan daftar malas) supaya semua kolom formulir ikut divalidasi.
class BrandHeroPage extends StatelessWidget {
  const BrandHeroPage({
    super.key,
    required this.heading,
    required this.pose,
    required this.child,
    this.title,
    this.message,
    this.onBack,
    this.bottom,
    this.onRefresh,
  });

  /// Judul di baris atas; tanpa ini yang tampil logo REXTRA.
  final String? title;
  final String heading;
  final String? message;
  final RexiPose pose;
  final VoidCallback? onBack;
  final Widget child;

  /// Aksi yang menempel di bawah layar.
  final Widget? bottom;

  /// Tarik ke bawah untuk memuat ulang.
  final RefreshCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final roomy = brandRoomy(context);
    final rexi = math.min(pose.isMedal ? 114.0 : 128.0, 148 / pose.ratio);
    // Teks besar membuat kepala lebih tinggi, jadi birunya ikut memanjang.
    // Di bawah lembar warnanya sama dengan halaman, sehingga lembar cukup
    // menutup sisa biru itu.
    final blue = roomy ? 360.0 : 640.0;
    return Scaffold(
      bottomNavigationBar: bottom == null
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 10, 24, 16),
                  child: bottom),
            ),
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Stack(children: [
          Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: blue,
              child: BrandBackdrop(wideText: !roomy, glow: roomy)),
          SafeArea(
            bottom: false,
            child: Column(children: [
              _HeroBar(title: title, onBack: onBack),
              Expanded(
                child: _refreshable(SingleChildScrollView(
                  physics: onRefresh == null
                      ? const ClampingScrollPhysics()
                      : const AlwaysScrollableScrollPhysics(
                          parent: ClampingScrollPhysics()),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.centerLeft,
                        children: [
                          if (roomy)
                            Positioned(
                              right: 14,
                              bottom: pose.isMedal ? 14 : -12,
                              child: Reveal(
                                  order: 1, child: Rexi(pose, height: rexi)),
                            ),
                          ConstrainedBox(
                            constraints:
                                BoxConstraints(minHeight: roomy ? 134 : 0),
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(24, 8,
                                  roomy ? rexi * pose.ratio + 26 : 24, 22),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Semantics(
                                    header: true,
                                    child: Text(heading,
                                        style: Brand.title(22,
                                            color: Colors.white)),
                                  ),
                                  if (message != null) ...[
                                    const SizedBox(height: 6),
                                    Text(message!,
                                        style: Brand.text(13,
                                            color: Colors.white)),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      Container(
                        constraints: BoxConstraints(minHeight: blue - 100),
                        decoration: const BoxDecoration(
                          color: Brand.canvas,
                          borderRadius: BorderRadius.vertical(
                              top: Radius.circular(Brand.sheetRadius)),
                        ),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                              24,
                              28,
                              24,
                              28 +
                                  (bottom == null
                                      ? MediaQuery.paddingOf(context).bottom
                                      : 0)),
                          child: Reveal(child: child),
                        ),
                      ),
                    ],
                  ),
                )),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _refreshable(Widget list) => onRefresh == null
      ? list
      : RefreshIndicator(onRefresh: onRefresh!, child: list);
}

class _HeroBar extends StatelessWidget {
  const _HeroBar({this.title, this.onBack});
  final String? title;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: kToolbarHeight,
        child: Stack(alignment: Alignment.center, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 56),
            child: title == null
                ? const BrandLogo()
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(title!,
                        style: Brand.title(18, color: Colors.white))),
          ),
          if (onBack != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 4),
                child: _WhiteBack(onTap: onBack!),
              ),
            ),
        ]),
      );
}

class _WhiteBack extends StatelessWidget {
  const _WhiteBack({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Kembali',
        icon: const Icon(Icons.arrow_back_ios_new_rounded,
            size: 20, color: Colors.white),
        onPressed: onTap,
      );
}
