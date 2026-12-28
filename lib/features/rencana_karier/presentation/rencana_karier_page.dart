import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../persona/presentation/persona_missions.dart';
import '../data/career_plan_repository.dart';

const _art = 'assets/images/design2025';

/// Pintu masuk Rencana Karier: intro bila belum ada rencana, daftar bila
/// sudah ada.
class RencanaKarierPage extends ConsumerStatefulWidget {
  const RencanaKarierPage({super.key});

  @override
  ConsumerState<RencanaKarierPage> createState() => _RencanaKarierPageState();
}

class _RencanaKarierPageState extends ConsumerState<RencanaKarierPage> {
  late Future<List<CareerPlan>> _plans;

  @override
  void initState() {
    super.initState();
    _plans = _list();
  }

  /// Rencana milik pengguna. Kalau sudah ada, misi Rencana Karier dicatat
  /// selesai (juga untuk rencana yang dibuat sebelum misi ini tercatat).
  Future<List<CareerPlan>> _list() {
    final missions = ref.read(personaMissionsProvider);
    return ref.read(careerPlanRepositoryProvider).list()
      ..then((plans) {
        if (plans.isNotEmpty) missions.complete(missionCareerPlan);
      }, onError: (_) {});
  }

  void _reload() {
    final f = _list();
    setState(() {
      _plans = f;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AuthAppBar(onBack: () => popOrGo(context, '/home')),
      body: SafeArea(
        top: false,
        child: FutureBuilder<List<CareerPlan>>(
          future: _plans,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return _LoadError(message: '${snap.error}', onRetry: _reload);
            }
            final plans = snap.data!;
            return plans.isEmpty ? const _Intro() : _PlanList(plans: plans);
          },
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});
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
            const Text('Rencana karier belum bisa dimuat',
                style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 16,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontFamily: 'Poppins', color: AuthColors.body)),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro();

  static const _body = TextStyle(
      fontFamily: 'Poppins', fontSize: 14, height: 1.65, color: AuthColors.ink);

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
      children: [
        const Text('Halo, Selamat Datang di Rencana Karier!',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 22,
                height: 1.35,
                fontWeight: FontWeight.w700,
                color: AuthColors.ink)),
        const SizedBox(height: 20),
        Image.asset('$_art/career_plan_intro.png',
            height: 190, excludeFromSemantics: true),
        const SizedBox(height: 24),
        const Text(
          'Mulailah perjalanan menuju masa depan yang kamu impikan. Di halaman '
          'ini, kamu bisa melihat gambaran tujuan kariermu dan mulai menyusun '
          'langkah-langkah strategis untuk mencapainya. Semua rencana yang kamu '
          'buat tersimpan rapi dan mudah diakses kapan saja.',
          style: _body,
        ),
        const SizedBox(height: 16),
        const Text('Yang bisa kamu lakukan di sini:', style: _body),
        const SizedBox(height: 6),
        for (final t in const [
          'Menyusun tujuan karier beserta posisi, skill, dan industri yang dituju.',
          'Melihat dan memperbarui daftar rencana yang pernah kamu buat.',
          'Membuat rencana baru untuk profesi lain yang ingin kamu kejar.',
        ])
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('•  ', style: _body),
                Expanded(child: Text(t, style: _body)),
              ],
            ),
          ),
        const SizedBox(height: 28),
        AuthPrimaryButton(
          label: 'Buat Sekarang',
          onPressed: () => context.push('/rencana-karier/buat'),
        ),
      ],
    );
  }
}

class _PlanList extends StatelessWidget {
  const _PlanList({required this.plans});
  final List<CareerPlan> plans;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
            children: [
              const Text('Rencana Karier Saya',
                  style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AuthColors.ink)),
              const SizedBox(height: 4),
              const Text('Ketuk rencana untuk melihat atau mengubahnya.',
                  style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      color: AuthColors.body)),
              const SizedBox(height: 16),
              for (final p in plans) ...[
                _PlanCard(plan: p),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: AuthPrimaryButton(
            label: 'Buat Rencana Baru',
            onPressed: () => context.push('/rencana-karier/buat'),
          ),
        ),
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan});
  final CareerPlan plan;

  @override
  Widget build(BuildContext context) {
    Widget tag(String t) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: const Color(0xFFEAF1FF),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(t,
              style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: AuthColors.blue)),
        );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
              color: Color(0x14102A5C), blurRadius: 16, offset: Offset(0, 6)),
        ],
      ),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE4E7EE)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.push('/rencana-karier/${plan.id}'),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [Color(0xFF015DFC), Color(0xFF20D4E2)]),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.flag_rounded, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(plan.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AuthColors.ink)),
                      const SizedBox(height: 2),
                      Text(
                          '${plan.level} ${plan.studyProgram} · Lulus ${plan.graduationYear}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 12.5,
                              color: AuthColors.body)),
                      const SizedBox(height: 8),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        tag(plan.goalTerm.label),
                        if (plan.targetPositions.length > 1)
                          tag('+${plan.targetPositions.length - 1} posisi'),
                      ]),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AuthColors.ink),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
