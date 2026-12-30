import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/select_fields.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../data/portfolio_repository.dart';
import 'portfolio_widgets.dart';

const _neededColor = Color(0xFF0B7A4B);

/// Tag skill satu kegiatan. Skill yang disebut di tulisan pengguna
/// ditawarkan sebagai saran; hanya yang dipilih yang tersimpan.
class ActivitySkillField extends StatefulWidget {
  const ActivitySkillField(
      {super.key,
      required this.options,
      required this.initialValue,
      required this.enabled,
      required this.sources,
      required this.detect,
      required this.onChanged});

  final List<String> options;
  final List<String> initialValue;
  final bool enabled;

  /// Isian yang dibaca untuk mencari saran.
  final List<TextEditingController> sources;
  final Future<List<String>> Function(String text) detect;
  final ValueChanged<List<String>> onChanged;

  @override
  State<ActivitySkillField> createState() => _ActivitySkillFieldState();
}

class _ActivitySkillFieldState extends State<ActivitySkillField> {
  static const _max = 10;

  late List<String> _value = widget.initialValue;
  List<String> _found = const [];
  Timer? _timer;
  String _checked = '';

  /// Naik saat saran ditambahkan, supaya kolom pilihan memuat nilai baru.
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    for (final c in widget.sources) {
      c.addListener(_schedule);
    }
    _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in widget.sources) {
      c.removeListener(_schedule);
    }
    super.dispose();
  }

  String get _text =>
      widget.sources.map((c) => c.text.trim()).join('\n').trim();

  void _schedule() {
    if (_text == _checked) return;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 800), _detect);
  }

  Future<void> _detect() async {
    final text = _checked = _text;
    if (text.isEmpty) return setState(() => _found = const []);
    try {
      final found = await widget.detect(text);
      if (mounted && text == _checked) setState(() => _found = found);
    } catch (_) {
      // Hanya saran; pengguna tetap bisa memilih sendiri.
    }
  }

  void _set(List<String> v) {
    setState(() => _value = v);
    widget.onChanged(v);
  }

  @override
  Widget build(BuildContext context) {
    final has = _value.map((v) => v.toLowerCase()).toSet();
    final suggestions = _value.length >= _max
        ? const <String>[]
        : _found.where((f) => !has.contains(f.toLowerCase())).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AuthLabel('Skill yang Diasah (opsional)'),
        ChipMultiSelectField(
          key: ValueKey('skills-$_revision'),
          fieldKey: const Key('activity-skills'),
          options: widget.options,
          hint: 'Pilih skill dari kegiatan ini',
          initialValue: _value,
          enabled: widget.enabled,
          maxItems: _max,
          onChanged: _set,
        ),
        if (suggestions.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('Disebut di tulisanmu, ketuk untuk menambahkan:',
              style: poppins.copyWith(fontSize: 13, color: AuthColors.body)),
          Wrap(spacing: 8, children: [
            for (final s in suggestions)
              ActionChip(
                avatar: const Icon(Icons.add_rounded,
                    size: 18, color: AuthColors.blue),
                label: Text(s, overflow: TextOverflow.ellipsis),
                labelStyle: poppins.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AuthColors.blue),
                backgroundColor: Colors.white,
                side: const BorderSide(color: AuthColors.blue),
                onPressed: widget.enabled
                    ? () {
                        _revision++;
                        _set([..._value, s]);
                      }
                    : null,
              ),
          ]),
        ],
      ],
    );
  }
}

/// Skill satu kegiatan di halaman detailnya, beserta target karier yang
/// membutuhkannya.
class ActivitySkillSummary extends ConsumerWidget {
  const ActivitySkillSummary(
      {super.key, required this.activity, required this.labelStyle});
  final PortfolioActivity activity;
  final TextStyle labelStyle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(portfolioSkillsProvider).valueOrNull;
    // Sebelum server menjawab, tag yang tersimpan sudah bisa ditampilkan.
    final skills = all == null
        ? [
            for (final s in activity.skills)
              PortfolioSkill(s, const [], const [])
          ]
        : all
            .where((s) => s.activities.any((a) => a.id == activity.id))
            .toList();
    if (skills.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Skill', style: labelStyle),
          for (final s in skills)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: _SkillText(skill: s),
            ),
        ],
      ),
    );
  }
}

class _SkillText extends StatelessWidget {
  const _SkillText({required this.skill, this.detail});
  final PortfolioSkill skill;
  final String? detail;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(skill.name,
              style: poppins.copyWith(
                  fontSize: 14.5, height: 1.45, fontWeight: FontWeight.w500)),
          if (detail != null)
            Text(detail!,
                style: poppins.copyWith(
                    fontSize: 13, height: 1.45, color: AuthColors.body)),
          if (skill.neededFor.isNotEmpty)
            Text('Dibutuhkan untuk ${skill.neededFor.join(', ')}',
                style: poppins.copyWith(
                    fontSize: 13, height: 1.45, color: _neededColor)),
        ],
      );
}

/// Skill dari seluruh kegiatan, di tab Portofolio.
class PortfolioSkillSection extends ConsumerStatefulWidget {
  const PortfolioSkillSection({super.key});

  @override
  ConsumerState<PortfolioSkillSection> createState() =>
      _PortfolioSkillSectionState();
}

class _PortfolioSkillSectionState extends ConsumerState<PortfolioSkillSection> {
  static const _short = 5;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final skills = ref.watch(portfolioSkillsProvider).valueOrNull;
    if (skills == null) return const SizedBox.shrink();
    final shown = _all ? skills : skills.take(_short).toList();
    return Padding(
      padding: const EdgeInsets.only(top: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Skill di Portofoliomu',
              style:
                  poppins.copyWith(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
              skills.isEmpty
                  ? 'Belum ada skill yang terbaca. Tandai skill saat mengedit kegiatan.'
                  : 'Dari tag dan tulisan di kegiatanmu.',
              style: poppins.copyWith(
                  fontSize: 13, height: 1.5, color: AuthColors.body)),
          for (final s in shown)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: _SkillText(
                  skill: s,
                  detail: s.activities.length == 1
                      ? s.activities.first.name
                      : '${s.activities.length} kegiatan'),
            ),
          if (skills.length > _short)
            TextButton(
              onPressed: () => setState(() => _all = !_all),
              style: TextButton.styleFrom(
                  foregroundColor: AuthColors.blue,
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(48, 48),
                  textStyle: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600)),
              child: Text(_all
                  ? 'Tampilkan lebih sedikit'
                  : 'Lihat ${skills.length} skill'),
            ),
        ],
      ),
    );
  }
}
