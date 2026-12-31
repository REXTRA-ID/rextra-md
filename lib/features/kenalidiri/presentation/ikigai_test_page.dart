import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_ribbon.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../auth/presentation/widgets/brand_sky.dart';
import '../../laporan_ai/ai_report.dart';
import '../data/career_profile_api.dart';
import '../kenalidiri_controller.dart';
import 'kenali_widgets.dart';

/// "Lainnya – Tulis Sendiri" in the option list.
const _other = -1;

/// Text the AI puts in an option it could not generate (no LLM answer).
const _missingOption = 'Opsi tidak tersedia';

class IkigaiTestPage extends ConsumerStatefulWidget {
  final String token;
  const IkigaiTestPage({super.key, required this.token});

  @override
  ConsumerState<IkigaiTestPage> createState() => _IkigaiTestPageState();
}

class _IkigaiTestPageState extends ConsumerState<IkigaiTestPage> {
  final _text = TextEditingController();
  bool _intro = true;
  bool _loading = true;
  String? _loadError;

  List<IkigaiDimension> _dims = const [];
  List<IkigaiCandidate> _candidates = const [];
  final Set<String> _answered = {};
  int? _choice;
  String? _fieldError;
  String? _submitError;
  bool _sending = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  CareerProfileApi get _api => ref.read(careerProfileApiProvider);

  IkigaiDimension? get _current {
    for (final d in _dims) {
      if (!_answered.contains(d.key)) return d;
    }
    return null;
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final session = await _api.getSession(widget.token);
      if (session.status != 'ikigai_ongoing') {
        final route =
            routeForSession(session.status, session.testGoal, session.token);
        if (mounted) context.go(route ?? '/kenali');
        return;
      }
      final content = await _api.getIkigaiContent(widget.token);
      final dims = await _api.getDimensions();
      if (!mounted) return;
      setState(() {
        _dims = dims;
        _candidates = [...content.candidates]
          ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
        _answered
          ..clear()
          ..addAll(session.ikigaiDimensionsCompleted);
        _loading = false;
      });
    } on KenaliError catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = e.message;
        });
      }
    }
  }

  void _choose(int value) {
    setState(() {
      _choice = value;
      _fieldError = null;
    });
  }

  Future<void> _submit() async {
    final dim = _current;
    if (dim == null || _sending) return;
    if (_choice == null) {
      setState(() => _fieldError = 'Pilih salah satu jawaban dulu.');
      return;
    }
    final text = _text.text.trim();
    if (text.length < dim.minChars) {
      setState(() => _fieldError =
          'Tulis minimal ${dim.minChars} karakter (sekarang ${text.length}).');
      return;
    }
    setState(() {
      _sending = true;
      _fieldError = null;
      _submitError = null;
    });
    try {
      final r = await _api.submitDimension(
        token: widget.token,
        dimension: dim.key,
        professionIds: _choice == _other ? const [] : [_choice!],
        reasoning: text,
      );
      _advance(dim.key, completed: r.completed);
    } on ApiException catch (e) {
      // Saved on an earlier try (e.g. the answer arrived but the reply did not).
      if (e.status == 400 && e.message.contains('sudah dijawab')) {
        _advance(dim.key, completed: false);
        return;
      }
      await _failUnlessCompleted(dim.key, e.message);
    } on KenaliError catch (e) {
      await _failUnlessCompleted(dim.key, e.message);
    }
  }

  /// The reply to the last answer can be lost (timeout, gateway error) after
  /// the server already finished scoring. Ask the server before showing an
  /// error, so the user is not sent round a retry loop.
  Future<void> _failUnlessCompleted(String key, String message) async {
    try {
      final session = await _api.getSession(widget.token);
      if (session.status == 'completed') {
        _advance(key, completed: true);
        return;
      }
    } on KenaliError {
      // Fall through to the original error.
    }
    _fail(message);
  }

  void _advance(String key, {required bool completed}) {
    if (!mounted) return;
    setState(() {
      _sending = false;
      _answered.add(key);
      _choice = null;
      _text.clear();
      _done = completed;
    });
    if (completed) ref.read(kenaliDiriProvider.notifier).load();
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _sending = false;
      _submitError = message;
    });
  }

  /// All answers are saved but scoring failed last time: resending the last
  /// dimension makes the server score again (its saved answer is kept).
  Future<void> _retryScoring() async {
    final last = _dims.isEmpty ? null : _dims.last;
    if (last == null || _sending) return;
    setState(() {
      _sending = true;
      _submitError = null;
    });
    try {
      final r = await _api.submitDimension(
        token: widget.token,
        dimension: last.key,
        professionIds: const [],
        reasoning: 'Menghitung ulang rekomendasi dari jawaban yang tersimpan.',
      );
      if (!mounted) return;
      setState(() {
        _sending = false;
        _done = r.completed;
        if (!r.completed) _submitError = 'Rekomendasimu belum bisa dihitung.';
      });
      if (r.completed) ref.read(kenaliDiriProvider.notifier).load();
    } on KenaliError catch (e) {
      await _failUnlessCompleted(last.key, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return _DoneView(token: widget.token);
    if (_intro) {
      return KdTransition(
        title: 'Subtest 2',
        heading: 'Ikigai',
        pose: RexiPose.ide,
        steps: const [
          'Ada 4 pertanyaan, satu untuk tiap dimensi Ikigai.',
          'Pilih profesi yang paling sesuai, atau pilih "Lainnya – Tulis Sendiri".',
          'Tulis alasanmu dengan jujur, sesuai pengalamanmu sendiri.',
          'Jawaban yang sudah dikirim tidak bisa diubah.',
        ],
        onBack: () => popOrGo(context, '/kenali'),
        onNext: () => setState(() => _intro = false),
      );
    }
    return Scaffold(appBar: kdAppBar(context, 'Ikigai'), body: _body());
  }

  Widget _body() {
    if (_loading) {
      return const KdLoading(message: 'Menyiapkan pertanyaan Ikigai untukmu…');
    }
    if (_loadError != null) {
      return KdErrorView(message: _loadError!, onRetry: _load);
    }
    final dim = _current;
    if (dim == null) return _scoringRetryView();

    final number = _dims.indexOf(dim) + 1;
    final last = number == _dims.length;
    if (_sending && last) {
      return const KdLoading(message: 'Menghitung rekomendasimu…');
    }
    final selected = _choice != null && _choice != _other;
    return Column(
      children: [
        Expanded(
          // Pertanyaan baru selalu mulai dari atas.
          child: ListView(
            key: ValueKey(number),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            children: [
              _ProgressHeader(number: number, total: _dims.length),
              const SizedBox(height: 16),
              BrandCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    KdPill(dim.label),
                    const SizedBox(height: 10),
                    Text(dim.questionPrompt,
                        style: Brand.text(15.5,
                            color: Brand.ink, weight: FontWeight.w600)),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              for (final c in _candidates) ...[
                KdOption(
                  title: c.professionName,
                  detail: _optionText(c, dim.key),
                  selected: _choice == c.professionId,
                  onTap: _sending ? null : () => _choose(c.professionId),
                ),
                const SizedBox(height: 10),
              ],
              KdOption(
                title: 'Lainnya – Tulis Sendiri',
                selected: _choice == _other,
                onTap: _sending ? null : () => _choose(_other),
              ),
              if (_choice != null) ...[
                const SizedBox(height: 18),
                Text(
                  selected
                      ? 'Mengapa Sesuai untukmu?'
                      : 'Ceritakan preferensimu',
                  style: Brand.title(16),
                ),
                const SizedBox(height: 4),
                Text(
                  selected ? dim.helperSelected : dim.helperNotSelected,
                  style: Brand.text(13),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _text,
                  enabled: !_sending,
                  minLines: 4,
                  maxLines: 8,
                  maxLength: dim.maxChars,
                  onChanged: (_) {
                    if (_fieldError != null) setState(() => _fieldError = null);
                  },
                  style: Brand.text(14.5, color: Brand.ink),
                  decoration: authInputDecoration(
                    selected ? dim.exampleSelected : dim.exampleNotSelected,
                  ).copyWith(
                      hintMaxLines: 4,
                      errorText: _fieldError,
                      errorMaxLines: 2),
                ),
              ] else if (_fieldError != null) ...[
                const SizedBox(height: 10),
                Text(_fieldError!, style: Brand.text(13, color: kdError)),
              ],
              const SizedBox(height: 8),
              AiReportButton(
                  feature: AiFeature.ikigai,
                  reference: widget.token,
                  content: [
                    for (final c in _candidates)
                      if (_optionText(c, dim.key) case final text?)
                        '${c.professionName}: $text'
                  ].join('\n')),
            ],
          ),
        ),
        KdBottomBar(children: [
          if (_submitError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.error_outline, color: kdError, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(_submitError!,
                        // Dengan keyboard terbuka, sisakan ruang untuk isian;
                        // pesan utuh tampil lagi setelah ditutup.
                        maxLines: MediaQuery.viewInsetsOf(context).bottom > 0
                            ? 2
                            : null,
                        overflow: MediaQuery.viewInsetsOf(context).bottom > 0
                            ? TextOverflow.ellipsis
                            : null,
                        style: Brand.text(13, color: kdError)),
                  ),
                ],
              ),
            ),
          KdButton(
            label: _submitError != null
                ? 'Coba lagi'
                : (last ? 'Selesai' : 'Lanjut'),
            busy: _sending,
            onPressed: _submit,
          ),
        ]),
      ],
    );
  }

  String? _optionText(IkigaiCandidate c, String key) {
    final t = c.options[key]?.trim() ?? '';
    if (t.isEmpty || t.startsWith(_missingOption)) return null;
    return t;
  }

  Widget _scoringRetryView() {
    if (_sending) return const KdLoading(message: 'Menghitung rekomendasimu…');
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: RexiMessage(
          pose: RexiPose.bingung,
          title: 'Rekomendasi belum terhitung',
          message:
              'Semua jawabanmu sudah tersimpan, tapi rekomendasinya belum berhasil dihitung.',
          action: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_submitError != null) ...[
                Text(_submitError!,
                    textAlign: TextAlign.center,
                    style: Brand.text(13, color: kdError)),
                const SizedBox(height: 12),
              ],
              KdButton(label: 'Hitung Rekomendasi', onPressed: _retryScoring),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProgressHeader extends StatelessWidget {
  final int number;
  final int total;
  const _ProgressHeader({required this.number, required this.total});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Soal ke $number dari $total', style: Brand.title(16)),
        const SizedBox(height: 8),
        RibbonProgress(
          step: number - 1,
          total: total,
          label: '${number - 1} dari $total dimensi selesai',
        ),
      ],
    );
  }
}

/// Figma 6742:106500 "Tes Profil Karier Berhasil Dituntaskan!".
class _DoneView extends StatelessWidget {
  final String token;
  const _DoneView({required this.token});

  @override
  Widget build(BuildContext context) {
    return RexiStagePage(
      pose: RexiPose.bintang,
      bottom: KdButton(
        label: 'Lihat Hasil',
        onPressed: () => context.go('/kenali/result/recommendation/$token'),
      ),
      child: Column(
        children: [
          Text('Tes Profil Karier',
              textAlign: TextAlign.center, style: Brand.title(24)),
          Text('Berhasil Dituntaskan!',
              textAlign: TextAlign.center,
              style: Brand.title(18, color: Brand.blue)),
          const SizedBox(height: 10),
          Text('Ketuk tombol di bawah untuk melihat rekomendasi profesimu.',
              textAlign: TextAlign.center, style: Brand.text(14.5)),
        ],
      ),
    );
  }
}
