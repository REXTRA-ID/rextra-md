import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/presentation/widgets/auth_kit.dart';
import '../../portfolio/presentation/portfolio_widgets.dart';
import '../data/cv_repository.dart';
import '../domain/cv_models.dart';
import '../domain/cv_quality.dart';
import 'cv_format.dart';

/// Kualitas CV per kriteria: cek otomatis yang gratis, ditambah penilaian
/// tulisan oleh AI. Ditutup dengan `true` bila draf berubah.
class CvQualityPage extends ConsumerStatefulWidget {
  const CvQualityPage({super.key, required this.id});
  final String id;

  @override
  ConsumerState<CvQualityPage> createState() => _CvQualityPageState();
}

class _CvQualityPageState extends ConsumerState<CvQualityPage> {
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

  CvRepository get _repo => ref.read(cvRepositoryProvider);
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
      final q = await _repo.quality(widget.id);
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
    try {
      final q = await _repo.review(widget.id);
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
      final q = await _repo.quality(widget.id);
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
      // Read the draft again so other edits are kept.
      final doc = await _repo.get(widget.id);
      final content = replaceCvText(doc.content, activityId, before, after);
      if (content == null) {
        message = 'Teks ini sudah berubah, jadi tidak diganti.';
      } else {
        _changed = true;
        await _repo.update(widget.id, doc.title, content);
        replaced = true;
      }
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
      context.go('/cv/${widget.id}');
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _leave();
        },
        child: Scaffold(
          backgroundColor: const Color(0xFFF7F8FA),
          appBar: AuthAppBar(title: 'Kualitas CV', onBack: _leave),
          body: _loadError != null
              ? PortfolioLoadError(
                  title: 'Kualitas CV belum bisa dimuat',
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
            applying: _applying,
            onEdit: _leave,
            onApply: _busy
                ? null
                : (i) => _replace(i.activityId, i.before, i.suggestion),
          ),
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
      Text(
          '${quality.count(CvStatus.good)} dari ${quality.criteria.length} kriteria sudah baik',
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
    required this.quality,
    required this.reviewing,
    required this.error,
    required this.onReview,
  });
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
                ? 'AI membaca ringkasan dan poin kegiatanmu, lalu menunjukkan yang perlu diperjelas. Sisa $left dari $cvMaxReviews penilaian, sudah termasuk dalam $cvDraftCost token untuk draf ini.'
                : 'Penilaian AI untuk draf ini sudah dipakai $cvMaxReviews kali. Cek otomatis tetap diperbarui setiap kali CV disimpan.',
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
    required this.applying,
    required this.onApply,
    required this.onEdit,
  });
  final VoidCallback onEdit;
  final CvCriterion criterion;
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
                applying: i.canApply && widget.applying == i.before,
                onApply:
                    widget.onApply == null ? null : () => widget.onApply!(i)),
          // Education is fixed in Jejak Studi, as its issue says.
          if (c.key != 'education' && c.issues.any((i) => !i.canApply))
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: OutlinedButton(
                  key: Key('cv-edit-${c.key}'),
                  style: _outlined,
                  onPressed: widget.onEdit,
                  child: const Text('Perbaiki di editor',
                      textAlign: TextAlign.center)),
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
  const _Issue(this.issue, {required this.applying, required this.onApply});
  final CvIssue issue;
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
              Text('Saran AI. Pastikan isinya benar.', style: label),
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
