import 'package:flutter/material.dart';

import '../auth/presentation/widgets/auth_kit.dart';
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
    final (icon, title, body, action, route) =
        switch (study.complete! ? study.kind : null) {
      null => (
          Icons.badge_rounded,
          'Lengkapi profilmu',
          'Pilih tujuanmu supaya Beranda menyesuaikan.',
          'Lengkapi Profil',
          profileRoute
        ),
      StudyKind.sma => (
          Icons.school_rounded,
          'Mencari jurusan kuliah?',
          'Kenali minatmu dulu sebelum menentukan pilihan jurusan.',
          'Buka Kenali Diri',
          '/kenali'
        ),
      StudyKind.mahasiswa => (
          Icons.flag_rounded,
          'Bersiap mencari kerja?',
          'Tentukan profesi tujuanmu dan susun langkahnya.',
          'Buka Rencana Karier',
          '/rencana-karier'
        ),
      StudyKind.smk => (
          Icons.work_rounded,
          'Lanjut kerja setelah lulus?',
          'Lihat pilihan profesi dan kemampuan yang dibutuhkan.',
          'Buka Kamus Karier',
          '/home?tab=kamus'
        ),
    };
    return Material(
      key: const Key('home-goal-card'),
      color: Colors.white,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AuthColors.line)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onOpen(route),
        child: Semantics(
          button: true,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: const Color(0xFFEAF1FF),
                      borderRadius: BorderRadius.circular(12)),
                  child: Icon(icon, size: 22, color: AuthColors.blue),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AuthColors.ink)),
                      const SizedBox(height: 2),
                      Text(body,
                          style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 13,
                              height: 1.45,
                              color: AuthColors.body)),
                      const SizedBox(height: 8),
                      Text(action,
                          style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AuthColors.blue)),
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
