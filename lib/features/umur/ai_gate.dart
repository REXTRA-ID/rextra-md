import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/brand/brand.dart';
import '../../core/utils/external_link.dart';
import '../../core/utils/nav_utils.dart';
import '../auth/presentation/widgets/auth_kit.dart';
import '../auth/presentation/widgets/form_scroll.dart';
import '../club/data/transaction_models.dart';
import '../cv/presentation/cv_format.dart';
import 'age_info.dart';
import 'ai_consent_text.dart';
import 'birth_date_field.dart';

/// Membungkus halaman yang seluruh isinya memakai AI: umur dan persetujuan
/// dicek sebelum pengguna mengisi apa pun atau membayar.
class AiGate extends ConsumerStatefulWidget {
  const AiGate({super.key, required this.child, required this.fallback});
  final Widget child;

  /// Tujuan tombol kembali bila tidak ada halaman sebelumnya.
  final String fallback;

  @override
  ConsumerState<AiGate> createState() => _AiGateState();
}

class _AiGateState extends ConsumerState<AiGate> {
  AgeInfo? _info;

  @override
  void initState() {
    super.initState();
    ref.read(ageRepositoryProvider).load().then((v) {
      if (mounted) setState(() => _info = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    void back() => popOrGo(context, widget.fallback);
    if (info == null) {
      return Scaffold(
        appBar: AuthAppBar(onBack: back),
        body: const Center(
            child: CircularProgressIndicator(semanticsLabel: 'Memuat')),
      );
    }
    if (_passes(info, AgeCopy.ai)) return widget.child;
    return AiAccessPage(
        info: info,
        onBack: back,
        onAllowed: () =>
            setState(() => _info = const AgeInfo(access: AiAccess.allowed)));
  }
}

bool _passes(AgeInfo info, AgeCopy copy) => switch (info.access) {
      AiAccess.allowed || AiAccess.unknown => true,
      AiAccess.consentRequired => !copy.needsConsent,
      AiAccess.birthDateRequired || AiAccess.ageRestricted => false,
    };

/// Alasan umur ditanyakan, untuk isi [AiAccessPage].
class AgeCopy {
  const AgeCopy(
      {required this.appBar,
      required this.ask,
      required this.restrictedTitle,
      required this.restrictedBody,
      this.needsConsent = true});
  final String appBar;
  final String ask;
  final String restrictedTitle;
  final String restrictedBody;

  /// Halaman ini memakai AI, bukan hanya batas umurnya.
  final bool needsConsent;

  static const ai = AgeCopy(
    appBar: 'Fitur AI',
    ask: 'Cukup diisi sekali, sebelum memakai fitur AI.',
    restrictedTitle: 'Fitur AI untuk usia $aiMinAge tahun ke atas',
    restrictedBody:
        'Batas ini mengikuti ketentuan penyedia AI yang dipakai REXTRA. '
        'Token kamu tidak terpotong, dan fitur lain tetap bisa dipakai.',
  );
  static const publicProfile = AgeCopy(
    appBar: 'Profil Publik',
    needsConsent: false,
    ask: 'Cukup diisi sekali. Tanggal lahir tidak tampil di profil publikmu.',
    restrictedTitle: 'Profil publik untuk usia $aiMinAge tahun ke atas',
    restrictedBody:
        'Batas ini menjaga data pribadi pengguna yang belum dewasa. '
        'Portofoliomu tetap tersimpan dan tetap bisa kamu pakai.',
  );
}

/// Untuk tombol AI di halaman yang isinya juga berguna tanpa AI. True bila
/// permintaan boleh dikirim.
Future<bool> ensureAiAccess(BuildContext context, WidgetRef ref,
    {AgeCopy copy = AgeCopy.ai}) async {
  final info = await ref.read(ageRepositoryProvider).load();
  if (_passes(info, copy)) return true;
  if (!context.mounted) return false;
  final navigator = Navigator.of(context);
  final ok = await navigator.push<bool>(MaterialPageRoute(
      builder: (_) => AiAccessPage(
          info: info,
          copy: copy,
          onBack: () => navigator.pop(false),
          onAllowed: () => navigator.pop(true))));
  return ok ?? false;
}

/// Menanyakan tanggal lahir lalu persetujuan, atau menjelaskan bahwa fitur AI
/// belum terbuka.
class AiAccessPage extends ConsumerStatefulWidget {
  const AiAccessPage(
      {super.key,
      required this.info,
      required this.onBack,
      required this.onAllowed,
      this.copy = AgeCopy.ai});
  final AgeCopy copy;
  final AgeInfo info;
  final VoidCallback onBack;
  final VoidCallback onAllowed;

  @override
  ConsumerState<AiAccessPage> createState() => _AiAccessPageState();
}

class _AiAccessPageState extends ConsumerState<AiAccessPage> {
  final _form = GlobalKey<FormState>();
  late AgeInfo _info = widget.info;
  DateTime? _born;
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    if (!validateAndReveal(_form)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final info = await ref.read(ageRepositoryProvider).save(_born!);
      if (!mounted) return;
      if (_passes(info, widget.copy)) return widget.onAllowed();
      setState(() => _info = info);
    } on BirthDateException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _agree() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final info = await ref.read(ageRepositoryProvider).setConsent(true);
      if (!mounted) return;
      if (_passes(info, widget.copy)) return widget.onAllowed();
      setState(() => _info = info);
    } on AiConsentException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _support() async {
    final messenger = ScaffoldMessenger.of(context);
    final opened = await ref.read(openExternalProvider)(supportWhatsApp(
        message: 'Halo REXTRA, tanggal lahir di akun saya salah.'));
    if (!opened) {
      messenger.showSnackBar(const SnackBar(
          content: Text(
              'WhatsApp tidak bisa dibuka. Hubungi REXTRA di $supportPhone.')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AuthAppBar(
            title: widget.copy.appBar, onBack: _saving ? null : widget.onBack),
        body: SafeArea(
            top: false,
            child: switch (_info.access) {
              AiAccess.ageRestricted => _restricted(),
              AiAccess.consentRequired => _consent(),
              _ => _ask(),
            }),
      );

  Widget _link(String label, VoidCallback? onPressed) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: TextButton(
            style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                foregroundColor: AuthColors.blue,
                textStyle: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.w600)),
            onPressed: onPressed,
            child: Text(label, textAlign: TextAlign.center)),
      );

  Widget _restricted() {
    final from = _info.allowedFrom;
    return AuthStatusView(
      art: const ExcludeSemantics(
          child: Icon(Icons.event_outlined, size: 72, color: AuthColors.hint)),
      title: widget.copy.restrictedTitle,
      body: Text('${from == null ? '' : 'Kamu bisa memakainya mulai '
              '${cvDate(from)}. '}'
          '${widget.copy.restrictedBody}'),
      actions: [
        AuthPrimaryButton(label: 'Kembali', onPressed: widget.onBack),
        _link('Tanggal lahir salah? Hubungi Bantuan', _support),
      ],
    );
  }

  Widget _consent() => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(
              header: true,
              child: Text('Sebelum memakai fitur AI', style: Brand.title(22))),
          const SizedBox(height: 8),
          Text(aiConsentIntro, style: Brand.text(15)),
          const SizedBox(height: 20),
          const AiConsentText(),
          const SizedBox(height: 20),
          Text(
              'Hasil AI bisa salah, jadi periksa sebelum memakainya. '
              'Persetujuan ini bisa ditarik kapan saja di Profil, bagian '
              'Fitur AI dan datamu.',
              style: Brand.text(14)),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Semantics(
                liveRegion: true,
                child: Text(_error!,
                    style: Brand.text(14, color: AuthColors.error))),
          ],
          const SizedBox(height: 24),
          AuthPrimaryButton(
              label: 'Setuju dan lanjut', loading: _saving, onPressed: _agree),
          _link('Nanti saja', _saving ? null : widget.onBack),
        ]),
      );

  Widget _ask() => Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Semantics(
              header: true,
              child: const Text('Kapan tanggal lahirmu?',
                  style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AuthColors.ink)),
            ),
            const SizedBox(height: 6),
            Text(widget.copy.ask,
                style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    height: 1.5,
                    color: AuthColors.body)),
            const SizedBox(height: 22),
            BirthDateField(
                value: _born,
                enabled: !_saving,
                onChanged: (v) => setState(() => _born = v)),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Semantics(
                liveRegion: true,
                child: Text(_error!,
                    style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13,
                        height: 1.5,
                        color: AuthColors.error)),
              ),
            ],
            const SizedBox(height: 24),
            AuthPrimaryButton(
                label: 'Simpan', loading: _saving, onPressed: _save),
          ]),
        ),
      );
}
