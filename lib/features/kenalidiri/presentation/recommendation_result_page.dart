import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../../core/utils/nav_utils.dart';
import '../../laporan_ai/ai_report.dart';
import '../../laporan_ai/ai_report_text.dart';
import '../data/career_profile_api.dart';
import 'kenali_widgets.dart';

/// Ikigai dimension scores are out of 25 each; the total is out of 100.
const _dimMax = 25.0;

const _dimLabels = {
  'what_you_love': 'Apa yang kamu cintai',
  'what_you_are_good_at': 'Apa yang kamu kuasai',
  'what_the_world_needs': 'Apa yang dibutuhkan dunia',
  'what_you_can_be_paid_for': 'Apa yang bisa menghasilkan',
};

String _num(double v) => v == v.roundToDouble()
    ? v.toStringAsFixed(0)
    : v.toStringAsFixed(1).replaceAll('.', ',');

class RecommendationResultPage extends ConsumerStatefulWidget {
  final String token;
  const RecommendationResultPage({super.key, required this.token});

  @override
  ConsumerState<RecommendationResultPage> createState() =>
      _RecommendationResultPageState();
}

class _RecommendationResultPageState
    extends ConsumerState<RecommendationResultPage> {
  RecommendationResult? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final r = await ref
          .read(careerProfileApiProvider)
          .getRecommendation(widget.token);
      if (mounted) setState(() => _data = r);
    } on KenaliError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final found = _error == null && (_data?.professions.isNotEmpty ?? false);
    return BrandHeroPage(
      title: 'Rekomendasi Profesi',
      heading: found
          ? 'Profesi yang paling cocok untukmu'
          : 'Hasil Tes Profil Karier',
      message: 'Dari hasil RIASEC dan jawaban Ikigai-mu.',
      pose: found ? RexiPose.bintang : RexiPose.potensi,
      onBack: () => popOrGo(context, '/kenali'),
      child: _error != null
          ? KdErrorView(message: _error!, onRetry: _load)
          : _data == null
              ? const KdLoading()
              : _content(_data!),
    );
  }

  Widget _content(RecommendationResult d) {
    final top = d.professions.take(2).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (top.isEmpty) ...[
          const RexiMessage(
            pose: RexiPose.kosong,
            title: 'Belum ada rekomendasi',
            message: 'Belum ada rekomendasi profesi untuk tes ini.',
          ),
          const SizedBox(height: 24),
        ],
        for (final p in top) ...[
          _ProfessionCard(p),
          const SizedBox(height: 14),
        ],
        if (d.ikigaiSummary.values.any((v) => v.isNotEmpty)) ...[
          KdCard(children: [
            const KdSectionTitle('Profil Ikigai-mu'),
            const SizedBox(height: 10),
            for (final e in _dimLabels.entries)
              if ((d.ikigaiSummary[e.key] ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.value,
                          style: Brand.text(13.5,
                              color: Brand.ink, weight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(d.ikigaiSummary[e.key]!, style: Brand.text(14)),
                    ],
                  ),
                ),
          ]),
          const SizedBox(height: 14),
        ],
        KdCard(children: [
          const KdSectionTitle('Profil RIASEC-mu'),
          const SizedBox(height: 10),
          KdCodeRow(code: d.riasecCode, title: d.riasecTitle),
          const SizedBox(height: 14),
          KdRiasecBars(d.scores, code: d.riasecCode),
          const SizedBox(height: 4),
          KdButton(
            label: 'Lihat Profil RIASEC',
            outline: true,
            onPressed: () =>
                context.push('/kenali/result/personality/${widget.token}'),
          ),
        ]),
        const SizedBox(height: 8),
        AiReportButton(
            feature: AiFeature.ikigai,
            reference: widget.token,
            content: recommendationReportText(d)),
      ],
    );
  }
}

class _ProfessionCard extends StatelessWidget {
  final RecommendedProfession p;
  const _ProfessionCard(this.p);

  @override
  Widget build(BuildContext context) {
    final dims = [
      ('what_you_love', p.love),
      ('what_you_are_good_at', p.goodAt),
      ('what_the_world_needs', p.worldNeeds),
      ('what_you_can_be_paid_for', p.paidFor),
    ];
    return BrandCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BrandIconTile(
                child: Text('${p.rank}',
                    textScaler: TextScaler.noScaling,
                    style: Brand.title(18, color: Brand.blue)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name, style: Brand.title(18)),
                    const SizedBox(height: 2),
                    Text('Skor total ${_num(p.total)} dari 100',
                        style: Brand.text(13.5,
                            color: Brand.blue, weight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
          ),
          if (p.reasoning.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(p.reasoning, style: Brand.text(14)),
          ],
          const SizedBox(height: 12),
          for (final (key, v) in dims)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Semantics(
                label: '${_dimLabels[key]}: ${_num(v)} dari 25',
                excludeSemantics: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(_dimLabels[key]!, style: Brand.text(13)),
                        ),
                        Text('${_num(v)}/25',
                            style: Brand.text(13,
                                color: Brand.ink, weight: FontWeight.w600)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    KdBar(v / _dimMax),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 4),
          KdButton(
            label: 'Tambahkan ke Rencana Karier',
            outline: true,
            onPressed: () => context.push(
                '/rencana-karier/buat?posisi=${Uri.encodeQueryComponent(p.name)}'),
          ),
        ],
      ),
    );
  }
}
