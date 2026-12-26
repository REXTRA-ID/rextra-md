import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/career_profile_api.dart';
import '../kenalidiri_controller.dart';

/// Starts a career-profile test with [start] and opens it. When another
/// test is still open, asks whether to continue it or (while its RIASEC is
/// unfinished) cancel it and start again.
Future<void> startCareerTest(
  BuildContext context,
  WidgetRef ref,
  Future<StartedSession> Function(CareerProfileApi api) start,
) async {
  final api = ref.read(careerProfileApiProvider);
  final messenger = ScaffoldMessenger.of(context);
  try {
    final s = await start(api);
    if (context.mounted) context.push('/kenali/riasec/${s.token}');
  } on ActiveSessionException catch (e) {
    if (!context.mounted) return;
    final choice = await showDialog<_ActiveChoice>(
      context: context,
      builder: (_) => _ActiveSessionDialog(canCancel: e.status == 'riasec_ongoing'),
    );
    if (!context.mounted || choice == null) return;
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
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  }
}

enum _ActiveChoice { resume, restart }

class _ActiveSessionDialog extends StatelessWidget {
  final bool canCancel;
  const _ActiveSessionDialog({required this.canCancel});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Kamu masih punya tes yang belum selesai.'),
      content: Text(canCancel
          ? 'Lanjutkan tes itu, atau batalkan lalu mulai tes baru. '
              'Jawaban tes yang dibatalkan tidak disimpan.'
          : 'Lanjutkan tes itu dulu sampai selesai.'),
      actions: [
        if (canCancel)
          TextButton(
            onPressed: () => Navigator.pop(context, _ActiveChoice.restart),
            child: const Text('Batalkan & mulai baru'),
          ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _ActiveChoice.resume),
          child: const Text('Lanjutkan'),
        ),
      ],
    );
  }
}
