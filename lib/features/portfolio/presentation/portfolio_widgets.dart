import 'package:flutter/material.dart';

import '../../auth/presentation/widgets/auth_kit.dart';
import '../data/portfolio_repository.dart';

const portfolioArt = 'assets/images/design2025';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', //
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// `10 Jan 2024`
String formatDateId(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// `10-01-2024`, format isian tanggal di desain.
String formatDateInput(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';

const poppins = TextStyle(fontFamily: 'Poppins', color: AuthColors.ink);

/// Chip status semester portofolio.
class SemesterStatusChip extends StatelessWidget {
  const SemesterStatusChip(this.status, {super.key});
  final SemesterStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      SemesterStatus.completed => (
          const Color(0xFFE6F6EC),
          const Color(0xFF17803D)
        ),
      SemesterStatus.ongoing => (const Color(0xFFE8F0FF), AuthColors.blue),
      SemesterStatus.planned => (const Color(0xFFF1F2F4), AuthColors.body),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(status.label,
          style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: fg)),
    );
  }
}

/// Ilustrasi + judul + penjelasan untuk daftar yang masih kosong.
class PortfolioEmpty extends StatelessWidget {
  const PortfolioEmpty({super.key, required this.body, this.action});
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Image.asset('$portfolioArt/portfolio_empty.png',
            height: 170, excludeFromSemantics: true),
        const SizedBox(height: 20),
        Text('Portofolio Masih Kosong',
            textAlign: TextAlign.center,
            style: poppins.copyWith(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(body,
            textAlign: TextAlign.center,
            style: poppins.copyWith(
                fontSize: 14, height: 1.55, color: AuthColors.body)),
        if (action != null) ...[const SizedBox(height: 24), action!],
      ],
    );
  }
}

/// Tampilan gagal memuat dengan tombol coba lagi.
class PortfolioLoadError extends StatelessWidget {
  const PortfolioLoadError(
      {super.key,
      required this.title,
      required this.message,
      required this.onRetry});
  final String title;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded,
                size: 44, color: AuthColors.hint),
            const SizedBox(height: 12),
            Text(title,
                textAlign: TextAlign.center,
                style: poppins.copyWith(
                    fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text(message,
                textAlign: TextAlign.center,
                style: poppins.copyWith(color: AuthColors.body)),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}

/// Tombol kecil bergaris dengan ikon, seperti "Tambah" di desain.
class PortfolioOutlineButton extends StatelessWidget {
  const PortfolioOutlineButton(
      {super.key,
      required this.icon,
      required this.label,
      required this.onPressed});
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: AuthColors.ink,
        minimumSize: const Size(0, 44),
        side: const BorderSide(color: AuthColors.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(
            fontFamily: 'Poppins', fontSize: 14, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Snackbar hijau "Berhasil disimpan" seperti di desain Detail Kegiatan.
void showSavedToast(BuildContext context, [String text = 'Berhasil disimpan']) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colors.white,
      elevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AuthColors.line),
      ),
      content: Row(
        children: [
          const Icon(Icons.check_circle_rounded, color: Color(0xFF17803D)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: poppins.copyWith(
                    fontSize: 15, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    ));
}

/// Dialog konfirmasi hapus. Mengembalikan `true` bila pengguna setuju.
Future<bool> confirmDelete(BuildContext context,
    {required String title, required String body}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal')),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: TextButton.styleFrom(foregroundColor: AuthColors.error),
          child: const Text('Hapus'),
        ),
      ],
    ),
  );
  return ok == true;
}
