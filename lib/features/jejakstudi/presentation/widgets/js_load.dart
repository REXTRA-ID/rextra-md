import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/education_repository.dart';
import '../providers/jejak_studi_provider.dart';
import 'js_widgets.dart';

/// Isi halaman selama data dimuat, atau saat gagal dimuat.
class JsLoadState extends StatelessWidget {
  /// Null selama masih memuat.
  final Object? error;
  final VoidCallback onRetry;
  const JsLoadState({super.key, required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final e = error;
    if (e == null) return const Center(child: CircularProgressIndicator());
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Text(
              'Data pendidikan belum bisa dimuat',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: JsColors.heading),
            ),
            const SizedBox(height: 8),
            Text(
              e is EducationException
                  ? e.message
                  : 'Coba lagi beberapa saat lagi.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 14, height: 1.5, color: JsColors.text),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 180,
              child: JsButton(label: 'Coba lagi', onPressed: onRetry),
            ),
          ],
        ),
      ),
    );
  }
}

/// Halaman utuh untuk [JsLoadState].
Widget jsLoadPage(BuildContext context, WidgetRef ref) {
  final async = ref.watch(jejakStudiProvider);
  return Scaffold(
    backgroundColor: Colors.white,
    appBar: jsAppBar(context),
    body: JsLoadState(
      error: async.isLoading ? null : async.error,
      onRetry: () => ref.invalidate(jejakStudiProvider),
    ),
  );
}
