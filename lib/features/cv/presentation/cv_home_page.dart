import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../persona/domain/persona_models.dart';
import '../../persona/presentation/providers/persona_provider.dart';
import '../../portfolio/presentation/portfolio_widgets.dart';
import '../data/cv_repository.dart';
import '../domain/cv_models.dart';
import '../domain/cv_tailor.dart';
import 'cv_format.dart';
import '../../panduan/guide_content.dart';
import '../../panduan/guide_spotlight.dart';

/// CV Generator: terbuka untuk Achiever (K1). Berisi tombol buat CV dan
/// riwayat CV. Draf lama bisa dibuka dan diunduh ulang tanpa biaya.
class CvHomePage extends ConsumerStatefulWidget {
  const CvHomePage({super.key});

  @override
  ConsumerState<CvHomePage> createState() => _CvHomePageState();
}

class _CvHomePageState extends ConsumerState<CvHomePage> {
  /// Dimuat hanya untuk Achiever.
  Future<List<CvSummary>>? _list;

  @override
  void initState() {
    super.initState();
    if (ref.read(personaProvider).finalPersona == null) {
      ref.read(personaProvider.notifier).fetchExistingPersona();
    }
  }

  Future<void> _reload() async {
    final f = ref.read(cvRepositoryProvider).list();
    setState(() => _list = f);
    await f.catchError((_) => <CvSummary>[]);
  }

  Future<void> _open(String location) async {
    await context.push(location);
    if (mounted) _reload();
  }

  Future<void> _delete(CvSummary cv) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus CV ini?'),
        content: Text(
            '"${cv.title}" akan dihapus. Token yang sudah dipakai tidak kembali.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(foregroundColor: AuthColors.error),
              child: const Text('Hapus')),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    try {
      await ref.read(cvRepositoryProvider).delete(cv.id);
      if (mounted) showSavedToast(context, 'CV dihapus');
      _reload();
    } on CvException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final persona = ref.watch(personaProvider).finalPersona;
    return Scaffold(
      appBar: AuthAppBar(
          title: 'CV Generator',
          onBack: () => popOrGo(context, '/home?tab=portofolio')),
      body: switch (persona) {
        null => const Center(child: CircularProgressIndicator()),
        PersonaType.achiever => _achiever(),
        _ => const _Locked(),
      },
    );
  }

  Widget _achiever() {
    _list ??= ref.read(cvRepositoryProvider).list();
    return GuideHost(GuideId.cv,
        child: RefreshIndicator(
          onRefresh: _reload,
          child: ListView(
            scrollCacheExtent: const ScrollCacheExtent.pixels(1200),
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
            children: [
              Text('CV dari datamu sendiri',
                  style: poppins.copyWith(
                      fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(
                'REXTRA AI menyusun draf dari Portofolio, Jejak Studi, dan '
                'Tautan Profesional. Kamu memeriksa dan mengedit drafnya, lalu '
                'mengunduhnya sebagai CV ATS atau CV Profesional dengan foto.',
                style: poppins.copyWith(
                    fontSize: 13, height: 1.5, color: AuthColors.body),
              ),
              const SizedBox(height: 10),
              Text(
                  'Biaya $cvDraftCost token per draf, atau $cvTailorCost token untuk versi yang disesuaikan dengan satu lowongan. Mengedit dan mengunduh ulang gratis.',
                  style: poppins.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AuthColors.ink)),
              const SizedBox(height: 16),
              GuideTarget('cv.buat',
                  onTap: () => _open('/cv/buat'),
                  child: AuthPrimaryButton(
                      label: 'Buat CV Baru',
                      onPressed: () => _open('/cv/buat'))),
              const SizedBox(height: 12),
              GuideTarget('cv.foto',
                  child: Material(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: Color(0xFFE3E6EB)),
                    ),
                    child: ListTile(
                      key: const Key('cv-photo-entry'),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      leading: const Icon(Icons.portrait_outlined,
                          color: AuthColors.blue),
                      title: Text('Foto untuk CV Profesional',
                          style: poppins.copyWith(
                              fontSize: 14, fontWeight: FontWeight.w600)),
                      subtitle: Text(
                          'Foto formal dengan jas, dipakai di setiap CV Profesional.',
                          style: poppins.copyWith(
                              fontSize: 12,
                              height: 1.4,
                              color: AuthColors.body)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/cv/foto'),
                    ),
                  )),
              const SizedBox(height: 28),
              GuideTarget('cv.riwayat',
                  child: Text('Riwayat CV',
                      style: poppins.copyWith(
                          fontSize: 16, fontWeight: FontWeight.w700))),
              const SizedBox(height: 10),
              FutureBuilder<List<CvSummary>>(
                future: _list,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snap.hasError) {
                    return PortfolioLoadError(
                        title: 'Riwayat CV belum bisa dimuat',
                        message: '${snap.error}',
                        onRetry: _reload);
                  }
                  final list = snap.data!;
                  if (list.isEmpty) {
                    return Text(
                        'Belum ada CV. Draf yang kamu buat akan muncul di sini.',
                        style: poppins.copyWith(
                            fontSize: 13, height: 1.5, color: AuthColors.body));
                  }
                  return Column(children: [
                    for (final cv in list) ...[
                      _CvTile(
                        cv: cv,
                        onTap: () => _open('/cv/${cv.id}'),
                        onDelete: () => _delete(cv),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ]);
                },
              ),
            ],
          ),
        ));
  }
}

class _CvTile extends StatelessWidget {
  const _CvTile(
      {required this.cv, required this.onTap, required this.onDelete});
  final CvSummary cv;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE3E6EB)),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
          child: Row(
            children: [
              const Icon(Icons.description_outlined,
                  color: AuthColors.blue, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(cv.title,
                        style: poppins.copyWith(
                            fontSize: 15, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    if (cv.forJob)
                      Text(
                          [
                            'Versi untuk lowongan',
                            if (cv.company.isNotEmpty) cv.company
                          ].join(' · '),
                          style: poppins.copyWith(
                              fontSize: 12.5,
                              height: 1.4,
                              fontWeight: FontWeight.w600,
                              color: AuthColors.ink)),
                    Text(
                        'ATS & Profesional · ${cvLanguageLabel(cv.language)} · Diubah ${cvDate(cv.updatedAt)}',
                        style: poppins.copyWith(
                            fontSize: 12.5, color: AuthColors.body)),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Pilihan untuk ${cv.title}',
                onSelected: (_) => onDelete(),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'delete', child: Text('Hapus')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Locked extends StatelessWidget {
  const _Locked();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline_rounded,
                size: 44, color: AuthColors.hint),
            const SizedBox(height: 12),
            Text('CV Generator terbuka untuk Achiever',
                textAlign: TextAlign.center,
                style: poppins.copyWith(
                    fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text(
              'Selesaikan misi persona sampai Achiever. Dari Builder, kamu naik '
              'setelah mencatat 5 kegiatan di Portofolio. Setelah itu REXTRA AI '
              'bisa menyusun draf CV ATS dari datamu.',
              textAlign: TextAlign.center,
              style: poppins.copyWith(height: 1.5, color: AuthColors.body),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => popOrGo(context, '/home?tab=portofolio'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              child: const Text('Kembali ke Portofolio'),
            ),
          ],
        ),
      ),
    );
  }
}
