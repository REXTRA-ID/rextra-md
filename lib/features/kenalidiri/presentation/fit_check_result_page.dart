import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../persona/presentation/persona_missions.dart';
import '../data/career_profile_api.dart';
import 'kenali_widgets.dart';

/// Label shown for the server's match category.
String fitLabel(String category) => switch (category) {
      'HIGH' => 'Sangat cocok',
      'MEDIUM' => 'Cukup cocok',
      _ => 'Kurang cocok',
    };

const _fitColors = {
  'HIGH': Color(0xFF166534),
  'MEDIUM': Color(0xFF1E40AF),
  'LOW': Color(0xFF9A3412),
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
    return Scaffold(
      backgroundColor: const Color(0xFFEFF6FF),
      appBar: kdAppBar(context, 'KECOCOKAN PROFESI'),
      body: _error != null
          ? KdErrorView(message: _error!, onRetry: _load)
          : _fit == null
              ? const KdLoading()
              : _content(_fit!, _riasec!),
    );
  }

  Widget _content(FitCheckResult f, RiasecSubmitResult r) {
    final color = _fitColors[f.category] ?? _fitColors['LOW']!;
    final code = r.code.isNotEmpty ? r.code : f.userCode;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        KdCard(children: [
          const Text('Profesi target',
              style: TextStyle(fontSize: 13, color: kdMuted)),
          const SizedBox(height: 2),
          Text(f.targetName,
              style: const TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w900, color: kdInk)),
          const SizedBox(height: 12),
          Semantics(
            label: 'Kecocokan: ${fitLabel(f.category)}',
            excludeSemantics: true,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.verified, color: Colors.white, size: 18),
                  const SizedBox(width: 6),
                  Text(fitLabel(f.category),
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15)),
                ],
              ),
            ),
          ),
          if (f.meaning.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(f.meaning,
                style:
                    const TextStyle(fontSize: 14, height: 1.5, color: kdBody)),
          ],
        ]),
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
            Text(f.implication,
                style:
                    const TextStyle(fontSize: 14, height: 1.5, color: kdBody)),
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
          KdRiasecBars(r.scores),
          Text('${r.totalCandidates} profesi relevan dengan kode $code.',
              style: const TextStyle(fontSize: 14, color: kdBody)),
        ]),
      ],
    );
  }
}
