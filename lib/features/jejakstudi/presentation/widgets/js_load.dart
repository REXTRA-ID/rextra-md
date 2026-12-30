import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/brand/brand_widgets.dart';
import '../../../auth/presentation/widgets/auth_kit.dart';
import '../../data/education_repository.dart';
import '../providers/jejak_studi_provider.dart';
import 'js_widgets.dart';

/// Isi halaman selama data dimuat, atau saat gagal dimuat.
class JsLoadState extends ConsumerWidget {
  const JsLoadState({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(jejakStudiProvider);
    final e = async.isLoading ? null : async.error;
    if (e == null) {
      return const Padding(
        padding: EdgeInsets.only(top: 64),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return RexiMessage(
      pose: RexiPose.galat,
      title: 'Data pendidikan belum bisa dimuat',
      message:
          e is EducationException ? e.message : 'Coba lagi beberapa saat lagi.',
      action: SizedBox(
        width: 200,
        child: AuthPrimaryButton(
            label: 'Coba lagi',
            onPressed: () => ref.invalidate(jejakStudiProvider)),
      ),
    );
  }
}

/// Halaman utuh untuk [JsLoadState], dengan kepala yang sama dengan halaman
/// jadinya supaya tidak melompat saat data tiba.
Widget jsLoadPage({
  required String heading,
  String? message,
  RexiPose pose = RexiPose.wisuda,
}) =>
    JsPage(
        heading: heading,
        message: message,
        pose: pose,
        child: const JsLoadState());
