import 'package:flutter/material.dart';

import '../../../core/brand/brand.dart';
import 'package:flutter/services.dart';

import '../../auth/presentation/widgets/auth_kit.dart';

/// Latar halaman Kenali Diri: abu kebiruan tipis supaya kartu putih
/// terlihat terangkat.
const kenaliCanvas = Brand.canvas;

/// Garis tepi kartu putih.
const kenaliCardLine = Color(0xFFE4E7EE);

const kenaliText = TextStyle(fontFamily: 'Poppins', color: AuthColors.ink);

/// Bayangan lembut untuk kartu di atas [kenaliCanvas].
const kenaliShadow = [
  BoxShadow(color: Color(0x14102A5C), blurRadius: 18, offset: Offset(0, 6)),
];

/// Kepala bergradasi biru-sian (sama dengan Beranda dan Kamus Karier).
/// Baris atas berisi tombol kembali dan judul; [children] tampil di bawahnya.
/// Gradasi setinggi [gradientHeight] dari bawah status bar, jadi kartu yang
/// diletakkan terakhir di [children] akan menumpang separuh di tepinya.
class KenaliHero extends StatelessWidget {
  const KenaliHero({
    super.key,
    required this.onBack,
    required this.gradientHeight,
    required this.children,
    this.title = 'Kenali Diri',
  });

  final VoidCallback onBack;
  final double gradientHeight;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: top + gradientHeight,
            child: const ClipRRect(
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    // Sian dikumpulkan di pojok kanan bawah (tertutup
                    // kartu) supaya teks putih di kiri tetap terbaca.
                    colors: [
                      Color(0xFF015DFC),
                      Color(0xFF0A7BF0),
                      Color(0xFF20D4E2)
                    ],
                    stops: [0, 0.6, 1],
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned(right: -70, top: -50, child: _Glow(220)),
                    Positioned(left: -60, bottom: -70, child: _Glow(170)),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(top: top),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 56,
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Kembali',
                        onPressed: onBack,
                        icon: const Icon(Icons.arrow_back_ios_new_rounded,
                            color: Colors.white, size: 20),
                      ),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(title,
                              textAlign: TextAlign.center,
                              style: kenaliText.copyWith(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700)),
                        ),
                      ),
                      const SizedBox(width: 48),
                    ],
                  ),
                ),
                ...children,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow(this.size);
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
            Colors.white.withValues(alpha: 0.28),
            Colors.white.withValues(alpha: 0),
          ]),
        ),
      ),
    );
  }
}

/// Judul tagline di kepala: putih, dua baris, kontras cukup di atas gradasi
/// bagian kiri yang lebih gelap.
class KenaliTagline extends StatelessWidget {
  const KenaliTagline(
      {super.key, required this.title, this.subtitle, this.eyebrow});
  final String title;

  /// Label kecil di atas judul, misalnya "Subtest 1".
  final String? eyebrow;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (eyebrow != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
              ),
              child: Text(eyebrow!,
                  style: kenaliText.copyWith(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 8),
          ],
          Text(title,
              style: kenaliText.copyWith(
                  color: Colors.white,
                  fontSize: 22,
                  height: 1.3,
                  fontWeight: FontWeight.w700)),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(subtitle!,
                style: kenaliText.copyWith(
                    color: Colors.white.withValues(alpha: 0.92),
                    fontSize: 13.5,
                    height: 1.45)),
          ],
        ],
      ),
    );
  }
}
