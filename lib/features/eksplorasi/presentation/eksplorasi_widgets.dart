import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/widgets/auth_kit.dart';
import '../../portfolio/presentation/portfolio_widgets.dart';
import '../data/exploration_repository.dart';

/// Hari ini, bisa diganti di test.
final explorationTodayProvider = Provider<DateTime>((_) => DateTime.now());

const _green = Color(0xFF17803D);
const _amber = Color(0xFFB45309);

/// Chip status kegiatan.
class ActivityStatusChip extends StatelessWidget {
  const ActivityStatusChip(this.status, {super.key});
  final ActivityStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      ActivityStatus.planned => (const Color(0xFFF1F2F4), AuthColors.body),
      ActivityStatus.ongoing => (const Color(0xFFE8F0FF), AuthColors.blue),
      ActivityStatus.done => (const Color(0xFFE6F6EC), _green),
      ActivityStatus.failed => (
          const Color(0xFFFDECEC),
          const Color(0xFFC0262D)
        ),
      ActivityStatus.canceled => (const Color(0xFFF1F2F4), AuthColors.body),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(status.label,
          style: poppins.copyWith(
              fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
    );
  }
}

/// Ikon dan warna untuk status satu tahap.
(IconData, Color) stageLook(StageStatus s) => switch (s) {
      StageStatus.waiting => (
          Icons.radio_button_unchecked_rounded,
          AuthColors.hint
        ),
      StageStatus.passed => (Icons.check_circle_rounded, _green),
      StageStatus.failed => (Icons.cancel_rounded, const Color(0xFFC0262D)),
    };

/// Label tenggat, warnanya makin tegas bila makin dekat.
class DeadlineBadge extends StatelessWidget {
  const DeadlineBadge(this.daysLeft, {super.key});
  final int daysLeft;

  @override
  Widget build(BuildContext context) {
    final near = daysLeft <= 1;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: near ? const Color(0xFFFFF4E5) : const Color(0xFFF1F2F4),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(deadlineLabel(daysLeft),
          style: poppins.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: near ? _amber : AuthColors.body)),
    );
  }
}

/// `1 Feb 2026 – 31 Jul 2026`, atau satu tanggal saja bila hanya satu.
String? dateRange(DateTime? start, DateTime? end) {
  if (start == null && end == null) return null;
  if (start != null && end != null) {
    return '${formatDateId(start)} – ${formatDateId(end)}';
  }
  return start != null
      ? 'Mulai ${formatDateId(start)}'
      : 'Sampai ${formatDateId(end!)}';
}

/// Chip pilihan tunggal (filter daftar, hasil tahap) yang bisa turun baris.
class OptionChip extends StatelessWidget {
  const OptionChip(
      {super.key,
      required this.label,
      required this.selected,
      required this.onSelected});
  final String label;
  final bool selected;
  final VoidCallback? onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: onSelected == null ? null : (_) => onSelected!(),
      labelStyle: poppins.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: selected ? AuthColors.blue : AuthColors.body),
      selectedColor: const Color(0xFFE8F0FF),
      backgroundColor: Colors.white,
      side: BorderSide(color: selected ? AuthColors.blue : AuthColors.line),
      showCheckmark: false,
    );
  }
}
