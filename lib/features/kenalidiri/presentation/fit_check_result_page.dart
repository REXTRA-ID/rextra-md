import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../../core/utils/nav_utils.dart';
import '../../persona/presentation/persona_missions.dart';
import '../data/career_profile_api.dart';
import 'kenali_widgets.dart';

/// Label shown for the server's match category.
String fitLabel(String category) => switch (category) {
      'HIGH' => 'Sangat cocok',
      'MEDIUM' => 'Cukup cocok',
      _ => 'Kurang cocok',
    };

/// Teks gelap di atas latar muda.
const _fitTones = {
  'HIGH': (Color(0xFF0E7A4F), Color(0xFFE6F6EE), RexiPose.bintang),
  'MEDIUM': (Color(0xFF8A5100), Color(0xFFFFF4DE), RexiPose.ide),
  'LOW': (Color(0xFFB42318), Color(0xFFFEECEB), RexiPose.cari),
};

class FitCheckResultPage extends ConsumerStatefulWidget {
  final String token;
  const FitCheckResultPage({super.key, required this.token});

  @override
  ConsumerState<FitCheckResultPage> createState() => _FitCheckResultPageState();
}

class _FitCheckResultPageState extends ConsumerState<FitCheckResultPage> {
  FitCheckResult? _fit;
  RiasecSubmitResult? _riasec;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    final api = ref.read(careerProfileApiProvider);
    try {
      final fit = await api.getFitCheck(widget.token);
      final riasec = await api.getRiasecResult(widget.token);
      if (mounted) {
        setState(() {
          _fit = fit;
          _riasec = riasec;
        });
        ref.read(personaMissionsProvider).complete(missionFitCheck);
      }
    } on KenaliError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = _fit;
    return BrandHeroPage(
      title: 'Kecocokan Profesi',
      heading: f?.targetName ?? 'Profesi target',
      message: f == null ? null : 'Profesi target',
      pose: (_fitTones[f?.category] ?? _fitTones['LOW']!).$3,
      onBack: () => popOrGo(context, '/kenali'),
      child: _error != null
          ? KdErrorView(message: _error!, onRetry: _load)
          : f == null
              ? const KdLoading()
              : _content(f, _riasec!),
    );
  }

  Widget _content(FitCheckResult f, RiasecSubmitResult r) {
    final (fg, bg, _) = _fitTones[f.category] ?? _fitTones['LOW']!;
    final code = r.code.isNotEmpty ? r.code : f.userCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BrandCard(
          flat: true,
          color: bg,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                label: 'Kecocokan: ${fitLabel(f.category)}',
                excludeSemantics: true,
                child: Row(
                  children: [
                    Icon(
                        f.category == 'HIGH'
                            ? Icons.verified_rounded
                            : f.category == 'MEDIUM'
                                ? Icons.tune_rounded
                                : Icons.explore_rounded,
                        color: fg),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(fitLabel(f.category),
                          style: Brand.title(20, color: fg)),
                    ),
                  ],
                ),
              ),
              if (f.meaning.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(f.meaning, style: Brand.text(14, color: Brand.ink)),
              ],
            ],
          ),
        ),
        if (f.reasons.isNotEmpty) ...[
          const SizedBox(height: 14),
          KdCard(children: [
            const KdSectionTitle('Kenapa begitu?'),
            const SizedBox(height: 8),
            KdBullets(f.reasons.take(2).toList()),
          ]),
        ],
        if (f.implication.isNotEmpty) ...[
          const SizedBox(height: 14),
          KdCard(children: [
            const KdSectionTitle('Artinya untukmu'),
            const SizedBox(height: 8),
            Text(f.implication, style: Brand.text(14)),
          ]),
        ],
        if (f.nextSteps.isNotEmpty) ...[
          const SizedBox(height: 14),
          KdCard(children: [
            const KdSectionTitle('Langkah berikutnya'),
            const SizedBox(height: 8),
            KdBullets(f.nextSteps),
          ]),
        ],
        const SizedBox(height: 14),
        KdCard(children: [
          const KdSectionTitle('Profil RIASEC-mu'),
          const SizedBox(height: 10),
          KdCodeRow(
              code: code, title: r.title.isNotEmpty ? r.title : f.userTitle),
          const SizedBox(height: 14),
          KdRiasecBars(r.scores, code: code),
          Text('${r.totalCandidates} profesi relevan dengan kode $code.',
              style: Brand.text(14)),
        ]),
      ],
    );
  }
}
