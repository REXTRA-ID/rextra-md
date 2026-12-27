import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../domain/persona_models.dart';
import 'providers/persona_provider.dart';

/// Kuesioner persona (desain REXTRA NEW 2025): empat soal yang selalu
/// ditanyakan. Tipe persona ditentukan dari tiga jawaban Ya/Tidak dengan
/// aturan backend (lihat [personaFor]).
class PersonaQuestionnairePage extends ConsumerStatefulWidget {
  const PersonaQuestionnairePage({super.key});

  @override
  ConsumerState<PersonaQuestionnairePage> createState() =>
      _PersonaQuestionnairePageState();
}

const _blue = Color(0xFF0057FF);
const _ink = Color(0xFF1B1B1F);
const _selectedFill = Color(0xFFA5E9FE);
const _progressFill = Color(0xFF0076C0);
const _progressTrack = Color(0xFFBBDAEE);
const _stepCount = 4;

class _PersonaQuestionnairePageState
    extends ConsumerState<PersonaQuestionnairePage> {
  int _step = 0;
  bool? _hasCareerGoal;
  bool? _buildingPortfolio;
  bool? _inRecruitment;
  final _aspirations = List.generate(3, (_) => TextEditingController());
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    for (final c in _aspirations) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in _aspirations) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _canContinue => switch (_step) {
        0 => _hasCareerGoal != null,
        1 => true, // "maksimal 3": boleh dikosongkan
        2 => _buildingPortfolio != null,
        _ => _inRecruitment != null,
      };

  Future<void> _next() async {
    if (!_canContinue || _submitting) return;
    FocusScope.of(context).unfocus();
    if (_step < _stepCount - 1) {
      setState(() => _step++);
      return;
    }
    setState(() => _submitting = true);
    await ref.read(personaProvider.notifier).submitAnswers(PersonaAnswers(
          hasCareerGoal: _hasCareerGoal!,
          aspirations: [
            for (final c in _aspirations)
              if (c.text.trim().isNotEmpty) c.text.trim(),
          ],
          buildingPortfolio: _buildingPortfolio!,
          inRecruitmentProcess: _inRecruitment!,
        ));
    if (!mounted) return;
    setState(() => _submitting = false);
    // go, bukan push: hasil menggantikan kuesioner supaya jawaban tidak
    // dikirim ulang (backend hanya menyimpan persona sekali).
    context.go('/persona/reveal');
  }

  void _back() {
    if (_step > 0) {
      setState(() => _step--);
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go('/persona/info');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Tombol kembali membawa ke soal sebelumnya, bukan keluar kuesioner.
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step > 0) setState(() => _step--);
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 30),
            child: Column(
              children: [
                const SizedBox(height: 8),
                Row(
                  children: [
                    // Tambahan di luar desain: tanpa ini jawaban yang salah
                    // tidak bisa diperbaiki di iOS.
                    IconButton(
                      tooltip: 'Kembali',
                      onPressed: _back,
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.arrow_back_ios_new,
                          size: 18, color: _ink),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                        child: _ProgressBar(value: (_step + 1) / _stepCount)),
                  ],
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(top: 40, bottom: 24),
                    child: _question(),
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton(
                    onPressed: _canContinue && !_submitting ? _next : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _blue,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: const Color(0xFFB9C8E8),
                      disabledForegroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6)),
                      textStyle: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 14,
                          fontWeight: FontWeight.w500),
                    ),
                    child: _submitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('Selanjutnya'),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _question() {
    switch (_step) {
      case 0:
        return _YesNoQuestion(
          title: 'Bagaimana Rencana Karirmu?',
          question: 'Apakah kamu sudah memiliki rencana karir yang jelas?',
          value: _hasCareerGoal,
          onChanged: (v) => setState(() => _hasCareerGoal = v),
        );
      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Heading(
              title: 'Apa Impian Karir Digitalmu?',
              question:
                  'Sebutkan maksimal 3 profesi digital yang menjadi target karirmu',
            ),
            const SizedBox(height: 28),
            for (var i = 0; i < 3; i++) ...[
              Text('Pilihan ${i + 1}',
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w500, color: _ink)),
              const SizedBox(height: 8),
              TextField(
                controller: _aspirations[i],
                maxLength: 100,
                textInputAction:
                    i < 2 ? TextInputAction.next : TextInputAction.done,
                style: const TextStyle(fontSize: 14, color: _ink),
                decoration: InputDecoration(
                  hintText: 'Masukkan pilihan ${i + 1}',
                  hintStyle:
                      const TextStyle(fontSize: 14, color: Color(0xFF6B6B73)),
                  counterText: '',
                  isDense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide: const BorderSide(color: Color(0xFFDADADA)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide: const BorderSide(color: _blue, width: 1.4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
            ],
          ],
        );
      case 2:
        return _YesNoQuestion(
          question:
              'Apakah kamu sedang membangun portofolio untuk mendukung karir digitalmu?',
          value: _buildingPortfolio,
          onChanged: (v) => setState(() => _buildingPortfolio = v),
        );
      default:
        return _YesNoQuestion(
          question:
              'Apakah kamu sedang mempersiapkan aplikasi untuk magang/kerja profesional?',
          value: _inRecruitment,
          onChanged: (v) => setState(() => _inRecruitment = v),
        );
    }
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.value});
  final double value;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Langkah ${(value * _stepCount).round()} dari $_stepCount',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: value),
          duration: const Duration(milliseconds: 250),
          builder: (_, v, __) => LinearProgressIndicator(
            value: v,
            minHeight: 5,
            color: _progressFill,
            backgroundColor: _progressTrack,
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({this.title, required this.question});
  final String? title;
  final String question;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Column(
        children: [
          if (title != null) ...[
            Text(title!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700, color: _ink)),
            const SizedBox(height: 40),
          ],
          Text(question,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 1.6,
                  color: _ink)),
        ],
      ),
    );
  }
}

class _YesNoQuestion extends StatelessWidget {
  const _YesNoQuestion({
    this.title,
    required this.question,
    required this.value,
    required this.onChanged,
  });

  final String? title;
  final String question;
  final bool? value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _Heading(title: title, question: question),
        const SizedBox(height: 44),
        _Option(
            label: 'Ya', selected: value == true, onTap: () => onChanged(true)),
        const SizedBox(height: 16),
        _Option(
            label: 'Tidak',
            selected: value == false,
            onTap: () => onChanged(false)),
      ],
    );
  }
}

class _Option extends StatelessWidget {
  const _Option(
      {required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected ? _selectedFill : Colors.white,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: Text(label,
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: _ink)),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? _blue : const Color(0xFF8E8E93),
                      width: selected ? 3 : 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
