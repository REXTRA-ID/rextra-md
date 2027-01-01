import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/presentation/widgets/auth_kit.dart';
import '../../laporan_ai/ai_report.dart';
import '../../laporan_ai/ai_report_text.dart';
import '../../portfolio/presentation/portfolio_widgets.dart';
import '../data/cv_repository.dart';
import '../domain/cv_education.dart';
import '../domain/cv_job.dart';
import '../domain/cv_tailor.dart';
import 'cv_format.dart';
import 'job_widgets.dart';

typedef _Group = ({
  CvJobStatus status,
  String title,
  String? note,
  IconData icon,
  Color ink
});

const List<_Group> _groups = [
  (
    status: CvJobStatus.inPortfolio,
    title: 'Kamu punya, belum terlihat di CV',
    note: null,
    icon: Icons.add_circle_outline_rounded,
    ink: AuthColors.blue
  ),
  (
    status: CvJobStatus.missing,
    title: 'Belum terlihat',
    note:
        'Tambahkan hanya yang benar-benar kamu kuasai. HRD bisa menanyakannya saat wawancara.',
    icon: Icons.remove_circle_outline_rounded,
    ink: Color(0xFF8A4B00)
  ),
  (
    status: CvJobStatus.inCv,
    title: 'Sudah ada di CV',
    note: null,
    icon: Icons.check_circle_rounded,
    ink: Color(0xFF17803D)
  ),
  (
    status: CvJobStatus.self,
    title: 'Cek sendiri',
    note: 'Tidak dihitung, karena tidak bisa dinilai dari isi CV.',
    icon: Icons.help_outline_rounded,
    ink: AuthColors.body
  ),
];

/// Syarat satu lowongan dibandingkan dengan isi CV saat ini.
class JobFitPage extends ConsumerStatefulWidget {
  const JobFitPage({super.key, required this.cvId, required this.checkId});
  final String cvId, checkId;

  @override
  ConsumerState<JobFitPage> createState() => _JobFitPageState();
}

class _JobFitPageState extends ConsumerState<JobFitPage> {
  CvJobFit? _fit;
  String? _loadError;

  /// null = iklan memuat beberapa posisi dan pengguna belum memilih.
  int? _position;
  bool _busy = false;
  bool _changed = false;
  bool _showAd = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({int? position}) async {
    setState(() => _loadError = null);
    try {
      final fit = await ref.read(cvRepositoryProvider).jobFit(
          widget.cvId, widget.checkId,
          position: position ?? _position ?? 0);
      if (!mounted) return;
      setState(() {
        _fit = fit;
        _position = position ??
            _position ??
            (fit.positions.length > 1 ? null : fit.position);
      });
    } on CvException catch (e) {
      if (mounted) setState(() => _loadError = e.message);
    }
  }

  Future<void> _choose(int i) async {
    if (_busy) return;
    setState(() => _busy = true);
    await _load(position: i);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _addSkill(CvJobItem item) async {
    final name = await showDialog<String>(
        context: context, builder: (_) => _SkillDialog(item));
    if (name == null || !mounted) return;
    setState(() => _busy = true);
    String message;
    try {
      final repo = ref.read(cvRepositoryProvider);
      // Read the draft again so other edits are kept.
      final doc = await repo.get(widget.cvId);
      final added =
          addCvSkill(doc.content.skills, name, tool: item.kind == 'tool');
      if (added.skills == null) {
        message = added.problem!;
      } else {
        await repo.update(
            doc.id, doc.title, doc.content.copyWith(skills: added.skills));
        _changed = true;
        message = '$name ditambahkan ke daftar skill CV.';
        if (mounted) await _load();
      }
    } on CvException catch (e) {
      message = e.message;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _leave({bool toEditor = false}) {
    // Leaving while a skill is being saved would show the old draft.
    if (_busy) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (GoRouter.of(context).canPop()) {
      context.pop(JobFitExit(changed: _changed, toEditor: toEditor));
    } else {
      context.go('/cv/${widget.cvId}${toEditor ? '' : '/lowongan'}');
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _leave();
        },
        child: Scaffold(
          appBar: AuthAppBar(title: 'Kecocokan CV', onBack: _leave),
          body: _loadError != null
              ? PortfolioLoadError(
                  title: 'Hasil belum bisa dimuat',
                  message: _loadError!,
                  onRetry: _load)
              : _fit == null
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
                      children: _position == null
                          ? _positions(_fit!)
                          : _result(_fit!)),
        ),
      );

  List<Widget> _warning(CvJobFit f) => [
        if (f.asksPayment) ...[
          const JobNotice(
              key: Key('job-payment'),
              warn: true,
              text:
                  'Iklan ini menyebut biaya. Rekrutmen resmi tidak memungut biaya dari pelamar. Periksa lowongannya di situs resmi perusahaan.'),
          const SizedBox(height: 16),
        ],
      ];

  List<Widget> _positions(CvJobFit f) => [
        ..._warning(f),
        Text('Posisi mana yang kamu lamar?',
            style: poppins.copyWith(
                fontSize: 20, height: 1.3, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text('Iklan ini memuat ${f.positions.length} posisi.',
            style: poppins.copyWith(fontSize: 14, color: AuthColors.body)),
        const SizedBox(height: 16),
        for (var i = 0; i < f.positions.length; i++)
          JobSurface(
            gap: 10,
            padding: EdgeInsets.zero,
            child: ListTile(
              key: Key('job-position-$i'),
              enabled: !_busy,
              title: Text(cvJobPosition(f.positions, i),
                  style: poppins.copyWith(
                      fontSize: 14, fontWeight: FontWeight.w600)),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _choose(i),
            ),
          ),
      ];

  Future<void> _openTailor(CvJobFit f) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    await context.push(
        '/cv/${widget.cvId}/lowongan/${widget.checkId}/versi?posisi=${f.position}');
    // A version may exist now, even when its answer was lost.
    if (mounted) await _load();
  }

  List<Widget> _tailor(CvJobFit f) {
    final made = f.versionId.isNotEmpty;
    if (!made && f.tailor == CvTailorState.noEvidence) {
      return const [
        JobNotice(
            key: Key('tailor-none'),
            text:
                'Versi CV khusus lowongan ini belum bisa dibuat, karena belum ada kegiatanmu yang menunjukkan skill yang diminta. Kalau pernah memakainya, tulis di kegiatan Portofolio.'),
        SizedBox(height: 12),
      ];
    }
    if (!made && f.tailor != CvTailorState.ready) return const [];
    return [
      JobSurface(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
              made
                  ? 'Versi untuk lowongan ini'
                  : 'Buat versi untuk lowongan ini',
              style:
                  poppins.copyWith(fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(
              made
                  ? 'CV khusus lowongan ini sudah kamu buat dan tersimpan di Riwayat CV.'
                  : 'Rextra AI menonjolkan pengalamanmu yang cocok dengan lowongan ini. CV yang sekarang tidak berubah.',
              style: poppins.copyWith(
                  fontSize: 13, height: 1.5, color: AuthColors.body)),
          const SizedBox(height: 12),
          AuthPrimaryButton(
              key: const Key('tailor-entry'),
              label: made ? 'Buka versi' : 'Buat versi · $cvTailorCost token',
              onPressed: _busy
                  ? null
                  : made
                      ? () => context.go('/cv/${f.versionId}/perubahan')
                      : () => _openTailor(f)),
        ]),
      ),
    ];
  }

  List<Widget> _result(CvJobFit f) {
    final body =
        poppins.copyWith(fontSize: 14, height: 1.5, color: AuthColors.body);
    return [
      ..._warning(f),
      Text([f.title, if (f.company.isNotEmpty) f.company].join(' · '),
          style: body),
      const SizedBox(height: 4),
      Text(
          f.total == 0
              ? 'Tidak ada syarat yang bisa dinilai dari CV'
              : '${f.met} dari ${f.total} syarat terlihat di CV',
          style: poppins.copyWith(
              fontSize: 20, height: 1.3, fontWeight: FontWeight.w700)),
      if (f.total > 0) ...[
        const SizedBox(height: 4),
        Text(
            f.met == f.total
                ? 'Semua syarat yang bisa dinilai sudah terlihat.'
                : f.enough
                    ? 'Lebih kuat lagi jika yang kamu punya juga terlihat di CV.'
                    : 'Kamu tetap bisa melamar. Mulai dari yang sudah kamu punya tetapi belum terlihat.',
            style: body),
      ],
      if (f.positions.length > 1)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
              key: const Key('job-change-position'),
              style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 48),
                  foregroundColor: AuthColors.blue),
              onPressed: _busy ? null : () => setState(() => _position = null),
              child: const Text('Ganti posisi')),
        ),
      if (f.languageDiffers) ...[
        const SizedBox(height: 12),
        JobNotice(
            text:
                'Lowongan ini berbahasa ${cvLanguageLabel(f.language)}, sedangkan CV-mu tidak. Pertimbangkan membuat draf CV dalam bahasa ${cvLanguageLabel(f.language)}.'),
      ],
      const SizedBox(height: 16),
      ..._tailor(f),
      for (final g in _groups)
        if (f.of(g.status) case final items when items.isNotEmpty)
          _GroupCard(
            group: g,
            items: items,
            onAdd: _busy ? null : _addSkill,
            onEdit: _busy ? null : () => _leave(toEditor: true),
          ),
      TextButton.icon(
        key: const Key('job-ad'),
        style: TextButton.styleFrom(
            alignment: Alignment.centerLeft,
            minimumSize: const Size(0, 48),
            foregroundColor: AuthColors.blue),
        onPressed: () => setState(() => _showAd = !_showAd),
        iconAlignment: IconAlignment.end,
        icon: Icon(
            _showAd ? Icons.expand_less_rounded : Icons.expand_more_rounded,
            size: 20),
        label: Text(_showAd ? 'Tutup teks lowongan' : 'Lihat teks lowongan'),
      ),
      if (_showAd)
        JobSurface(
            child: SelectableText(f.adText,
                style: poppins.copyWith(fontSize: 13, height: 1.5))),
      AiReportButton(
          feature: AiFeature.jobCheck,
          reference: widget.checkId,
          content: jobReportText(f)),
    ];
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard(
      {required this.group,
      required this.items,
      required this.onAdd,
      required this.onEdit});
  final _Group group;
  final List<CvJobItem> items;
  final void Function(CvJobItem)? onAdd;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) => JobSurface(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(group.icon, size: 20, color: group.ink),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text('${group.title} (${items.length})',
                  style: poppins.copyWith(
                      fontSize: 15, fontWeight: FontWeight.w600)),
            ),
          ]),
          if (group.note != null) ...[
            const SizedBox(height: 4),
            Text(group.note!,
                style: poppins.copyWith(
                    fontSize: 13, height: 1.5, color: AuthColors.body)),
          ],
          for (final it in items)
            _Requirement(it,
                onAdd: group.status == CvJobStatus.missing && it.isSkill
                    ? () => onAdd?.call(it)
                    : null,
                enabled: onAdd != null),
          if (group.status == CvJobStatus.inPortfolio)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: PortfolioOutlineButton(
                  key: const Key('job-edit'),
                  icon: Icons.edit_outlined,
                  label: 'Perbaiki di editor',
                  onPressed: onEdit),
            ),
        ]),
      );
}

class _Requirement extends StatelessWidget {
  const _Requirement(this.item, {this.onAdd, this.enabled = true});
  final CvJobItem item;
  final VoidCallback? onAdd;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final small =
        poppins.copyWith(fontSize: 13, height: 1.5, color: AuthColors.body);
    // The ad's own words help when the label is only a short name.
    final quote = item.status == CvJobStatus.inCv ||
            item.quote.toLowerCase() == item.label.toLowerCase()
        ? ''
        : item.quote;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Divider(height: 1, color: Color(0xFFE3E6EB)),
        const SizedBox(height: 12),
        Text(item.preferred ? '${item.label} (nilai tambah)' : item.label,
            style: poppins.copyWith(fontSize: 14, fontWeight: FontWeight.w600)),
        if (quote.isNotEmpty) Text('Di iklan: “$quote”', style: small),
        if (item.evidence.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(item.evidence,
              style: poppins.copyWith(fontSize: 13, height: 1.5)),
          if (item.source.isNotEmpty)
            Text('Dari: ${item.source}', style: small),
        ],
        if (item.hint.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(item.hint, style: small),
        ],
        if (onAdd != null)
          TextButton(
              key: Key('job-add-${item.label}'),
              style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 48),
                  foregroundColor: AuthColors.blue),
              onPressed: enabled ? onAdd : null,
              child: const Text('Saya menguasai ini')),
      ]),
    );
  }
}

/// Memastikan nama skill sebelum masuk ke CV.
class _SkillDialog extends StatefulWidget {
  const _SkillDialog(this.item);
  final CvJobItem item;

  @override
  State<_SkillDialog> createState() => _SkillDialogState();
}

class _SkillDialogState extends State<_SkillDialog> {
  // "Figma atau Sketch": the user says which one.
  late final bool _several = RegExp(r'\b(atau|or)\b', caseSensitive: false)
      .hasMatch(widget.item.label);
  late final _name =
      TextEditingController(text: _several ? '' : widget.item.label);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _done() {
    final v = _name.text.trim();
    if (v.isNotEmpty) Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Tambahkan ke skill CV?'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
                _several
                    ? 'Tulis yang kamu kuasai: ${widget.item.label}.'
                    : 'Setelah itu, tulis pemakaiannya di salah satu poin kegiatan supaya ada buktinya.',
                style: poppins.copyWith(fontSize: 14, height: 1.5)),
            const SizedBox(height: 14),
            TextField(
                key: const Key('job-skill-name'),
                controller: _name,
                maxLength: 60,
                autofocus: _several,
                decoration: authInputDecoration('Nama skill'),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _done()),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal')),
          FilledButton(
              onPressed: _name.text.trim().isEmpty ? null : _done,
              child: const Text('Tambahkan')),
        ],
      );
}
