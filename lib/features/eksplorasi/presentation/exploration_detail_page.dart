import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../portfolio/presentation/portfolio_widgets.dart';
import '../data/exploration_repository.dart';
import 'eksplorasi_widgets.dart';

/// Isian lengkap dari kegiatan yang ada, dengan tahap atau status baru.
ExplorationInput inputOf(ExplorationActivity a,
        {List<ExplorationStage>? stages, ActivityStatus? status}) =>
    ExplorationInput(
      name: a.name,
      type: a.type,
      organizer: a.organizer,
      hasSelection: a.hasSelection,
      status: status ?? a.status,
      startDate: a.startDate,
      endDate: a.endDate,
      link: a.link,
      notes: a.notes,
      stages: stages,
    );

class ExplorationDetailPage extends ConsumerStatefulWidget {
  const ExplorationDetailPage({super.key, required this.activityId});
  final String activityId;

  @override
  ConsumerState<ExplorationDetailPage> createState() =>
      _ExplorationDetailPageState();
}

class _ExplorationDetailPageState extends ConsumerState<ExplorationDetailPage> {
  late Future<ExplorationActivity> _activity;
  bool busy = false;

  ExplorationRepository get _repo => ref.read(explorationRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _activity = _repo.activity(widget.activityId);
  }

  void _reload() {
    // FutureBuilder menampilkan gagalnya; ignore() supaya galat yang datang
    // sebelum frame berikutnya tidak dianggap tak tertangani.
    final f = _repo.activity(widget.activityId)..ignore();
    setState(() {
      _activity = f;
    });
  }

  void _toast(String text, {SnackBarAction? action}) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text(text),
            duration: Duration(seconds: action == null ? 4 : 8),
            persist: false,
            action: action));

  Future<void> _save(ExplorationInput input, String done) async {
    setState(() => busy = true);
    try {
      await _repo.update(widget.activityId, input);
      if (!mounted) return;
      markExplorationChanged(ref);
      showSavedToast(context, done);
    } catch (e) {
      if (mounted) _toast('Gagal menyimpan: $e');
    }
    if (mounted) {
      setState(() => busy = false);
      _reload();
    }
  }

  Future<void> _setStage(ExplorationActivity a, int i) async {
    final picked = await showModalBottomSheet<StageStatus>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('Hasil tahap ${a.stages[i].name}',
                  style: poppins.copyWith(
                      fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            for (final st in StageStatus.values)
              ListTile(
                leading: Icon(stageLook(st).$1, color: stageLook(st).$2),
                title: Text(st.label, style: poppins),
                trailing: st == a.stages[i].status
                    ? const Icon(Icons.check_rounded, color: AuthColors.blue)
                    : null,
                onTap: () => Navigator.pop(ctx, st),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked == null || picked == a.stages[i].status || !mounted) return;
    final stages = [
      for (var j = 0; j < a.stages.length; j++)
        j == i ? a.stages[j].copyWith(status: picked) : a.stages[j],
    ];
    await _save(inputOf(a, stages: stages), 'Tahap diperbarui');
    if (!mounted) return;
    // Tidak lolos di satu tahap biasanya berarti seleksinya berakhir; status
    // kegiatan tetap pilihan pengguna.
    if (picked == StageStatus.failed && a.status.isActive) {
      _toast('Tahap ${a.stages[i].name} tidak lolos.',
          action: SnackBarAction(
            label: 'Tandai kegiatan',
            onPressed: () => _save(
                inputOf(a, stages: stages, status: ActivityStatus.failed),
                'Kegiatan ditandai tidak lolos'),
          ));
    }
  }

  Future<void> _delete(ExplorationActivity a) async {
    final ok = await confirmDelete(context,
        title: 'Hapus kegiatan ini?',
        body: '"${a.name}" dan tahapannya akan dihapus dari Eksplorasi. '
            'Item Portofolio yang sudah disimpan tidak ikut terhapus.');
    if (!ok || !mounted) return;
    setState(() => busy = true);
    try {
      await _repo.delete(a.id);
      if (!mounted) return;
      markExplorationChanged(ref);
      _toast('Kegiatan dihapus');
      popOrGo(context, '/eksplorasi');
    } catch (e) {
      if (!mounted) return;
      setState(() => busy = false);
      _toast('Gagal menghapus: $e');
    }
  }

  Future<void> _openLink(String link) async {
    final ok =
        await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
    if (!ok && mounted) _toast('Tautan tidak bisa dibuka.');
  }

  void _edit() => context.push('/eksplorasi/${widget.activityId}/edit');

  @override
  Widget build(BuildContext context) {
    ref.listen(explorationRevisionProvider, (_, __) => _reload());
    return Scaffold(
      appBar: AuthAppBar(
          title: 'Detail Kegiatan',
          onBack: () => popOrGo(context, '/eksplorasi')),
      body: SafeArea(
        top: false,
        child: FutureBuilder<ExplorationActivity>(
          future: _activity,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return PortfolioLoadError(
                title: 'Kegiatan belum bisa dimuat',
                message: '${snap.error}',
                onRetry: _reload,
              );
            }
            return _body(snap.data!);
          },
        ),
      ),
    );
  }

  Widget _body(ExplorationActivity a) {
    final done = a.status == ActivityStatus.done;
    final saved = a.portfolioActivityId != null;
    final (primaryLabel, primaryAction) = done && saved
        ? (
            'Lihat di Portofolio',
            () => context.push('/portofolio/kegiatan/${a.portfolioActivityId}')
          )
        : done
            ? (
                'Simpan ke Portofolio',
                () => context.push('/eksplorasi/${a.id}/portofolio')
              )
            : ('Ubah Kegiatan', _edit);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      children: [
        _InfoCard(activity: a, onOpenLink: _openLink),
        if (a.hasSelection) ...[
          const SizedBox(height: 20),
          Text('Tahap seleksi',
              style:
                  poppins.copyWith(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(
              a.stages.isEmpty
                  ? 'Belum ada tahap. Tambahkan lewat Ubah Kegiatan.'
                  : 'Ketuk tahap untuk mencatat hasilnya.',
              style: poppins.copyWith(fontSize: 13, color: AuthColors.body)),
          const SizedBox(height: 8),
          for (var i = 0; i < a.stages.length; i++)
            _StageTile(
              key: Key('detail-stage-$i'),
              stage: a.stages[i],
              last: i == a.stages.length - 1,
              onTap: busy ? null : () => _setStage(a, i),
            ),
        ],
        if (done && !saved) ...[
          const SizedBox(height: 16),
          Text(
              'Kegiatan ini sudah selesai. Simpan ke Portofolio supaya tidak '
              'perlu mengisi ulang.',
              style: poppins.copyWith(
                  fontSize: 13, height: 1.5, color: AuthColors.body)),
        ],
        const SizedBox(height: 24),
        AuthPrimaryButton(
            label: primaryLabel, onPressed: busy ? null : primaryAction),
        if (done)
          TextButton(
            onPressed: busy ? null : _edit,
            style: TextButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              textStyle: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 15,
                  fontWeight: FontWeight.w600),
            ),
            child: const Text('Ubah Kegiatan'),
          ),
        TextButton.icon(
          onPressed: busy ? null : () => _delete(a),
          icon: const Icon(Icons.delete_outline_rounded, size: 20),
          label: const Text('Hapus Kegiatan'),
          style: TextButton.styleFrom(
            foregroundColor: AuthColors.error,
            minimumSize: const Size.fromHeight(48),
            textStyle: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 15,
                fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.activity, required this.onOpenLink});
  final ExplorationActivity activity;
  final ValueChanged<String> onOpenLink;

  static final _label = poppins.copyWith(
      fontSize: 13, fontWeight: FontWeight.w600, color: AuthColors.body);
  static final _value = poppins.copyWith(fontSize: 15, height: 1.45);

  Widget _field(String label, Widget value) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: _label),
            const SizedBox(height: 4),
            value
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final a = activity;
    final dates = dateRange(a.startDate, a.endDate);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE3E6EB)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0F102A5C), blurRadius: 16, offset: Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(a.type,
                    style:
                        poppins.copyWith(fontSize: 13, color: AuthColors.body)),
              ),
              ActivityStatusChip(a.status),
            ],
          ),
          const SizedBox(height: 8),
          Text(a.name,
              style: poppins.copyWith(
                  fontSize: 19, height: 1.35, fontWeight: FontWeight.w700)),
          if (a.organizer.isNotEmpty)
            Text(a.organizer,
                style: poppins.copyWith(fontSize: 14, color: AuthColors.body)),
          _field('Waktu', Text(dates ?? 'Tanggal belum diisi', style: _value)),
          if (a.link.isNotEmpty)
            _field(
              'Tautan',
              InkWell(
                onTap: () => onOpenLink(a.link),
                child: Text(a.link,
                    style: _value.copyWith(
                        color: AuthColors.blue,
                        decoration: TextDecoration.underline,
                        decorationColor: AuthColors.blue)),
              ),
            ),
          if (a.notes.isNotEmpty)
            _field('Catatan', Text(a.notes, style: _value)),
          if (a.portfolioActivityId != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_rounded,
                      size: 18, color: Color(0xFF17803D)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text('Tersimpan di Portofolio',
                        style: poppins.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF17803D))),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _StageTile extends StatelessWidget {
  const _StageTile(
      {super.key, required this.stage, required this.last, this.onTap});
  final ExplorationStage stage;
  final bool last;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = stageLook(stage.status);
    return Semantics(
      button: onTap != null,
      label: 'Tahap ${stage.name}, ${stage.status.label}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 28,
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    Icon(icon, size: 22, color: color),
                    if (!last)
                      Expanded(
                        child:
                            Container(width: 2, color: const Color(0xFFE3E6EB)),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(stage.name,
                          style: poppins.copyWith(
                              fontSize: 15, fontWeight: FontWeight.w600)),
                      Text(
                          stage.date == null
                              ? 'Tanggal belum diisi'
                              : formatDateId(stage.date!),
                          style: poppins.copyWith(
                              fontSize: 13, color: AuthColors.body)),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 12, left: 8),
                child: Text(stage.status.label,
                    style: poppins.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: stage.status == StageStatus.waiting
                            ? AuthColors.body
                            : color)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
