import 'package:flutter/material.dart';

import '../../auth/presentation/widgets/auth_kit.dart';

const kamusNavy = Color(0xFF0B1F66);
const kamusLikeRed = Color(0xFFD92D20);
const kamusPoppins = TextStyle(fontFamily: 'Poppins', color: AuthColors.ink);

/// Ikon per kategori utama. Dicocokkan lewat kode atau nama kategori dari
/// server (keduanya kata yang sama, misalnya ENGINEERING / Engineering).
IconData kamusCategoryIcon(String codeOrName) =>
    switch (codeOrName.trim().toUpperCase()) {
      'BUSINESS' => Icons.business_center_rounded,
      'DATA' => Icons.query_stats_rounded,
      'DESIGN' => Icons.format_paint_rounded,
      'ENGINEERING' => Icons.code_rounded,
      'FINANCE' => Icons.account_balance_wallet_rounded,
      'LEGAL' => Icons.gavel_rounded,
      'MARKETING' => Icons.campaign_rounded,
      'OPERATIONS' => Icons.settings_suggest_rounded,
      'PEOPLE' => Icons.groups_rounded,
      'PRODUCT' => Icons.rocket_launch_rounded,
      _ => Icons.work_outline_rounded,
    };

/// Foto profesi, atau bidang bergradasi dengan ikon kategorinya selama
/// foto belum tersedia atau gagal dimuat.
class ProfessionImage extends StatelessWidget {
  const ProfessionImage(
      {super.key,
      required this.imageUrl,
      required this.category,
      this.iconSize = 34});

  final String? imageUrl;
  final String category;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final fallback = DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF015DFC), Color(0xFF20D4E2)],
        ),
      ),
      child: Center(
        child: Icon(kamusCategoryIcon(category),
            size: iconSize, color: Colors.white),
      ),
    );
    final url = imageUrl;
    return ExcludeSemantics(
      child: url == null
          ? fallback
          : Image.network(url,
              fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback),
    );
  }
}

String planCountLabel(int n) => '$n orang menambahkan ke rencana karier';
String likeCountLabel(int n) => '$n orang menyukai';

/// Ikon orang + angka: jumlah mahasiswa yang memasukkan profesi ke Rencana
/// Karier.
class PlanCount extends StatelessWidget {
  const PlanCount({super.key, required this.count, this.size = 14});
  final int count;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: planCountLabel(count),
      excludeSemantics: true,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.groups_rounded, size: size + 6, color: AuthColors.blue),
        const SizedBox(width: 4),
        Text('$count',
            style: kamusPoppins.copyWith(
                fontSize: size,
                fontWeight: FontWeight.w600,
                color: AuthColors.blue)),
      ]),
    );
  }
}

/// Hati + angka: jumlah mahasiswa yang menyukai profesi.
class LikeCount extends StatelessWidget {
  const LikeCount(
      {super.key, required this.count, required this.liked, this.size = 14});
  final int count;
  final bool liked;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          size: size + 6, color: kamusLikeRed),
      const SizedBox(width: 4),
      Text('$count',
          style: kamusPoppins.copyWith(
              fontSize: size,
              fontWeight: FontWeight.w600,
              color: kamusLikeRed)),
    ]);
  }
}
