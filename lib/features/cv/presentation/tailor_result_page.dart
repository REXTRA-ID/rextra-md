import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/presentation/widgets/auth_kit.dart';
import '../../laporan_ai/ai_report.dart';
import '../../laporan_ai/ai_report_text.dart';
import '../../portfolio/presentation/portfolio_widgets.dart';
import '../data/cv_repository.dart';
import '../domain/cv_models.dart';
import '../domain/cv_quality.dart';
import '../domain/cv_tailor.dart';
import 'job_widgets.dart';

/// Yang berubah di versi CV untuk satu lowongan, dan cara membatalkannya.
/// Ditutup dengan `true` bila CV berubah.
class TailorResultPage extends ConsumerStatefulWidget {
  const TailorResultPage({super.key, required this.cvId});
  final String cvId;

  @override
  ConsumerState<TailorResultPage> createState() => _TailorResultPageState();
}

class _TailorResultPageState extends ConsumerState<TailorResultPage> {
  CvDocument? _doc;
  String? _loadError;
  bool _busy = false;
  bool _changed = false;

  /// Poin baru yang dihapus di halaman ini, jadi masih bisa dikembalikan.
  final _removed = <CvJobChange>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final doc = await ref.read(cvRepositoryProvider).get(widget.cvId);
      if (mounted) setState(() => _show(doc));
    } on CvException catch (e) {
      if (mounted) setState(() => _loadError = e.message);
    }
  }

  void _show(CvDocument doc) {
    // Changes are new objects after every load.
    final kept = [
      for (final c in doc.job?.changes ?? const <CvJobChange>[])
        if (_removed
            .any((r) => r.activityId == c.activityId && r.after == c.after))
          c
    ];
    _removed
      ..clear()
      ..addAll(kept);
    _doc = doc;
  }

  /// Menyimpan satu perubahan pada isi CV terbaru. false bila tidak jadi.
  Future<bool> _apply(CvContent? Function(CvContent) edit) async {
    if (_busy) return false;
    setState(() => _busy = true);
    String? problem;
    try {
      final repo = ref.read(cvRepositoryProvider);
      // Read the CV again so other edits are kept.
      final doc = await repo.get(widget.cvId);
      final content = edit(doc.content);
      if (content == null) {
        problem = 'Bagian ini sudah berubah, jadi tidak ditimpa.';
        if (mounted) _show(doc);
      } else {
        final saved = await repo.update(doc.id, doc.title, content);
        _changed = true;
        if (mounted) _show(saved);
      }
    } on CvException catch (e) {
      problem = e.message;
    }
    if (!mounted) return false;
    setState(() => _busy = false);
    if (problem != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(problem)));
    }
    return problem == null;
  }

  Future<void> _useOld(CvJobChange c) async {
    final done = await _apply((v) => c.isNew
        ? removeCvBullet(v, c)
        : replaceCvText(v, c.activityId, c.after, c.before));
    if (done && c.isNew && mounted) {
      setState(() => _removed.add(_doc!.job!.changes.firstWhere(
          (n) => n.activityId == c.activityId && n.after == c.after,
          orElse: () => c)));
    }
  }

  Future<void> _useTailored(CvJobChange c) => _apply((v) => c.isNew
      ? restoreCvBullet(v, c)
      : replaceCvText(v, c.activityId, c.before, c.after));

  void _leave({bool toEditor = false}) {
    if (_busy) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (GoRouter.of(context).canPop()) {
      context.pop(_changed); // opened from the editor
    } else {
      context.go(toEditor ? '/cv/${widget.cvId}' : '/cv');
    }
  }

  Future<void> _openFit() async {
    final exit = await context
        .push<JobFitExit>('/cv/${widget.cvId}/lowongan/${_doc!.job!.checkId}');
    if (!mounted || exit == null) return;
    if (exit.changed) _changed = true;
    if (exit.toEditor) return _leave(toEditor: true);
    if (exit.changed) await _load();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _leave();
        },
        child: Scaffold(
          appBar: AuthAppBar(title: 'Perubahan CV', onBack: _leave),
          body: _loadError != null
              ? PortfolioLoadError(
                  title: 'Perubahan belum bisa dimuat',
                  message: _loadError!,
                  onRetry: _load)
              : _doc == null
                  ? const Center(child: CircularProgressIndicator())
                  : _body(_doc!),
          bottomNavigationBar: _doc == null
              ? null
              : SafeArea(
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(top: BorderSide(color: Color(0xFFE3E6EB))),
                    ),
                    child: AuthPrimaryButton(
                        label: 'Buka di editor',
                        onPressed: _busy ? null : () => _leave(toEditor: true)),
                  ),
                ),
        ),
      );

  Widget _body(CvDocument doc) {
    final job = doc.job;
    final body =
        poppins.copyWith(fontSize: 14, height: 1.5, color: AuthColors.body);
    if (job == null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child:
            Text('CV ini tidak dibuat untuk lowongan tertentu.', style: body),
      );
    }
    final items = {for (final i in doc.content.items) i.activityId: i};
    List<CvItem> of(List<String> ids) => [
          for (final id in ids)
            if (items[id] case final it?) it
        ];
    final off = of(job.turnedOff), on = of(job.turnedOn);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
      children: [
        Text(
            [doc.targetPosition, if (job.company.isNotEmpty) job.company]
                .join(' · '),
            style: body),
        const SizedBox(height: 4),
        Text('Periksa sebelum dikirim',
            style: poppins.copyWith(
                fontSize: 20, height: 1.3, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(
            'Pastikan setiap kalimat benar dan bisa kamu ceritakan saat wawancara. CV asalmu tidak berubah.',
            style: body),
        if (doc.language == 'en') ...[
          const SizedBox(height: 12),
          const JobNotice(
              key: Key('tailor-translated'),
              text:
                  'Cek artinya juga. Kegiatanmu ditulis dalam bahasa Indonesia, jadi teks Inggris ini adalah terjemahan.'),
        ],
        const SizedBox(height: 16),
        for (var i = 0; i < job.changes.length; i++)
          _ChangeCard(
            index: i,
            change: job.changes[i],
            title: _title(job.changes[i], items[job.changes[i].activityId]),
            state: cvChangeState(doc.content, job.changes[i]),
            removed: _removed.contains(job.changes[i]),
            onOld: _busy ? null : () => _useOld(job.changes[i]),
            onTailored: _busy ? null : () => _useTailored(job.changes[i]),
          ),
        if (off.isNotEmpty)
          _Activities(
              title: 'Disembunyikan',
              note:
                  'Tidak terkait langsung dengan lowongan ini. Nyalakan untuk menampilkannya lagi.',
              items: off,
              onChanged: _busy ? null : _showItem),
        if (on.isNotEmpty)
          _Activities(
              title: 'Ditampilkan',
              note: 'Menunjukkan skill yang diminta lowongan ini.',
              items: on,
              onChanged: _busy ? null : _showItem),
        if (job.rejected > 0) ...[
          Text(
              '${job.rejected} usulan AI tidak dipakai karena memuat hal yang tidak ada di datamu.',
              key: const Key('tailor-rejected'),
              style: poppins.copyWith(
                  fontSize: 13, height: 1.5, color: AuthColors.body)),
          const SizedBox(height: 12),
        ],
        if (job.checkId.isNotEmpty)
          PortfolioOutlineButton(
              key: const Key('tailor-fit'),
              icon: Icons.work_outline_rounded,
              label: 'Lihat kecocokan versi ini',
              onPressed: _busy ? null : _openFit),
        const SizedBox(height: 8),
        AiReportButton(
            feature: AiFeature.cvTailor,
            reference: widget.cvId,
            content: tailorReportText(job)),
      ],
    );
  }

  void _showItem(CvItem it, bool on) =>
      _apply((c) => showCvItem(c, it.activityId, on));

  String _title(CvJobChange c, CvItem? it) =>
      c.isSummary ? 'Ringkasan' : (it == null ? c.title : _itemTitle(it));
}

/// Peran saja sering kembar ("Anggota"), jadi nama kegiatannya ikut ditulis.
String _itemTitle(CvItem it) => [
      if (it.title.isNotEmpty) it.title,
      if (it.name.isNotEmpty && it.name != it.title) it.name,
    ].join(' · ');

class _ChangeCard extends StatelessWidget {
  const _ChangeCard({
    required this.index,
    required this.change,
    required this.title,
    required this.state,
    required this.removed,
    required this.onOld,
    required this.onTailored,
  });
  final int index;
  final CvJobChange change;
  final String title;
  final CvChangeState state;

  /// Poin baru yang dihapus di halaman ini.
  final bool removed;
  final VoidCallback? onOld, onTailored;

  @override
  Widget build(BuildContext context) {
    final text = poppins.copyWith(fontSize: 14, height: 1.5);
    final faded = text.copyWith(color: AuthColors.body);
    final label = poppins.copyWith(
        fontSize: 13, fontWeight: FontWeight.w600, color: AuthColors.body);
    final tailored = state == CvChangeState.tailored;
    final back = state == CvChangeState.original || (change.isNew && removed);
    Widget part(String name, String value, bool used) =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 10),
          Text(used ? '$name (dipakai)' : name,
              style: used ? label.copyWith(color: AuthColors.ink) : label),
          const SizedBox(height: 2),
          Text(value, style: used ? text : faded),
        ]);
    return JobSurface(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: poppins.copyWith(fontSize: 15, fontWeight: FontWeight.w600)),
        if (!change.isNew && change.before.trim().isNotEmpty)
          part('Sebelumnya', change.before, state == CvChangeState.original),
        part(change.isNew ? 'Poin baru' : 'Untuk lowongan ini', change.after,
            tailored),
        if (tailored || back)
          TextButton(
              key: Key('tailor-change-$index'),
              style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 48),
                  foregroundColor: AuthColors.blue),
              onPressed: tailored ? onOld : onTailored,
              child: Text(tailored
                  ? (change.isNew ? 'Hapus poin ini' : 'Pakai yang lama')
                  : (change.isNew
                      ? 'Kembalikan poin ini'
                      : 'Pakai yang untuk lowongan ini')))
        else ...[
          const SizedBox(height: 10),
          Text('Sudah kamu ubah di editor.', style: faded),
        ],
      ]),
    );
  }
}

class _Activities extends StatelessWidget {
  const _Activities(
      {required this.title,
      required this.note,
      required this.items,
      required this.onChanged});
  final String title, note;
  final List<CvItem> items;
  final void Function(CvItem, bool)? onChanged;

  @override
  Widget build(BuildContext context) => JobSurface(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$title (${items.length} kegiatan)',
              style:
                  poppins.copyWith(fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(note,
              style: poppins.copyWith(
                  fontSize: 13, height: 1.5, color: AuthColors.body)),
          for (final it in items)
            SwitchListTile(
              key: Key('tailor-item-${it.activityId}'),
              contentPadding: EdgeInsets.zero,
              title: Text(_itemTitle(it),
                  style: poppins.copyWith(fontSize: 14, height: 1.4)),
              value: it.included,
              onChanged: onChanged == null ? null : (v) => onChanged!(it, v),
            ),
        ]),
      );
}
