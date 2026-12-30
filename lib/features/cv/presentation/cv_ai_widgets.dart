import 'package:flutter/material.dart';

import '../../auth/presentation/widgets/auth_kit.dart';
import '../../portfolio/presentation/portfolio_widgets.dart';
import '../data/cv_repository.dart';

/// Menunggu AI menyusun draf atau versi CV.
class CvWorking extends StatelessWidget {
  const CvWorking({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Semantics(
            liveRegion: true,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 18),
              Text(title,
                  textAlign: TextAlign.center,
                  style: poppins.copyWith(
                      fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Text(
                'Biasanya 10–30 detik. Biarkan halaman ini terbuka.',
                textAlign: TextAlign.center,
                style: poppins.copyWith(height: 1.5, color: AuthColors.body),
              ),
            ]),
          ),
        ),
      );
}

/// Draf atau versi CV tidak jadi dibuat, dengan langkah berikutnya.
class CvFailed extends StatelessWidget {
  const CvFailed({
    super.key,
    required this.failure,
    required this.title,
    required this.backLabel,
    required this.onRetry,
    required this.onTopUp,
    required this.onBack,
  });
  final CvException failure;
  final String title, backLabel;
  final VoidCallback onRetry;
  final VoidCallback onTopUp;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(
              failure.insufficientTokens
                  ? Icons.toll_outlined
                  : failure.code == 'no_changes'
                      ? Icons.info_outline_rounded
                      : Icons.error_outline_rounded,
              size: 44,
              color: AuthColors.hint),
          const SizedBox(height: 12),
          Text(failure.insufficientTokens ? 'Token belum cukup' : title,
              textAlign: TextAlign.center,
              style:
                  poppins.copyWith(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(failure.message,
              key: const Key('cv-failure'),
              textAlign: TextAlign.center,
              style: poppins.copyWith(height: 1.5, color: AuthColors.body)),
          const SizedBox(height: 18),
          if (failure.insufficientTokens)
            AuthPrimaryButton(label: 'Top Up Token', onPressed: onTopUp)
          else if (failure.uncertain || failure.status == 503)
            AuthPrimaryButton(label: 'Coba lagi', onPressed: onRetry),
          TextButton(
              style: TextButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  foregroundColor: AuthColors.blue),
              onPressed: onBack,
              child: Text(backLabel)),
        ]),
      ),
    );
  }
}
