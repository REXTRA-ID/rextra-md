import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/indo_date.dart';
import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../portfolio/presentation/portfolio_widgets.dart';
import '../data/exploration_repository.dart';
import 'eksplorasi_widgets.dart';
import '../../panduan/guide_content.dart';
import '../../panduan/guide_spotlight.dart';

const _weekdays = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
const _weekdayNames = [
  'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu', //
];

/// Kalender (menu Beranda): tenggat tahap seleksi dari Pantau Kegiatan,
/// per bulan. Tanggal bertitik punya tenggat; memilih tanggal menampilkan
/// tahapnya.
class KalenderPage extends ConsumerStatefulWidget {
  const KalenderPage({super.key});

  @override
  ConsumerState<KalenderPage> createState() => _KalenderPageState();
}

class _KalenderPageState extends ConsumerState<KalenderPage> {
  late Future<List<ExplorationActivity>> _list;
  late DateTime _selected = _day(ref.read(explorationTodayProvider));
  late DateTime _month = DateTime(_selected.year, _selected.month);

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  void initState() {
    super.initState();
    _list = ref.read(explorationRepositoryProvider).activities();
  }

  void _reload() {
    final f = ref.read(explorationRepositoryProvider).activities()..ignore();
    setState(() {
      _list = f;
    });
  }

  void _shiftMonth(int by) =>
      setState(() => _month = DateTime(_month.year, _month.month + by));

  @override
  Widget build(BuildContext context) {
    ref.listen(explorationRevisionProvider, (_, __) => _reload());
    return Scaffold(
      appBar: AuthAppBar(
          title: 'Kalender', onBack: () => popOrGo(context, '/home')),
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
                title: 'Kalender belum bisa dimuat',
                message: '${snap.error}',
                onRetry: _reload,
              );
            }
            return GuideHost(GuideId.kalender,
                child: _body(stagesByDay(snap.data!)));
          },
        ),
      ),
    );
  }

  Widget _body(Map<DateTime, List<DatedStage>> days) {
    final today = _day(ref.watch(explorationTodayProvider));
    return RefreshIndicator(
      onRefresh: () async {
        _reload();
        await _list.catchError((_) => <ExplorationActivity>[]);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text('Tenggat tahap seleksi dari kegiatan yang kamu pantau.',
              style: poppins.copyWith(
                  fontSize: 13, height: 1.4, color: AuthColors.body)),
          const SizedBox(height: 12),
          _MonthHeader(
            month: _month,
            onPrev: () => _shiftMonth(-1),
            onNext: () => _shiftMonth(1),
          ),
          const SizedBox(height: 8),
          GuideTarget('kalender.bulan',
              child: _MonthGrid(
                month: _month,
                today: today,
                selected: _selected,
                counts: {for (final e in days.entries) e.key: e.value.length},
                onSelect: (d) => setState(() => _selected = d),
              )),
          const SizedBox(height: 20),
          if (days.isEmpty)
            const _NoDeadlines()
          else
            _DayAgenda(
              day: _selected,
              today: today,
              stages: days[_selected] ?? const [],
              onOpen: (a) => context.push('/eksplorasi/${a.id}'),
            ),
        ],
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader(
      {required this.month, required this.onPrev, required this.onNext});
  final DateTime month;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          onPressed: onPrev,
          tooltip: 'Bulan sebelumnya',
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Expanded(
          child: Text('${indoMonth(month.month)} ${month.year}',
              textAlign: TextAlign.center,
              style:
                  poppins.copyWith(fontSize: 16, fontWeight: FontWeight.w700)),
        ),
        IconButton(
          onPressed: onNext,
          tooltip: 'Bulan berikutnya',
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.today,
    required this.selected,
    required this.counts,
    required this.onSelect,
  });
  final DateTime month;
  final DateTime today;
  final DateTime selected;
  final Map<DateTime, int> counts;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    // Senin di kolom pertama; sel sebelum tanggal 1 dibiarkan kosong.
    final lead = DateTime(month.year, month.month, 1).weekday - 1;
    final length = DateTime(month.year, month.month + 1, 0).day;
    final cells = <DateTime?>[
      for (var i = 0; i < lead; i++) null,
      for (var d = 1; d <= length; d++) DateTime(month.year, month.month, d),
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }
    return Column(
      children: [
        ExcludeSemantics(
          child: Row(
            children: [
              for (final w in _weekdays)
                Expanded(
                  child: Text(w,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      style: poppins.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AuthColors.body)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        for (var r = 0; r < cells.length; r += 7)
          Row(
            children: [
              for (final d in cells.sublist(r, r + 7))
                Expanded(
                  child: d == null
                      ? const SizedBox(height: 48)
                      : _DayCell(
                          day: d,
                          count: counts[d] ?? 0,
                          isToday: d == today,
                          isSelected: d == selected,
                          onTap: () => onSelect(d),
                        ),
                ),
            ],
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.count,
    required this.isToday,
    required this.isSelected,
    required this.onTap,
  });
  final DateTime day;
  final int count;
  final bool isToday;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = StringBuffer('${day.day} ${indoMonth(day.month)}');
    if (count > 0) label.write(', $count tenggat');
    if (isToday) label.write(', hari ini');
    return Semantics(
      button: true,
      selected: isSelected,
      label: label.toString(),
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          height: 48,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected ? AuthColors.blue : null,
                  border: isToday && !isSelected
                      ? Border.all(color: AuthColors.blue, width: 1.5)
                      : null,
                ),
                child: Text('${day.day}',
                    maxLines: 1,
                    style: poppins.copyWith(
                        fontSize: 14,
                        fontWeight: count > 0 || isToday
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: isSelected ? Colors.white : AuthColors.ink)),
              ),
              if (count > 0)
                Positioned(
                  bottom: 1,
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                        color: Color(0xFFE0730B), shape: BoxShape.circle),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayAgenda extends StatelessWidget {
  const _DayAgenda({
    required this.day,
    required this.today,
    required this.stages,
    required this.onOpen,
  });
  final DateTime day;
  final DateTime today;
  final List<DatedStage> stages;
  final ValueChanged<ExplorationActivity> onOpen;

  @override
  Widget build(BuildContext context) {
    final left = day.difference(today).inDays;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${_weekdayNames[day.weekday - 1]}, ${indoDate(day)}',
            style: poppins.copyWith(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        if (stages.isEmpty)
          Text('Tidak ada tenggat di tanggal ini.',
              style: poppins.copyWith(fontSize: 13, color: AuthColors.body))
        else
          for (final s in stages)
            InkWell(
              onTap: () => onOpen(s.activity),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Icon(stageLook(s.stage.status).$1,
                        size: 22, color: stageLook(s.stage.status).$2),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.stage.name,
                              style: poppins.copyWith(
                                  fontSize: 14, fontWeight: FontWeight.w600)),
                          Text(s.activity.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: poppins.copyWith(
                                  fontSize: 13, color: AuthColors.body)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (s.stage.status == StageStatus.waiting && left >= 0)
                      DeadlineBadge(left)
                    else
                      Text(s.stage.status.label,
                          style: poppins.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: stageLook(s.stage.status).$2 ==
                                      AuthColors.hint
                                  ? AuthColors.body
                                  : stageLook(s.stage.status).$2)),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _NoDeadlines extends StatelessWidget {
  const _NoDeadlines();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE3E6EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Belum ada tenggat',
              style:
                  poppins.copyWith(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
              'Catat kegiatan yang ada seleksinya di Pantau Kegiatan dan beri '
              'tanggal pada tahapnya. Tenggatnya akan muncul di sini.',
              style: poppins.copyWith(
                  fontSize: 13, height: 1.45, color: AuthColors.body)),
          const SizedBox(height: 14),
          AuthPrimaryButton(
            label: 'Tambah Kegiatan',
            onPressed: () => context.push('/eksplorasi/tambah'),
          ),
        ],
      ),
    );
  }
}
