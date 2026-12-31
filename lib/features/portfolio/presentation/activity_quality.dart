import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../akses/plan_access.dart';
import '../../cv/data/cv_repository.dart';
import '../../cv/domain/cv_quality.dart';
import '../../cv/presentation/quality_page.dart';
import '../../laporan_ai/ai_report.dart';
import '../data/portfolio_repository.dart';
import 'portfolio_widgets.dart';

/// Kualitas satu kegiatan (RFS Portofolio: aksi, hasil, dan dampak).
class ActivitySubject extends QualitySubject {
  const ActivitySubject(this.id);
  @override
  final String id;

  @override
  AiFeature get aiFeature => AiFeature.activityReview;

  @override
  PlanFeature get planFeature => PlanFeature.activityReview;
  @override
  String get title => 'Kualitas Kegiatan';
  @override
  String get home => '/portofolio/kegiatan/$id';
  @override
  String get editLabel => 'Edit kegiatan';

  @override
  String intro(int left, int limit) =>
      'AI membaca Aktivitas dan Luaran, lalu menunjukkan yang perlu diperjelas untuk CV. Gratis, sisa $left dari $limit penilaian untuk kegiatan ini.';
  @override
  String spent(int limit) =>
      'Penilaian AI untuk kegiatan ini sudah dipakai $limit kali. Cek otomatis tetap diperbarui setiap kali kegiatan disimpan.';

  @override
  Future<CvQuality> load(WidgetRef ref) =>
      ref.read(cvRepositoryProvider).activityQuality(id);
  @override
  Future<CvQuality> review(WidgetRef ref) =>
      ref.read(cvRepositoryProvider).reviewActivity(id);

  @override
  Future<bool> replace(
      WidgetRef ref, String target, String before, String after) async {
    final repo = ref.read(portfolioRepositoryProvider);
    try {
      final a = await repo.activity(id);
      final isAction = target == 'activities';
      final now = isAction ? a.activities : a.outcomes;
      if (now.trim() != before.trim()) return false;
      await repo.updateActivity(
          id,
          a.copyWith(
              activities: isAction ? after : null,
              outcomes: isAction ? null : after));
      if (ref.context.mounted) markPortfolioChanged(ref);
      return true;
    } on PortfolioException catch (e) {
      throw CvException(400, 'portfolio', e.message);
    } on DioException {
      throw const CvException(0, 'connection', 'Koneksi terputus. Coba lagi.');
    }
  }

  @override
  Future<void> Function(BuildContext) get edit =>
      (context) => context.push('$home/edit');
}

/// Ringkasan kualitas di Detail Kegiatan, dengan tombol ke rinciannya.
class ActivityQualitySummary extends ConsumerStatefulWidget {
  const ActivityQualitySummary({super.key, required this.activityId});
  final String activityId;

  @override
  ConsumerState<ActivityQualitySummary> createState() =>
      _ActivityQualitySummaryState();
}

class _ActivityQualitySummaryState
    extends ConsumerState<ActivityQualitySummary> {
  late Future<CvQuality> _quality;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => _quality =
      ref.read(cvRepositoryProvider).activityQuality(widget.activityId);

  Future<void> _open() async {
    await context.push('/portofolio/kegiatan/${widget.activityId}/kualitas');
    // The AI may have reviewed it without changing the activity.
    if (mounted) setState(_load);
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FutureBuilder<CvQuality>(
            future: _quality,
            builder: (_, s) => Text(
                s.connectionState != ConnectionState.done
                    ? 'Memeriksa…'
                    : s.data?.headline ?? 'Belum bisa dimuat.',
                style: poppins.copyWith(fontSize: 15, height: 1.45)),
          ),
          const SizedBox(height: 8),
          PortfolioOutlineButton(
              icon: Icons.fact_check_outlined,
              label: 'Cek kualitas',
              onPressed: _open),
        ],
      );
}
