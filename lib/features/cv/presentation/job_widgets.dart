import 'package:flutter/material.dart';

import '../../auth/presentation/widgets/auth_kit.dart';
import '../../portfolio/presentation/portfolio_widgets.dart';

/// Cara halaman hasil ditutup.
class JobFitExit {
  final bool changed;

  /// Pengguna ingin langsung ke editor CV, bukan ke halaman tempel teks.
  final bool toEditor;
  const JobFitExit({this.changed = false, this.toEditor = false});
}

/// Kartu putih di halaman lowongan, dengan jarak ke kartu berikutnya.
class JobSurface extends StatelessWidget {
  const JobSurface(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(14),
      this.gap = 12});
  final Widget child;
  final EdgeInsets padding;
  final double gap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: gap),
        child: Material(
          color: Colors.white,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Color(0xFFE3E6EB)),
          ),
          child: Padding(
              padding: padding,
              child: SizedBox(width: double.infinity, child: child)),
        ),
      );
}

class JobNotice extends StatelessWidget {
  const JobNotice(
      {super.key, required this.text, this.warn = false, this.error = false});
  final String text;
  final bool warn, error;

  @override
  Widget build(BuildContext context) {
    final (fill, line, icon, ink) = error
        ? (
            const Color(0xFFFDECEC),
            const Color(0xFFF3B9BB),
            Icons.error_outline_rounded,
            AuthColors.error
          )
        : warn
            ? (
                const Color(0xFFFFF4E5),
                const Color(0xFFF5C77E),
                Icons.warning_amber_rounded,
                const Color(0xFF8A4B00)
              )
            : (
                const Color(0xFFE8F0FF),
                const Color(0xFFC9DAFF),
                Icons.info_outline_rounded,
                AuthColors.ink
              );
    return Semantics(
      liveRegion: error,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: line)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: ink),
          const SizedBox(width: 8),
          Expanded(
              child: Text(text,
                  style: poppins.copyWith(fontSize: 13, height: 1.5))),
        ]),
      ),
    );
  }
}
