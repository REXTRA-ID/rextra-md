import 'package:flutter/material.dart';

import '../../auth/presentation/widgets/auth_kit.dart';
import '../data/checkout_repository.dart';
import 'payment_method_widgets.dart' show dangerRed;

const _text = TextStyle(fontFamily: 'Poppins', color: AuthColors.ink);

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', //
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// Mis. "28 Des 2026, 21.54" dalam waktu perangkat.
String transactionTime(DateTime t) {
  final l = t.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${l.day} ${_months[l.month - 1]} ${l.year}, '
      '${two(l.hour)}.${two(l.minute)}';
}

/// Badge status transaksi. Gagal (sistem) abu gelap, Dibatalkan (pengguna)
/// merah, agar keduanya tidak tertukar.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});
  final TransactionStatus status;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = switch (status) {
      TransactionStatus.success => (
          const Color(0xFF17803D),
          const Color(0xFFE6F4EA)
        ),
      TransactionStatus.pending => (
          const Color(0xFF9A4F00),
          const Color(0xFFFFF1DF)
        ),
      TransactionStatus.failed => (
          const Color(0xFF3F444B),
          const Color(0xFFECEEF1)
        ),
      TransactionStatus.cancelled => (dangerRed, const Color(0xFFFDECEC)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(status.label,
          style: _text.copyWith(
              fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
    );
  }
}

/// ID transaksi dalam chip.
class TransactionIdChip extends StatelessWidget {
  const TransactionIdChip({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
            color: const Color(0xFFF1F3F6),
            borderRadius: BorderRadius.circular(8)),
        child: Text(id,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _text.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AuthColors.body)),
      );
}

/// Satu item: ikon jenis, nama, keterangan, dan harga bila ada.
class TransactionItemRow extends StatelessWidget {
  const TransactionItemRow(
      {super.key,
      required this.title,
      required this.subtitle,
      required this.kind,
      this.price});
  final String title;
  final String subtitle;
  final TransactionItemKind kind;
  final String? price;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
                color: const Color(0xFFE8F0FF),
                borderRadius: BorderRadius.circular(10)),
            child: Icon(
                kind == TransactionItemKind.membership
                    ? Icons.workspace_premium_rounded
                    : Icons.toll_rounded,
                size: 22,
                color: AuthColors.blue),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: _text.copyWith(
                        fontSize: 14,
                        height: 1.35,
                        fontWeight: FontWeight.w600)),
                if (subtitle.isNotEmpty)
                  Text(subtitle,
                      style:
                          _text.copyWith(fontSize: 12, color: AuthColors.body)),
              ],
            ),
          ),
          if (price != null) ...[
            const SizedBox(width: 8),
            Text(price!,
                style:
                    _text.copyWith(fontSize: 14, fontWeight: FontWeight.w600)),
          ],
        ],
      );
}

/// Kerangka kartu selama daftar dimuat.
class TransactionCardSkeleton extends StatelessWidget {
  const TransactionCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    Widget bar(double w, double h) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
              color: const Color(0xFFE9ECF1),
              borderRadius: BorderRadius.circular(6)),
        );
    return Semantics(
      label: 'Memuat transaksi',
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AuthColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [bar(150, 20), const Spacer(), bar(72, 20)]),
            const SizedBox(height: 14),
            Row(children: [
              bar(40, 40),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  bar(160, 14),
                  const SizedBox(height: 6),
                  bar(90, 12)
                ],
              ),
            ]),
            const SizedBox(height: 14),
            Row(children: [bar(90, 18), const Spacer(), bar(88, 36)]),
          ],
        ),
      ),
    );
  }
}

/// Pesan kosong, tanpa hasil, atau gagal dimuat, dengan aksi opsional.
class HistoryMessage extends StatelessWidget {
  const HistoryMessage(
      {super.key,
      required this.icon,
      required this.title,
      required this.body,
      this.action,
      this.onAction});
  final IconData icon;
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(32, 56, 32, 32),
        children: [
          Icon(icon, size: 56, color: AuthColors.hint),
          const SizedBox(height: 14),
          Text(title,
              textAlign: TextAlign.center,
              style: _text.copyWith(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(body,
              textAlign: TextAlign.center,
              style: _text.copyWith(
                  fontSize: 14, height: 1.5, color: AuthColors.body)),
          if (action != null) ...[
            const SizedBox(height: 18),
            Center(
              child: FilledButton(
                onPressed: onAction,
                style: FilledButton.styleFrom(
                  backgroundColor: AuthColors.blue,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(160, 48),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  textStyle: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 15,
                      fontWeight: FontWeight.w600),
                ),
                child: Text(action!),
              ),
            ),
          ],
        ],
      );
}
