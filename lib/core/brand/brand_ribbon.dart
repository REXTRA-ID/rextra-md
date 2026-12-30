import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'brand.dart';

/// Pita GSM sebagai penunjuk kemajuan: bergelombang, bagian yang sudah
/// dilalui bergradasi. Hanya untuk halaman perjalanan (lihat DESIGN.md).
class RibbonProgress extends StatelessWidget {
  const RibbonProgress(
      {super.key, required this.step, required this.total, this.label});

  /// Langkah yang sedang dikerjakan, mulai dari 1.
  final int step;
  final int total;

  /// Bacaan pembaca layar; bawaannya "Langkah x dari y".
  final String? label;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: label ?? 'Langkah $step dari $total',
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: step / total),
        duration: Duration(milliseconds: still ? 0 : 420),
        curve: Curves.easeInOutCubic,
        builder: (_, v, __) => CustomPaint(
            painter: _WavePainter(v), size: const Size(double.infinity, 28)),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  const _WavePainter(this.progress);
  final double progress;

  static const _stroke = 10.0;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    const inset = 12.0;
    final width = size.width - inset * 2;
    for (var i = 0; i <= 60; i++) {
      final t = i / 60;
      final p = Offset(
          inset + width * t, size.height / 2 - math.sin(t * math.pi * 4) * 5);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = _stroke;
    canvas.drawPath(path, pen..color = Brand.ribbonBase);

    final metric = path.computeMetrics().first;
    final end = metric.length * progress.clamp(0.0, 1.0);
    canvas.drawPath(
        metric.extractPath(0, end),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = _stroke
          ..shader = Brand.ribbon.createShader(Offset.zero & size));
    final tip = metric.getTangentForOffset(end)!.position;
    canvas.drawCircle(tip, 11, Paint()..color = Colors.white);
    canvas.drawCircle(
        tip,
        9,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = Brand.blue);
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.progress != progress;
}

/// Satu perhentian di jalur pita tegak. Ruas sesudah perhentian berwarna
/// bila perhentian itu selesai, jadi urutan selesai boleh acak dan isinya
/// boleh bertambah tinggi.
class RibbonStop extends StatelessWidget {
  const RibbonStop({
    super.key,
    this.number,
    this.icon,
    required this.done,
    required this.child,
    this.previousDone = false,
    this.first = false,
    this.last = false,
  });
  final int? number;

  /// Pengganti nomor, untuk perhentian yang punya nama sendiri.
  final IconData? icon;
  final bool done;

  /// Status perhentian di atasnya, untuk ruas yang menuju ke sini.
  final bool previousDone;
  final bool first;
  final bool last;
  final Widget child;

  static const _node = 30.0;
  static const _nodeTop = 22.0;
  static const _line = 12.0;

  @override
  Widget build(BuildContext context) => Stack(children: [
        if (!first)
          Positioned(
            left: (_node - _line) / 2,
            top: 0,
            height: _nodeTop + _node / 2,
            width: _line,
            child:
                ColoredBox(color: previousDone ? Brand.blue : Brand.ribbonBase),
          ),
        if (!last)
          Positioned(
            left: (_node - _line) / 2,
            top: _nodeTop + _node / 2,
            bottom: 0,
            width: _line,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: done ? null : Brand.ribbonBase,
                gradient: done
                    ? const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Brand.turquoise, Brand.blue])
                    : null,
              ),
            ),
          ),
        Positioned(
          left: 0,
          top: _nodeTop,
          child: ExcludeSemantics(
            child: Container(
              width: _node,
              height: _node,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done ? Brand.blue : Colors.white,
                border: Border.all(
                    color: done ? Colors.white : Brand.blue, width: 2.5),
              ),
              child: done
                  ? const Icon(Icons.check_rounded,
                      size: 18, color: Colors.white)
                  : icon != null
                      ? Icon(icon, size: 16, color: Brand.blue)
                      : Text('$number',
                          textScaler: TextScaler.noScaling,
                          style: Brand.text(12,
                              color: Brand.blue, weight: FontWeight.w600)),
            ),
          ),
        ),
        Padding(
            padding: const EdgeInsets.only(left: _node + 12, bottom: 14),
            child: child),
      ]);
}
