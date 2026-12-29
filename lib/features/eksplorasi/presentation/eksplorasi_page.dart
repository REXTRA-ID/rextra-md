import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../portfolio/presentation/portfolio_widgets.dart';
import '../data/exploration_repository.dart';
import 'eksplorasi_widgets.dart';

enum _Filter {
  active('Aktif'),
  done('Selesai'),
  stopped('Berhenti');

  const _Filter(this.label);
  final String label;

  bool has(ActivityStatus s) => switch (this) {
        active => s.isActive,
        done => s == ActivityStatus.done,
        stopped => s == ActivityStatus.failed || s == ActivityStatus.canceled,
      };
}

/// Eksplorasi > Pantau Kegiatan: kegiatan yang direncanakan atau diikuti,
/// tenggat tahap seleksi terdekat, dan kegiatan yang sudah selesai.
class EksplorasiPage extends ConsumerStatefulWidget {
  const EksplorasiPage({super.key, this.embedded = false});

  /// Di tab Kegiatan Beranda: kepala halaman milik Beranda, tanpa tombol
  /// kembali.
  final bool embedded;

  @override
  ConsumerState<EksplorasiPage> createState() => _EksplorasiPageState();
}

class _EksplorasiPageState extends ConsumerState<EksplorasiPage> {
  late Future<List<ExplorationActivity>> _list;
  _Filter filter = _Filter.active;

  @override
  void initState() {
    super.initState();
    _list = ref.read(explorationRepositoryProvider).activities();
  }

  void _reload() {
    // FutureBuilder menampilkan gagalnya; ignore() supaya galat yang datang
    // sebelum frame berikutnya tidak dianggap tak tertangani.
    final f = ref.read(explorationRepositoryProvider).activities()..ignore();
    setState(() {
      _list = f;
    });
  }

  void _open(ExplorationActivity a) => context.push('/eksplorasi/${a.id}');

  @override
  Widget build(BuildContext context) {
    ref.listen(explorationRevisionProvider, (_, __) => _reload());
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: widget.embedded
          ? null
          : AuthAppBar(
              title: 'Eksplorasi', onBack: () => popOrGo(context, '/home')),
      body: SafeArea(
        top: false,
        child: FutureBuilder<List<ExplorationActivity>>(
          future: _list,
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
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: AuthPrimaryButton(
          label: 'Tambah Kegiatan',
          onPressed: () => context.push('/eksplorasi/tambah'),
        ),
      ),
    );
  }

  Widget _body(List<ExplorationActivity> all) {
    final today = ref.watch(explorationTodayProvider);
    final deadlines = upcomingDeadlines(all, today).take(3).toList();
    final shown = all.where((a) => filter.has(a.status)).toList();
    return RefreshIndicator(
      onRefresh: () async {
        _reload();
        await _list.catchError((_) => <ExplorationActivity>[]);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          Text(
              'Catat kegiatan yang kamu rencanakan atau ikuti, pantau tahap '
              'seleksinya, lalu simpan ke Portofolio setelah selesai.',
              style: poppins.copyWith(
                  fontSize: 14, height: 1.5, color: AuthColors.body)),
          const SizedBox(height: 16),
          _JelajahEntry(onTap: () => context.push('/eksplorasi/jelajah')),
          if (all.isEmpty) ...[
            const SizedBox(height: 40),
            const Icon(Icons.event_note_rounded,
                size: 56, color: AuthColors.hint),
            const SizedBox(height: 12),
            Text('Belum ada kegiatan',
                textAlign: TextAlign.center,
                style: poppins.copyWith(
                    fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(
                'Tambahkan kursus, lomba, magang, atau kegiatan lain yang '
                'sedang kamu incar.',
                textAlign: TextAlign.center,
                style: poppins.copyWith(
                    fontSize: 14, height: 1.5, color: AuthColors.body)),
          ] else ...[
            if (deadlines.isNotEmpty) ...[
              const SizedBox(height: 20),
              _Deadlines(deadlines: deadlines, onOpen: _open),
            ],
            const SizedBox(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in _Filter.values)
                  OptionChip(
                    key: Key('filter-${f.name}'),
                    label:
                        '${f.label} (${all.where((a) => f.has(a.status)).length})',
                    selected: filter == f,
                    onSelected: () => setState(() => filter = f),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (shown.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                    switch (filter) {
                      _Filter.active => 'Tidak ada kegiatan aktif.',
                      _Filter.done => 'Belum ada kegiatan yang selesai.',
                      _Filter.stopped =>
                        'Tidak ada kegiatan yang tidak lolos atau dibatalkan.',
                    },
                    textAlign: TextAlign.center,
                    style: poppins.copyWith(color: AuthColors.body)),
              )
            else
              for (final a in shown)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _ActivityCard(activity: a, onTap: () => _open(a)),
                ),
          ],
        ],
      ),
    );
  }
}

/// Pintu masuk ke katalog Jelajah Kegiatan.
class _JelajahEntry extends StatelessWidget {
  const _JelajahEntry({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFFE8F0FF),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            child: Row(
              children: [
                const Icon(Icons.travel_explore_rounded,
                    size: 28, color: AuthColors.blue),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Jelajah Kegiatan',
                          style: poppins.copyWith(
                              fontSize: 15, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(
                          'Cari kursus, lomba, magang, dan program lain dari '
                          'katalog REXTRA.',
                          style: poppins.copyWith(
                              fontSize: 13,
                              height: 1.4,
                              color: AuthColors.body)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AuthColors.blue),
              ],
            ),
          ),
        ),
      );
}

class _Deadlines extends StatelessWidget {
  const _Deadlines({required this.deadlines, required this.onOpen});
  final List<Deadline> deadlines;
  final ValueChanged<ExplorationActivity> onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF7F9FC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE3E6EB)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tenggat terdekat',
              style:
                  poppins.copyWith(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          for (final d in deadlines)
            InkWell(
              onTap: () => onOpen(d.activity),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              '${d.stage.name} · ${formatDateId(d.stage.date!)}',
                              style: poppins.copyWith(
                                  fontSize: 14, fontWeight: FontWeight.w600)),
                          Text(d.activity.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: poppins.copyWith(
                                  fontSize: 13, color: AuthColors.body)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    DeadlineBadge(d.daysLeft),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({required this.activity, required this.onTap});
  final ExplorationActivity activity;
  final VoidCallback onTap;

  String? get _progress {
    final a = activity;
    if (a.status == ActivityStatus.done) {
      return a.portfolioActivityId != null
          ? 'Tersimpan di Portofolio'
          : 'Belum disimpan ke Portofolio';
    }
    if (!a.hasSelection || a.stages.isEmpty) {
      return dateRange(a.startDate, a.endDate);
    }
    final next =
        a.stages.where((s) => s.status == StageStatus.waiting).firstOrNull;
    if (next == null || !a.status.isActive) {
      final passed =
          a.stages.where((s) => s.status == StageStatus.passed).length;
      return '$passed dari ${a.stages.length} tahap lolos';
    }
    return next.date == null
        ? 'Tahap berikutnya: ${next.name}'
        : 'Tahap berikutnya: ${next.name} · ${formatDateId(next.date!)}';
  }

  @override
  Widget build(BuildContext context) {
    final a = activity;
    final progress = _progress;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE3E6EB)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(a.type,
                        style: poppins.copyWith(
                            fontSize: 12, color: AuthColors.body)),
                  ),
                  ActivityStatusChip(a.status),
                ],
              ),
              const SizedBox(height: 6),
              Text(a.name,
                  style: poppins.copyWith(
                      fontSize: 16, height: 1.35, fontWeight: FontWeight.w700)),
              if (a.organizer.isNotEmpty)
                Text(a.organizer,
                    style:
                        poppins.copyWith(fontSize: 13, color: AuthColors.body)),
              if (progress != null) ...[
                const SizedBox(height: 8),
                Text(progress,
                    style:
                        poppins.copyWith(fontSize: 13, color: AuthColors.ink)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
