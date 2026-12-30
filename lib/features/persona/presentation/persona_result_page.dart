import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_ribbon.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../domain/persona_models.dart';
import 'providers/persona_provider.dart';

class PersonaResultPage extends ConsumerStatefulWidget {
  const PersonaResultPage({super.key});

  @override
  ConsumerState<PersonaResultPage> createState() => _PersonaResultPageState();
}

class _PersonaResultPageState extends ConsumerState<PersonaResultPage> {
  @override
  void initState() {
    super.initState();
    // Refresh progres misi dari backend tiap kali halaman ini dibuka,
    // supaya statusnya selalu sesuai data yang benar-benar tersimpan.
    Future.microtask(
        () => ref.read(personaProvider.notifier).fetchExistingPersona());
  }

  void _openMission(MissionSpec m) {
    final route = m.route;
    if (route != null) {
      context.go(route);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Fitur ini segera hadir.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final personaState = ref.watch(personaProvider);
    final type = personaState.finalPersona ?? PersonaType.pathfinder;
    final (name, pose) = switch (type) {
      PersonaType.pathfinder => ('Pathfinder', RexiPose.peta),
      PersonaType.builder => ('Builder', RexiPose.tangga),
      PersonaType.achiever => ('Achiever', RexiPose.laptop),
    };
    final nextPersona = switch (type) {
      PersonaType.pathfinder => 'The Builder',
      PersonaType.builder => 'The Achiever',
      PersonaType.achiever => 'The Achiever',
    };

    final missions = missionsFor(type);
    final status = personaState.missionStatus;
    final total = missions.length;
    final doneCount = completedMissionCount(type, status);
    final progress = total == 0 ? 0.0 : doneCount / total;

    // Sengaja tanpa tombol profil: user baru harus lewat perkenalan misi
    // dulu, tidak bisa kabur ke profil.
    return BrandHeroPage(
      heading: name,
      message: 'Selamat 🎉 Ini persona kamu.',
      pose: pose,
      bottom: AuthPrimaryButton(
          label: 'Kenali Diri', onPressed: () => context.go('/kenali')),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ProgressCard(
            doneCount: doneCount,
            total: total,
            progress: progress,
            nextPersona: nextPersona,
          ),
          const SizedBox(height: 14),
          _AboutPersonaCard(type: type),
          const SizedBox(height: 28),
          Semantics(
              header: true,
              child: Text('Misi Wajib Persona', style: Brand.title(18))),
          const SizedBox(height: 4),
          Text(
              'Mulai persiapan karier impian kamu dengan menyelesaikan misi '
              'wajib berikut',
              style: Brand.text(13)),
          const SizedBox(height: 14),
          for (final (i, m) in missions.indexed)
            RibbonStop(
              number: i + 1,
              done: status[m.key] == true,
              previousDone: i > 0 && status[missions[i - 1].key] == true,
              first: i == 0,
              last: i == missions.length - 1,
              child: _MissionTile(
                mission: m,
                done: status[m.key] == true,
                onStart: () => _openMission(m),
              ),
            ),
          Center(
            child: TextButton(
              onPressed: () => context.go('/home'),
              style: TextButton.styleFrom(
                  foregroundColor: Brand.body,
                  minimumSize: const Size(48, 48),
                  textStyle: Brand.text(14, weight: FontWeight.w600)),
              child: const Text('Lewati Misi'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu "x dari n misi wajib Terselesaikan" (Figma node 8497:92045).
class _ProgressCard extends StatelessWidget {
  final int doneCount;
  final int total;
  final double progress;
  final String nextPersona;

  const _ProgressCard({
    required this.doneCount,
    required this.total,
    required this.progress,
    required this.nextPersona,
  });

  @override
  Widget build(BuildContext context) {
    return BrandCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              style: Brand.text(14, color: Brand.ink),
              children: [
                TextSpan(text: '$doneCount ', style: Brand.title(22)),
                TextSpan(text: 'dari $total misi wajib terselesaikan'),
              ],
            ),
          ),
          const SizedBox(height: 10),
          ExcludeSemantics(
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: progress),
              duration: Duration(
                  milliseconds:
                      MediaQuery.disableAnimationsOf(context) ? 0 : 420),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  height: 12,
                  color: Brand.ribbonBase,
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: v.clamp(0.0, 1.0),
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                          gradient: LinearGradient(
                              colors: [Brand.turquoise, Brand.blue]),
                          borderRadius: BorderRadius.all(Radius.circular(8))),
                      child: SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              style: Brand.text(13),
              children: [
                const TextSpan(text: 'Persona berikutnya '),
                TextSpan(
                    text: nextPersona,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, color: Brand.ink)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu "Tentang Persona" (Figma node 8497:92060).
///
/// Figma belum punya isi versi lengkap, jadi "Lihat Selengkapnya" sementara
/// menampilkan copy yang sudah ada di app (definisi dari halaman info
/// persona + deskripsi dari kartu reveal). Ganti kalau desainer kasih copy.
class _AboutPersonaCard extends StatefulWidget {
  final PersonaType type;
  const _AboutPersonaCard({required this.type});

  @override
  State<_AboutPersonaCard> createState() => _AboutPersonaCardState();
}

class _AboutPersonaCardState extends State<_AboutPersonaCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final type = widget.type;
    final more = switch (type) {
      PersonaType.pathfinder =>
        'Pathfinder adalah mahasiswa yang saat ini sedang merencanakan langkah '
            'awal karier impian setelah lulus. Kamu sedang dalam proses mencari '
            'dan merencanakan karier digital impian.',
      PersonaType.builder =>
        'Builder adalah mahasiswa yang sudah memiliki rencana karier dan sedang '
            'berproses membangun portofolio. Kamu akan mulai membangun fondasi '
            'karier dengan membuat portofolio profesional.',
      PersonaType.achiever =>
        'Achiever adalah mahasiswa yang siap mengikuti seleksi rekrutmen kerja '
            'dan memulai perjalanan karier pertama. Kamu semakin dekat dengan '
            'karier impian! Di tahap ini, kamu sudah siap menghadapi proses '
            'seleksi kerja atau magang.',
    };
    final (name, middle, focus) = switch (type) {
      PersonaType.pathfinder => (
          'Pathfinder',
          ', kamu sedang dalam ',
          'proses mencari dan merencanakan karier'
        ),
      PersonaType.builder => (
          'Builder',
          ', kamu mulai membangun ',
          'fondasi karier dengan membuat portofolio'
        ),
      PersonaType.achiever => (
          'Achiever',
          ', kamu fokus mempersiapkan ',
          'diri untuk proses seleksi kerja'
        ),
    };
    const bold = TextStyle(fontWeight: FontWeight.w600, color: Brand.ink);

    return BrandCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tentang Persona', style: Brand.title(16)),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(
              style: Brand.text(14).copyWith(height: 1.6),
              children: [
                const TextSpan(text: 'Sebagai '),
                TextSpan(text: name, style: bold),
                TextSpan(text: middle),
                TextSpan(text: focus, style: bold),
              ],
            ),
          ),
          if (_expanded) ...[
            const SizedBox(height: 6),
            Text(more, style: Brand.text(14).copyWith(height: 1.6)),
          ],
          TextButton(
            onPressed: () => setState(() => _expanded = !_expanded),
            style: TextButton.styleFrom(
                foregroundColor: Brand.blue,
                padding: EdgeInsets.zero,
                minimumSize: const Size(48, 48),
                textStyle: Brand.text(14, weight: FontWeight.w600)),
            child: Text(_expanded ? 'Sembunyikan' : 'Lihat Selengkapnya'),
          ),
        ],
      ),
    );
  }
}

/// Kartu misi yang bisa dibuka untuk melihat alasan dan tombolnya.
class _MissionTile extends StatefulWidget {
  final MissionSpec mission;
  final bool done;
  final VoidCallback onStart;

  const _MissionTile({
    required this.mission,
    required this.done,
    required this.onStart,
  });

  @override
  State<_MissionTile> createState() => _MissionTileState();
}

class _MissionTileState extends State<_MissionTile> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    final m = widget.mission;
    return BrandCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: _isExpanded,
            child: InkWell(
              borderRadius: BorderRadius.circular(Brand.cardRadius),
              onTap: () => setState(() => _isExpanded = !_isExpanded),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (brandRoomy(context)) ...[
                          ExcludeSemantics(
                            child: Image.asset(m.imageAsset,
                                width: 52, height: 52, fit: BoxFit.contain),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: Text(m.title,
                              style: Brand.text(13,
                                  color: Brand.ink, weight: FontWeight.w600)),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          _isExpanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          size: 22,
                          color: Brand.blue,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (m.isMandatory)
                          const _Chip('Wajib', Brand.blue, Colors.white)
                        else
                          const _Chip('Dianjurkan', _gold, _goldInk),
                        if (widget.done)
                          const _Chip(
                              'Selesai', Color(0xFFDDF5E6), Color(0xFF14693A))
                        else ...[
                          const _Chip('Belum Selesai', Brand.tint, Brand.body),
                          if (m.access == MissionAccess.token)
                            const _Chip('Akses Token', Brand.tint, Brand.blue),
                          if (m.access == MissionAccess.limited)
                            const _Chip('Akses Terbatas', Color(0xFFFDEBEC),
                                AuthColors.error),
                        ],
                        _CoinChip(point: m.point),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: Duration(
                milliseconds:
                    MediaQuery.disableAnimationsOf(context) ? 0 : 240),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !_isExpanded
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Divider(height: 1, color: Brand.line),
                        const SizedBox(height: 12),
                        Text(m.description, style: Brand.text(13)),
                        const SizedBox(height: 14),
                        AuthSecondaryButton(
                            label: 'Kerjakan Misi', onPressed: widget.onStart),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

const _gold = Color(0xFFFFF3CC);
const _goldInk = Color(0xFF7A5200);

class _Chip extends StatelessWidget {
  const _Chip(this.label, this.bg, this.fg);
  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
        child: Text(label,
            style: Brand.text(11, color: fg, weight: FontWeight.w600)
                .copyWith(height: 1.3)),
      );
}

class _CoinChip extends StatelessWidget {
  final int point;
  const _CoinChip({required this.point});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(6, 4, 9, 4),
        decoration: BoxDecoration(
            color: _gold, borderRadius: BorderRadius.circular(12)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/images/rextra_koin.png',
                width: 14, height: 14, excludeFromSemantics: true),
            const SizedBox(width: 5),
            Text('+$point',
                style: Brand.text(11, color: _goldInk, weight: FontWeight.w600)
                    .copyWith(height: 1.3)),
          ],
        ),
      );
}
