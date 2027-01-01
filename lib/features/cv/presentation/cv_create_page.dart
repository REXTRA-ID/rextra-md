import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../auth/presentation/widgets/form_scroll.dart';
import '../../club/data/checkout_repository.dart';
import '../../jejakstudi/domain/education_models.dart';
import '../../jejakstudi/presentation/providers/jejak_studi_provider.dart';
import '../../persona/presentation/providers/persona_provider.dart';
import '../../portfolio/data/portfolio_repository.dart';
import '../../portfolio/presentation/portfolio_widgets.dart';
import '../../rencana_karier/data/career_plan_repository.dart';
import '../data/cv_repository.dart';
import '../domain/cv_education.dart';
import '../domain/cv_models.dart';
import 'cv_ai_widgets.dart';
import 'cv_format.dart';
import '../../panduan/guide_content.dart';
import '../../panduan/guide_spotlight.dart';

const _languageLevels = ['Penutur asli', 'Mahir', 'Menengah', 'Dasar'];

/// Membuat draf CV ATS: posisi target, bahasa, kota, data yang dipakai,
/// skill yang benar-benar dikuasai, lalu bayar 5 token.
class CvCreatePage extends ConsumerStatefulWidget {
  const CvCreatePage({super.key});

  @override
  ConsumerState<CvCreatePage> createState() => _CvCreatePageState();
}

enum _Stage { loading, loadError, form, working, failed }

class _CvCreatePageState extends ConsumerState<CvCreatePage> {
  final _formKey = GlobalKey<FormState>();
  final _target = TextEditingController();
  final _city = TextEditingController();
  final _customSkill = TextEditingController();

  _Stage _stage = _Stage.loading;
  String _error = '';
  String _language = 'id';
  List<String> _targets = const [];
  List<String> _skillChoices = const [];
  final _skills = <String>{};
  final _languages = <CvSpokenLanguage>[
    const CvSpokenLanguage('Bahasa Indonesia', 'Penutur asli'),
  ];
  EducationData _education = const EducationData();
  int _activities = 0;
  int? _balance;
  CvException? _failure;

  /// Satu per draf yang dibuat; dipakai ulang saat mencoba lagi.
  String? _requestId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _target.dispose();
    _city.dispose();
    _customSkill.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _stage = _Stage.loading);
    try {
      final plans = ref
          .read(careerPlanRepositoryProvider)
          .list()
          .then<List<CareerPlan>>((v) => v)
          .catchError((_) => <CareerPlan>[]);
      final balance = ref
          .read(checkoutRepositoryProvider)
          .tokenBalance()
          .catchError((_) => null);
      final education = await ref.read(educationRepositoryProvider).load();
      final activities =
          await ref.read(portfolioRepositoryProvider).activityTotal();
      final planList = await plans;
      _targets = {
        for (final p in planList)
          ...p.targetPositions.where((t) => t.isNotEmpty)
      }.toList();
      _skillChoices = {for (final p in planList) ...p.skills}.toList();
      if (_target.text.isEmpty && _targets.isNotEmpty) {
        _target.text = _targets.first;
      }
      _education = education;
      _activities = activities;
      _balance = await balance;
      _stage = _Stage.form;
    } catch (e) {
      _error = '$e';
      _stage = _Stage.loadError;
    }
    if (mounted) setState(() {});
  }

  bool get _hasEducation =>
      _education.ongoing != null || _education.completed.isNotEmpty;

  bool get _ready => _hasEducation && _activities >= cvMinActivities;

  bool get _enoughTokens => _balance == null || _balance! >= cvDraftCost;

  Future<void> _submit() async {
    if (!validateAndReveal(_formKey)) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Gunakan 5 token?'),
        content: const Text(
            'Rextra AI akan menyusun draf CV dari datamu. Token hanya terpotong '
            'jika draf berhasil dibuat.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Gunakan 5 token')),
        ],
      ),
    );
    if (yes != true) return;
    _requestId ??= newRequestId();
    await _generate();
  }

  Future<void> _generate() async {
    setState(() {
      _stage = _Stage.working;
      _failure = null;
    });
    final input = CvCreateInput(
      requestId: _requestId!,
      language: _language,
      targetPosition: _target.text.trim(),
      city: _city.text.trim(),
      education: cvEducationFrom(_education, _language),
      skills: groupSkills(_skills),
      languages: _languages,
    );
    try {
      final doc = await ref.read(cvRepositoryProvider).create(input);
      ref.read(personaProvider.notifier).fetchExistingPersona().ignore();
      if (mounted) context.pushReplacement('/cv/${doc.id}');
    } on CvException catch (e) {
      if (!mounted) return;
      setState(() {
        _failure = e;
        _stage = _Stage.failed;
        if (e.insufficientTokens) _balance = e.balance;
        // A refusal is final for this attempt; a lost answer is retried
        // with the same id so it is charged once.
        if (!e.uncertain && e.status != 503) _requestId = null;
      });
    }
  }

  void _addSkill() {
    final v = _customSkill.text.trim();
    if (v.isEmpty || v.length > 60) return;
    setState(() {
      if (!_skillChoices.contains(v)) _skillChoices = [..._skillChoices, v];
      _skills.add(v);
      _customSkill.clear();
    });
  }

  Future<void> _addLanguage() async {
    final added = await showDialog<CvSpokenLanguage>(
      context: context,
      builder: (_) => const _LanguageDialog(),
    );
    if (!mounted || added == null || _languages.length >= 6) return;
    setState(() => _languages.add(added));
  }

  @override
  Widget build(BuildContext context) {
    final working = _stage == _Stage.working;
    return PopScope(
      canPop: !working,
      child: GuideHost(GuideId.cvBuat,
          ready: _stage == _Stage.form,
          child: Scaffold(
            appBar: AuthAppBar(
                title: 'Buat CV ATS',
                onBack: working ? null : () => popOrGo(context, '/cv')),
            body: switch (_stage) {
              _Stage.loading =>
                const Center(child: CircularProgressIndicator()),
              _Stage.loadError => PortfolioLoadError(
                  title: 'Data CV belum bisa dimuat',
                  message: _error,
                  onRetry: _load),
              _Stage.working => const CvWorking(title: 'Menyusun draf CV…'),
              _Stage.failed => CvFailed(
                  failure: _failure!,
                  title: 'Draf belum berhasil dibuat',
                  backLabel: 'Kembali ke form',
                  onRetry: _generate,
                  onTopUp: () => context.push('/token'),
                  onBack: () => setState(() => _stage = _Stage.form),
                ),
              _Stage.form => _form(),
            },
          )),
    );
  }

  Widget _form() {
    return Form(
      key: _formKey,
      child: FormScroll(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
        children: [
          if (!_ready) ...[
            GuideTarget('cvbuat.syarat',
                child: _Requirements(
                  hasEducation: _hasEducation,
                  activities: _activities,
                  onEducation: () async {
                    await context.push('/jejak-studi');
                    _load();
                  },
                  onPortfolio: () => context.go('/home?tab=portofolio'),
                )),
            const SizedBox(height: 20),
          ],
          GuideTarget('cvbuat.posisi',
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AuthLabel('Posisi yang dilamar'),
                    TextFormField(
                      key: const Key('cv-target'),
                      controller: _target,
                      maxLength: 150,
                      decoration: authInputDecoration('Contoh: Data Analyst'),
                      validator: (v) => (v ?? '').trim().isEmpty
                          ? 'Isi posisi yang kamu lamar'
                          : null,
                    ),
                    if (_targets.length > 1)
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final t in _targets)
                          ChoiceChip(
                            label: Text(t),
                            selected: _target.text == t,
                            onSelected: (_) => setState(() => _target.text = t),
                          ),
                      ]),
                  ])),
          const SizedBox(height: 16),
          GuideTarget('cvbuat.domisili',
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AuthLabel('Bahasa CV'),
                    Wrap(spacing: 8, children: [
                      for (final (code, label) in [
                        ('id', 'Indonesia'),
                        ('en', 'Inggris')
                      ])
                        ChoiceChip(
                          key: Key('cv-lang-$code'),
                          label: Text(label),
                          selected: _language == code,
                          onSelected: (_) => setState(() => _language = code),
                        ),
                    ]),
                    const SizedBox(height: 16),
                    const AuthLabel('Kota domisili'),
                    TextFormField(
                      key: const Key('cv-city'),
                      controller: _city,
                      maxLength: 100,
                      decoration: authInputDecoration('Contoh: Bandung'),
                      validator: (v) => (v ?? '').trim().isEmpty
                          ? 'HRD memeriksa kota domisili. Isi kotamu.'
                          : null,
                    ),
                  ])),
          const SizedBox(height: 12),
          GuideTarget('cvbuat.skill',
              child: _Section(
                title: 'Skill yang kamu kuasai',
                body: 'Centang hanya skill yang benar-benar kamu kuasai. '
                    'AI tidak menambahkan skill sendiri.',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_skillChoices.isNotEmpty)
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final s in _skillChoices)
                          FilterChip(
                            label: Text(s),
                            selected: _skills.contains(s),
                            onSelected: (on) => setState(
                                () => on ? _skills.add(s) : _skills.remove(s)),
                          ),
                      ]),
                    const SizedBox(height: 10),
                    TextField(
                      key: const Key('cv-skill'),
                      controller: _customSkill,
                      maxLength: 60,
                      decoration: authInputDecoration('Tambah skill lain'),
                      onSubmitted: (_) => _addSkill(),
                    ),
                    PortfolioOutlineButton(
                        icon: Icons.add_rounded,
                        label: 'Tambah skill',
                        onPressed: _addSkill),
                  ],
                ),
              )),
          const SizedBox(height: 12),
          GuideTarget('cvbuat.bahasa',
              child: _Section(
                title: 'Bahasa yang kamu kuasai',
                child: Column(children: [
                  for (final l in [..._languages])
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      minTileHeight: 48,
                      title: Text('${l.name} (${l.level})',
                          style: poppins.copyWith(fontSize: 14)),
                      trailing: IconButton(
                        tooltip: 'Hapus ${l.name}',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => setState(() => _languages.remove(l)),
                      ),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PortfolioOutlineButton(
                        icon: Icons.add_rounded,
                        label: 'Tambah bahasa',
                        onPressed: _languages.length < 6 ? _addLanguage : null),
                  ),
                ]),
              )),
          const SizedBox(height: 12),
          GuideTarget('cvbuat.data',
              child: _Section(
                title: 'Data yang dipakai',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Fact(
                        ok: _hasEducation,
                        text: _hasEducation
                            ? 'Pendidikan dari Jejak Studi'
                            : 'Pendidikan belum diisi di Jejak Studi'),
                    _Fact(
                        ok: _activities >= cvMinActivities,
                        text: '$_activities kegiatan dari Portofolio'),
                    const _Fact(
                        ok: true,
                        text:
                            'Nama, email, dan nomor HP dari profil; tautan dari '
                            'Tautan Profesional'),
                    const SizedBox(height: 4),
                    Text(
                      'Ke Rextra AI hanya dikirim posisi, program studi, dan teks '
                      'kegiatan. Nama, kontak, dan tautan tidak dikirim.',
                      style: poppins.copyWith(
                          fontSize: 12.5, height: 1.5, color: AuthColors.body),
                    ),
                  ],
                ),
              )),
          const SizedBox(height: 20),
          GuideTarget('cvbuat.biaya',
              child: Text(
                _balance == null
                    ? 'Biaya: $cvDraftCost token'
                    : 'Biaya: $cvDraftCost token · Saldo kamu: $_balance token',
                key: const Key('cv-cost'),
                style: poppins.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AuthColors.ink),
              )),
          const SizedBox(height: 10),
          if (_enoughTokens)
            AuthPrimaryButton(
                label: 'Buat Draf CV', onPressed: _ready ? _submit : null)
          else ...[
            Text('Token belum cukup untuk membuat draf.',
                style: poppins.copyWith(fontSize: 13, color: AuthColors.body)),
            const SizedBox(height: 8),
            AuthPrimaryButton(
                label: 'Top Up Token',
                onPressed: () async {
                  await context.push('/token');
                  _load();
                }),
          ],
        ],
      ),
    );
  }
}

/// Isian bahasa dan tingkatnya. Controller-nya milik dialog ini, karena
/// dialog masih digambar selama animasi tutupnya.
class _LanguageDialog extends StatefulWidget {
  const _LanguageDialog();

  @override
  State<_LanguageDialog> createState() => _LanguageDialogState();
}

class _LanguageDialogState extends State<_LanguageDialog> {
  final _name = TextEditingController();
  String _level = _languageLevels[2];

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _add() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    Navigator.pop(context, CvSpokenLanguage(name, _level));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Tambah bahasa'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            maxLength: 40,
            decoration: authInputDecoration('Contoh: Bahasa Inggris'),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _level,
            isExpanded: true,
            decoration: authInputDecoration('Tingkat'),
            items: [
              for (final l in _languageLevels)
                DropdownMenuItem(value: l, child: Text(l))
            ],
            onChanged: (v) => setState(() => _level = v ?? _level),
          ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal')),
        FilledButton(onPressed: _add, child: const Text('Tambah')),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, this.body, required this.child});
  final String title;
  final String? body;
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFFE3E6EB)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: poppins.copyWith(
                      fontSize: 15, fontWeight: FontWeight.w600)),
              if (body != null) ...[
                const SizedBox(height: 4),
                Text(body!,
                    style: poppins.copyWith(
                        fontSize: 12.5, height: 1.5, color: AuthColors.body)),
              ],
              const SizedBox(height: 10),
              child,
            ],
          ),
        ),
      );
}

class _Fact extends StatelessWidget {
  const _Fact({required this.ok, required this.text});
  final bool ok;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(ok ? Icons.check_circle_rounded : Icons.error_outline_rounded,
              size: 18, color: ok ? const Color(0xFF17803D) : AuthColors.error),
          const SizedBox(width: 8),
          Expanded(
              child: Text(text,
                  style: poppins.copyWith(fontSize: 13, height: 1.4))),
        ]),
      );
}

class _Requirements extends StatelessWidget {
  const _Requirements({
    required this.hasEducation,
    required this.activities,
    required this.onEducation,
    required this.onPortfolio,
  });
  final bool hasEducation;
  final int activities;
  final VoidCallback onEducation;
  final VoidCallback onPortfolio;

  @override
  Widget build(BuildContext context) => Container(
        key: const Key('cv-requirements'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF4E5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFF5C77E)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Lengkapi dulu sebelum membuat draf',
                style: poppins.copyWith(
                    fontSize: 14, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            if (!hasEducation) ...[
              Text('Simpan data pendidikanmu di Jejak Studi.',
                  style: poppins.copyWith(fontSize: 13, height: 1.4)),
              TextButton(
                  onPressed: onEducation,
                  child: const Text('Buka Jejak Studi')),
            ],
            if (activities < cvMinActivities) ...[
              Text(
                  'Butuh minimal $cvMinActivities kegiatan di Portofolio. '
                  'Saat ini ada $activities.',
                  style: poppins.copyWith(fontSize: 13, height: 1.4)),
              TextButton(
                  onPressed: onPortfolio,
                  child: const Text('Kembali ke Portofolio')),
            ],
          ],
        ),
      );
}
