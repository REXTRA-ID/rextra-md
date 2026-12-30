import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../../core/brand/brand_ribbon.dart';
import '../../persona/presentation/persona_missions.dart';
import '../data/career_profile_api.dart';
import '../kenalidiri_controller.dart';
import 'kenali_widgets.dart';
import '../../../core/utils/nav_utils.dart';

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
        content:
            Text('${e.message} Jawabanmu masih tersimpan, coba kirim lagi.'),
      ));
    }
  }

  /// Marks the persona mission and refreshes home; failures are ignored.
  void _afterRiasec() {
    ref.read(personaMissionsProvider).complete(careerTestMissionKey);
    ref.read(kenaliDiriProvider.notifier).load();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _intro || _answers.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: _intro
          ? _transition()
          : Scaffold(
              appBar: kdAppBar(context, 'Tes RIASEC', onBack: _leave),
              body: _body(),
            ),
    );
  }

  Widget _transition() => KdTransition(
        title: 'Subtest 1',
        heading: 'Tes RIASEC',
        pose: RexiPose.cari,
        extra: const RiasecTileRow(),
        steps: const [
          'Baca setiap pernyataan dengan cermat.',
          'Pilih opsi yang paling menggambarkan dirimu (dilihat dari minat/bakat).',
          'Jawab secara jujur dan spontan agar hasil tes profil karier terdefinisikan dengan akurat.',
          'Tuntaskan tes tanpa keluar dari aplikasi.',
        ],
        onBack: () => popOrGo(context, '/kenali'),
        onNext: () => setState(() => _intro = false),
      );

  Widget _body() {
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
                      style: Brand.title(15),
                    ),
                  ),
                  Text(
                    '${_answers.length}/${_questions.length} terjawab',
                    style: Brand.text(13),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              RibbonProgress(
                step: _answers.length,
                total: _questions.length,
                label:
                    '${_answers.length} dari ${_questions.length} soal terjawab',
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
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Jawab semua soal di bagian ini untuk lanjut.',
                textAlign: TextAlign.center,
                style: Brand.text(13),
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
    return BrandCard(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Soal ke $index dari $total',
                  style: Brand.text(12.5,
                      color: Brand.blue, weight: FontWeight.w600),
                ),
              ),
              if (value != null)
                const Icon(Icons.check_circle_rounded,
                    size: 18, color: Brand.blue),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            question.text,
            style: Brand.text(15.5, color: Brand.ink, weight: FontWeight.w600),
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
      child: Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 160),
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? Brand.tint : Brand.tint.withValues(alpha: 0),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                KdRadio(selected),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: Brand.text(14,
                        color: Brand.ink,
                        weight: selected ? FontWeight.w600 : FontWeight.w400),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
