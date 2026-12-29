import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../../core/utils/web_link.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../portfolio/presentation/portfolio_widgets.dart';
import '../../rencana_karier/data/career_plan_repository.dart';
import '../data/profile_link_repository.dart';
import '../domain/link_platforms.dart';

/// CV menampilkan paling banyak sekian tautan, urut dari atas.
const cvLinkLimit = 4;
const _maxLinks = 10;

/// Tautan profesional di profil. Kolom yang disarankan mengikuti bidang di
/// Rencana Karier: GitHub untuk IT; Behance/Dribbble/Instagram untuk desain;
/// media sosial untuk sosial/people. LinkedIn dan Link Portofolio selalu ada.
class TautanPage extends ConsumerStatefulWidget {
  const TautanPage({super.key});

  @override
  ConsumerState<TautanPage> createState() => _TautanPageState();
}

class _TautanPageState extends ConsumerState<TautanPage> {
  final _formKey = GlobalKey<FormState>();
  final _controllers = <LinkPlatform, TextEditingController>{};
  List<LinkPlatform> _platforms = const [];
  Set<FieldGroup> _groups = const {};
  bool _noPlan = false;
  bool _loading = true;
  bool _saving = false;
  String? _loadError;
  final _serverErrors = <LinkPlatform, String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _controller(LinkPlatform p) =>
      _controllers.putIfAbsent(p, TextEditingController.new);

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final plansFuture = ref
          .read(careerPlanRepositoryProvider)
          .list()
          .then<List<CareerPlan>?>((v) => v)
          .catchError((_) => null);
      final saved = await ref.read(profileLinkRepositoryProvider).list();
      final plans = await plansFuture;
      _groups = fieldGroupsFor(
        [for (final p in plans ?? const <CareerPlan>[]) ...p.careerFields],
        [for (final p in plans ?? const <CareerPlan>[]) ...p.targetPositions],
      );
      _noPlan = plans != null && plans.isEmpty;
      final suggested = suggestedPlatforms(_groups);
      _platforms = [
        ...suggested,
        for (final l in saved)
          if (LinkPlatform.byId(l.platform) case final p?)
            if (!suggested.contains(p)) p,
      ];
      for (final l in saved) {
        final p = LinkPlatform.byId(l.platform);
        if (p != null) _controller(p).text = l.url;
      }
    } catch (e) {
      _loadError = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  int get _filled =>
      _platforms.where((p) => _controller(p).text.trim().isNotEmpty).length;

  Future<void> _addPlatform() async {
    final rest =
        LinkPlatform.values.where((p) => !_platforms.contains(p)).toList();
    final picked = await showModalBottomSheet<LinkPlatform>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('Pilih jenis tautan',
                  style: poppins.copyWith(
                      fontSize: 16, fontWeight: FontWeight.w600)),
            ),
            for (final p in rest)
              ListTile(
                minTileHeight: 48,
                title: Text(p.label, style: poppins.copyWith(fontSize: 14)),
                onTap: () => Navigator.pop(ctx, p),
              ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() => _platforms = [..._platforms, picked]);
    }
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(_serverErrors.clear);
    if (!_formKey.currentState!.validate()) return;
    final links = [
      for (final p in _platforms)
        if (_controller(p).text.trim().isNotEmpty)
          ProfileLink(p.id, _controller(p).text.trim()),
    ];
    if (links.length > _maxLinks) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Maksimal $_maxLinks tautan. Kosongkan salah satu.')));
      return;
    }
    setState(() => _saving = true);
    try {
      final saved = await ref.read(profileLinkRepositoryProvider).save(links);
      if (!mounted) return;
      for (final l in saved) {
        final p = LinkPlatform.byId(l.platform);
        if (p != null) _controller(p).text = l.url;
      }
      setState(() => _saving = false);
      showSavedToast(context, 'Tautan tersimpan');
    } on ProfileLinkException catch (e) {
      if (!mounted) return;
      final p = e.platform == null ? null : LinkPlatform.byId(e.platform!);
      setState(() {
        _saving = false;
        if (p != null) {
          _serverErrors[p] = 'Tautan ${p.label} belum valid. Periksa lagi.';
        }
      });
      if (p == null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      } else {
        _formKey.currentState!.validate();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal menyimpan tautan. Coba lagi.')));
    }
  }

  Widget _note(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: AuthColors.blue),
            const SizedBox(width: 6),
            Expanded(
              child: Text(text,
                  style: poppins.copyWith(
                      fontSize: 12, color: AuthColors.body, height: 1.4)),
            ),
          ],
        ),
      );

  Widget _linkField(LinkPlatform p) {
    final c = _controller(p);
    final value = c.text.trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AuthLabel(p.label),
          TextFormField(
            key: Key('link-${p.id}'),
            controller: c,
            enabled: !_saving,
            keyboardType: TextInputType.url,
            autocorrect: false,
            maxLength: 500,
            style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
            decoration: authInputDecoration(p.hint)
                .copyWith(counterText: '', hintMaxLines: 2),
            onChanged: (_) => setState(() => _serverErrors.remove(p)),
            validator: (v) => linkError(p, v ?? '') ?? _serverErrors[p],
          ),
          if (p.isSocial && value.isNotEmpty)
            _note(Icons.visibility_outlined,
                'Pastikan akun ini publik dan isinya pantas dilihat HRD. Rekruter bisa membukanya.'),
          if (p.domains.isEmpty && isSharedDocLink(value))
            _note(Icons.info_outline_rounded, sharedDocReminder),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AuthAppBar(
        title: 'Tautan Profesional',
        onBack: () => popOrGo(context, '/home?tab=profile'),
      ),
      body: SafeArea(
        top: false,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
                ? PortfolioLoadError(
                    title: 'Tautan belum bisa dimuat',
                    message: 'Periksa koneksimu lalu coba lagi.',
                    onRetry: _load,
                  )
                : Form(
                    key: _formKey,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                      children: [
                        Text(
                            'Tautan ini akan dipakai di CV Generator REXTRA (segera hadir). CV memuat '
                            'maksimal $cvLinkLimit tautan, diambil dari yang '
                            'paling atas. Kosongkan yang tidak dipakai.',
                            style: poppins.copyWith(
                                fontSize: 13,
                                color: AuthColors.body,
                                height: 1.45)),
                        const SizedBox(height: 16),
                        if (_groups.isNotEmpty)
                          _GroupBadge(
                              'Disarankan untuk bidang ${_groups.map((g) => g.label).join(' & ')}')
                        else if (_noPlan)
                          _PlanHint(
                              onOpen: () => context.push('/rencana-karier')),
                        const SizedBox(height: 16),
                        for (final p in _platforms) _linkField(p),
                        if (_filled > cvLinkLimit)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _note(Icons.info_outline_rounded,
                                '$_filled tautan terisi. CV menampilkan $cvLinkLimit yang paling atas.'),
                          ),
                        if (_platforms.length < LinkPlatform.values.length)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: PortfolioOutlineButton(
                              icon: Icons.add_rounded,
                              label: 'Tambah tautan lain',
                              onPressed: _saving ? null : _addPlatform,
                            ),
                          ),
                        const SizedBox(height: 24),
                        AuthPrimaryButton(
                            label: 'Simpan Tautan',
                            loading: _saving,
                            onPressed: _save),
                      ],
                    ),
                  ),
      ),
    );
  }
}

class _GroupBadge extends StatelessWidget {
  const _GroupBadge(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFFEAF1FF),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(text,
              style: poppins.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AuthColors.blue)),
        ),
      );
}

class _PlanHint extends StatelessWidget {
  const _PlanHint({required this.onOpen});
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
        decoration: BoxDecoration(
          color: const Color(0xFFF6F8FB),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE3E6EB)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
                'Isi Rencana Karier supaya REXTRA menyarankan tautan sesuai '
                'bidangmu, misalnya GitHub untuk IT atau Behance untuk desain.',
                style: poppins.copyWith(
                    fontSize: 13, color: AuthColors.body, height: 1.45)),
            TextButton(
              style: TextButton.styleFrom(
                  foregroundColor: AuthColors.blue,
                  minimumSize: const Size(48, 48),
                  padding: EdgeInsets.zero),
              onPressed: onOpen,
              child: const Text('Buka Rencana Karier'),
            ),
          ],
        ),
      );
}
