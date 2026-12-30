import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../auth/presentation/widgets/brand_sky.dart';

/// Sesudah data studi ditambahkan atau dihapus.
class JejakStudiSuccessPage extends StatelessWidget {
  final bool deleted;
  const JejakStudiSuccessPage({super.key, this.deleted = false});

  @override
  Widget build(BuildContext context) {
    void back() => context.go('/jejak-studi');

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) back();
      },
      child: RexiStagePage(
        pose: deleted ? RexiPose.terhapus : RexiPose.dokumen,
        onBack: back,
        bottom: AuthPrimaryButton(label: 'Kembali', onPressed: back),
        child: Column(
          children: [
            Semantics(
              header: true,
              child: Text(
                  deleted
                      ? 'Data Studi Berhasil Dihapus'
                      : 'Data Studi Berhasil Ditambahkan',
                  textAlign: TextAlign.center,
                  style: Brand.title(22)),
            ),
            const SizedBox(height: 10),
            Text(
                deleted
                    ? 'Data studi telah dihapus dari Jejak Studi dan sudah tidak ditampilkan lagi pada daftar maupun detail studi kamu'
                    : 'Informasi ini akan disimpan sebagai bagian dari riwayat studi dan dapat digunakan pada fitur lanjutan yang relevan',
                textAlign: TextAlign.center,
                style: Brand.text(14)),
          ],
        ),
      ),
    );
  }
}
