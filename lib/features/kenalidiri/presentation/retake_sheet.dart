import 'package:flutter/material.dart';

import '../../../core/brand/brand.dart';
import '../data/career_profile_api.dart';
import '../kenalidiri_controller.dart';
import 'kenali_widgets.dart';

/// Pertanyaan sebelum tes dimulai lagi: pakai hasil yang sudah ada, atau
/// tes ulang.
@immutable
class RetakeQuestion {
  const RetakeQuestion({
    required this.result,
    required this.number,
    required this.title,
    required this.message,
    required this.useLabel,
    required this.againLabel,
    required this.resultRoute,
    this.againFirst = false,
  });

  final HistoryEntry result;
  final int number;
  final String title;
  final String message;
  final String useLabel;
  final String againLabel;
  final String resultRoute;

  /// Tes baru jadi tombol utama: hasil lama tidak bisa menggantikannya.
  final bool againFirst;
}

const _kept = 'Hasil lama tetap ada di Riwayat, dan hasil tes ulang menjadi '
    'hasil terbarumu.';

/// Ada tes yang belum selesai; server menolak tes baru sampai dilanjutkan
/// atau dibatalkan.
bool hasOpenTest(List<HistoryEntry> history) => history.any((e) =>
    e.sessionStatus == 'riasec_ongoing' || e.sessionStatus == 'ikigai_ongoing');

/// Pertanyaan untuk tes baru, atau null bila belum ada hasil yang bisa dipakai.
/// [target] diisi untuk cek kecocokan profesi.
RetakeQuestion? retakeQuestion(List<HistoryEntry> history,
    {ProfessionOption? target}) {
  final results = testResults(history);
  if (results.isEmpty) return null;
  final numbers = testNumbers(history);

  if (target != null) {
    final slug = target.slug;
    if (slug == null) return null;
    final latest = results.first;
    return RetakeQuestion(
      result: latest,
      number: numbers[latest.id]!,
      title: 'Kamu sudah tes RIASEC',
      message: 'Kecocokan dengan ${target.name} bisa dilihat dari hasil '
          'terakhirmu, tanpa tes lagi. Kalau merasa sudah berubah, ulangi '
          'tesnya. $_kept',
      useLabel: 'Pakai hasil terakhir',
      againLabel: 'Tes ulang RIASEC',
      resultRoute: '/kamus-karier/$slug/kecocokan',
    );
  }

  String? route(HistoryEntry e) => e.sessionToken == null
      ? null
      : routeForSession(
          e.sessionStatus ?? '', e.testGoal ?? '', e.sessionToken!);

  for (final e in results) {
    if (e.testGoal == 'FIT_CHECK') continue;
    final to = route(e);
    if (to == null) continue;
    final done = e.sessionStatus == 'completed';
    return RetakeQuestion(
      result: e,
      number: numbers[e.id]!,
      title:
          done ? 'Kamu sudah menyelesaikan tes ini' : 'Kamu sudah tes RIASEC',
      message: done
          ? 'Mau melihat hasilnya, atau tes ulang dari awal? RIASEC gratis, '
              'dan Ikigai di tes ulang memakai 3 token lagi. $_kept'
          : 'Kamu bisa langsung lanjut ke Ikigai dari hasil ini. Mau tes '
              'ulang? RIASEC tetap gratis. $_kept',
      useLabel: done ? 'Lihat hasil terbaru' : 'Lanjut ke Ikigai',
      againLabel: done ? 'Tes ulang' : 'Tes ulang RIASEC',
      resultRoute: to,
    );
  }

  final fit = results.first;
  final to = route(fit);
  if (to == null) return null;
  return RetakeQuestion(
    result: fit,
    number: numbers[fit.id]!,
    title: 'Hasil RIASEC-mu dari cek kecocokan',
    message: 'Hasil ini hanya berlaku untuk cek kecocokan. Untuk mendapat '
        'rekomendasi profesi, kerjakan RIASEC sekali lagi sebagai tes baru. '
        'Gratis.',
    useLabel: 'Lihat hasil kecocokan',
    againLabel: 'Mulai tes baru',
    resultRoute: to,
    againFirst: true,
  );
}

/// True = tes ulang, false = pakai hasil yang ada, null = ditutup.
Future<bool?> showRetakeSheet(BuildContext context, RetakeQuestion q) {
  final code = q.result.riasecCode ?? '';
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            KdSheetTitle(q.title),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final l in code.split('')) RiasecTile(l, size: 36),
                Text(
                    '$code · Tes ke-${q.number}, '
                    '${historyDate(q.result.startedAt)}',
                    style: Brand.text(13.5,
                        color: Brand.ink, weight: FontWeight.w600)),
              ],
            ),
            const SizedBox(height: 12),
            Text(q.message, style: Brand.text(14)),
            const SizedBox(height: 20),
            for (final again in [q.againFirst, !q.againFirst]) ...[
              if (again != q.againFirst) const SizedBox(height: 10),
              KdButton(
                label: again ? q.againLabel : q.useLabel,
                outline: again != q.againFirst,
                onPressed: () => Navigator.pop(c, again),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
