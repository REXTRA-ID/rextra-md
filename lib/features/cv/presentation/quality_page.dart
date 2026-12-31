import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../akses/plan_access.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../laporan_ai/ai_report.dart';
import '../../laporan_ai/ai_report_text.dart';
import '../../portfolio/presentation/portfolio_widgets.dart';
import '../data/cv_repository.dart';
import '../domain/cv_quality.dart';
import 'cv_format.dart';
import '../../umur/ai_gate.dart';

/// Apa yang dinilai: draf CV atau satu kegiatan Portofolio.
abstract class QualitySubject {
  const QualitySubject();

  String get title;

  /// Halaman asal, untuk tombol kembali tanpa tumpukan navigasi.
  String get home;
  String get editLabel;

  /// Kriteria yang tidak bisa diperbaiki lewat [edit].
  Set<String> get fixedElsewhere => const {};

  String intro(int left, int limit);
  String spent(int limit);

  PlanFeature get planFeature;

  /// Untuk laporan hasil AI.
  AiFeature get aiFeature;
  String get id;
  Future<CvQuality> load(WidgetRef ref);
  Future<CvQuality> review(WidgetRef ref);

  /// Mengganti satu teks. false bila teksnya sudah berubah.
  Future<bool> replace(
      WidgetRef ref, String target, String before, String after);

  /// Membuka form isian. null berarti formnya halaman sebelumnya.
  Future<void> Function(BuildContext context)? get edit => null;
}

class CvSubject extends QualitySubject {
  const CvSubject(this.id);
  @override
  final String id;

  @override
  AiFeature get aiFeature => AiFeature.cvReview;

  @override
  PlanFeature get planFeature => PlanFeature.cvReview;
  @override
  String get title => 'Kualitas CV';
  @override
  String get home => '/cv/$id';
  @override
  String get editLabel => 'Perbaiki di editor';

  /// Pendidikan diperbaiki di Jejak Studi, seperti tertulis di masalahnya.
  @override
  Set<String> get fixedElsewhere => const {'education'};

  @override
  String intro(int left, int limit) =>
      'AI membaca ringkasan dan poin kegiatanmu, lalu menunjukkan yang perlu diperjelas. Sisa $left dari $limit penilaian, sudah termasuk dalam biaya CV ini.';
  @override
  String spent(int limit) =>
      'Penilaian AI untuk draf ini sudah dipakai $limit kali. Cek otomatis tetap diperbarui setiap kali CV disimpan.';

  @override
  Future<CvQuality> load(WidgetRef ref) =>
      ref.read(cvRepositoryProvider).quality(id);
  @override
  Future<CvQuality> review(WidgetRef ref) =>
      ref.read(cvRepositoryProvider).review(id);

  @override
  Future<bool> replace(
      WidgetRef ref, String target, String before, String after) async {
    final repo = ref.read(cvRepositoryProvider);
    // Read the draft again so other edits are kept.
    final doc = await repo.get(id);
    final content = replaceCvText(doc.content, target, before, after);
    if (content == null) return false;
    await repo.update(id, doc.title, content);
    return true;
  }
}

/// Kualitas per kriteria: cek otomatis yang gratis, ditambah penilaian
/// tulisan oleh AI. Ditutup dengan `true` bila isinya berubah.
class QualityPage extends ConsumerStatefulWidget {
  const QualityPage({super.key, required this.subject});
  final QualitySubject subject;

  @override
  ConsumerState<QualityPage> createState() => _QualityPageState();
}

class _QualityPageState extends ConsumerState<QualityPage> {
  CvQuality? _quality;
  String? _loadError;
  String? _reviewError;
  bool _reviewing = false;

  /// Teks yang sedang diganti.
  String? _applying;
  bool _changed = false;

  /// Urutan kartu. Dihitung saat memuat dan setelah AI menilai saja, supaya
  /// kartu tidak berpindah ketika saran diterapkan.
  List<String> _order = const [];

  QualitySubject get _subject => widget.subject;
  bool get _busy => _reviewing || _applying != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _show(CvQuality q, {bool sort = false}) => setState(() {
        _quality = q;
        if (!sort) return;
        const rank = {
          CvStatus.improve: 0,
          CvStatus.unchecked: 1,
          CvStatus.good: 2
        };
        _order = [
          for (final s in rank.keys)
            for (final c in q.criteria)
              if (c.status == s) c.key
        ];
      });

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final q = await _subject.load(ref);
      if (mounted) _show(q, sort: true);
    } on CvException catch (e) {
      if (mounted) setState(() => _loadError = e.message);
    }
  }

  Future<void> _review() async {
    setState(() {
      _reviewing = true;
      _reviewError = null;
    });
    if (!await ensureAiAccess(context, ref) ||
        !mounted ||
        !await ensurePlan(context, ref, _subject.planFeature)) {
      if (mounted) setState(() => _reviewing = false);
      return;
    }
    try {
      final q = await _subject.review(ref);
      if (mounted) _show(q, sort: true);
    } on CvException catch (e) {
      if (!mounted) return;
      setState(() => _reviewError = e.message);
      if (e.status == 409) await _refresh();
    } finally {
      if (mounted) setState(() => _reviewing = false);
    }
  }

  /// Memuat ulang tanpa mengosongkan halaman.
  Future<void> _refresh() async {
    try {
      final q = await _subject.load(ref);
      if (mounted) _show(q);
    } on CvException catch (e) {
      if (mounted) setState(() => _loadError = e.message);
    }
  }

  Future<void> _replace(String activityId, String before, String after,
      {bool undo = false}) async {
    if (_busy) return;
    setState(() => _applying = before);
    var message = undo ? 'Teks dikembalikan' : 'Saran diterapkan';
    var replaced = false;
    try {
      _changed = true;
      replaced = await _subject.replace(ref, activityId, before, after);
      if (!replaced) message = 'Teks ini sudah berubah, jadi tidak diganti.';
      if (mounted) await _refresh();
    } on CvException catch (e) {
      message = e.message;
    }
    if (!mounted) return;
    setState(() => _applying = null);
    // Only now, so that "Urungkan" is never offered while it would be ignored.
    _snack(message,
        undo: replaced && !undo
            ? () => _replace(activityId, after, before, undo: true)
            : null);
  }

  void _snack(String text, {VoidCallback? undo}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text),
        duration: Duration(seconds: undo == null ? 4 : 8),
        persist: false,
        action: undo == null
            ? null
            : SnackBarAction(label: 'Urungkan', onPressed: undo),
      ));
  }

  void _leave() {
    // Leaving while a replacement is being saved would show the old draft.
    if (_applying != null) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (GoRouter.of(context).canPop()) {
      context.pop(_changed);
    } else {
      context.go(_subject.home);
    }
  }

  Future<void> _edit() async {
    final open = _subject.edit;
    if (open == null) return _leave();
    if (_busy) return;
    await open(context);
    if (!mounted) return;
    _changed = true;
    await _load();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _leave();
        },
        child: Scaffold(
          appBar: AuthAppBar(title: _subject.title, onBack: _leave),
          body: _loadError != null
              ? PortfolioLoadError(
                  title: '${_subject.title} belum bisa dimuat',
                  message: _loadError!,
                  onRetry: _load)
              : _quality == null
                  ? const Center(child: CircularProgressIndicator())
                  : _body(_quality!),
        ),
      );

  Widget _body(CvQuality q) {
    final cards = [...q.criteria]
      ..sort((a, b) => _order.indexOf(a.key).compareTo(_order.indexOf(b.key)));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      children: [
        _Overview(q),
        const SizedBox(height: 16),
        _AiReview(
          subject: _subject,
          quality: q,
          reviewing: _reviewing,
          error: _reviewError,
          onReview: _busy ? null : _review,
        ),
        const SizedBox(height: 16),
        for (final c in cards)
          _CriterionCard(
            key: ValueKey(c.key),
            criterion: c,
            translated: q.translated,
            applying: _applying,
            editLabel: _subject.editLabel,
            onEdit: _subject.fixedElsewhere.contains(c.key) ? null : _edit,
            onApply: _busy
                ? null
                : (i) => _replace(i.activityId, i.before, i.suggestion),
          ),
        if (q.reviewedAt != null)
          AiReportButton(
              feature: _subject.aiFeature,
              reference: _subject.id,
              content: qualityReportText(q)),
      ],
    );
  }
}

({String label, IconData icon, Color ink, Color fill}) _look(CvStatus s) =>
    switch (s) {
      CvStatus.good => (
          label: 'Baik',
          icon: Icons.check_circle_rounded,
          ink: const Color(0xFF17803D),
          fill: const Color(0xFFE7F6EC)
        ),
      CvStatus.improve => (
          label: 'Perlu perbaikan',
          icon: Icons.edit_note_rounded,
          ink: const Color(0xFF8A4B00),
          fill: const Color(0xFFFFF4E5)
        ),
      CvStatus.unchecked => (
          label: 'Belum dinilai',
          icon: Icons.remove_circle_outline_rounded,
          ink: AuthColors.body,
          fill: const Color(0xFFEEF0F3)
        ),
    };

final _outlined = OutlinedButton.styleFrom(
  backgroundColor: Colors.white,
  foregroundColor: AuthColors.blue,
  minimumSize: const Size(0, 48),
  side: const BorderSide(color: AuthColors.blue),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
  textStyle: const TextStyle(
      fontFamily: 'Poppins', fontSize: 14, fontWeight: FontWeight.w600),
);

class _Overview extends StatelessWidget {
  const _Overview(this.quality);
  final CvQuality quality;

  @override
  Widget build(BuildContext context) {
    final improve = quality.count(CvStatus.improve);
    final unchecked = quality.count(CvStatus.unchecked);
    final rest = [
      if (improve > 0) '$improve perlu perbaikan',
      if (unchecked > 0) '$unchecked belum dinilai',
    ].join(' · ');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(quality.headline,
          style: poppins.copyWith(
              fontSize: 20, height: 1.3, fontWeight: FontWeight.w700)),
      if (rest.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(rest,
            style: poppins.copyWith(fontSize: 14, color: AuthColors.body)),
      ],
    ]);
  }
}

class _AiReview extends StatelessWidget {
  const _AiReview({
    required this.subject,
    required this.quality,
    required this.reviewing,
    required this.error,
    required this.onReview,
  });
  final QualitySubject subject;
  final CvQuality quality;
  final bool reviewing;
  final String? error;
  final VoidCallback? onReview;

  @override
  Widget build(BuildContext context) {
    final left = quality.reviewsLeft;
    final body =
        poppins.copyWith(fontSize: 13, height: 1.5, color: AuthColors.body);
    return _Surface(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Penilaian tulisan oleh REXTRA AI',
            style: poppins.copyWith(fontSize: 15, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(
            left > 0
                ? subject.intro(left, quality.reviewLimit)
                : subject.spent(quality.reviewLimit),
            style: body),
        if (quality.reviewedAt != null) ...[
          const SizedBox(height: 4),
          Text('Terakhir dinilai ${cvDate(quality.reviewedAt)}', style: body),
        ],
        if (error != null) ...[
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.error_outline_rounded,
                  size: 18, color: AuthColors.error),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(error!,
                      style: poppins.copyWith(fontSize: 13, height: 1.5))),
            ]),
          ),
        ],
        if (left > 0) ...[
          const SizedBox(height: 12),
          // After a review the next step is fixing the CV, not asking again.
          if (quality.reviewedAt == null || reviewing)
            AuthPrimaryButton(
                key: const Key('cv-review'),
                label: 'Nilai dengan AI',
                loading: reviewing,
                onPressed: onReview)
          else
            SizedBox(
              key: const Key('cv-review'),
              width: double.infinity,
              child: OutlinedButton(
                  style: _outlined,
                  onPressed: onReview,
                  child: const Text('Nilai ulang dengan AI',
                      textAlign: TextAlign.center)),
            ),
          if (reviewing) ...[
            const SizedBox(height: 8),
            Semantics(
                liveRegion: true,
                child: Text('Sedang menilai. Biasanya kurang dari 30 detik.',
                    style: body)),
          ],
        ],
      ]),
    );
  }
}

class _CriterionCard extends StatefulWidget {
  const _CriterionCard({
    super.key,
    required this.criterion,
    required this.translated,
    required this.applying,
    required this.onApply,
    required this.editLabel,
    required this.onEdit,
  });
  final String editLabel;
  final VoidCallback? onEdit;
  final CvCriterion criterion;
  final bool translated;
  final String? applying;
  final void Function(CvIssue)? onApply;

  @override
  State<_CriterionCard> createState() => _CriterionCardState();
}

class _CriterionCardState extends State<_CriterionCard> {
  bool _why = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.criterion;
    final look = _look(c.status);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _Surface(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(c.title,
                  style: poppins.copyWith(
                      fontSize: 15, fontWeight: FontWeight.w600)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                    color: look.fill, borderRadius: BorderRadius.circular(999)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(look.icon, size: 15, color: look.ink),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(look.label,
                        style: poppins.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: look.ink)),
                  ),
                ]),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(c.analysis,
              style: poppins.copyWith(
                  fontSize: 13, height: 1.5, color: AuthColors.body)),
          for (final i in c.issues)
            _Issue(i,
                translated: widget.translated,
                applying: i.canApply && widget.applying == i.before,
                onApply:
                    widget.onApply == null ? null : () => widget.onApply!(i)),
          if (widget.onEdit != null && c.issues.any((i) => !i.canApply))
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: OutlinedButton(
                  key: Key('cv-edit-${c.key}'),
                  style: _outlined,
                  onPressed: widget.onEdit,
                  child: Text(widget.editLabel, textAlign: TextAlign.center)),
            ),
          if (c.why.isNotEmpty)
            TextButton.icon(
              key: Key('cv-why-${c.key}'),
              style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 48),
                  foregroundColor: AuthColors.blue),
              onPressed: () => setState(() => _why = !_why),
              iconAlignment: IconAlignment.end,
              icon: Icon(
                  _why ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  size: 20),
              label: const Text('Mengapa penting'),
            ),
          if (_why)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(c.why,
                  style: poppins.copyWith(fontSize: 13, height: 1.5)),
            ),
        ]),
      ),
    );
  }
}

class _Issue extends StatelessWidget {
  const _Issue(this.issue,
      {required this.translated,
      required this.applying,
      required this.onApply});
  final CvIssue issue;
  final bool translated;
  final bool applying;
  final VoidCallback? onApply;

  @override
  Widget build(BuildContext context) {
    final text = poppins.copyWith(fontSize: 13, height: 1.5);
    final label = poppins.copyWith(fontSize: 12, color: AuthColors.body);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Divider(height: 1, color: Color(0xFFE3E6EB)),
        const SizedBox(height: 12),
        // The summary card already carries this name.
        if (issue.title.isNotEmpty && issue.activityId != 'summary')
          Text(issue.title,
              style:
                  poppins.copyWith(fontSize: 13, fontWeight: FontWeight.w600)),
        Text(issue.text, style: text),
        if (issue.before.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('Teks sekarang', style: label),
          Text(issue.before, style: text),
        ],
        if (issue.canApply) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: const Color(0xFFE8F0FF),
                borderRadius: BorderRadius.circular(8)),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                  translated
                      ? 'Saran AI. Cek dulu, ini terjemahan dari teksmu.'
                      : 'Saran AI. Pastikan isinya benar.',
                  style: label),
              Text(issue.suggestion, style: text),
              const SizedBox(height: 8),
              OutlinedButton(
                style: _outlined,
                onPressed: onApply,
                child: Text(applying ? 'Menerapkan…' : 'Terapkan'),
              ),
            ]),
          ),
        ],
      ]),
    );
  }
}

class _Surface extends StatelessWidget {
  const _Surface({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFFE3E6EB)),
        ),
        child: Padding(
            padding: const EdgeInsets.all(14),
            child: SizedBox(width: double.infinity, child: child)),
      );
}
