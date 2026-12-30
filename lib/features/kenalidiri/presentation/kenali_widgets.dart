import 'package:flutter/material.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';

/// Bagian bersama halaman tes dan hasil Kenali Diri.
const kdBlue = Brand.blue;
const kdInk = Brand.ink;
const kdBody = Brand.body;
const kdLine = Brand.line;
const kdError = AuthColors.error;

/// Warna tiap huruf RIASEC, mengikuti ubin dan medali GSM. Teks putih di
/// atasnya, atau teks warna ini di atas putih, minimal 4,5:1.
const riasecColors = {
  'R': Color(0xFFA31D1D),
  'I': Color(0xFF1E3A8A),
  'A': Color(0xFF166534),
  'S': Color(0xFF7E22CE),
  'E': Color(0xFF9A3412),
  'C': Color(0xFF854D0E),
};

const riasecNames = {
  'R': 'Realistic',
  'I': 'Investigative',
  'A': 'Artistic',
  'S': 'Social',
  'E': 'Enterprising',
  'C': 'Conventional',
};

PreferredSizeWidget kdAppBar(
  BuildContext context,
  String title, {
  VoidCallback? onBack,
  String fallback = '/kenali',
}) {
  return BrandAppBar(
      title: title, onBack: onBack ?? () => popOrGo(context, fallback));
}

class KdButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final bool outline;

  const KdButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.outline = false,
  });

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Brand.buttonRadius));
    final child = busy
        ? const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: kdBlue),
          )
        : Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 15,
                fontWeight: FontWeight.w600),
          );
    return SizedBox(
      width: double.infinity,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: outline
            ? FilledButton(
                onPressed: busy ? null : onPressed,
                style: FilledButton.styleFrom(
                  backgroundColor: Brand.tint,
                  foregroundColor: Brand.blue,
                  shape: shape,
                ),
                child: child,
              )
            : ElevatedButton(
                onPressed: busy ? null : onPressed,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kdBlue,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Brand.line,
                  disabledForegroundColor: Brand.body,
                  elevation: 0,
                  shape: shape,
                ),
                child: child,
              ),
      ),
    );
  }
}

/// Aksi yang menempel di bawah layar tes.
class KdBottomBar extends StatelessWidget {
  final List<Widget> children;
  const KdBottomBar({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: Brand.shadow,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          child: Column(mainAxisSize: MainAxisSize.min, children: children),
        ),
      ),
    );
  }
}

class KdLoading extends StatelessWidget {
  final String? message;
  const KdLoading({super.key, this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            if (message != null) ...[
              const SizedBox(height: 16),
              Text(message!,
                  textAlign: TextAlign.center, style: Brand.text(15)),
            ],
          ],
        ),
      ),
    );
  }
}

class KdErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const KdErrorView({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: RexiMessage(
          pose: RexiPose.galat,
          title: 'Belum bisa ditampilkan',
          message: message,
          action: SizedBox(
            width: 200,
            child: KdButton(label: 'Coba lagi', onPressed: onRetry),
          ),
        ),
      ),
    );
  }
}

/// Layar sebelum tiap subtes: cara mengerjakan, lalu Lanjutkan.
class KdTransition extends StatelessWidget {
  final String title;
  final String heading;
  final RexiPose pose;
  final List<String> steps;
  final Widget? extra;
  final VoidCallback onBack;
  final VoidCallback onNext;

  const KdTransition({
    super.key,
    required this.title,
    required this.heading,
    required this.pose,
    required this.steps,
    this.extra,
    required this.onBack,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return BrandHeroPage(
      title: title,
      heading: heading,
      message: 'Baca dulu cara mengerjakannya.',
      pose: pose,
      onBack: onBack,
      bottom: KdButton(label: 'Lanjutkan', onPressed: onNext),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (extra != null) ...[extra!, const SizedBox(height: 24)],
          const KdSectionTitle('Langkah Pengerjaan'),
          const SizedBox(height: 14),
          for (final (i, s) in steps.indexed) KdStep(i + 1, s),
        ],
      ),
    );
  }
}

/// Langkah bernomor.
class KdStep extends StatelessWidget {
  const KdStep(this.number, this.text, {super.key});
  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BrandIconTile(
            size: 30,
            child: Text('$number',
                textScaler: TextScaler.noScaling,
                style:
                    Brand.text(13, color: Brand.blue, weight: FontWeight.w600)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(text, style: Brand.text(14, color: Brand.ink)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ubin huruf RIASEC dari GSM. Hiasan: kodenya dibacakan oleh pemakainya.
class RiasecTile extends StatelessWidget {
  const RiasecTile(this.letter, {super.key, this.size = 40});
  final String letter;
  final double size;

  @override
  Widget build(BuildContext context) => riasecNames.containsKey(letter)
      ? Image.asset('assets/images/riasec/huruf_$letter.webp',
          width: size, height: size, excludeFromSemantics: true)
      : SizedBox.square(
          dimension: size,
          child: Center(
              child: Text(letter,
                  textScaler: TextScaler.noScaling,
                  style: Brand.title(size * .5, color: Brand.blue))));
}

/// Enam ubin RIASEC selebar halaman.
class RiasecTileRow extends StatelessWidget {
  const RiasecTileRow({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, box) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final (i, l) in riasecNames.keys.indexed)
              Reveal(
                  order: i,
                  child: RiasecTile(l,
                      size: ((box.maxWidth - 40) / 6).clamp(0, 56).toDouble())),
          ],
        ),
      );
}

/// Section heading on result pages.
class KdSectionTitle extends StatelessWidget {
  final String text;
  const KdSectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) =>
      Semantics(header: true, child: Text(text, style: Brand.title(17)));
}

/// Butir penjelasan. "Judul: penjelasan" ditampilkan dengan judul tebal
/// supaya daftar panjang mudah dipindai.
class KdBullets extends StatelessWidget {
  final List<String> items;
  const KdBullets(this.items, {super.key});

  static (String, String) _split(String s) {
    final i = s.indexOf(': ');
    return i <= 0 || i > 60
        ? ('', s)
        : (s.substring(0, i + 1), s.substring(i + 1));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (lead, rest) in items.map(_split))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 7, right: 10),
                  child: CircleAvatar(radius: 3, backgroundColor: Brand.blue),
                ),
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      if (lead.isNotEmpty)
                        TextSpan(
                            text: lead,
                            style: Brand.text(14,
                                color: Brand.ink, weight: FontWeight.w600)),
                      TextSpan(text: rest),
                    ]),
                    style: Brand.text(14),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Batang nilai di dalam kartu.
class KdBar extends StatelessWidget {
  const KdBar(this.value, {super.key, this.color = Brand.blue});

  /// 0 sampai 1.
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: LinearProgressIndicator(
          value: value.clamp(0, 1).toDouble(),
          minHeight: 10,
          backgroundColor: Brand.tint,
          color: color,
        ),
      );
}

/// Skor enam tipe RIASEC (12–60). Huruf pada [code] ditonjolkan.
class KdRiasecBars extends StatelessWidget {
  final Map<String, int> scores;
  final String code;
  const KdRiasecBars(this.scores, {super.key, required this.code});

  @override
  Widget build(BuildContext context) {
    final roomy = brandRoomy(context);
    return Column(
      children: [
        for (final MapEntry(key: l, value: name) in riasecNames.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Semantics(
              label: '$name: ${scores[l] ?? 0} dari 60',
              excludeSemantics: true,
              child: _row(
                  roomy,
                  Text(name,
                      style: Brand.text(13,
                          color: code.contains(l) ? Brand.ink : Brand.body,
                          weight: code.contains(l)
                              ? FontWeight.w600
                              : FontWeight.w400)),
                  KdBar((scores[l] ?? 0) / 60,
                      color: code.contains(l)
                          ? Brand.blue
                          : const Color(0xFF8FB4FF)),
                  Text('${scores[l] ?? 0}',
                      textAlign: TextAlign.end,
                      style: Brand.text(13,
                          color: Brand.ink, weight: FontWeight.w600))),
            ),
          ),
      ],
    );
  }

  Widget _row(bool roomy, Widget name, Widget bar, Widget value) => roomy
      ? Row(children: [
          SizedBox(width: 108, child: name),
          Expanded(child: bar),
          SizedBox(width: 36, child: value),
        ])
      : Column(children: [
          Row(children: [Expanded(child: name), value]),
          const SizedBox(height: 4),
          bar,
        ]);
}

/// Kartu putih halaman hasil.
class KdCard extends StatelessWidget {
  final List<Widget> children;
  const KdCard({super.key, required this.children});

  @override
  Widget build(BuildContext context) => BrandCard(
        padding: const EdgeInsets.all(18),
        child: SizedBox(
          width: double.infinity,
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: children),
        ),
      );
}

/// Label kecil bernada: teks gelap di atas latar muda.
class KdPill extends StatelessWidget {
  const KdPill(this.text,
      {super.key, this.fg = Brand.blue, this.bg = Brand.tint});
  final String text;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(text,
            style: Brand.text(11.5, color: fg, weight: FontWeight.w600)),
      );
}

/// Kode RIASEC sebagai ubin huruf, lalu kode dan namanya sebagai teks
/// (huruf I pada ubin GSM mirip P, jadi kodenya selalu ikut ditulis).
class KdCodeRow extends StatelessWidget {
  final String code;
  final String title;
  const KdCodeRow({super.key, required this.code, required this.title});

  @override
  Widget build(BuildContext context) {
    final tiles = Row(mainAxisSize: MainAxisSize.min, children: [
      for (final l in code.split(''))
        Padding(padding: const EdgeInsets.only(right: 6), child: RiasecTile(l)),
    ]);
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(code, style: Brand.title(17, color: Brand.blue)),
        if (title.isNotEmpty) Text(title, style: Brand.text(13.5)),
      ],
    );
    return Semantics(
      label: 'Kode RIASEC $code, $title',
      excludeSemantics: true,
      child: brandRoomy(context)
          ? Row(children: [
              tiles,
              const SizedBox(width: 6),
              Expanded(child: text),
            ])
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [tiles, const SizedBox(height: 6), text]),
    );
  }
}

/// Pilihan tunggal berbentuk kartu (profesi target, jawaban Ikigai).
class KdOption extends StatelessWidget {
  const KdOption({
    super.key,
    required this.title,
    this.detail,
    required this.selected,
    required this.onTap,
  });
  final String title;
  final String? detail;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(Brand.fieldRadius);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      child: Material(
        color: selected ? Brand.tint : Colors.white,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 160),
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                  color: selected ? Brand.blue : Brand.line, width: 1.5),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KdRadio(selected),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: Brand.text(14.5,
                              color: Brand.ink, weight: FontWeight.w600)),
                      if (detail != null) ...[
                        const SizedBox(height: 4),
                        Text(detail!, style: Brand.text(13)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class KdRadio extends StatelessWidget {
  const KdRadio(this.selected, {super.key});
  final bool selected;

  @override
  Widget build(BuildContext context) => Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_off,
        color: selected ? Brand.blue : Brand.body,
        size: 22,
      );
}

/// Judul lembar bawah dengan tombol tutup.
class KdSheetTitle extends StatelessWidget {
  const KdSheetTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Semantics(
                header: true, child: Text(text, style: Brand.title(20))),
          ),
          IconButton(
            tooltip: 'Tutup',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded, color: Brand.ink),
          ),
        ],
      );
}

/// Catatan berwarna di dalam halaman.
class KdNote extends StatelessWidget {
  const KdNote({super.key, required this.icon, required this.text, this.title});
  final IconData icon;
  final String? title;
  final String text;

  @override
  Widget build(BuildContext context) => BrandCard(
        flat: true,
        color: Brand.tint,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Brand.blue),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null) ...[
                    KdSectionTitle(title!),
                    const SizedBox(height: 4),
                  ],
                  Text(text, style: Brand.text(13.5, color: Brand.ink)),
                ],
              ),
            ),
          ],
        ),
      );
}
