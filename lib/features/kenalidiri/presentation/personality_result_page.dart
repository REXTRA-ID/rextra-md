import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/career_profile_api.dart';
import '../kenalidiri_controller.dart';
import 'access_code_sheet.dart';
import 'kenali_widgets.dart';
import '../../umur/ai_gate.dart';

/// Tokens Ikigai costs to unlock (decided by the product owner).
const ikigaiCost = 3;

const _roles = ['SIFAT DOMINAN', 'SIFAT PENDAMPING', 'SIFAT PELENGKAP'];

class PersonalityResultPage extends ConsumerStatefulWidget {
  final String token;
  const PersonalityResultPage({super.key, required this.token});

  @override
  ConsumerState<PersonalityResultPage> createState() =>
      _PersonalityResultPageState();
}

class _Data {
  final SessionState session;
  final RiasecSubmitResult riasec;
  final PersonalityResult personality;
  const _Data(this.session, this.riasec, this.personality);
}

class _PersonalityResultPageState extends ConsumerState<PersonalityResultPage> {
  _Data? _data;
  String? _error;
  bool _details = false;
  bool _unlocking = false;

  @override
  void initState() {
    super.initState();
    _load();
    if (ref.read(kenaliDiriProvider).balance == null) {
      Future.microtask(() => ref.read(kenaliDiriProvider.notifier).load());
    }
  }

  CareerProfileApi get _api => ref.read(careerProfileApiProvider);

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final session = await _api.getSession(widget.token);
      if (session.isFitCheck || session.status == 'riasec_ongoing') {
        final route =
            routeForSession(session.status, session.testGoal, session.token);
        if (mounted) context.go(route ?? '/kenali');
        return;
      }
      final riasec = await _api.getRiasecResult(widget.token);
      final personality = await _api.getPersonality(widget.token);
      if (mounted) setState(() => _data = _Data(session, riasec, personality));
    } on KenaliError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _unlock() async {
    if (_unlocking) return;
    // No client-side balance check: the shown balance may be stale (tokens
    // added elsewhere). The server decides; a 402 opens the sheet below.
    _unlocking = true; // set before any await: a second tap is a no-op
    setState(() {});
    if (!await ensureAiAccess(context, ref)) {
      _unlocking = false;
      if (mounted) setState(() {});
      return;
    }
    try {
      await _api.startIkigai(widget.token);
      ref.read(kenaliDiriProvider.notifier).load();
      if (mounted) context.go('/kenali/ikigai/${widget.token}');
    } on InsufficientTokenException catch (e) {
      _unlocking = false;
      if (!mounted) return;
      setState(() {});
      await showAccessCodeSheet(context, required: e.required);
    } on KenaliError catch (e) {
      _unlocking = false;
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final body = _error != null
        ? KdErrorView(message: _error!, onRetry: _load)
        : _data == null
            ? const KdLoading()
            : _content(_data!);
    return Scaffold(
      backgroundColor: const Color(0xFFEFF6FF),
      appBar: kdAppBar(context, 'TES PROFIL KARIER'),
      body: Stack(
        children: [
          Positioned.fill(child: body),
          if (_unlocking)
            const Positioned.fill(
              child: ColoredBox(
                color: Color(0xE6FFFFFF),
                child:
                    KdLoading(message: 'Menyiapkan pertanyaan Ikigai untukmu…'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _content(_Data d) {
    final p = d.personality;
    final r = d.riasec;
    final code = p.code.isNotEmpty ? p.code : r.code;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
            decoration: BoxDecoration(
              color: kdBlue,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'Hasil Tes Profil Karier',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w900),
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Ternyata, Kamu itu Tipe…',
          textAlign: TextAlign.center,
          style: TextStyle(
              fontSize: 15, fontWeight: FontWeight.w700, color: kdInk),
        ),
        const SizedBox(height: 10),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: const LinearGradient(
                  colors: [Color(0xFF1E63F6), Color(0xFF38BDF8)]),
            ),
            child: Semantics(
              label: 'Kode RIASEC $code',
              excludeSemantics: true,
              child: Text(
                code.split('').join(' '),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 4,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          p.about.isNotEmpty ? p.about : r.description,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, height: 1.5, color: kdBody),
        ),
        if (r.validityWarning != null) ...[
          const SizedBox(height: 12),
          _Note(text: r.validityWarning!),
        ],
        const SizedBox(height: 16),
        for (var i = 0; i < p.topTypes.length && i < _roles.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _TypeRow(role: _roles[i], type: p.topTypes[i]),
          ),
        const SizedBox(height: 6),
        KdButton(
          label: _details ? 'Sembunyikan Detail' : 'Lihat Detail',
          outline: true,
          onPressed: () => setState(() => _details = !_details),
        ),
        if (_details) ..._detailSection(p, r),
        if (!d.session.isFitCheck) ...[
          const SizedBox(height: 20),
          _ikigaiCard(d),
        ],
      ],
    );
  }

  List<Widget> _detailSection(PersonalityResult p, RiasecSubmitResult r) => [
        const SizedBox(height: 20),
        const KdSectionTitle('Skor RIASEC'),
        const SizedBox(height: 10),
        KdRiasecBars(r.scores),
        Text(
          '${r.totalCandidates} profesi relevan dengan kode ${r.code}.',
          style: const TextStyle(fontSize: 14, color: kdBody),
        ),
        if (p.strengths.isNotEmpty) ...[
          const SizedBox(height: 18),
          const KdSectionTitle('Kekuatan'),
          const SizedBox(height: 8),
          KdBullets(p.strengths),
        ],
        if (p.challenges.isNotEmpty) ...[
          const SizedBox(height: 10),
          const KdSectionTitle('Tantangan'),
          const SizedBox(height: 8),
          KdBullets(p.challenges),
        ],
        if (p.strategies.isNotEmpty) ...[
          const SizedBox(height: 10),
          const KdSectionTitle('Strategi Pengembangan'),
          const SizedBox(height: 8),
          KdBullets(p.strategies),
        ],
      ];

  Widget _ikigaiCard(_Data d) {
    final s = d.session;
    final balance = ref.watch(kenaliDiriProvider).balance;
    Widget child;
    if (s.status == 'ikigai_ongoing') {
      child = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Ikigai sudah terbuka. Lanjutkan pertanyaannya.',
              style: TextStyle(fontSize: 14, height: 1.5, color: kdBody)),
          const SizedBox(height: 12),
          KdButton(
            label: 'Lanjutkan Ikigai',
            onPressed: () => context.go('/kenali/ikigai/${s.token}'),
          ),
        ],
      );
    } else if (s.status == 'completed') {
      child = KdButton(
        label: 'Lihat Rekomendasi Profesi',
        onPressed: () => context.go('/kenali/result/recommendation/${s.token}'),
      );
    } else if (d.riasec.totalCandidates == 0) {
      child = const Text(
        'Belum ada profesi yang cocok dengan hasil RIASEC-mu, jadi Ikigai belum bisa dibuka.',
        style: TextStyle(fontSize: 14, height: 1.5, color: kdBody),
      );
    } else {
      child = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Ikigai menyaring profesi dari hasil RIASEC-mu jadi 2 rekomendasi teratas.',
            style: TextStyle(fontSize: 14, height: 1.5, color: kdBody),
          ),
          const SizedBox(height: 12),
          KdButton(
            label: 'Buka Ikigai · $ikigaiCost token',
            onPressed: _unlock,
          ),
          const SizedBox(height: 8),
          Text(
            balance == null
                ? 'Saldo tokenmu: memuat…'
                : 'Saldo tokenmu: $balance',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: kdMuted),
          ),
        ],
      );
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kdBlue, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const KdSectionTitle('Lanjutkan ke Ikigai'),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _TypeRow extends StatelessWidget {
  final String role;
  final RiasecType type;
  const _TypeRow({required this.role, required this.type});

  @override
  Widget build(BuildContext context) {
    final color = riasecColors[type.letter] ?? kdBlue;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              type.letter,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  role,
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w800, color: kdBlue),
                ),
                const SizedBox(height: 2),
                Text(
                  type.name,
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w900, color: color),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  final String text;
  const _Note({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF59E0B)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: Color(0xFF92400E), size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                style: const TextStyle(
                    fontSize: 13, height: 1.5, color: Color(0xFF78350F))),
          ),
        ],
      ),
    );
  }
}
