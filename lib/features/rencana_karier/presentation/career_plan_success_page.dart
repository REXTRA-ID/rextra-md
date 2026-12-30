import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../auth/presentation/widgets/brand_sky.dart';

/// "Rencana Berhasil Dibuat!" setelah rencana baru tersimpan.
class CareerPlanSuccessPage extends StatelessWidget {
  const CareerPlanSuccessPage({super.key, this.planId});
  final String? planId;

  @override
  Widget build(BuildContext context) => RexiStagePage(
        pose: RexiPose.bintang,
        bottom: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AuthPrimaryButton(
              label: 'Lihat Rencana',
              onPressed: planId == null
                  ? null
                  : () => context.go('/rencana-karier/$planId'),
            ),
            const SizedBox(height: 10),
            AuthSecondaryButton(
              label: 'Buat Rencana Lain',
              onPressed: () => context.go('/rencana-karier/buat'),
            ),
          ],
        ),
        child: Column(
          children: [
            Semantics(
              header: true,
              child: Text('Rencana Berhasil Dibuat!',
                  textAlign: TextAlign.center, style: Brand.title(22)),
            ),
            const SizedBox(height: 10),
            Text(
              'Langkah pertamamu menuju karier impian sudah dimulai. Terus '
              'pantau progresmu dan wujudkan tujuan yang sudah kamu '
              'rencanakan!',
              textAlign: TextAlign.center,
              style: Brand.text(14.5),
            ),
          ],
        ),
      );
}
