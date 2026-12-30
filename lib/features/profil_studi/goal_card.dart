import 'package:flutter/material.dart';

import '../../core/brand/brand.dart';
import '../../core/brand/brand_widgets.dart';
import 'study_profile.dart';

/// Satu ajakan di Beranda sesuai tujuan pengguna, atau ajakan melengkapi
/// profil bila datanya belum ada.
class GoalCard extends StatelessWidget {
  const GoalCard({super.key, required this.study, required this.onOpen});

  final StudyProfile study;

  /// Menerima rute yang dituju.
  final ValueChanged<String> onOpen;

  static const profileRoute = '/profil/lengkapi';

  @override
  Widget build(BuildContext context) {
    // Server belum mengenal data studi: jangan menagih apa pun.
    if (study.complete == null) return const SizedBox.shrink();
    final (pose, title, body, action, route) =
        switch (study.complete! ? study.kind : null) {
      null => (
          RexiPose.menulis,
          'Lengkapi profilmu',
          'Pilih tujuanmu supaya Beranda menyesuaikan.',
          'Lengkapi Profil',
          profileRoute
        ),
      StudyKind.sma => (
          RexiPose.wisuda,
          'Mencari jurusan kuliah?',
          'Kenali minatmu dulu sebelum menentukan pilihan jurusan.',
          'Buka Kenali Diri',
          '/kenali'
        ),
      StudyKind.mahasiswa => (
          RexiPose.laptop,
          'Bersiap mencari kerja?',
          'Tentukan profesi tujuanmu dan susun langkahnya.',
          'Buka Rencana Karier',
          '/rencana-karier'
        ),
      StudyKind.smk => (
          RexiPose.tangga,
          'Lanjut kerja setelah lulus?',
          'Lihat pilihan profesi dan kemampuan yang dibutuhkan.',
          'Buka Kamus Karier',
          '/home?tab=kamus'
        ),
    };
    final roomy = brandRoomy(context);
    return Semantics(
      button: true,
      child: BrandCard(
        key: const Key('home-goal-card'),
        onTap: () => onOpen(route),
        gradient: Brand.deep,
        radius: 26,
        padding: const EdgeInsets.fromLTRB(18, 18, 14, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: Brand.title(18, color: Colors.white)),
                      const SizedBox(height: 6),
                      Text(body, style: Brand.text(13, color: Brand.onBlue)),
                    ],
                  ),
                ),
                if (roomy) ...[
                  const SizedBox(width: 8),
                  Rexi(pose, height: 104),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(99)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(
                  child: Text(action,
                      style: Brand.text(13,
                          color: Brand.blue, weight: FontWeight.w600)),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.arrow_forward_rounded,
                    size: 17, color: Brand.blue),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}
