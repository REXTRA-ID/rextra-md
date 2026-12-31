import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_ribbon.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../jejakstudi/domain/education_models.dart' show MonthYear;
import '../../kenalidiri/presentation/kenali_widgets.dart';
import '../data/career_plan_repository.dart';
import '../domain/roadmap_models.dart';
import 'rencana_karier_page.dart';
import 'step_sheet.dart';
import '../../panduan/guide_content.dart';
import '../../panduan/guide_spotlight.dart';

final _strong = Brand.text(14, color: Brand.ink, weight: FontWeight.w600);
final _text = Brand.text(13);
const _shownColor = Color(0xFF0B7A4B);
const _lateColor = Color(0xFFB3261E);

/// Skill yang tampil per kelompok sebelum "Lihat skill lainnya" diketuk.
const _skillPreview = 4;

/// Satu Rencana Karier: skill yang sudah dan belum terlihat dibanding Kamus
/// Karier, lalu langkah per semester, kelas, atau setengah tahun.
class CareerPlanRoadmapPage extends ConsumerStatefulWidget {
  const CareerPlanRoadmapPage({super.key, required this.planId});
  final String planId;

  @override
  ConsumerState<CareerPlanRoadmapPage> createState() =>
      _CareerPlanRoadmapPageState();
}

class _CareerPlanRoadmapPageState extends ConsumerState<CareerPlanRoadmapPage> {
  CareerPlan? _plan;
  Roadmap? _road;
  String? _error;
  int _target = 0;
  bool _busy = false;

  CareerPlanRepository get _repo => ref.read(careerPlanRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait<Object>(
          [_repo.get(widget.planId), _repo.roadmap(widget.planId)]);
      final plan = results[0] as CareerPlan, road = results[1] as Roadmap;
      if (!mounted) return;
      setState(() {
        _plan = plan;
        _road = road;
        _error = null;
        if (_target >= road.targets.length) _target = 0;
      });
    } catch (e) {
      _failed(e);
    }
  }

  /// Data yang sudah tampil tidak diganti halaman gagal.
  void _failed(Object e) {
    if (!mounted) return;
    if (_road == null) {
      setState(() => _error = careerPlanError(e));
    } else {
      _toast(careerPlanError(e));
    }
  }

  void _toast(String message, {SnackBarAction? action}) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text(message),
            duration: Duration(seconds: action == null ? 4 : 8),
            persist: false,
            action: action));

  /// Menjalankan satu perubahan lalu memuat ulang. True bila tersimpan.
  Future<bool> _change(Future<void> Function() write) async {
    if (_busy) return false;
    setState(() => _busy = true);
    try {
      await write();
      await _load();
      return true;
    } catch (e) {
      if (mounted) _toast(careerPlanError(e));
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setSkills(List<String> skills) async {
    await _repo.update(widget.planId, _plan!.withSkills(skills));
    ref.invalidate(careerPlansProvider);
  }

  Future<void> _claim(SkillState skill) async {
    final before = _plan!.skills;
    if (before.length >= maxPlanSkills) {
      _toast('Satu rencana memuat maksimal $maxPlanSkills skill.');
      return;
    }
    if (!await _change(() => _setSkills([...before, skill.name])) || !mounted) {
      return;
    }
    _toast('${skill.name} ditandai sudah kamu kuasai.',
        action: SnackBarAction(
            label: 'Urungkan',
            onPressed: () => _change(() => _setSkills(before))));
  }

  Future<void> _toggle(PlanStep step) async {
    final done = !step.done;
    if (!await _change(
            () => _repo.saveStep(widget.planId, step.copyWith(done: done))) ||
        !mounted ||
        !done ||
        step.skill.isEmpty) {
      return;
    }
    _toast(
        'Langkah selesai. Catat kegiatannya di Portofolio supaya ${step.skill} ada buktinya.',
        action: SnackBarAction(
            label: 'Portofolio',
            onPressed: () => context.go('/home?tab=portofolio')));
  }

  Future<void> _suggest() async {
    var created = 0;
    if (await _change(
            () async => created = await _repo.suggestSteps(widget.planId)) &&
        mounted) {
      _toast(created == 0
          ? 'Tidak ada langkah baru yang ditambahkan.'
          : '$created langkah ditambahkan. Ketuk langkah untuk mengubahnya.');
    }
  }

  Future<void> _edit(PlanStep step) async {
    final saved = await showStepSheet(
      context,
      step: step,
      onSave: (s) => _repo.saveStep(widget.planId, s),
      onDelete: step.id.isEmpty
          ? null
          : () => _repo.deleteStep(widget.planId, step.id),
    );
    if (saved && mounted) await _load();
  }

  Future<void> _openForm() async {
    await context.push('/rencana-karier/${widget.planId}/ubah');
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan, road = _road;
    return GuideHost(GuideId.roadmap,
        ready: plan != null && road != null,
        child: BrandHeroPage(
          title: 'Rencana Karier',
          heading: plan?.title ?? 'Rencanamu',
          message: plan == null ? null : planStudyLine(plan),
          pose: RexiPose.tangga,
          onBack: () => popOrGo(context, '/rencana-karier'),
          child: plan == null || road == null
              ? _error == null
                  ? const CareerPlanLoading()
                  : CareerPlanLoadError(
                      title: 'Rencana ini belum bisa dimuat',
                      message: _error!,
                      onRetry: () {
                        setState(() => _error = null);
                        _load();
                      })
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    GuideTarget('roadmap.kemajuan',
                        child: _progress(plan, road)),
                    ..._skills(road),
                    ..._roadmap(road),
                  ],
                ),
        ));
  }

  /// Kemajuan rencana, dan ajakan menyusun langkah selama masih ada skill
  /// yang belum masuk roadmap.
  Widget _progress(CareerPlan plan, Roadmap road) {
    final unplanned = road.unplannedSkills;
    return BrandCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (road.total > 0) ...[
            ExcludeSemantics(
                child: RibbonProgress(step: road.done, total: road.total)),
            const SizedBox(height: 6),
          ],
          Text(
              road.total == 0
                  ? 'Belum ada langkah. Mulai dari skill yang belum ada, atau tambah sendiri.'
                  : '${road.done} dari ${road.total} langkah selesai${road.late > 0 ? ' · ${road.late} lewat target' : ''}',
              style: _strong),
          if (unplanned > 0) ...[
            const SizedBox(height: 14),
            AuthPrimaryButton(
                label: 'Susun Langkah dari $unplanned Skill',
                loading: _busy,
                onPressed: _suggest),
          ],
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              KdPill(plan.goalTerm.label),
              TextButton.icon(
                onPressed: _busy ? null : _openForm,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Ubah Rencana'),
                style: _linkStyle,
              ),
            ],
          ),
        ],
      ),
    );
  }

  static final _linkStyle = TextButton.styleFrom(
    foregroundColor: Brand.blue,
    padding: EdgeInsets.zero,
    minimumSize: const Size(48, 48),
    alignment: Alignment.centerLeft,
    textStyle: Brand.text(13.5, weight: FontWeight.w600),
  );

  List<Widget> _skills(Roadmap road) {
    if (road.targets.isEmpty) return const [];
    final target = road.targets[_target];
    final known = target.skills.isNotEmpty;
    final planned = road.plannedSkills;
    return [
      const SizedBox(height: 28),
      const KdSectionTitle('Skill untuk posisi ini'),
      const SizedBox(height: 8),
      if (road.targets.length > 1) ...[
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final (i, t) in road.targets.indexed)
            ChoiceChip(
              label: Text(t.position, overflow: TextOverflow.ellipsis),
              selected: i == _target,
              showCheckmark: false,
              onSelected: (_) => setState(() => _target = i),
              labelStyle: Brand.text(13,
                  color: i == _target ? Colors.white : Brand.ink,
                  weight: FontWeight.w600),
              selectedColor: Brand.blue,
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              side: BorderSide(
                  color: i == _target ? Brand.blue : AuthColors.line),
            ),
        ]),
        const SizedBox(height: 8),
      ],
      if (!known) ...[
        Text(
            'Kamus Karier belum punya daftar skill untuk ${target.position}, jadi belum ada yang bisa dibandingkan. Roadmap di bawah tetap bisa kamu isi sendiri.',
            style: _text),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
              onPressed: _busy ? null : _openForm,
              style: _linkStyle,
              child: const Text('Pilih posisi lain')),
        ),
      ] else ...[
        Text(
            'Dibandingkan dengan ${target.profession} di Kamus Karier. Skill dianggap terlihat kalau namanya tertulis atau ditandai di kegiatan Portofoliomu.',
            style: _text),
        for (final (status, label, icon, color) in const [
          (
            SkillStatus.missing,
            'Belum ada',
            Icons.radio_button_unchecked_rounded,
            AuthColors.hint
          ),
          (
            SkillStatus.claimed,
            'Kamu kuasai, belum ada buktinya',
            Icons.check_circle_outline_rounded,
            Brand.blue
          ),
          (
            SkillStatus.shown,
            'Terlihat di Portofolio',
            Icons.check_circle_rounded,
            _shownColor
          ),
        ])
          if (target.withStatus(status) case final skills
              when skills.isNotEmpty)
            _SkillCard(
              key: ValueKey('$_target-${status.name}'),
              title: '$label (${skills.length})',
              rows: [
                for (final s in skills)
                  _SkillRow(
                    icon: icon,
                    color: color,
                    skill: s,
                    note: switch (status) {
                      SkillStatus.missing => switch (
                            planned[s.name.toLowerCase()]) {
                          final label? => 'Di roadmap: $label',
                          _ => null,
                        },
                      SkillStatus.claimed => null,
                      SkillStatus.shown => s.evidence.isEmpty
                          ? 'Ditandai di ${s.activity}'
                          : '${s.activity}: "${s.evidence}"',
                    },
                    action: status != SkillStatus.missing
                        ? null
                        : TextButton(
                            onPressed: _busy ? null : () => _claim(s),
                            style: _linkStyle,
                            child: Text('Sudah bisa',
                                semanticsLabel: 'Tandai ${s.name} sudah bisa')),
                  ),
              ],
            ),
      ],
    ];
  }

  Widget _addStep(RoadmapPeriod p, {required bool guided}) {
    final button = TextButton.icon(
      onPressed: _busy
          ? null
          : () => _edit(PlanStep(title: '', targetMonth: p.end ?? p.start)),
      icon: const Icon(Icons.add_rounded, size: 18),
      label:
          Text('Tambah langkah', semanticsLabel: 'Tambah langkah ${p.label}'),
      style: _linkStyle,
    );
    return guided ? GuideTarget('roadmap.tambah', child: button) : button;
  }

  List<Widget> _roadmap(Roadmap road) {
    final now = MonthYear.now();
    bool allDone(List<PlanStep> steps) =>
        steps.isNotEmpty && steps.every((s) => s.done);
    final current = road.periods
        .where((p) =>
            !p.start.isAfter(now) && (p.end == null || !now.isAfter(p.end!)))
        .firstOrNull;
    final stops = [
      if (road.earlier.isNotEmpty)
        (
          allDone(road.earlier),
          _PeriodCard(
              label: 'Sebelumnya',
              children: [for (final s in road.earlier) _step(s)])
        ),
      for (final p in road.periods)
        (
          allDone(p.steps),
          _PeriodCard(
            label: p.label,
            range: p.range,
            current: identical(p, current),
            children: [
              for (final s in p.steps) _step(s),
              _addStep(p, guided: identical(p, current ?? road.periods.first)),
            ],
          )
        ),
    ];
    return [
      const SizedBox(height: 28),
      KdSectionTitle(switch (road.basis) {
        'semester' => 'Roadmap per semester',
        'kelas' => 'Roadmap per kelas',
        _ => 'Roadmap per setengah tahun',
      }),
      if (road.basis == 'waktu')
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
              onPressed: () async {
                await context.push('/jejak-studi');
                if (mounted) await _load();
              },
              style: _linkStyle,
              child: const Text('Isi Jejak Studi agar mengikuti semestermu')),
        ),
      const SizedBox(height: 6),
      for (final (i, (done, card)) in stops.indexed)
        RibbonStop(
          icon: Icons.calendar_month_rounded,
          done: done,
          previousDone: i > 0 && stops[i - 1].$1,
          first: i == 0,
          last: i == stops.length - 1,
          child: card,
        ),
    ];
  }

  Widget _step(PlanStep s) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            key: Key('step-${s.id}'),
            value: s.done,
            onChanged: _busy ? null : (_) => _toggle(s),
            activeColor: Brand.blue,
            side: const BorderSide(color: AuthColors.hint, width: 1.6),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
            semanticLabel: s.title,
          ),
          Expanded(
            child: InkWell(
              onTap: _busy ? null : () => _edit(s),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.title,
                        style: s.done
                            ? Brand.text(14, weight: FontWeight.w500).copyWith(
                                decoration: TextDecoration.lineThrough)
                            : _strong),
                    Text(
                        '${s.late ? 'Lewat target' : 'Target'} ${s.targetMonth.label}',
                        style: Brand.text(13,
                            color: s.late ? _lateColor : Brand.body)),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
}

/// Satu kelompok skill. Daftar panjang dilipat supaya roadmap tetap dekat.
class _SkillCard extends StatefulWidget {
  const _SkillCard({super.key, required this.title, required this.rows});
  final String title;
  final List<Widget> rows;

  @override
  State<_SkillCard> createState() => _SkillCardState();
}

class _SkillCardState extends State<_SkillCard> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows;
    // Satu baris tersisa lebih baik langsung ditampilkan daripada dilipat.
    final folded = !_all && rows.length > _skillPreview + 1;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: BrandCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: _strong),
            const SizedBox(height: 4),
            ...folded ? rows.take(_skillPreview) : rows,
            if (folded)
              TextButton(
                onPressed: () => setState(() => _all = true),
                style: _CareerPlanRoadmapPageState._linkStyle,
                child:
                    Text('Lihat ${rows.length - _skillPreview} skill lainnya'),
              ),
          ],
        ),
      ),
    );
  }
}

class _SkillRow extends StatelessWidget {
  const _SkillRow(
      {required this.icon,
      required this.color,
      required this.skill,
      this.note,
      this.action});
  final IconData icon;
  final Color color;
  final SkillState skill;
  final String? note;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    // Huruf besar: tombol pindah ke bawah supaya nama skill tidak terpotong.
    final below = MediaQuery.textScalerOf(context).scale(10) > 13;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: action == null ? 8 : 4),
      child: Row(
        children: [
          ExcludeSemantics(child: Icon(icon, size: 20, color: color)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(skill.required ? skill.name : '${skill.name} (dianjurkan)',
                    style: Brand.text(14,
                        color: Brand.ink, weight: FontWeight.w500)),
                if (note != null) Text(note!, style: _text),
                if (action != null && below) action!,
              ],
            ),
          ),
          if (action != null && !below) ...[const SizedBox(width: 8), action!],
        ],
      ),
    );
  }
}

class _PeriodCard extends StatelessWidget {
  const _PeriodCard(
      {required this.label,
      this.range = '',
      this.current = false,
      required this.children});
  final String label;
  final String range;

  /// Bagian yang sedang berjalan menurut tanggal hari ini.
  final bool current;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: BrandCard(
          padding: const EdgeInsets.fromLTRB(14, 14, 10, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(label, style: Brand.title(15)),
                  if (current) const KdPill('Sekarang'),
                ],
              ),
              if (range.isNotEmpty) Text(range, style: _text),
              ...children,
            ],
          ),
        ),
      );
}
