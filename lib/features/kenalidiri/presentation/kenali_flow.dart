import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../akses/plan_access.dart';
import '../data/career_profile_api.dart';
import '../../persona/domain/persona_models.dart';
import '../kenalidiri_controller.dart';
import 'goal_sheet.dart';
import 'retake_sheet.dart';

/// Starts a career-profile test and opens it: a fit check against [target],
/// or a recommendation without one. A user who already has a result is asked
/// first whether to use it or to test again. When another test is still
/// open, asks whether to continue it or (while its RIASEC is unfinished)
/// cancel it and start again.
Future<void> startCareerTest(
  BuildContext context,
  WidgetRef ref, {
  ProfessionOption? target,
  ValueChanged<bool>? onBusy,
}) async {
  final api = ref.read(careerProfileApiProvider);
  final messenger = ScaffoldMessenger.of(context);
  Future<StartedSession> start(CareerProfileApi api) => target == null
      ? api.startRecommendation()
      : api.startFitCheck(target.id);

  onBusy?.call(true);
  if (!await ensurePlan(context, ref, PlanFeature.kenaliDiri)) {
    onBusy?.call(false);
    return;
  }
  // Dibaca dari server, bukan dari memori: halaman ini bisa dibuka sebelum
  // riwayatnya dimuat.
  final RetakeQuestion? question;
  final bool open;
  try {
    final history = await api.getHistory();
    question = retakeQuestion(history, target: target);
    open = hasOpenTest(history);
  } on KenaliError catch (e) {
    onBusy?.call(false);
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
    return;
  }
  if (!context.mounted) return;
  // Dengan tes yang masih terbuka, dialog di bawah menanyakan semuanya
  // sekaligus.
  if (question != null && !open) {
    onBusy?.call(false);
    final again = await showRetakeSheet(context, question);
    if (!context.mounted || again == null) return;
    if (!again) {
      context.push(question.resultRoute);
      return;
    }
    onBusy?.call(true);
  }
  try {
    final s = await start(api);
    onBusy?.call(false);
    if (context.mounted) context.push('/kenali/riasec/${s.token}');
  } on ActiveSessionException catch (e) {
    onBusy?.call(false);
    if (!context.mounted) return;
    // Hasil sesi yang masih terbuka itu sendiri sama dengan "Lanjutkan".
    final earlier = target == null && question?.result.sessionToken == e.token
        ? null
        : question;
    final choice = await showDialog<_ActiveChoice>(
      context: context,
      builder: (_) => _ActiveSessionDialog(
          canCancel: e.status == 'riasec_ongoing', earlier: earlier),
    );
    if (!context.mounted || choice == null) return;
    if (choice == _ActiveChoice.earlier) {
      context.push(earlier!.resultRoute);
      return;
    }
    if (choice == _ActiveChoice.resume) {
      final route = routeForSession(e.status, e.testGoal, e.token);
      if (route != null) context.push(route);
      return;
    }
    try {
      await api.cancelSession(e.token);
      final s = await start(api);
      ref.read(kenaliDiriProvider.notifier).load();
      if (context.mounted) context.push('/kenali/riasec/${s.token}');
    } on KenaliError catch (e2) {
      messenger.showSnackBar(SnackBar(content: Text(e2.message)));
    }
  } on KenaliError catch (e) {
    onBusy?.call(false);
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  }
}

enum _ActiveChoice { resume, restart, earlier }

class _ActiveSessionDialog extends StatelessWidget {
  final bool canCancel;

  /// Hasil tes sebelumnya yang bisa dipakai tanpa menyelesaikan tes ini.
  final RetakeQuestion? earlier;
  const _ActiveSessionDialog({required this.canCancel, this.earlier});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Kamu masih punya tes yang belum selesai.'),
      scrollable: true,
      content: Text([
        if (earlier case final q?)
          'Hasil tesmu sebelumnya (${q.result.riasecCode}) tetap bisa dipakai '
              'tanpa menyelesaikan tes ini.',
        canCancel
            ? 'Lanjutkan tes itu, atau batalkan lalu mulai tes baru. '
                'Jawaban tes yang dibatalkan tidak disimpan.'
            : 'Lanjutkan tes itu dulu sampai selesai.',
      ].join('\n\n')),
      actions: [
        if (canCancel)
          TextButton(
            onPressed: () => Navigator.pop(context, _ActiveChoice.restart),
            child: const Text('Batalkan & mulai baru'),
          ),
        if (earlier case final q?) ...[
          TextButton(
            onPressed: () => Navigator.pop(context, _ActiveChoice.resume),
            child: const Text('Lanjutkan tes ini'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, _ActiveChoice.earlier),
            child: Text(q.useLabel),
          ),
        ] else
          FilledButton(
            onPressed: () => Navigator.pop(context, _ActiveChoice.resume),
            child: const Text('Lanjutkan'),
          ),
      ],
    );
  }
}

/// "Mulai": Pathfinder goes straight to a recommendation; Builder and
/// Achiever first choose between a recommendation and a fit check.
Future<void> beginCareerTest(BuildContext context, WidgetRef ref,
    {ValueChanged<bool>? onBusy}) async {
  onBusy?.call(true);
  final open = await ensurePlan(context, ref, PlanFeature.kenaliDiri);
  onBusy?.call(false);
  if (!open || !context.mounted) return;
  final persona = ref.read(kenaliDiriProvider).persona;
  if (persona == PersonaType.pathfinder) {
    return startCareerTest(context, ref, onBusy: onBusy);
  }
  final goal = await showGoalSheet(context);
  if (!context.mounted || goal == null) return;
  if (goal == TestGoal.fitCheck) {
    context.push('/kenali/fit-check/pick');
    return;
  }
  return startCareerTest(context, ref, onBusy: onBusy);
}
