import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_ribbon.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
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
        appBar: BrandAppBar(title: 'Tes Persona', onBack: _back),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
            child: Column(children: [
              RibbonProgress(step: _step + 1, total: _stepCount),
              const SizedBox(height: 4),
              ExcludeSemantics(
                child: Text('Langkah ${_step + 1} dari $_stepCount',
                    style: Brand.text(12, weight: FontWeight.w500)),
              ),
            ]),
          ),
          Expanded(
            child: SingleChildScrollView(
              key: ValueKey(_step),
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
              child: Reveal(child: _question()),
            ),
          ),
          // Di dalam body, supaya ikut naik di atas keyboard.
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 16),
              child: AuthPrimaryButton(
                label: 'Selanjutnya',
                loading: _submitting,
                onPressed: _canContinue ? _next : null,
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _question() {
    switch (_step) {
      case 0:
        return _YesNoQuestion(
          title: 'Bagaimana Rencana Kariermu?',
          pose: RexiPose.peta,
          question: 'Apakah kamu sudah memiliki rencana karier yang jelas?',
          value: _hasCareerGoal,
          onChanged: (v) => setState(() => _hasCareerGoal = v),
        );
      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Heading(
              title: 'Apa Impian Karier Digitalmu?',
              pose: RexiPose.ide,
              question:
                  'Sebutkan maksimal 3 profesi digital yang menjadi target kariermu',
            ),
            const SizedBox(height: 28),
            for (var i = 0; i < 3; i++) ...[
              AuthLabel('Pilihan ${i + 1}'),
              TextField(
                controller: _aspirations[i],
                maxLength: 100,
                textInputAction:
                    i < 2 ? TextInputAction.next : TextInputAction.done,
                style: const TextStyle(
                    fontFamily: 'Poppins', fontSize: 14, color: AuthColors.ink),
                decoration: authInputDecoration('Masukkan pilihan ${i + 1}')
                    .copyWith(counterText: ''),
              ),
              const SizedBox(height: 18),
            ],
          ],
        );
      case 2:
        return _YesNoQuestion(
          question:
              'Apakah kamu sedang membangun portofolio untuk mendukung karier digitalmu?',
          pose: RexiPose.tangga,
          value: _buildingPortfolio,
          onChanged: (v) => setState(() => _buildingPortfolio = v),
        );
      default:
        return _YesNoQuestion(
          question:
              'Apakah kamu sedang mempersiapkan aplikasi untuk magang/kerja profesional?',
          pose: RexiPose.laptop,
          value: _inRecruitment,
          onChanged: (v) => setState(() => _inRecruitment = v),
        );
    }
  }
}

/// Rexi yang bertanya, dengan pertanyaannya di balon ucapan.
class _Heading extends StatelessWidget {
  const _Heading({this.title, required this.question, required this.pose});
  final String? title;
  final String question;
  final RexiPose pose;

  @override
  Widget build(BuildContext context) {
    final roomy = brandRoomy(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) ...[
          Semantics(
            header: true,
            child: Text(title!, style: Brand.title(22)),
          ),
          const SizedBox(height: 18),
        ],
        Row(children: [
          if (roomy) ...[
            Rexi(pose, height: 96 / pose.ratio),
            const SizedBox(width: 6),
            CustomPaint(painter: _TailPainter(), size: const Size(10, 18)),
          ],
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: Brand.ice, borderRadius: BorderRadius.circular(20)),
              child: Text(question,
                  style: Brand.text(15,
                      color: Brand.ink, weight: FontWeight.w600)),
            ),
          ),
        ]),
      ],
    );
  }
}

class _TailPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
      Path()
        ..moveTo(0, size.height / 2)
        ..lineTo(size.width + 1, 0)
        ..lineTo(size.width + 1, size.height)
        ..close(),
      Paint()..color = Brand.ice);

  @override
  bool shouldRepaint(_TailPainter old) => false;
}

class _YesNoQuestion extends StatelessWidget {
  const _YesNoQuestion({
    this.title,
    required this.question,
    required this.pose,
    required this.value,
    required this.onChanged,
  });

  final String? title;
  final String question;
  final RexiPose pose;
  final bool? value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _Heading(title: title, question: question, pose: pose),
        const SizedBox(height: 28),
        _Option(
            label: 'Ya', selected: value == true, onTap: () => onChanged(true)),
        const SizedBox(height: 12),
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
    final quick = Duration(
        milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 160);
    final radius = BorderRadius.circular(Brand.buttonRadius);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        child: AnimatedContainer(
          duration: quick,
          decoration: BoxDecoration(
            color: selected ? Brand.tint : Colors.white,
            borderRadius: radius,
            border: Border.all(
                color: selected ? Brand.blue : AuthColors.line, width: 1.5),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              borderRadius: radius,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 60),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(label,
                            style: Brand.text(15,
                                color: Brand.ink, weight: FontWeight.w600)),
                      ),
                      AnimatedContainer(
                        duration: quick,
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: selected ? Brand.blue : Colors.white,
                          border: Border.all(
                              color: selected ? Brand.blue : AuthColors.hint,
                              width: 1.5),
                        ),
                        child: selected
                            ? const Icon(Icons.check_rounded,
                                size: 16, color: Colors.white)
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
