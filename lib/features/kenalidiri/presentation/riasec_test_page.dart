import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../jejakstudi/presentation/providers/jejak_studi_provider.dart'
    show jejakPersonaRepositoryProvider;
import '../../persona/presentation/providers/persona_provider.dart';
import '../data/career_profile_api.dart';
import '../kenalidiri_controller.dart';
import 'kenali_widgets.dart';

/// Persona mission completed by finishing a RIASEC test.
const careerTestMissionKey = 'career_recommendation_tried';

/// Figma 6742:105246 scale, most to least agree. The AI sums the values per
/// type (12–60), so "Sangat Setuju" must send 5.
const likertScale = [
  (5, 'Sangat Setuju'),
  (4, 'Setuju'),
  (3, 'Netral'),
  (2, 'Tidak Setuju'),
  (1, 'Sangat Tidak Setuju'),
];

const _perPage = 12;

class RiasecTestPage extends ConsumerStatefulWidget {
  final String token;
  const RiasecTestPage({super.key, required this.token});

  @override
  ConsumerState<RiasecTestPage> createState() => _RiasecTestPageState();
}

class _RiasecTestPageState extends ConsumerState<RiasecTestPage> {
  final _scroll = ScrollController();
  bool _intro = true;
  bool _loading = true;
  String? _error;
  List<RiasecQuestion> _questions = const [];
  final Map<int, int> _answers = {};
  int _page = 0;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  CareerProfileApi get _api => ref.read(careerProfileApiProvider);

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final session = await _api.getSession(widget.token);
      if (session.status != 'riasec_ongoing') {
        final route =
            routeForSession(session.status, session.testGoal, session.token);
        if (mounted) context.go(route ?? '/kenali');
        return;
      }
      final all = await _api.getQuestions();
      final byNumber = {for (final q in all) q.number: q};
      final ordered = session.questionIds.isEmpty
          ? all
          : [
              for (final id in session.questionIds)
                if (byNumber[id] != null) byNumber[id]!
            ];
      if (!mounted) return;
      setState(() {
        _questions = ordered;
        _loading = false;
      });
    } on KenaliError catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.message;
        });
      }
    }
  }

  int get _pages => (_questions.length / _perPage).ceil();

  List<RiasecQuestion> get _pageQuestions =>
      _questions.skip(_page * _perPage).take(_perPage).toList();

  bool get _pageDone => _pageQuestions.every((q) => _answers[q.number] != null);

  bool get _allDone =>
      _questions.isNotEmpty && _answers.length == _questions.length;

  void _goPage(int p) {
    setState(() => _page = p);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<bool> _confirmLeave() async {
    if (_answers.isEmpty || _sending) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Keluar dari tes?'),
        content: const Text(
            'Jawabanmu belum terkirim dan akan hilang. Tes ini tetap bisa kamu lanjutkan dari awal lewat Riwayat.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Keluar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Tetap di sini'),
          ),
        ],
      ),
    );
    return leave == true;
  }

  Future<void> _leave() async {
    if (await _confirmLeave() && mounted) {
      if (GoRouter.of(context).canPop()) {
        context.pop();
      } else {
        context.go('/kenali');
      }
    }
  }

  Future<void> _submit() async {
    if (_sending || !_allDone) return;
    setState(() => _sending = true);
    try {
      final r = await _api.submitRiasec(widget.token, Map.of(_answers));
      _afterRiasec();
      if (!mounted) return;
      context.go(r.testGoal == 'FIT_CHECK'
          ? '/kenali/result/fit-check/${widget.token}'
          : '/kenali/result/personality/${widget.token}');
    } on KenaliError catch (e) {
      // A timeout may still have been saved: check before asking to resend.
      if (e is ApiException && e.status == 0) {
        try {
          final s = await _api.getSession(widget.token);
          if (s.status != 'riasec_ongoing') {
            _afterRiasec();
            final route = routeForSession(s.status, s.testGoal, s.token);
            if (mounted) context.go(route ?? '/kenali');
            return;
          }
        } on KenaliError {
          // Still offline; fall through and keep the answers.
        }
      }
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('${e.message} Jawabanmu masih tersimpan, coba kirim lagi.'),
      ));
    }
  }

  /// Marks the persona mission and refreshes home; failures are ignored.
  void _afterRiasec() {
    final missions = ref.read(jejakPersonaRepositoryProvider);
    final persona = ref.read(personaProvider.notifier);
    missions
        .completeMission(careerTestMissionKey)
        .then((_) => persona.fetchExistingPersona())
        .catchError((_) => null);
    ref.read(kenaliDiriProvider.notifier).load();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _intro || _answers.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: kdAppBar(context, 'RIASEC TEST',
            onBack: _intro ? null : _leave),
        body: _body(),
      ),
    );
  }

  Widget _body() {
    if (_intro) {
      return KdTransition(
        subtitle: 'Subtest 1 – Tes Profil Karier',
        pill: 'RIASEC TEST',
        bannerAsset: 'assets/images/riasec.png',
        steps: const [
          'Baca setiap pernyataan dengan cermat.',
          'Pilih opsi yang paling menggambarkan dirimu (dilihat dari minat/bakat).',
          'Jawab secara jujur dan spontan agar hasil tes profil karier terdefinisikan dengan akurat.',
          'Tuntaskan tes tanpa keluar dari aplikasi.',
        ],
        onNext: () => setState(() => _intro = false),
      );
    }
    if (_loading) return const KdLoading(message: 'Menyiapkan soal…');
    if (_error != null) return KdErrorView(message: _error!, onRetry: _load);

    final last = _page == _pages - 1;
    final offset = _page * _perPage;
    final qs = _pageQuestions;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Bagian ${_page + 1} dari $_pages',
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800, color: kdInk),
                    ),
                  ),
                  Text(
                    '${_answers.length}/${_questions.length} terjawab',
                    style: const TextStyle(fontSize: 13, color: kdMuted),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: _questions.isEmpty
                      ? 0
                      : _answers.length / _questions.length,
                  minHeight: 8,
                  backgroundColor: const Color(0xFFE5E7EB),
                  color: kdBlue,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            itemCount: qs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 14),
            itemBuilder: (_, i) => _QuestionCard(
              index: offset + i + 1,
              total: _questions.length,
              question: qs[i],
              value: _answers[qs[i].number],
              onChanged: _sending
                  ? null
                  : (v) => setState(() => _answers[qs[i].number] = v),
            ),
          ),
        ),
        KdBottomBar(children: [
          if (!(last ? _allDone : _pageDone))
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Jawab semua soal di bagian ini untuk lanjut.',
                style: TextStyle(fontSize: 13, color: kdMuted),
              ),
            ),
          Row(
            children: [
              if (_page > 0) ...[
                Expanded(
                  child: KdButton(
                    label: 'Sebelumnya',
                    outline: true,
                    onPressed: _sending ? null : () => _goPage(_page - 1),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: last
                    ? KdButton(
                        label: 'Kirim Jawaban',
                        busy: _sending,
                        onPressed: _allDone ? _submit : null,
                      )
                    : KdButton(
                        label: 'Bagian Berikutnya',
                        onPressed: _pageDone ? () => _goPage(_page + 1) : null,
                      ),
              ),
            ],
          ),
        ]),
      ],
    );
  }
}

class _QuestionCard extends StatelessWidget {
  final int index;
  final int total;
  final RiasecQuestion question;
  final int? value;
  final ValueChanged<int>? onChanged;

  const _QuestionCard({
    required this.index,
    required this.total,
    required this.question,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: value == null ? kdLine : kdBlue),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Soal ke $index dari $total',
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w700, color: kdBlue),
          ),
          const SizedBox(height: 6),
          Text(
            question.text,
            style: const TextStyle(
                fontSize: 15, height: 1.5, fontWeight: FontWeight.w600, color: kdInk),
          ),
          const SizedBox(height: 10),
          for (final (v, label) in likertScale)
            _LikertOption(
              key: ValueKey('q${question.number}-$v'),
              label: label,
              selected: value == v,
              onTap: onChanged == null ? null : () => onChanged!(v),
            ),
        ],
      ),
    );
  }
}

class _LikertOption extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const _LikertOption({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? kdBlue : kdMuted,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    color: kdInk,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
