import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Lama splash tampil sebelum lanjut ke onboarding: cukup untuk satu putaran
/// animasi isi logo.
const splashDuration = Duration(milliseconds: 1800);

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});
  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> with TickerProviderStateMixin {
  Timer? _splashTimer;

  /// Isi logo naik dari bawah ke atas, menandakan loading.
  late final AnimationController _fill = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  /// Garis melingkar yang bergerak dari bawah ke atas di latar.
  late final AnimationController _loops = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 7),
  );

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.of(context).disableAnimations) {
      _fill.value = 1;
    } else {
      _fill.repeat();
      _loops.repeat();
    }
    // Navigasi setelah frame pertama ter-render.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _splashTimer = Timer(splashDuration, () {
        if (mounted) context.go('/onboarding');
      });
    });
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
    _fill.dispose();
    _loops.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const icon = 'assets/images/design2025/logo_icon_white.png';
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          // Desain REXTRA NEW 2025: biru ke cyan, atas ke bawah.
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF015DFC), Color(0xFF20D4E2)],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (!reduceMotion)
              ExcludeSemantics(
                child: CustomPaint(
                  key: const Key('splash-loops'),
                  painter: SplashLoopsPainter(_loops),
                ),
              ),
            Semantics(
              label: 'REXTRA, memuat',
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedBuilder(
                    animation: _fill,
                    builder: (context, _) {
                      final t = _fill.value;
                      // Isi naik pada 70% pertama, lalu logo "bernapas"
                      // sebentar sebelum putaran berikutnya.
                      final fill =
                          Curves.easeInOut.transform((t / 0.7).clamp(0.0, 1.0));
                      final pulse = t > 0.7
                          ? 1 + 0.06 * math.sin((t - 0.7) / 0.3 * math.pi)
                          : 1.0;
                      return Transform.scale(
                        scale: pulse,
                        child: SizedBox(
                          width: 76,
                          height: 88,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Opacity(
                                opacity: 0.35,
                                child: Image.asset(icon, fit: BoxFit.contain),
                              ),
                              // Align luar melonggarkan ukuran, supaya
                              // heightFactor benar-benar memotong gambar.
                              Align(
                                alignment: Alignment.bottomCenter,
                                child: ClipRect(
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    heightFactor: fill,
                                    child: Image.asset(icon,
                                        width: 76,
                                        height: 88,
                                        fit: BoxFit.contain),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 18),
                  Image.asset('assets/images/design2025/rextra_white.png',
                      width: 156, fit: BoxFit.contain),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Satu garis: posisi horizontal (0–1), fase awal, lebar lingkaran, tebal,
/// dan kecerahan.
typedef _Loop = ({
  double x,
  double phase,
  double radius,
  double width,
  double alpha
});

const List<_Loop> _loopsSpec = [
  (x: 0.12, phase: 0.00, radius: 26, width: 2.0, alpha: 0.28),
  (x: 0.86, phase: 0.38, radius: 34, width: 2.4, alpha: 0.24),
  (x: 0.50, phase: 0.66, radius: 22, width: 1.6, alpha: 0.18),
  (x: 0.30, phase: 0.82, radius: 18, width: 1.4, alpha: 0.20),
];

/// Garis tipis berbentuk lingkaran-lingkaran bersambung (seperti kabel
/// spiral) yang naik dari bawah ke atas layar.
class SplashLoopsPainter extends CustomPainter {
  SplashLoopsPainter(this.animation) : super(repaint: animation);
  final Animation<double> animation;

  /// Garis sikloid memanjang ke atas: y = a·t − b·sin t, x = b·cos t.
  /// Karena b > a, setiap putaran membentuk satu lingkaran kecil.
  static Path loopPath(double radius, double length) {
    final a = radius * 0.42;
    final path = Path();
    final turns = length / (2 * math.pi * a);
    final steps = (turns * 48).ceil();
    for (var i = 0; i <= steps; i++) {
      final t = i / steps * turns * 2 * math.pi;
      final x = radius * math.cos(t);
      final y = -(a * t - radius * math.sin(t));
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final length = size.height * 0.55;
    for (final l in _loopsSpec) {
      final p = (animation.value + l.phase) % 1.0;
      // Mulai tepat di bawah layar, berakhir tepat di atasnya.
      final dy = size.height + length * 0.1 - p * (size.height + length * 1.2);
      // Muncul dan memudar di tepi perjalanan.
      final fade = math.sin(p * math.pi);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = l.width
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: l.alpha * fade);
      canvas.save();
      canvas.translate(size.width * l.x, dy);
      canvas.drawPath(loopPath(l.radius, length), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(SplashLoopsPainter old) => old.animation != animation;
}
