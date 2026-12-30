import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import 'widgets/auth_kit.dart';

/// Onboarding: Rexi di panggung biru, teks di lembar terang yang melengkung,
/// tombol Masuk/Daftar hanya di halaman terakhir. Arah desain di DESIGN.md.
class OnboardingPager extends StatefulWidget {
  const OnboardingPager({super.key});

  @override
  State<OnboardingPager> createState() => _OnboardingPagerState();
}

class _Slide {
  final RexiPose pose;
  final String title, body;
  const _Slide(this.pose, this.title, this.body);
}

const _slides = [
  _Slide(
    RexiPose.peta,
    'Buat rencana karier yang mudah dan praktis',
    'Rencanakan tujuan karier kamu dengan lebih jelas dan terarah menggunakan teknologi AI dari REXTRA yang terpersonalisasi.',
  ),
  _Slide(
    RexiPose.dokumen,
    'Catat kegiatan yang mendukung capaian karier',
    'Catat semua kegiatan yang mendukung tujuan karier kamu dan dapatkan rekomendasi kegiatan yang relevan.',
  ),
  _Slide(
    RexiPose.laptop,
    'Tingkatkan Peluang Lolos Seleksi Rekrutmen Kerja',
    'Persiapkan CV terbaik, latihan interview, dan mentoring dari para expert untuk meningkatkan peluang lolos seleksi.',
  ),
];

class _OnboardingPagerState extends State<OnboardingPager> {
  final _controller = PageController();
  int _index = 0;
  Timer? _autoSlideTimer;

  bool get _isLast => _index == _slides.length - 1;

  @override
  void initState() {
    super.initState();
    // Geser otomatis, berhenti di halaman terakhir supaya tombol Masuk/Daftar
    // tidak hilang lagi.
    _autoSlideTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!_controller.hasClients || _isLast) return;
      _controller.animateToPage(
        _index + 1,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _autoSlideTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final topInset = MediaQuery.paddingOf(context).top;
    // Panel lengkung mulai sedikit di atas tengah layar (desain: ~53%).
    // Layar pendek: panel dinaikkan supaya teks dan tombol muat tanpa gulir.
    final compact = size.height < 700;
    final panelTop = size.height * (compact ? 0.40 : 0.53);
    final arcDepth = size.width * (compact ? 0.12 : 0.17);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: panelTop + arcDepth,
              child: const _Stage(),
            ),
            Positioned(
              top: panelTop,
              left: 0,
              right: 0,
              bottom: 0,
              child: ClipPath(
                clipper: _ArcTopClipper(depth: arcDepth),
                child: const ColoredBox(color: Brand.canvas),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: PageView.builder(
                      controller: _controller,
                      itemCount: _slides.length,
                      onPageChanged: (i) => setState(() => _index = i),
                      itemBuilder: (_, i) => _SlideView(
                        slide: _slides[i],
                        index: i,
                        // Ilustrasi di area atas, teks mulai tepat di bawah
                        // titik terdalam lengkungan.
                        heroAreaHeight: panelTop + arcDepth - topInset,
                        heroHeight: size.height * (compact ? 0.22 : 0.29),
                      ),
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 250),
                    child: _isLast
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(22, 12, 22, 0),
                            child: Column(
                              children: [
                                AuthPrimaryButton(
                                  label: 'Masuk',
                                  onPressed: () => context.go('/login'),
                                ),
                                const SizedBox(height: 10),
                                _SecondaryButton(
                                  label: 'Daftar',
                                  onPressed: () => context.go('/register'),
                                ),
                              ],
                            ),
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Gradasi merek yang makin terang ke bawah, dengan cahaya lembut di
/// belakang Rexi supaya badannya yang biru lepas dari latar.
class _Stage extends StatelessWidget {
  const _Stage();

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Brand.blue, Color(0xFF20B8F0)],
            ),
          ),
        ),
        Opacity(
          opacity: 0.35,
          child: Image.asset('assets/images/brand/latar.webp',
              fit: BoxFit.cover, excludeFromSemantics: true),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, 0.25),
              radius: 0.62,
              colors: [Color(0xB3E0F6FF), Color(0x00E0F6FF)],
            ),
          ),
        ),
      ]);
}

class _SlideView extends StatelessWidget {
  const _SlideView({
    required this.slide,
    required this.index,
    required this.heroAreaHeight,
    required this.heroHeight,
  });
  final _Slide slide;
  final int index;
  final double heroAreaHeight;
  final double heroHeight;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        children: [
          SizedBox(
            height: heroAreaHeight,
            child: Align(
              alignment: const Alignment(0, 0.45),
              child: Rexi(slide.pose, height: heroHeight),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            slide.title,
            textAlign: TextAlign.center,
            style: Brand.title(22),
          ),
          const SizedBox(height: 12),
          Text(
            slide.body,
            textAlign: TextAlign.center,
            style: Brand.text(14).copyWith(height: 1.6),
          ),
          const SizedBox(height: 22),
          _Dots(current: index, total: _slides.length),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// Tepi atas panel melengkung ke bawah di tengah (bentuk mangkuk).
class _ArcTopClipper extends CustomClipper<Path> {
  const _ArcTopClipper({required this.depth});
  final double depth;

  @override
  Path getClip(Size size) => Path()
    ..moveTo(0, 0)
    ..quadraticBezierTo(size.width / 2, depth * 2, size.width, 0)
    ..lineTo(size.width, size.height)
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldReclip(_ArcTopClipper old) => old.depth != depth;
}

class _SecondaryButton extends StatelessWidget {
  const _SecondaryButton({required this.label, required this.onPressed});
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: Brand.blue,
          backgroundColor: Colors.white,
          side: const BorderSide(color: Brand.line),
          minimumSize: const Size.fromHeight(48),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          textStyle: Brand.text(15, weight: FontWeight.w600),
        ),
        child: Text(label),
      );
}

class _Dots extends StatelessWidget {
  final int current, total;
  const _Dots({required this.current, required this.total});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Halaman ${current + 1} dari $total',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(total, (i) {
          final active = i == current;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: active ? 32 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: active ? Brand.blue : const Color(0xFFB9CFF5),
              borderRadius: BorderRadius.circular(8),
            ),
          );
        }),
      ),
    );
  }
}
