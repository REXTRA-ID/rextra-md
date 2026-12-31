import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/brand/brand.dart';
import '../../core/brand/brand_widgets.dart';
import '../persona/presentation/persona_missions.dart'
    show personaUpgradeOpenProvider;
import '../persona/presentation/providers/persona_provider.dart';
import 'guide_content.dart';
import 'guide_store.dart';

class _GuideScope extends InheritedWidget {
  const _GuideScope({required this.host, required super.child});
  final _GuideHostState host;

  @override
  bool updateShouldNotify(_GuideScope old) => old.host != host;
}

/// Menandai bagian halaman yang bisa disorot [GuideHost] terdekat. Tidak
/// mengubah tampilan, dan tidak berpengaruh tanpa [GuideHost].
class GuideTarget extends StatefulWidget {
  const GuideTarget(this.id, {super.key, this.onTap, required this.child});
  final String id;

  /// Yang dijalankan saat Rexi meminta bagian ini diketuk ([GuideStep.tap]).
  final VoidCallback? onTap;
  final Widget child;

  @override
  State<GuideTarget> createState() => _GuideTargetState();
}

class _GuideTargetState extends State<GuideTarget> {
  _GuideHostState? _host;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final host =
        context.dependOnInheritedWidgetOfExactType<_GuideScope>()?.host;
    if (host == _host) return;
    _host?._remove(widget.id, this);
    _host = host?.._add(widget.id, this);
  }

  @override
  void didUpdateWidget(GuideTarget old) {
    super.didUpdateWidget(old);
    if (old.id == widget.id) return;
    _host?._remove(old.id, this);
    _host?._add(widget.id, this);
  }

  @override
  void dispose() {
    _host?._remove(widget.id, this);
    super.dispose();
  }

  RenderBox? get _box {
    if (!mounted) return null;
    final box = context.findRenderObject();
    return box is RenderBox && box.attached && box.hasSize && !box.size.isEmpty
        ? box
        : null;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Memandu halaman ini sekali: begitu [ready], halamannya terlihat, dan ada
/// langkah yang belum pernah dilihat akun ini, layar meredup dan Rexi
/// menjelaskan bagian yang ditandai [GuideTarget].
class GuideHost extends ConsumerStatefulWidget {
  const GuideHost(this.guide,
      {super.key, this.ready = true, required this.child});
  final GuideId guide;

  /// False selama isi halaman belum dimuat.
  final bool ready;
  final Widget child;

  /// Jeda supaya animasi masuk halaman selesai dulu.
  static const settle = Duration(milliseconds: 600);

  @override
  ConsumerState<GuideHost> createState() => _GuideHostState();
}

class _GuideHostState extends ConsumerState<GuideHost> {
  final _targets = <String, _GuideTargetState>{};
  Timer? _timer;
  bool _checking = false;
  bool _open = false;

  /// Ditutup dengan tombol kembali; sisanya menunggu halaman dibuka lagi.
  bool _dismissed = false;

  void _add(String id, _GuideTargetState target) {
    _targets[id] = target;
    _attempt();
  }

  void _remove(String id, _GuideTargetState target) {
    if (_targets[id] == target) _targets.remove(id);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Dipanggil lagi saat dialog atau halaman di atasnya ditutup.
    ModalRoute.of(context);
    _attempt();
  }

  @override
  void didUpdateWidget(GuideHost old) {
    super.didUpdateWidget(old);
    if (!old.ready && widget.ready) {
      // Beranda tetap hidup saat pindah tab: kembali ke sini berarti dibuka
      // lagi.
      _dismissed = false;
      _attempt();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  bool get _clear =>
      mounted &&
      widget.ready &&
      !_open &&
      !_dismissed &&
      (ModalRoute.of(context)?.isCurrent ?? true) &&
      !ref.read(personaUpgradeOpenProvider) &&
      View.of(context).viewInsets.bottom == 0;

  List<GuideStep> _pending(Set<String> seen) {
    final persona = ref.read(personaProvider).finalPersona;
    return [
      for (final s in guideSteps[widget.guide]!)
        if (!seen.contains(s.id) &&
            (s.only == null || s.only!.contains(persona)) &&
            _targets[s.target]?._box != null)
          s
    ];
  }

  Future<void> _attempt() async {
    if (_checking || _open || _dismissed || (_timer?.isActive ?? false)) return;
    _checking = true;
    final Set<String>? seen;
    try {
      // Menunggu sampai halamannya selesai dibangun, juga supaya semua
      // penanda sudah terdaftar.
      await Future<void>.value();
      seen = await ref.read(guideStoreProvider).load();
    } finally {
      _checking = false;
    }
    if (seen == null || !mounted) return;
    if (guideSteps[widget.guide]!.every((s) => seen!.contains(s.id))) return;
    _timer ??= Timer(GuideHost.settle, () {
      _timer = null;
      _show();
    });
  }

  Future<void> _show() async {
    final seen = await ref.read(guideStoreProvider).load();
    if (!mounted || seen == null || !_clear) return;
    final steps = _pending(seen);
    if (steps.isEmpty) return;
    _open = true;
    final still = MediaQuery.disableAnimationsOf(context);
    await Navigator.of(context, rootNavigator: true).push(RawDialogRoute<void>(
      barrierDismissible: false,
      barrierColor: Colors.transparent,
      transitionDuration:
          still ? Duration.zero : const Duration(milliseconds: 240),
      pageBuilder: (_, __, ___) => _Spotlight(
        guide: widget.guide,
        steps: steps,
        boxOf: (s) => _targets[s.target],
        onDismiss: () => _dismissed = true,
      ),
    ));
    _open = false;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(personaUpgradeOpenProvider, (_, open) {
      if (!open) _attempt();
    });
    return _GuideScope(host: this, child: widget.child);
  }
}

class _Spotlight extends ConsumerStatefulWidget {
  const _Spotlight(
      {required this.guide,
      required this.steps,
      required this.boxOf,
      required this.onDismiss});
  final GuideId guide;
  final List<GuideStep> steps;
  final _GuideTargetState? Function(GuideStep) boxOf;
  final VoidCallback onDismiss;

  @override
  ConsumerState<_Spotlight> createState() => _SpotlightState();
}

class _SpotlightState extends ConsumerState<_Spotlight> {
  final _done = <String>{};
  final _scrolled = <ScrollPosition, double>{};
  int _index = 0;
  Rect? _rect;

  /// Halaman sedang digulir ke bagian berikutnya.
  bool _moving = true;
  bool _closing = false;

  GuideStep get _step => widget.steps[_index];
  bool get _skippable => skippableGuides.contains(widget.guide);

  /// Bagian yang harus diketuk; null bila langkahnya cukup dibaca.
  VoidCallback? get _action =>
      _step.tap == null ? null : widget.boxOf(_step)?.widget.onTap;
  bool get _last => _index == widget.steps.length - 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _watch();
      _enter(0);
    });
  }

  /// Mengukur ulang pada setiap frame yang memang digambar, tanpa meminta
  /// frame baru: bagian yang disorot bisa bergeser saat isi lain dimuat.
  void _watch() {
    if (!mounted) return;
    final rect = _measure();
    // Bagiannya hilang di tengah cerita: jangan tinggalkan layar redup.
    if (rect == null && !_moving && !_closing) return _close();
    if (rect != _rect) setState(() => _rect = rect);
    WidgetsBinding.instance.addPostFrameCallback((_) => _watch());
  }

  Rect? _measure() {
    final box = widget.boxOf(_step)?._box;
    final own = context.findRenderObject();
    if (box == null || own is! RenderBox || !own.hasSize) return null;
    return own.globalToLocal(box.localToGlobal(Offset.zero)) & box.size;
  }

  /// Pindah ke langkah [i], atau yang berikutnya bila bagiannya sudah tidak
  /// ada di halaman.
  Future<void> _enter(int i) async {
    while (i < widget.steps.length &&
        widget.boxOf(widget.steps[i])?._box == null) {
      i++;
    }
    if (i >= widget.steps.length) return _close();
    setState(() {
      _index = i;
      _moving = true;
    });
    await _reveal(widget.boxOf(_step)!);
    if (!mounted || _closing) return;
    setState(() {
      _rect = _measure();
      _moving = false;
    });
  }

  Future<void> _reveal(_GuideTargetState target) async {
    final scrollable = Scrollable.maybeOf(target.context);
    final view = scrollable?.context.findRenderObject();
    final box = target._box;
    if (scrollable == null || view is! RenderBox || box == null) return;
    final frame = view.localToGlobal(Offset.zero) & view.size;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    // Bagian yang tinggi cukup terlihat bagian atasnya.
    final need = math.min(rect.height, frame.height * 0.45);
    if (rect.top >= frame.top && rect.top + need <= frame.bottom) return;
    _scrolled.putIfAbsent(
        scrollable.position, () => scrollable.position.pixels);
    await Scrollable.ensureVisible(target.context,
        alignment: 0.1, duration: _motion, curve: Curves.easeOutCubic);
  }

  Duration get _motion => MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 260);

  /// [all]: dilewati, jadi seluruh panduan halaman ini dianggap sudah dilihat.
  void _mark({bool all = false}) {
    final persona = ref.read(personaProvider).finalPersona;
    ref.read(guideStoreProvider).mark(all
        ? [
            for (final s in guideSteps[widget.guide]!)
              if (s.only == null || s.only!.contains(persona)) s.id
          ]
        : _done);
  }

  void _close({bool skipped = false, bool mark = true}) {
    if (_closing) return;
    _closing = true;
    if (mark) _mark(all: skipped);
    _restore();
    Navigator.of(context).pop();
  }

  /// Halaman dikembalikan ke posisi sebelum dipandu.
  void _restore() {
    for (final MapEntry(key: position, value: pixels) in _scrolled.entries) {
      if (!position.hasPixels) continue;
      if (_motion == Duration.zero) {
        position.jumpTo(pixels);
      } else {
        position.animateTo(pixels,
            duration: _motion, curve: Curves.easeOutCubic);
      }
    }
  }

  void _finish() {
    // Ganti tab baru dianggap selesai bersama penjelasan isinya.
    if (_step.tap != GuideTap.here) _done.add(_step.id);
    if (_index > 0 && widget.steps[_index - 1].tap == GuideTap.here) {
      _done.add(widget.steps[_index - 1].id);
    }
  }

  void _next() {
    if (_moving || _closing) return;
    _finish();
    _last ? _close() : _enter(_index + 1);
  }

  Future<void> _tap() async {
    final action = _action;
    if (action == null) return _next();
    if (_moving || _closing) return;
    _finish();
    if (_step.tap == GuideTap.away) {
      _close();
      action();
      return;
    }
    setState(() => _moving = true);
    action();
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || _closing) return;
    _last ? _close() : _enter(_index + 1);
  }

  @override
  Widget build(BuildContext context) {
    // Pengumuman naik persona didahulukan; panduan ini muncul lagi nanti.
    ref.listen(personaUpgradeOpenProvider, (_, open) {
      if (open) _close(mark: false);
    });
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop || _closing) return;
        _closing = true;
        _mark(all: _skippable);
        _restore();
        widget.onDismiss();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Material(
          type: MaterialType.transparency,
          child: LayoutBuilder(builder: (context, box) {
            final size = box.biggest;
            final hole = _hole(size);
            return Stack(children: [
              Positioned.fill(
                child: ExcludeSemantics(
                  child: _moving || hole == null
                      ? const CustomPaint(painter: _DimPainter(null))
                      : TweenAnimationBuilder<Rect?>(
                          tween: RectTween(end: hole),
                          duration: _motion,
                          curve: Curves.easeOutCubic,
                          builder: (_, r, __) =>
                              CustomPaint(painter: _DimPainter(r)),
                        ),
                ),
              ),
              if (!_moving && hole != null) ...[
                // Teks besar: kartu bisa menutupi sorotan yang harus diketuk,
                // jadi area ketuknya di atas kartu.
                if (_action != null) _placeCard(size, hole),
                Positioned.fromRect(
                  rect: hole,
                  child: _action == null
                      ? ExcludeSemantics(
                          child: GestureDetector(
                              key: const Key('panduan-sorotan'),
                              behavior: HitTestBehavior.opaque,
                              onTap: _next),
                        )
                      // Satu-satunya jalan lanjut: harus terjangkau pembaca
                      // layar dan papan ketik.
                      : Semantics(
                          button: true,
                          label: 'Ketuk di sini untuk lanjut',
                          child: InkWell(
                              key: const Key('panduan-sorotan'),
                              borderRadius: BorderRadius.circular(22),
                              onTap: _tap),
                        ),
                ),
                if (_action == null) _placeCard(size, hole),
              ],
            ]);
          }),
        ),
      ),
    );
  }

  /// Bagian yang tetap terang. Bagian yang tinggi dipotong supaya masih ada
  /// tempat untuk kartu Rexi.
  Rect? _hole(Size size) {
    final rect = _rect;
    if (rect == null) return null;
    final safe = MediaQuery.paddingOf(context);
    final r = rect.inflate(6).intersect(Rect.fromLTRB(4, safe.top + 2,
        size.width - 4, size.height - math.max(4, safe.bottom)));
    if (r.width <= 0 || r.height <= 0) return null;
    return Rect.fromLTWH(
        r.left, r.top, r.width, math.min(r.height, size.height * 0.4));
  }

  Widget _placeCard(Size size, Rect hole) {
    const gap = 14.0, side = 16.0, least = 170.0;
    final safe = MediaQuery.paddingOf(context);
    final above = hole.top - safe.top - gap * 2;
    final below = size.height - safe.bottom - hole.bottom - gap * 2;
    final under = below >= above;
    final room = math.max(above, below);
    // Teks besar di layar pendek: kartu boleh menutupi sebagian sorotan.
    final tight = room < least;
    final card = ConstrainedBox(
      constraints: BoxConstraints(
          maxHeight: tight ? math.min(300, size.height * 0.6) : room,
          maxWidth: 440),
      child: Reveal(
        key: ValueKey(_index),
        child: _GuideCard(
          key: const Key('panduan-kartu'),
          step: _step,
          number: _index + 1,
          total: widget.steps.length,
          onNext: _action == null ? _next : null,
          onSkip: _last || !_skippable ? null : () => _close(skipped: true),
        ),
      ),
    );
    return Positioned(
      left: side,
      right: side,
      top: under && !tight ? hole.bottom + gap : null,
      bottom: under
          ? (tight ? safe.bottom + gap : null)
          : (tight ? safe.bottom + gap : size.height - hole.top + gap),
      child: Center(heightFactor: 1, child: card),
    );
  }
}

class _GuideCard extends StatelessWidget {
  const _GuideCard({
    super.key,
    required this.step,
    required this.number,
    required this.total,
    required this.onNext,
    required this.onSkip,
  });
  final GuideStep step;
  final int number;
  final int total;

  /// Null bila bagian yang disorot harus diketuk.
  final VoidCallback? onNext;

  /// Null bila tidak boleh dilewati atau sudah langkah terakhir.
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 14, 10),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(26)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              child: Row(children: [
                if (brandRoomy(context)) ...[
                  SizedBox(
                      width: 76,
                      child: Center(
                          child: _Hop(
                              key: ValueKey(step.id),
                              child: Rexi(step.pose,
                                  height:
                                      math.min(76, 76 / step.pose.ratio))))),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Semantics(
                    container: true,
                    liveRegion: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(step.title, style: Brand.title(16)),
                        const SizedBox(height: 4),
                        Text(step.body, style: Brand.text(14)),
                      ],
                    ),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 10),
          Row(children: [
            if (onNext == null) ...[
              const Icon(Icons.touch_app_rounded, size: 22, color: Brand.blue),
              const SizedBox(width: 8),
              Expanded(
                flex: 4,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Ketuk yang menyala',
                        style: Brand.text(14,
                            color: Brand.blue, weight: FontWeight.w600)),
                  ),
                ),
              ),
            ],
            if (onSkip != null)
              TextButton(
                onPressed: onSkip,
                style: TextButton.styleFrom(
                    foregroundColor: Brand.body,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    minimumSize: const Size(48, 48),
                    textStyle: Brand.text(14, weight: FontWeight.w600)),
                child: const Text('Lewati'),
              ),
            Expanded(
              child: total == 1
                  ? const SizedBox.shrink()
                  : Text('$number/$total',
                      textAlign: TextAlign.center,
                      semanticsLabel: 'Langkah $number dari $total',
                      style: Brand.text(13)),
            ),
            if (onNext != null)
              FilledButton(
                onPressed: onNext,
                style: FilledButton.styleFrom(
                    backgroundColor: Brand.blue,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    textStyle: Brand.text(14, weight: FontWeight.w600)),
                child: Text(number == total ? 'Siap!' : 'Lanjut'),
              ),
          ]),
        ],
      ),
    );
  }
}

/// Rexi melompat kecil sekali setiap ganti cerita.
class _Hop extends StatelessWidget {
  const _Hop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOut,
      child: child,
      builder: (_, t, child) => Transform.translate(
          offset: Offset(0, -10 * math.sin(math.pi * t)), child: child),
    );
  }
}

class _DimPainter extends CustomPainter {
  const _DimPainter(this.hole);
  final Rect? hole;

  @override
  void paint(Canvas canvas, Size size) {
    final dim = Paint()..color = const Color(0xB8060B33);
    final hole = this.hole;
    if (hole == null) {
      canvas.drawRect(Offset.zero & size, dim);
      return;
    }
    final shape = RRect.fromRectAndRadius(hole, const Radius.circular(22));
    canvas.drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(Offset.zero & size)
          ..addRRect(shape),
        dim);
    canvas.drawRRect(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = Brand.turquoise);
  }

  @override
  bool shouldRepaint(_DimPainter old) => old.hole != hole;
}
