import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../cv/domain/cv_models.dart';
import '../../persona/domain/persona_models.dart';
import '../../persona/presentation/persona_missions.dart';
import '../../persona/presentation/providers/persona_provider.dart';
import '../data/portfolio_repository.dart';
import 'activity_skills.dart';
import 'portfolio_widgets.dart';
import '../../panduan/guide_content.dart';
import '../../panduan/guide_spotlight.dart';

/// Tab Portofolio di Beranda: kartu CV Generator dan daftar
/// portofolio per semester.
class PortfolioTabView extends ConsumerStatefulWidget {
  const PortfolioTabView({super.key});

  @override
  ConsumerState<PortfolioTabView> createState() => _PortfolioTabViewState();
}

class _PortfolioTabViewState extends ConsumerState<PortfolioTabView> {
  late Future<List<PortfolioSemester>> _semesters;

  @override
  void initState() {
    super.initState();
    _semesters = _fetch();
  }

  /// Muat semester, lalu catat misi Portofolio bila kegiatannya sudah 5.
  Future<List<PortfolioSemester>> _fetch() {
    final missions = ref.read(personaMissionsProvider);
    final f = ref.read(portfolioRepositoryProvider).semesters();
    f
        .then((list) =>
            missions.completePortfolio(() async => totalActivities(list)))
        .ignore();
    return f;
  }

  Future<void> _reload() async {
    final f = _fetch();
    setState(() {
      _semesters = f;
    });
    await f.catchError((_) => <PortfolioSemester>[]);
  }

  void _open(String location) => context.push(location);

  @override
  Widget build(BuildContext context) {
    ref.listen(portfolioRevisionProvider, (_, __) => _reload());
    return FutureBuilder<List<PortfolioSemester>>(
      future: _semesters,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return PortfolioLoadError(
            title: 'Portofolio belum bisa dimuat',
            message: '${snap.error}',
            onRetry: _reload,
          );
        }
        final semesters = snap.data!;
        return GuideHost(GuideId.portofolio,
            child: RefreshIndicator(
              onRefresh: _reload,
              child: ListView(
                // Profil publik di ujung ikut dibangun, untuk Panduan Rexi.
                scrollCacheExtent: const ScrollCacheExtent.pixels(2400),
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                children: [
                  GuideTarget('portofolio.cv',
                      onTap: () => context.push('/cv'),
                      child: const _CvAtsCard()),
                  const SizedBox(height: 28),
                  Text('Portofolio Saya', style: Brand.title(18)),
                  const SizedBox(height: 4),
                  Text('Catat kegiatan ekstrakurikulermu per semester.',
                      style: poppins.copyWith(
                          fontSize: 13, height: 1.4, color: AuthColors.body)),
                  const SizedBox(height: 16),
                  if (semesters.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: PortfolioEmpty(
                        body:
                            'Tambahkan kegiatan ekstrakurikuler yang kamu ikuti '
                            'untuk karier masa depan.',
                        action: GuideTarget('portofolio.tambah',
                            child: AuthPrimaryButton(
                              label: 'Tambah Portofolio',
                              onPressed: () => _open('/portofolio/tambah'),
                            )),
                      ),
                    )
                  else ...[
                    for (final s in semesters) ...[
                      _SemesterCard(
                        semester: s,
                        onTap: () => _open('/portofolio/semester/${s.id}'),
                      ),
                      const SizedBox(height: 12),
                    ],
                    const SizedBox(height: 8),
                    GuideTarget('portofolio.tambah',
                        child: AuthPrimaryButton(
                          label: 'Tambah Portofolio',
                          onPressed: () => _open('/portofolio/tambah'),
                        )),
                    if (totalActivities(semesters) > 0) ...[
                      const PortfolioSkillSection(),
                      const SizedBox(height: 32),
                      Text('Profil publik', style: Brand.title(18)),
                      const SizedBox(height: 4),
                      Text(
                          'Bagikan kegiatan pilihanmu ke recruiter lewat satu tautan. '
                          'Kamu yang menentukan isinya.',
                          style: poppins.copyWith(
                              fontSize: 13,
                              height: 1.5,
                              color: AuthColors.body)),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: GuideTarget('portofolio.publik',
                            child: PortfolioOutlineButton(
                              key: const Key('open-public'),
                              icon: Icons.link_rounded,
                              label: 'Atur profil publik',
                              onPressed: () => _open('/portofolio/publik'),
                            )),
                      ),
                    ],
                  ],
                ],
              ),
            ));
      },
    );
  }
}

/// Pintu masuk CV Generator. Terbuka untuk Achiever; persona lain melihat
/// syaratnya.
class _CvAtsCard extends ConsumerWidget {
  const _CvAtsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final achiever =
        ref.watch(personaProvider).finalPersona == PersonaType.achiever;
    final roomy = brandRoomy(context);
    return BrandCard(
      gradient: Brand.deep,
      radius: 26,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('CV ATS dari Portofolio',
                    style: Brand.title(18, color: Colors.white)),
              ),
              if (roomy)
                Image.asset('assets/images/brand/ikon_cv.webp',
                    height: 52, excludeFromSemantics: true),
            ],
          ),
          const SizedBox(height: 10),
          Text(
              'Rextra AI menyusun draf CV ATS dari portofolio, Jejak Studi, '
              'dan tautan profesionalmu. Kamu mengedit drafnya lalu mengunduh '
              'PDF.',
              style: Brand.text(13, color: Brand.onBlue)),
          const SizedBox(height: 10),
          Text(
              achiever
                  ? '$cvDraftCost token per draf. Mengedit dan mengunduh ulang gratis.'
                  : 'Terbuka setelah kamu menjadi Achiever.',
              style:
                  Brand.text(13, color: Colors.white, weight: FontWeight.w600)),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('open-cv'),
            onPressed: () => context.push('/cv'),
            icon: Icon(
                achiever ? Icons.description_outlined : Icons.lock_outline,
                size: 18),
            label: Text(achiever ? 'Buka CV Generator' : 'Lihat syaratnya'),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Brand.blue,
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              shape: const StadiumBorder(),
              textStyle: Brand.text(14, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _SemesterCard extends StatelessWidget {
  const _SemesterCard({required this.semester, required this.onTap});
  final PortfolioSemester semester;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Di layar 320 chip status turun ke bawah teks.
    final roomy = brandWidth(context) >= 350;
    final status = SemesterStatusChip(semester.status);
    return BrandCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          const BrandIconTile(icon: Icons.folder_rounded, size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Semester ${semester.semester}',
                    style: Brand.text(15,
                        color: Brand.ink, weight: FontWeight.w600)),
                Text('${semester.activityCount} kegiatan',
                    style: Brand.text(13)),
                if (!roomy) ...[const SizedBox(height: 6), status],
              ],
            ),
          ),
          if (roomy) status,
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right_rounded, color: Brand.blue),
        ],
      ),
    );
  }
}
