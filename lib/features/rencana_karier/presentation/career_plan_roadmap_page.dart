import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../data/career_plan_repository.dart';
import '../domain/roadmap_models.dart';
import 'rencana_karier_page.dart';
import 'step_sheet.dart';

const _title = TextStyle(
    fontFamily: 'Poppins',
    fontSize: 17,
    fontWeight: FontWeight.w700,
    color: AuthColors.ink);
const _strong = TextStyle(
    fontFamily: 'Poppins',
    fontSize: 14,
    height: 1.45,
    fontWeight: FontWeight.w600,
    color: AuthColors.ink);
const _text = TextStyle(
    fontFamily: 'Poppins', fontSize: 13, height: 1.5, color: AuthColors.body);
const _shownColor = Color(0xFF0B7A4B);
const _lateColor = Color(0xFFB3261E);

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
        ..showSnackBar(SnackBar(content: Text(message), action: action));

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
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AuthAppBar(
          title: 'Rencana Karier',
          onBack: () => popOrGo(context, '/rencana-karier')),
      body: SafeArea(
        top: false,
        child: plan == null || road == null
            ? _error == null
                ? const Center(child: CircularProgressIndicator())
                : CareerPlanLoadError(
                    title: 'Rencana ini belum bisa dimuat',
                    message: _error!,
                    onRetry: () {
                      setState(() => _error = null);
                      _load();
                    })
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                children: [
                  ..._header(plan),
                  const SizedBox(height: 28),
                  ..._skills(road),
                  const SizedBox(height: 32),
                  ..._roadmap(road),
                ],
              ),
      ),
    );
  }

  List<Widget> _header(CareerPlan plan) => [
        Text(plan.title, style: _title.copyWith(fontSize: 22, height: 1.3)),
        const SizedBox(height: 4),
        Text(
            '${plan.level} ${plan.studyProgram} · Lulus ${plan.graduationYear}\n${plan.goalTerm.label}',
            style: _text),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _busy ? null : _openForm,
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Ubah Rencana'),
            style: _linkStyle,
          ),
        ),
      ];

  static final _linkStyle = TextButton.styleFrom(
    foregroundColor: AuthColors.blue,
    padding: EdgeInsets.zero,
    minimumSize: const Size(48, 48),
    textStyle: const TextStyle(
        fontFamily: 'Poppins', fontSize: 13.5, fontWeight: FontWeight.w600),
  );

  List<Widget> _skills(Roadmap road) {
    if (road.targets.isEmpty) return const [];
    final target = road.targets[_target];
    final known = target.skills.isNotEmpty;
    final shown = target.withStatus(SkillStatus.shown);
    final claimed = target.withStatus(SkillStatus.claimed);
    final missing = target.withStatus(SkillStatus.missing);
    final planned = road.plannedSkills;
    return [
      const Text('Skill untuk posisi ini', style: _title),
      if (road.targets.length > 1) ...[
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final (i, t) in road.targets.indexed)
            ChoiceChip(
              label: Text(t.position, overflow: TextOverflow.ellipsis),
              selected: i == _target,
              showCheckmark: false,
              onSelected: (_) => setState(() => _target = i),
              labelStyle: _text.copyWith(
                  fontWeight: FontWeight.w600,
                  color: i == _target ? Colors.white : AuthColors.ink),
              selectedColor: AuthColors.blue,
              backgroundColor: Colors.white,
              side: BorderSide(
                  color: i == _target ? AuthColors.blue : AuthColors.line),
            ),
        ]),
      ],
      const SizedBox(height: 8),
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
        if (missing.isNotEmpty) ...[
          _group('Belum ada', missing.length),
          for (final s in missing)
            _SkillRow(
              icon: Icons.radio_button_unchecked_rounded,
              color: AuthColors.hint,
              skill: s,
              note: switch (planned[s.name.toLowerCase()]) {
                final label? => 'Di roadmap: $label',
                _ => null,
              },
              action: TextButton(
                  onPressed: _busy ? null : () => _claim(s),
                  style: _linkStyle,
                  child: Text('Sudah bisa',
                      semanticsLabel: 'Tandai ${s.name} sudah bisa')),
            ),
        ],
        if (claimed.isNotEmpty) ...[
          _group('Kamu kuasai, belum ada buktinya', claimed.length),
          for (final s in claimed)
            _SkillRow(
                icon: Icons.check_circle_outline_rounded,
                color: AuthColors.blue,
                skill: s),
        ],
        if (shown.isNotEmpty) ...[
          _group('Terlihat di Portofolio', shown.length),
          for (final s in shown)
            _SkillRow(
                icon: Icons.check_circle_rounded,
                color: _shownColor,
                skill: s,
                note: s.evidence.isEmpty
                    ? 'Ditandai di ${s.activity}'
                    : '${s.activity}: "${s.evidence}"'),
        ],
      ],
    ];
  }

  Widget _group(String label, int count) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 2),
        child: Text('$label ($count)', style: _strong),
      );

  List<Widget> _roadmap(Roadmap road) {
    final unplanned = road.unplannedSkills;
    return [
      Text(
          switch (road.basis) {
            'semester' => 'Roadmap per semester',
            'kelas' => 'Roadmap per kelas',
            _ => 'Roadmap per setengah tahun',
          },
          style: _title),
      const SizedBox(height: 4),
      Text(
          road.total == 0
              ? 'Belum ada langkah. Mulai dari skill yang belum ada, atau tambah sendiri.'
              : '${road.done} dari ${road.total} langkah selesai${road.late > 0 ? ' · ${road.late} lewat target' : ''}',
          style: _text),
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
      if (unplanned > 0) ...[
        const SizedBox(height: 12),
        AuthPrimaryButton(
            label: 'Susun Langkah dari $unplanned Skill',
            loading: _busy,
            onPressed: _suggest),
      ],
      const SizedBox(height: 16),
      if (road.earlier.isNotEmpty)
        _PeriodCard(
            label: 'Sebelumnya',
            range: '',
            children: [for (final s in road.earlier) _step(s)]),
      for (final p in road.periods)
        _PeriodCard(label: p.label, range: p.range, children: [
          for (final s in p.steps) _step(s),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _busy
                  ? null
                  : () =>
                      _edit(PlanStep(title: '', targetMonth: p.end ?? p.start)),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text('Tambah langkah',
                  semanticsLabel: 'Tambah langkah ${p.label}'),
              style: _linkStyle,
            ),
          ),
        ]),
    ];
  }

  Widget _step(PlanStep s) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            key: Key('step-${s.id}'),
            value: s.done,
            onChanged: _busy ? null : (_) => _toggle(s),
            activeColor: AuthColors.blue,
            semanticLabel: s.title,
          ),
          Expanded(
            child: InkWell(
              onTap: _busy ? null : () => _edit(s),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.title,
                        style: s.done
                            ? _strong.copyWith(
                                fontWeight: FontWeight.w500,
                                color: AuthColors.body,
                                decoration: TextDecoration.lineThrough)
                            : _strong),
                    Text(
                        '${s.late ? 'Lewat target' : 'Target'} ${s.targetMonth.label}',
                        style: _text.copyWith(
                            color: s.late ? _lateColor : AuthColors.body)),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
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
                    style: _strong.copyWith(fontWeight: FontWeight.w500)),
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
      {required this.label, required this.range, required this.children});
  final String label;
  final String range;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AuthColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: _strong.copyWith(fontSize: 15)),
            if (range.isNotEmpty) Text(range, style: _text),
            ...children,
          ],
        ),
      );
}
