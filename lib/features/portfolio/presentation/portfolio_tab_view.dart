import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/presentation/widgets/auth_kit.dart';
import '../../cv/domain/cv_models.dart';
import '../../persona/domain/persona_models.dart';
import '../../persona/presentation/persona_missions.dart';
import '../../persona/presentation/providers/persona_provider.dart';
import '../data/portfolio_repository.dart';
import 'activity_skills.dart';
import 'portfolio_widgets.dart';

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
        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
            children: [
              const _CvAtsCard(),
              const SizedBox(height: 28),
              Text('Portofolio Saya',
                  style: poppins.copyWith(
                      fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('Catat kegiatan ekstrakurikulermu per semester.',
                  style: poppins.copyWith(
                      fontSize: 13, height: 1.4, color: AuthColors.body)),
              const SizedBox(height: 16),
              if (semesters.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: PortfolioEmpty(
                    body: 'Tambahkan kegiatan ekstrakurikuler yang kamu ikuti '
                        'untuk karier masa depan.',
                    action: AuthPrimaryButton(
                      label: 'Tambah Portofolio',
                      onPressed: () => _open('/portofolio/tambah'),
                    ),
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
                AuthPrimaryButton(
                  label: 'Tambah Portofolio',
                  onPressed: () => _open('/portofolio/tambah'),
                ),
                if (totalActivities(semesters) > 0) ...[
                  const PortfolioSkillSection(),
                  const SizedBox(height: 32),
                  Text('Profil publik',
                      style: poppins.copyWith(
                          fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(
                      'Bagikan kegiatan pilihanmu ke recruiter lewat satu tautan. '
                      'Kamu yang menentukan isinya.',
                      style: poppins.copyWith(
                          fontSize: 13, height: 1.5, color: AuthColors.body)),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PortfolioOutlineButton(
                      key: const Key('open-public'),
                      icon: Icons.link_rounded,
                      label: 'Atur profil publik',
                      onPressed: () => _open('/portofolio/publik'),
                    ),
                  ),
                ],
              ],
            ],
          ),
        );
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
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE3E6EB)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0F102A5C), blurRadius: 16, offset: Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('CV ATS dari Portofolio',
              style:
                  poppins.copyWith(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(
            'REXTRA AI menyusun draf CV ATS dari portofolio, Jejak Studi, dan '
            'tautan profesionalmu. Kamu mengedit drafnya lalu mengunduh PDF.',
            style: poppins.copyWith(
                fontSize: 13, height: 1.55, color: AuthColors.body),
          ),
          const SizedBox(height: 8),
          Text(
            achiever
                ? '$cvDraftCost token per draf. Mengedit dan mengunduh ulang gratis.'
                : 'Terbuka setelah kamu menjadi Achiever.',
            style: poppins.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AuthColors.ink),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton.icon(
              key: const Key('open-cv'),
              onPressed: () => context.push('/cv'),
              icon: Icon(
                  achiever ? Icons.description_outlined : Icons.lock_outline,
                  size: 18),
              label: Text(achiever ? 'Buka CV Generator' : 'Lihat syaratnya'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AuthColors.blue,
                side: const BorderSide(color: AuthColors.blue),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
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
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F0FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.folder_rounded,
                    color: AuthColors.blue, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Semester ${semester.semester}',
                        style: poppins.copyWith(
                            fontSize: 15, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text('${semester.activityCount} kegiatan',
                        style: poppins.copyWith(
                            fontSize: 13, color: AuthColors.body)),
                  ],
                ),
              ),
              SemesterStatusChip(semester.status),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded, color: AuthColors.hint),
            ],
          ),
        ),
      ),
    );
  }
}
