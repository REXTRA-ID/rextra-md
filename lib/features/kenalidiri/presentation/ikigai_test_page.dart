import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
    return Scaffold(
      appBar: _done ? null : kdAppBar(context, 'IKIGAI TEST'),
      body: _body(),
    );
  }

  Widget _body() {
    if (_done) return _DoneView(token: widget.token);
    if (_intro) {
      return KdTransition(
        subtitle: 'Subtest 2 – Tes Profil Karier',
        pill: 'IKIGAI TEST',
        bannerAsset: 'assets/images/ikigai.png',
        steps: const [
          'Ada 4 pertanyaan, satu untuk tiap dimensi Ikigai.',
          'Pilih profesi yang paling sesuai, atau pilih "Lainnya – Tulis Sendiri".',
          'Tulis alasanmu dengan jujur, sesuai pengalamanmu sendiri.',
          'Jawaban yang sudah dikirim tidak bisa diubah.',
        ],
        onNext: () => setState(() => _intro = false),
      );
    }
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
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: kdLine),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDBEAFE),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(dim.label,
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: kdBlue)),
                    ),
                    const SizedBox(height: 10),
                    Text(dim.questionPrompt,
                        style: const TextStyle(
                            fontSize: 15,
                            height: 1.5,
                            fontWeight: FontWeight.w600,
                            color: kdInk)),
                    const SizedBox(height: 14),
                    for (final c in _candidates)
                      _OptionTile(
                        title: c.professionName,
                        detail: _optionText(c, dim.key),
                        selected: _choice == c.professionId,
                        onTap: _sending ? null : () => _choose(c.professionId),
                      ),
                    _OptionTile(
                      title: 'Lainnya – Tulis Sendiri',
                      selected: _choice == _other,
                      onTap: _sending ? null : () => _choose(_other),
                    ),
                  ],
                ),
              ),
              if (_choice != null) ...[
                const SizedBox(height: 18),
                Text(
                  selected ? 'Mengapa Sesuai untukmu?' : 'Ceritakan preferensimu',
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w800, color: kdInk),
                ),
                const SizedBox(height: 4),
                Text(
                  selected ? dim.helperSelected : dim.helperNotSelected,
                  style: const TextStyle(fontSize: 13, height: 1.5, color: kdBody),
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
                  decoration: InputDecoration(
                    hintText: selected
                        ? dim.exampleSelected
                        : dim.exampleNotSelected,
                    hintMaxLines: 4,
                    errorText: _fieldError,
                    errorMaxLines: 2,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ] else if (_fieldError != null) ...[
                const SizedBox(height: 10),
                Text(_fieldError!,
                    style: const TextStyle(fontSize: 13, color: kdError)),
              ],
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
                        style: const TextStyle(fontSize: 13, color: kdError)),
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
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            'Semua jawabanmu sudah tersimpan, tapi rekomendasinya belum berhasil dihitung.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, height: 1.5, color: kdBody),
          ),
          if (_submitError != null) ...[
            const SizedBox(height: 8),
            Text(_submitError!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: kdError)),
          ],
          const SizedBox(height: 16),
          KdButton(label: 'Hitung Rekomendasi', onPressed: _retryScoring),
        ],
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
        Text('Soal ke $number dari $total',
            style: const TextStyle(
                fontSize: 15, fontWeight: FontWeight.w800, color: kdInk)),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: (number - 1) / total,
            minHeight: 8,
            backgroundColor: const Color(0xFFE5E7EB),
            color: kdBlue,
          ),
        ),
      ],
    );
  }
}

class _OptionTile extends StatelessWidget {
  final String title;
  final String? detail;
  final bool selected;
  final VoidCallback? onTap;

  const _OptionTile({
    required this.title,
    this.detail,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: selected,
        button: true,
        child: Material(
          color: selected ? const Color(0xFFEFF6FF) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color: selected ? kdBlue : kdLine,
                    width: selected ? 1.5 : 1),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: selected ? kdBlue : kdMuted,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: kdInk)),
                        if (detail != null) ...[
                          const SizedBox(height: 4),
                          Text(detail!,
                              style: const TextStyle(
                                  fontSize: 13, height: 1.5, color: kdBody)),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Figma 6742:106500 "Tes Profil Karier Berhasil Dituntaskan!".
class _DoneView extends StatelessWidget {
  final String token;
  const _DoneView({required this.token});

  @override
  Widget build(BuildContext context) {
    void open() => context.go('/kenali/result/recommendation/$token');
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3B82F6), Color(0xFFBFDBFE), Colors.white],
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 20),
          child: Column(
            children: [
              const Text(
                'Tes Profil Karier',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900),
              ),
              const Text(
                'Berhasil Dituntaskan!',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              Semantics(
                button: true,
                label: 'Lihat highlight profil karier',
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: open,
                  child: Image.asset(
                    'assets/images/kenali_diri/BannerKenaliDiri.png',
                    height: 200,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const Spacer(),
              const Text(
                'Ketuk gambar di atas atau tombol di bawah untuk melihat rekomendasi profesimu.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, height: 1.5, color: kdInk),
              ),
              const SizedBox(height: 16),
              KdButton(label: 'Lihat Hasil', onPressed: open),
            ],
          ),
        ),
      ),
    );
  }
}
