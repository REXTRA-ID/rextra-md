import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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

String _num(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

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
      final r =
          await ref.read(careerProfileApiProvider).getRecommendation(widget.token);
      if (mounted) setState(() => _data = r);
    } on KenaliError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEFF6FF),
      appBar: kdAppBar(context, 'REKOMENDASI PROFESI'),
      body: _error != null
          ? KdErrorView(message: _error!, onRetry: _load)
          : _data == null
              ? const KdLoading()
              : _content(_data!),
    );
  }

  Widget _content(RecommendationResult d) {
    final top = d.professions.take(2).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        const Text(
          'Profesi yang paling cocok untukmu',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: kdInk),
        ),
        const SizedBox(height: 4),
        const Text(
          'Dari hasil RIASEC dan jawaban Ikigai-mu.',
          style: TextStyle(fontSize: 14, color: kdBody),
        ),
        const SizedBox(height: 14),
        if (top.isEmpty)
          const KdCard(children: [
            Text('Belum ada rekomendasi profesi untuk tes ini.',
                style: TextStyle(fontSize: 14, color: kdBody)),
          ]),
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
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: kdBlue)),
                      const SizedBox(height: 2),
                      Text(d.ikigaiSummary[e.key]!,
                          style: const TextStyle(
                              fontSize: 14, height: 1.5, color: kdBody)),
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
          KdRiasecBars(d.scores),
          const SizedBox(height: 4),
          KdButton(
            label: 'Lihat Profil RIASEC',
            outline: true,
            onPressed: () =>
                context.push('/kenali/result/personality/${widget.token}'),
          ),
        ]),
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
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kdBlue, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                    color: kdBlue, shape: BoxShape.circle),
                child: Text('${p.rank}',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w900)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(p.name,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w900, color: kdInk)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text('Skor total ${_num(p.total)} dari 100',
              style: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w700, color: kdBlue)),
          if (p.reasoning.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(p.reasoning,
                style:
                    const TextStyle(fontSize: 14, height: 1.5, color: kdBody)),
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
                          child: Text(_dimLabels[key]!,
                              style:
                                  const TextStyle(fontSize: 13, color: kdBody)),
                        ),
                        Text('${_num(v)}/25',
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: (v / _dimMax).clamp(0, 1).toDouble(),
                        minHeight: 8,
                        backgroundColor: const Color(0xFFE5E7EB),
                        color: kdBlue,
                      ),
                    ),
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
