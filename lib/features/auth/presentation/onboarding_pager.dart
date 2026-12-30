import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';

/// Onboarding: Rexi di panggung biru, teks di bawahnya,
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
    // Layar pendek: area Rexi mengecil supaya teks dan tombol muat.
    final compact = size.height < 700;
    final heroArea = size.height * (compact ? 0.46 : 0.58);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            const Positioned.fill(child: _Backdrop()),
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
                        heroAreaHeight: heroArea - topInset,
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
                                _OnboardingButton(
                                  filled: true,
                                  label: 'Masuk',
                                  onPressed: () => context.go('/login'),
                                ),
                                const SizedBox(height: 10),
                                _OnboardingButton(
                                  filled: false,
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

/// Satu gradasi mulus dari atas sampai bawah: biru merek di belakang teks,
/// sian di ujung bawah, dan cahaya lembut di belakang Rexi.
class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Brand.blue, Color(0xFF0463FA), Color(0xFF20D4E2)],
            stops: [0, 0.76, 1],
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.26),
              radius: 0.72,
              colors: [Color(0xB37CD4FF), Color(0x4D4DB4FF), Color(0x004DB4FF)],
              stops: [0, 0.5, 1],
            ),
          ),
        ),
      );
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
            style: Brand.title(22, color: Colors.white),
          ),
          const SizedBox(height: 12),
          Text(
            slide.body,
            textAlign: TextAlign.center,
            style: Brand.text(14, color: Colors.white).copyWith(height: 1.6),
          ),
          const SizedBox(height: 22),
          _Dots(current: index, total: _slides.length),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// Di atas biru, tombol utama putih supaya tidak menyatu dengan latar.
class _OnboardingButton extends StatelessWidget {
  const _OnboardingButton(
      {required this.label, required this.filled, required this.onPressed});
  final String label;
  final bool filled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: filled ? Colors.white : Brand.blue,
          foregroundColor: filled ? Brand.blue : Colors.white,
          minimumSize: const Size.fromHeight(50),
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
              color: active ? Colors.white : const Color(0x80FFFFFF),
              borderRadius: BorderRadius.circular(8),
            ),
          );
        }),
      ),
    );
  }
}
