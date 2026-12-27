import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';

const _art = 'assets/images/design2025';
const _poppins = TextStyle(fontFamily: 'Poppins', color: AuthColors.ink);

/// Tombol utama yang menempel di bawah layar.
class _BottomAction extends StatelessWidget {
  const _BottomAction({required this.label, required this.onPressed});
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE6E8EC))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: AuthPrimaryButton(label: label, onPressed: onPressed),
        ),
      ),
    );
  }
}

/// Hadiah Saya. Penukaran hadiah belum ada di backend, jadi halaman ini
/// hanya memberi tahu bahwa fiturnya segera hadir.
class RewardsPage extends StatelessWidget {
  const RewardsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AuthAppBar(onBack: () => popOrGo(context, '/home')),
      bottomNavigationBar: _BottomAction(
        label: 'Lihat Papan Peringkat',
        onPressed: () => context.push('/hadiah/peringkat'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        children: [
          Text('Hadiah Saya',
              style:
                  _poppins.copyWith(fontSize: 26, fontWeight: FontWeight.w700)),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE3E6EB)),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x0F102A5C),
                    blurRadius: 16,
                    offset: Offset(0, 6)),
              ],
            ),
            child: Column(
              children: [
                Image.asset('$_art/menu_hadiah.png',
                    height: 96, excludeFromSemantics: true),
                const SizedBox(height: 16),
                Text('Belum ada hadiah',
                    textAlign: TextAlign.center,
                    style: _poppins.copyWith(
                        fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text(
                  'Hadiah yang kamu dapatkan akan tersimpan di sini dan bisa '
                  'ditukar. Fitur hadiah segera hadir.',
                  textAlign: TextAlign.center,
                  style: _poppins.copyWith(
                      fontSize: 14, height: 1.55, color: AuthColors.body),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Papan Peringkat. Belum ada data peringkat, jadi podium tampil kosong
/// tanpa nama atau poin.
class LeaderboardPage extends StatefulWidget {
  const LeaderboardPage({super.key});

  @override
  State<LeaderboardPage> createState() => _LeaderboardPageState();
}

class _LeaderboardPageState extends State<LeaderboardPage> {
  bool weekly = true;

  @override
  Widget build(BuildContext context) {
    final period = weekly ? 'mingguan' : 'bulanan';
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AuthAppBar(onBack: () => popOrGo(context, '/hadiah')),
      bottomNavigationBar: _BottomAction(
        label: 'Cek Misi Harian',
        onPressed: () => ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(
              content: Text('Misi harian segera hadir. Nantikan, ya!'))),
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF015DFC), Color(0xFF2A8BFF)],
              ),
            ),
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
            child: Column(
              children: [
                _PeriodToggle(
                    weekly: weekly,
                    onChanged: (v) => setState(() => weekly = v)),
                const SizedBox(height: 28),
                const _EmptyPodium(),
              ],
            ),
          ),
          Transform.translate(
            offset: const Offset(0, -22),
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: Column(
                children: [
                  Transform.translate(
                    offset: const Offset(0, -20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 22, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: const [
                          BoxShadow(
                              color: Color(0x1F0A2A6B),
                              blurRadius: 14,
                              offset: Offset(0, 4)),
                        ],
                      ),
                      child: Text('Papan Peringkat',
                          style: _poppins.copyWith(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AuthColors.blue)),
                    ),
                  ),
                  const Icon(Icons.emoji_events_outlined,
                      size: 44, color: Color(0xFFB5C6E8)),
                  const SizedBox(height: 12),
                  Text('Papan peringkat segera hadir',
                      textAlign: TextAlign.center,
                      style: _poppins.copyWith(
                          fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Text(
                    'Peringkat $period akan tampil di sini setelah fitur misi '
                    'dibuka.',
                    textAlign: TextAlign.center,
                    style: _poppins.copyWith(
                        fontSize: 14, height: 1.55, color: AuthColors.body),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PeriodToggle extends StatelessWidget {
  const _PeriodToggle({required this.weekly, required this.onChanged});
  final bool weekly;
  final ValueChanged<bool> onChanged;

  Widget _tab(String label, bool selected, VoidCallback onTap) => Expanded(
        child: Semantics(
          selected: selected,
          button: true,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(8),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? AuthColors.blue : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(label,
                  style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : AuthColors.blue)),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFDCE8FF),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(children: [
        _tab('Mingguan', weekly, () => onChanged(true)),
        _tab('Bulanan', !weekly, () => onChanged(false)),
      ]),
    );
  }
}

/// Podium juara 1–3 tanpa peserta.
class _EmptyPodium extends StatelessWidget {
  const _EmptyPodium();

  @override
  Widget build(BuildContext context) {
    return const ExcludeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: _Step(rank: 2, height: 78, medal: Color(0xFFC9D2DE))),
          SizedBox(width: 6),
          Expanded(
              child: _Step(rank: 1, height: 104, medal: Color(0xFFF5B82E))),
          SizedBox(width: 6),
          Expanded(child: _Step(rank: 3, height: 62, medal: Color(0xFFD08A5B))),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.rank, required this.height, required this.medal});
  final int rank;
  final double height;
  final Color medal;

  @override
  Widget build(BuildContext context) {
    final size = rank == 1 ? 72.0 : 60.0;
    return Column(
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.55)),
          ),
          child: Icon(Icons.person_outline_rounded,
              size: size * 0.5, color: Colors.white.withValues(alpha: 0.85)),
        ),
        const SizedBox(height: 10),
        Container(
          height: height,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: rank == 1 ? 0.28 : 0.2),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
          ),
          alignment: const Alignment(0, -0.5),
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: medal,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
            alignment: Alignment.center,
            child: Text('$rank',
                style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Colors.white)),
          ),
        ),
      ],
    );
  }
}
