import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../../core/utils/nav_utils.dart';
import '../../laporan_ai/ai_report.dart';
import '../data/career_profile_api.dart';
import '../kenalidiri_controller.dart';
import 'access_code_sheet.dart';
import 'kenali_widgets.dart';
import '../../umur/ai_gate.dart';

/// Tokens Ikigai costs to unlock (decided by the product owner).
const ikigaiCost = 3;

const _roles = ['Sifat dominan', 'Sifat pendamping', 'Sifat pelengkap'];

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
    final d = _data;
    final code = d == null
        ? ''
        : d.personality.code.isNotEmpty
            ? d.personality.code
            : d.riasec.code;
    return Stack(
      children: [
        BrandHeroPage(
          title: 'Tes Profil Karier',
          heading: d == null || _error != null
              ? 'Hasil Tes Profil Karier'
              : 'Ternyata, Kamu itu Tipe…',
          // Medali tipe dominan jadi Rexi halaman ini.
          pose: (code.isEmpty ? null : RexiPose.riasec(code[0])) ??
              RexiPose.potensi,
          onBack: () => popOrGo(context, '/kenali'),
          child: _error != null
              ? KdErrorView(message: _error!, onRetry: _load)
              : d == null
                  ? const KdLoading()
                  : _content(d, code),
        ),
        if (_unlocking)
          // Tombol kembali tetap terlihat.
          Positioned.fill(
            top: MediaQuery.paddingOf(context).top + kToolbarHeight,
            child: const Material(
              color: Color(0xF2F2F7FF),
              child:
                  KdLoading(message: 'Menyiapkan pertanyaan Ikigai untukmu…'),
            ),
          ),
      ],
    );
  }

  Widget _content(_Data d, String code) {
    final p = d.personality;
    final r = d.riasec;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BrandCard(
          padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
          child: Column(
            children: [
              KdPill('Kode RIASEC $code'),
              const SizedBox(height: 12),
              Text(p.about.isNotEmpty ? p.about : r.description,
                  textAlign: TextAlign.center, style: Brand.text(14)),
              // Server tidak memberi tahu apakah teks ini ditulis AI.
              AiReportButton(
                  feature: AiFeature.riasec,
                  reference: widget.token,
                  content: p.about),
            ],
          ),
        ),
        if (r.validityWarning != null) ...[
          const SizedBox(height: 14),
          _Note(text: r.validityWarning!),
        ],
        const SizedBox(height: 14),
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
        if (_details) ..._detailSection(p, r, code),
        if (!d.session.isFitCheck) ...[
          const SizedBox(height: 22),
          _ikigaiCard(d),
        ],
      ],
    );
  }

  List<Widget> _detailSection(
          PersonalityResult p, RiasecSubmitResult r, String code) =>
      [
        const SizedBox(height: 16),
        KdCard(children: [
          const KdSectionTitle('Skor RIASEC'),
          const SizedBox(height: 14),
          KdRiasecBars(r.scores, code: code),
          Text(
            '${r.totalCandidates} profesi relevan dengan kode ${r.code}.',
            style: Brand.text(13.5),
          ),
        ]),
        for (final (title, items) in [
          ('Kekuatan', p.strengths),
          ('Tantangan', p.challenges),
          ('Strategi Pengembangan', p.strategies),
        ])
          if (items.isNotEmpty) ...[
            const SizedBox(height: 14),
            KdCard(children: [
              KdSectionTitle(title),
              const SizedBox(height: 10),
              KdBullets(items),
            ]),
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
          Text('Ikigai sudah terbuka. Lanjutkan pertanyaannya.',
              style: Brand.text(14)),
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
      child = Text(
        'Belum ada profesi yang cocok dengan hasil RIASEC-mu, jadi Ikigai belum bisa dibuka.',
        style: Brand.text(14),
      );
    } else {
      child = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Ikigai menyaring profesi dari hasil RIASEC-mu jadi 2 rekomendasi teratas.',
            style: Brand.text(14),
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
            style: Brand.text(13),
          ),
        ],
      );
    }
    return BrandCard(
      padding: const EdgeInsets.all(18),
      gradient: const LinearGradient(colors: [Brand.tint, Brand.ice]),
      flat: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KdSectionTitle(s.status == 'completed'
              ? 'Hasil Ikigai sudah siap'
              : 'Lanjutkan ke Ikigai'),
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
    return BrandCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          RiasecTile(type.letter, size: 48),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(role, style: Brand.text(12)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(type.name, style: Brand.title(18, color: color)),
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
        borderRadius: BorderRadius.circular(Brand.fieldRadius),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: Color(0xFF92400E), size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                style: Brand.text(13, color: const Color(0xFF78350F))),
          ),
        ],
      ),
    );
  }
}
