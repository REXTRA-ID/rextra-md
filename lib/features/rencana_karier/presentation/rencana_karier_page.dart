import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../kenalidiri/presentation/kenali_widgets.dart';
import '../../persona/presentation/persona_missions.dart';
import '../data/career_plan_repository.dart';
import '../../panduan/guide_content.dart';
import '../../panduan/guide_spotlight.dart';

/// Pintu masuk Rencana Karier: intro bila belum ada rencana, daftar bila
/// sudah ada.
class RencanaKarierPage extends ConsumerWidget {
  const RencanaKarierPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Kalau sudah ada rencana, misi Rencana Karier dicatat selesai (juga untuk
    // rencana yang dibuat sebelum misi ini tercatat).
    ref.listen(careerPlansProvider, (_, next) {
      if (next.hasValue && !next.isLoading && next.value!.isNotEmpty) {
        ref.read(personaMissionsProvider).complete(missionCareerPlan);
      }
    });
    final plans = ref.watch(careerPlansProvider);
    final loading = plans.isLoading && !(plans.hasValue && !plans.hasError);
    final list = loading || plans.hasError ? null : plans.value!;
    final intro = list != null && list.isEmpty;

    return GuideHost(GuideId.rencana,
        ready: list != null,
        child: BrandHeroPage(
          heading: intro
              ? 'Halo, Selamat Datang di Rencana Karier!'
              : 'Rencana Karier Saya',
          message: intro
              ? 'Susun tujuan kariermu dan langkah untuk mencapainya.'
              : 'Ketuk rencana untuk melihat skill dan roadmapnya.',
          pose: RexiPose.peta,
          onBack: () => popOrGo(context, '/home'),
          bottom: list == null
              ? null
              : GuideTarget('rencana.buat',
                  child: AuthPrimaryButton(
                    label: intro ? 'Buat Sekarang' : 'Buat Rencana Baru',
                    onPressed: () => context.push('/rencana-karier/buat'),
                  )),
          child: loading
              ? const CareerPlanLoading()
              : plans.hasError
                  ? CareerPlanLoadError(
                      title: 'Rencana karier belum bisa dimuat',
                      message: careerPlanError(plans.error!),
                      onRetry: () => ref.invalidate(careerPlansProvider))
                  : intro
                      ? const _Intro()
                      : Column(children: [
                          for (final (i, p) in list!.indexed)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child:
                                  Reveal(order: i, child: _PlanCard(plan: p)),
                            ),
                        ]),
        ));
  }
}

class CareerPlanLoading extends StatelessWidget {
  const CareerPlanLoading({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.only(top: 64),
        child: Center(child: CircularProgressIndicator()),
      );
}

class CareerPlanLoadError extends StatelessWidget {
  const CareerPlanLoadError(
      {super.key,
      required this.title,
      required this.message,
      required this.onRetry});
  final String title;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: RexiMessage(
          pose: RexiPose.galat,
          title: title,
          message: message,
          action: SizedBox(
            width: 200,
            child: AuthPrimaryButton(label: 'Coba lagi', onPressed: onRetry),
          ),
        ),
      );
}

class _Intro extends StatelessWidget {
  const _Intro();

  static const _items = [
    (
      Icons.flag_outlined,
      'Menyusun tujuan karier beserta posisi, skill, dan industri yang dituju.'
    ),
    (
      Icons.fact_check_outlined,
      'Melihat skill yang sudah terlihat di Portofoliomu dan yang belum.'
    ),
    (
      Icons.route_outlined,
      'Membagi langkah per semester atau kelas, lalu mencentangnya.'
    ),
    (
      Icons.add_circle_outline_rounded,
      'Membuat rencana baru untuk profesi lain yang ingin kamu kejar.'
    ),
  ];

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const KdSectionTitle('Yang bisa kamu lakukan di sini'),
          const SizedBox(height: 14),
          for (final (i, (icon, text)) in _items.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Reveal(
                order: i + 1,
                child: BrandCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(children: [
                    BrandIconTile(icon: icon),
                    const SizedBox(width: 14),
                    Expanded(
                        child: Text(text,
                            style: Brand.text(13.5, color: Brand.ink))),
                  ]),
                ),
              ),
            ),
        ],
      );
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan});
  final CareerPlan plan;

  @override
  Widget build(BuildContext context) => BrandCard(
        onTap: () => context.push('/rencana-karier/${plan.id}'),
        padding: const EdgeInsets.fromLTRB(16, 16, 10, 16),
        child: Row(
          children: [
            const BrandIconTile(icon: Icons.flag_rounded, size: 48),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(plan.title, style: Brand.title(16)),
                  const SizedBox(height: 2),
                  Text(planStudyLine(plan), style: Brand.text(13)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    KdPill(plan.goalTerm.label),
                    if (plan.targetPositions.length > 1)
                      KdPill('+${plan.targetPositions.length - 1} posisi'),
                  ]),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Brand.blue),
          ],
        ),
      );
}

String planStudyLine(CareerPlan plan) =>
    '${plan.level} ${plan.studyProgram} · Lulus ${plan.graduationYear}';
