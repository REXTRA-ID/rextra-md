import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/brand/brand.dart';
import '../../../../core/brand/brand_widgets.dart';
import '../splash_page.dart' show SplashLoopsPainter;

/// Gradasi mulus tanpa lapisan: sian di belakang Rexi dan di bawah, biru
/// hanya di belakang teks ([textTop], 0–1) supaya teks putih terbaca.
class BrandSky extends StatelessWidget {
  const BrandSky(
      {super.key,
      this.textTop = 0.6,
      this.textBottom = 0.76,
      this.lowerLoop = true});
  final double textTop;

  /// Batas bawah teks (0–1); sesudahnya biru berganti sian.
  final double textBottom;

  /// Matikan bila ada tombol di bawah.
  final bool lowerLoop;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: const [
              Color(0xFF0A78FA),
              Color(0xFF27C3F0),
              _textBlue,
              _textBlue,
              Color(0xFF20D4E2),
            ],
            stops: [0, textTop * 0.58, textTop, textBottom, 1],
          ),
        ),
        child: CustomPaint(
            painter: _CirclesPainter(
                lowerLoop: lowerLoop, lowerDisc: textBottom < 0.8),
            child: const SizedBox.expand()),
      );
}

const _textBlue = Color(0xFF0868FB);

/// Lingkaran lembut dan garis spiral (sama dengan splash), diam, dan tidak
/// ada yang melintas di belakang teks.
class _CirclesPainter extends CustomPainter {
  const _CirclesPainter({required this.lowerLoop, required this.lowerDisc});
  final bool lowerLoop;
  final bool lowerDisc;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    void disc(double x, double y, double r, double alpha) => canvas.drawCircle(
        Offset(w * x, h * y),
        w * r,
        Paint()..color = Colors.white.withValues(alpha: alpha));
    disc(0.12, 0.05, 0.42, 0.10);
    disc(0.98, 0.24, 0.30, 0.12);
    disc(0.10, 0.38, 0.16, 0.14);
    if (lowerDisc) disc(0.94, 0.97, 0.30, 0.14);

    void loop(double x, double radius, double progress, double alpha) =>
        canvas.drawPath(
            SplashLoopsPainter.segment(size, x, radius, progress),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeCap = StrokeCap.round
              ..strokeWidth = 2
              ..color = Colors.white.withValues(alpha: alpha));
    loop(0.88, 24, 0.76, 0.40);
    if (lowerLoop) loop(0.10, 20, 0.16, 0.40);
  }

  @override
  bool shouldRepaint(_CirclesPainter old) =>
      old.lowerLoop != lowerLoop || old.lowerDisc != lowerDisc;
}

/// Panggung langit dengan Rexi besar, lalu lembar terang. Untuk momen
/// singkat (perkenalan, hasil persona), bukan halaman isi.
class RexiStagePage extends StatelessWidget {
  const RexiStagePage({
    super.key,
    required this.pose,
    required this.child,
    required this.bottom,
    this.onBack,
  });
  final RexiPose pose;
  final Widget child;
  final Widget bottom;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final top = MediaQuery.paddingOf(context).top;
    // Layar pendek atau teks besar: gambar mengecil supaya teks tetap muat.
    final stage = size.height * (brandRoomy(context) ? 0.42 : 0.3);
    return Scaffold(
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 16), child: bottom),
      ),
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Stack(children: [
          Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: stage + Brand.sheetRadius,
              child: const BrandSky(textTop: 0.72, lowerLoop: false)),
          Positioned.fill(
            top: stage,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                color: Brand.canvas,
                borderRadius: BorderRadius.vertical(
                    top: Radius.circular(Brand.sheetRadius)),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
                child: Reveal(child: child),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: top + 28,
            height: stage - top - 44,
            child: Center(
              child: LayoutBuilder(
                builder: (_, c) => Reveal(
                  order: 1,
                  child: Rexi(pose,
                      height:
                          c.maxHeight.clamp(0, (size.width - 72) / pose.ratio)),
                ),
              ),
            ),
          ),
          if (onBack != null)
            Positioned(
              left: 4,
              top: top + 4,
              child: IconButton(
                tooltip: 'Kembali',
                icon: const Icon(Icons.arrow_back_ios_new_rounded,
                    size: 20, color: Colors.white),
                onPressed: onBack,
              ),
            ),
        ]),
      ),
    );
  }
}
