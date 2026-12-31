import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../core/storage/secure_storage.dart';

/// Lama splash tampil sebelum lanjut ke onboarding: logogram terisi, tulisan
/// REXTRA terbuka, lalu logo utuh ditahan sebentar.
const splashDuration = Duration(milliseconds: 2600);

const _icon = 'assets/images/design2025/logo_icon_white.png';
const _wordmark = 'assets/images/design2025/rextra_white.png';

/// Harus siap sebelum animasi mulai, supaya logo tidak muncul mendadak.
const splashImages = [_icon, _wordmark];

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});
  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> with TickerProviderStateMixin {
  Timer? _splashTimer;

  /// Batas tunggu gambar logo; sesudahnya splash tetap berjalan.
  Timer? _waitTimer;

  /// Sekali jalan: logogram terisi, titik muncul, lalu tulisan terbuka.
  late final AnimationController _draw = AnimationController(
    vsync: this,
    duration: splashDuration,
  );

  late final Animation<double> _word = CurvedAnimation(
      parent: _draw,
      curve: const Interval(0.42, 0.74, curve: Curves.easeInOutCubic));

  /// Garis melingkar di latar yang menempuh lintasannya dari bawah ke atas.
  late final AnimationController _loops = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );

  ImageStream? _stream;
  ImageStreamListener? _listener;
  ui.Image? _logo;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolveLogo();
    if (_started) return;
    _started = true;
    if (MediaQuery.of(context).disableAnimations) {
      _draw.value = 1; // logo utuh, diam
    } else {
      _loops.repeat();
    }
    _waitTimer = Timer(const Duration(seconds: 1), _begin);
    Future.wait([
      for (final a in splashImages)
        precacheImage(AssetImage(a), context, onError: (_, __) {})
    ]).then((_) => _begin());
  }

  /// Animasi dan hitungan menuju onboarding mulai bersamaan, sekali saja.
  void _begin() {
    if (!mounted || _splashTimer != null) return;
    _waitTimer?.cancel();
    if (!_draw.isCompleted) _draw.forward();
    _splashTimer = Timer(splashDuration, () {
      if (!mounted) return;
      if (!AppSecureStorage.idleEnded) return context.go('/onboarding');
      final messenger = ScaffoldMessenger.of(context);
      context.go('/login');
      messenger.showSnackBar(const SnackBar(
          duration: Duration(seconds: 8),
          content: Text('Kamu keluar otomatis karena REXTRA tidak dipakai '
              'selama 1 jam 30 menit. Masuk lagi, ya.')));
    });
  }

  /// Gambar logogram dibutuhkan sebagai bitmap supaya garis yang bergerak
  /// bisa "membuka" bentuk logo yang asli.
  void _resolveLogo() {
    final stream =
        const AssetImage(_icon).resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;
    if (_listener != null) _stream?.removeListener(_listener!);
    _listener = ImageStreamListener((info, _) {
      if (mounted) setState(() => _logo = info.image);
    });
    _stream = stream..addListener(_listener!);
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
    _waitTimer?.cancel();
    if (_listener != null) _stream?.removeListener(_listener!);
    _draw.dispose();
    _loops.dispose();
    super.dispose();
  }

  /// Logo mendatar resmi (GSM): tinggi tulisan 0,6 dan jaraknya 0,16 dari
  /// tinggi logogram. Baris selalu di tengah, jadi logogram bergeser ke kiri
  /// sendiri saat tulisan melebar.
  Widget _lockup() {
    const h = 66.0;
    const wordSize = Size(h * 0.605 * 915 / 172, h * 0.605);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: h * 280 / 323,
          height: h,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Opacity(
                opacity: 0.25,
                child: Image.asset(_icon, fit: BoxFit.contain),
              ),
              CustomPaint(
                key: const Key('splash-logo-draw'),
                painter: _LogoDrawPainter(_draw, _logo),
              ),
            ],
          ),
        ),
        AnimatedBuilder(
          animation: _word,
          builder: (_, child) => Row(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(width: h * 0.16 * _word.value),
            ClipRect(
              key: const Key('splash-word'),
              child: Align(
                  alignment: Alignment.centerLeft,
                  widthFactor: _word.value,
                  child: child),
            ),
          ]),
          child: Image.asset(_wordmark,
              width: wordSize.width,
              height: wordSize.height,
              filterQuality: FilterQuality.medium),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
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
                  // Garis memudar di sekitar logo supaya tidak melintasinya.
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (r) => const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white,
                        Colors.transparent,
                        Colors.transparent,
                        Colors.white
                      ],
                      stops: [0.3, 0.44, 0.56, 0.7],
                    ).createShader(r),
                    child: CustomPaint(
                      key: const Key('splash-loops'),
                      size: Size.infinite,
                      painter: SplashLoopsPainter(_loops),
                    ),
                  ),
                ),
              Semantics(
                label: 'REXTRA, memuat',
                child: Center(child: _lockup()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Garis tengah logogram REXTRA dalam satuan gambar asli (280 × 323):
/// lengkung atas yang turun ke ekor, lalu mangkuk, lalu titik.
abstract final class LogoStroke {
  static const viewBox = Size(280, 323);
  static const dotCenter = Offset(26, 289);
  static const dotRadius = 27.0;

  /// Lebar garis penyingkap: sedikit lebih lebar dari pita logo (±46) agar
  /// tepi logo asli terbuka penuh.
  static const revealWidth = 62.0;

  static final Path arcAndTail = Path()
    ..moveTo(20, 30)
    ..cubicTo(65, 14, 125, 16, 160, 42)
    ..cubicTo(190, 66, 196, 112, 182, 158)
    ..cubicTo(176, 178, 172, 194, 182, 208)
    ..lineTo(255, 295);

  static final Path bowl = Path()
    ..moveTo(142, 166)
    ..cubicTo(128, 138, 95, 128, 62, 140)
    ..cubicTo(25, 155, 22, 205, 45, 228)
    ..cubicTo(75, 252, 135, 248, 166, 220);

  /// Bagian garis yang sudah tergambar pada [progress] 0–1, berurutan dari
  /// awal lengkung atas sampai ujung mangkuk.
  static Path partial(double progress) {
    final metrics = [
      ...arcAndTail.computeMetrics(),
      ...bowl.computeMetrics(),
    ];
    final total = metrics.fold(0.0, (a, m) => a + m.length);
    var remaining = total * progress.clamp(0.0, 1.0);
    final out = Path();
    for (final m in metrics) {
      if (remaining <= 0) break;
      out.addPath(m.extractPath(0, math.min(remaining, m.length)), Offset.zero);
      remaining -= m.length;
    }
    return out;
  }
}

class _LogoDrawPainter extends CustomPainter {
  _LogoDrawPainter(this.animation, this.logo) : super(repaint: animation);
  final Animation<double> animation;
  final ui.Image? logo;

  @override
  void paint(Canvas canvas, Size size) {
    final img = logo;
    if (img == null) return;
    final t = animation.value;
    final draw = Curves.easeInOut.transform((t / 0.36).clamp(0.0, 1.0));
    final dot =
        Curves.easeOutBack.transform(((t - 0.33) / 0.09).clamp(0.0, 1.0));
    if (draw == 0) return;

    // Gambar logo di-skala seperti BoxFit.contain.
    final scale = math.min(size.width / LogoStroke.viewBox.width,
        size.height / LogoStroke.viewBox.height);
    final dx = (size.width - LogoStroke.viewBox.width * scale) / 2;
    final dy = (size.height - LogoStroke.viewBox.height * scale) / 2;
    final bounds = Offset.zero & size;

    canvas.saveLayer(bounds, Paint());
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      Rect.fromLTWH(dx, dy, LogoStroke.viewBox.width * scale,
          LogoStroke.viewBox.height * scale),
      Paint()..filterQuality = FilterQuality.medium,
    );
    // Hanya bagian logo yang dilewati garis yang tetap terlihat.
    canvas.saveLayer(bounds, Paint()..blendMode = BlendMode.dstIn);
    canvas.translate(dx, dy);
    canvas.scale(scale);
    canvas.drawPath(
      LogoStroke.partial(draw),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = LogoStroke.revealWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    if (dot > 0) {
      canvas.drawCircle(
          LogoStroke.dotCenter, LogoStroke.dotRadius * dot, Paint());
    }
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LogoDrawPainter old) =>
      old.logo != logo || old.animation != animation;
}

/// Satu garis: posisi horizontal (0–1), fase, jari-jari lingkaran, tebal,
/// dan kecerahan.
typedef _Loop = ({
  double x,
  double phase,
  double radius,
  double width,
  double alpha
});

const List<_Loop> _loopsSpec = [
  (x: 0.12, phase: 0.00, radius: 26, width: 2.2, alpha: 0.55),
  (x: 0.86, phase: 0.45, radius: 32, width: 2.6, alpha: 0.45),
  (x: 0.25, phase: 0.72, radius: 16, width: 1.6, alpha: 0.35),
  (x: 0.76, phase: 0.22, radius: 20, width: 1.8, alpha: 0.30),
];

/// Garis tipis yang menggambar lingkaran-lingkaran bersambung (seperti kabel
/// spiral) sambil merambat dari bawah ke atas layar. Ekornya memudar.
class SplashLoopsPainter extends CustomPainter {
  SplashLoopsPainter(this.animation) : super(repaint: animation);
  final Animation<double> animation;

  /// Bagian garis yang terlihat, sepanjang 35% lintasan.
  static const segmentFraction = 0.35;

  /// Lintasan sikloid dari bawah ke atas: y = a·t − r·sin t, x = r·cos t.
  /// Karena r > a, setiap putaran membentuk satu lingkaran kecil.
  static Path track(Size size, double x, double radius) {
    final a = radius * 0.42;
    final height = size.height + radius * 4;
    final turns = height / (2 * math.pi * a);
    final steps = (turns * 48).ceil();
    final cx = size.width * x;
    final bottom = size.height + radius * 2;
    final path = Path();
    for (var i = 0; i <= steps; i++) {
      final t = i / steps * turns * 2 * math.pi;
      final px = cx + radius * math.cos(t);
      final py = bottom - (a * t - radius * math.sin(t));
      i == 0 ? path.moveTo(px, py) : path.lineTo(px, py);
    }
    return path;
  }

  static ({ui.PathMetric metric, double start, double end}) _range(
      Size size, double x, double radius, double progress) {
    final metric = track(size, x, radius).computeMetrics().first;
    final seg = metric.length * segmentFraction;
    final head = progress * (metric.length + seg);
    return (
      metric: metric,
      start: (head - seg).clamp(0.0, metric.length),
      end: head.clamp(0.0, metric.length),
    );
  }

  /// Bagian garis yang terlihat pada [progress] 0–1.
  static Path segment(Size size, double x, double radius, double progress) {
    final r = _range(size, x, radius, progress);
    return r.metric.extractPath(r.start, r.end);
  }

  @override
  void paint(Canvas canvas, Size size) {
    const pieces = 8;
    for (final l in _loopsSpec) {
      final r = _range(size, l.x, l.radius, (animation.value + l.phase) % 1.0);
      if (r.end <= r.start) continue;
      final step = (r.end - r.start) / pieces;
      // Ekor tipis dan pudar, kepala paling terang.
      for (var i = 0; i < pieces; i++) {
        final k = (i + 1) / pieces;
        canvas.drawPath(
          r.metric.extractPath(r.start + step * i, r.start + step * (i + 1)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = l.width * (0.4 + 0.6 * k)
            ..color = Colors.white.withValues(alpha: l.alpha * k),
        );
      }
    }
  }

  @override
  bool shouldRepaint(SplashLoopsPainter old) => old.animation != animation;
}
