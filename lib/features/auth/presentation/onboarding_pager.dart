import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

/// Onboarding sesuai desain REXTRA NEW 2025: latar gradien biru-cyan,
/// ilustrasi di atas, panel lengkung berisi teks, tombol Masuk/Daftar hanya
/// di halaman terakhir.
class OnboardingPager extends StatefulWidget {
  const OnboardingPager({super.key});

  @override
  State<OnboardingPager> createState() => _OnboardingPagerState();
}

class _Slide {
  final String title, body;
  const _Slide(this.title, this.body);
}

const _slides = [
  _Slide(
    'Buat rencana karir yang mudah dan praktis',
    'Rencanakan tujuan karir kamu dengan lebih jelas dan terarah menggunakan teknologi AI dari REXTRA yang terpersonalisasi.',
  ),
  _Slide(
    'Catat kegiatan yang mendukung capaian karir',
    'Catat semua kegiatan yang mendukung tujuan karir kamu dan dapatkan rekomendasi kegiatan yang relevan.',
  ),
  _Slide(
    'Tingkatkan Peluang Lolos Seleksi Rekrutmen Kerja',
    'Persiapkan CV terbaik, latihan interview, dan mentoring dari para expert untuk meningkatkan peluang lolos seleksi.',
  ),
];

const _blue = Color(0xFF0057FF);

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
        body: DecoratedBox(
          decoration: BoxDecoration(
            // Area atas sudah terang tepat di lengkungan, supaya panel biru
            // tua di bawahnya terlihat jelas (seperti desain).
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: const [Color(0xFF015DFC), Color(0xFF129AF0)],
              stops: [0, ((panelTop + arcDepth) / size.height).clamp(0.0, 1.0)],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                top: panelTop,
                left: 0,
                right: 0,
                bottom: 0,
                child: ClipPath(
                  clipper: _ArcTopClipper(depth: arcDepth),
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [_blue, Color(0xFF20D4E2)],
                      ),
                    ),
                  ),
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
                          heroHeight: size.height * (compact ? 0.2 : 0.25),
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
                                  _OnboardingButton(
                                    label: 'Masuk',
                                    filled: true,
                                    onPressed: () => context.go('/login'),
                                  ),
                                  const SizedBox(height: 10),
                                  _OnboardingButton(
                                    label: 'Daftar',
                                    filled: false,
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
      ),
    );
  }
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
              alignment: const Alignment(0, -0.15),
              child: Image.asset(
                'assets/images/design2025/onboarding_hero.png',
                height: heroHeight,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            slide.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              height: 1.45,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            slide.body,
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 14, height: 1.65, color: Colors.white),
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

class _OnboardingButton extends StatelessWidget {
  const _OnboardingButton(
      {required this.label, required this.filled, required this.onPressed});
  final String label;
  final bool filled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        elevation: 0,
        backgroundColor: filled ? _blue : Colors.white,
        foregroundColor: filled ? Colors.white : _blue,
        minimumSize: const Size.fromHeight(46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(
            fontFamily: 'Poppins', fontSize: 14, fontWeight: FontWeight.w500),
      ),
      child: Text(label),
    );
  }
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
            width: active ? 48 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
          );
        }),
      ),
    );
  }
}
