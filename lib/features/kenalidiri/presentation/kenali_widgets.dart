import 'package:flutter/material.dart';

import '../../../core/utils/nav_utils.dart';

/// Shared pieces of the Kenali Diri test and result screens (Figma
/// "UI MOBILE (SLICING)": REXTRA blue, Poppins, rounded 16 buttons).
const kdBlue = Color(0xFF0057FF);
const kdTitleBlue = Color(0xFF1E63F6);
const kdInk = Color(0xFF111827);
const kdBody = Color(0xFF374151);
const kdMuted = Color(0xFF4B5563);
const kdLine = Color(0xFFD1D5DB);
const kdError = Color(0xFFB91C1C);

/// One colour per RIASEC letter; white text passes 4.5:1 on each.
const riasecColors = {
  'R': Color(0xFF9F1D1D),
  'I': Color(0xFF1E2A78),
  'A': Color(0xFF1F6F3A),
  'S': Color(0xFF0E6178),
  'E': Color(0xFF9A3412),
  'C': Color(0xFF5B21B6),
};


PreferredSizeWidget kdAppBar(
  BuildContext context,
  String title, {
  VoidCallback? onBack,
  String fallback = '/kenali',
}) {
  return AppBar(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.white,
    elevation: 0,
    centerTitle: true,
    leading: IconButton(
      tooltip: 'Kembali',
      icon: const Icon(Icons.arrow_back_ios_new),
      onPressed: onBack ?? () => popOrGo(context, fallback),
    ),
    title: Text(
      title,
      style: const TextStyle(
        color: kdTitleBlue,
        fontSize: 20,
        fontWeight: FontWeight.w900,
      ),
    ),
  );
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
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
    final child = busy
        ? const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: kdBlue),
          )
        : Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          );
    return SizedBox(
      width: double.infinity,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: outline
            ? OutlinedButton(
                onPressed: busy ? null : onPressed,
                style: OutlinedButton.styleFrom(
                  foregroundColor: kdInk,
                  side: const BorderSide(color: kdLine),
                  shape: shape,
                ),
                child: child,
              )
            : ElevatedButton(
                onPressed: busy ? null : onPressed,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kdBlue,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: const Color(0xFFE5E7EB),
                  disabledForegroundColor: kdMuted,
                  elevation: 0,
                  shape: shape,
                ),
                child: child,
              ),
      ),
    );
  }
}

/// Pinned bottom area with a top divider, as in the Figma test frames.
class KdBottomBar extends StatelessWidget {
  final List<Widget> children;
  const KdBottomBar({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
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
              Text(
                message!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, color: kdBody),
              ),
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
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: kdError, size: 40),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, color: kdBody, height: 1.5),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: 200,
              child: KdButton(label: 'Coba lagi', onPressed: onRetry),
            ),
          ],
        ),
      ),
    );
  }
}

/// Figma 6742:94544 / 6742:94894: the screen before each subtest.
class KdTransition extends StatelessWidget {
  final String subtitle;
  final String pill;
  final String bannerAsset;
  final List<String> steps;
  final VoidCallback onNext;

  const KdTransition({
    super.key,
    required this.subtitle,
    required this.pill,
    required this.bannerAsset,
    required this.steps,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            children: [
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700, color: kdInk),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.asset(
                  bannerAsset,
                  height: 170,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1E63F6), Color(0xFF38BDF8)],
                  ),
                ),
                child: Text(
                  pill,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Langkah Pengerjaan',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w800, color: kdInk),
              ),
              const SizedBox(height: 10),
              for (final s in steps)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(Icons.auto_awesome, size: 16, color: kdBlue),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(s,
                            style: const TextStyle(
                                fontSize: 14, height: 1.5, color: kdBody)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        KdBottomBar(children: [KdButton(label: 'Lanjutkan', onPressed: onNext)]),
      ],
    );
  }
}

/// Section heading on result pages.
class KdSectionTitle extends StatelessWidget {
  final String text;
  const KdSectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(
        text,
        style: const TextStyle(
            fontSize: 18, fontWeight: FontWeight.w900, color: kdInk),
      ),
    );
  }
}

class KdBullets extends StatelessWidget {
  final List<String> items;
  const KdBullets(this.items, {super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final s in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('•  ',
                    style: TextStyle(fontSize: 14, color: kdBlue, height: 1.5)),
                Expanded(
                  child: Text(s,
                      style: const TextStyle(
                          fontSize: 14, height: 1.5, color: kdBody)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Six RIASEC score bars (raw sum, 12–60 per type).
class KdRiasecBars extends StatelessWidget {
  final Map<String, int> scores;
  const KdRiasecBars(this.scores, {super.key});

  static const names = {
    'R': 'Realistic',
    'I': 'Investigative',
    'A': 'Artistic',
    'S': 'Social',
    'E': 'Enterprising',
    'C': 'Conventional',
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final l in names.keys)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Semantics(
              label: '${names[l]}: ${scores[l] ?? 0} dari 60',
              excludeSemantics: true,
              child: Row(
                children: [
                  SizedBox(
                    width: 112,
                    child: Text(names[l]!,
                        style: const TextStyle(fontSize: 13, color: kdBody)),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: ((scores[l] ?? 0) / 60).clamp(0, 1).toDouble(),
                        minHeight: 10,
                        backgroundColor: const Color(0xFFE5E7EB),
                        color: kdBlue,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 26,
                    child: Text('${scores[l] ?? 0}',
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// White rounded panel on the light-blue result background.
class KdCard extends StatelessWidget {
  final List<Widget> children;
  const KdCard({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: children),
    );
  }
}

/// RIASEC code as coloured letter tiles followed by its title.
class KdCodeRow extends StatelessWidget {
  final String code;
  final String title;
  const KdCodeRow({super.key, required this.code, required this.title});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Kode RIASEC $code, $title',
      excludeSemantics: true,
      child: Row(
        children: [
          for (final l in code.split(''))
            Container(
              margin: const EdgeInsets.only(right: 6),
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: riasecColors[l] ?? kdBlue,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(l,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 18)),
            ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(title,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w800, color: kdInk)),
          ),
        ],
      ),
    );
  }
}
