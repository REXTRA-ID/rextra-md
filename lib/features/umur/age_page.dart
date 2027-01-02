import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/brand/brand.dart';
import '../../core/brand/brand_widgets.dart';
import '../../core/utils/indo_date.dart';
import '../auth/after_login.dart';
import '../auth/data/auth_service.dart';
import '../auth/presentation/widgets/auth_kit.dart';
import '../auth/presentation/widgets/form_scroll.dart';
import '../kenalidiri/kenalidiri_controller.dart' show forgetAccount;
import '../persona/presentation/providers/persona_provider.dart';
import 'age_info.dart';
import 'age_support.dart';
import 'birth_date_field.dart';

/// Pintu umur setelah masuk. Akun Google dan akun lama belum punya tanggal
/// lahir, jadi ditanyakan di sini; di bawah [minAge] tahun akunnya terkunci.
class AgePage extends ConsumerStatefulWidget {
  const AgePage({super.key, this.auth});

  /// Untuk tes; tanpa ini memakai [AuthService] biasa.
  final AuthService? auth;

  @override
  ConsumerState<AgePage> createState() => _AgePageState();
}

class _AgePageState extends ConsumerState<AgePage> {
  late final AuthService _auth = widget.auth ?? AuthService();
  final _form = GlobalKey<FormState>();

  /// Null selama memuat.
  AgeInfo? _info;
  DateTime? _born;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _info = null);
    final info = await ref.read(ageRepositoryProvider).load();
    if (mounted) await _show(info);
  }

  /// Menampilkan keadaan [info], atau melanjutkan kalau umurnya sudah beres.
  Future<void> _show(AgeInfo info) async {
    if (info.access.blocked || info.access == AiAccess.unknown) {
      setState(() => _info = info);
      return;
    }
    final path =
        await afterLoginPath(_auth, ref.read(personaProvider.notifier));
    if (mounted) context.go(path);
  }

  Future<void> _save() async {
    if (!validateAndReveal(_form)) return;
    final born = _born!;
    // Salah pilih tahun bisa mengunci akun orang dewasa, jadi ditanya ulang.
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text('Lahir ${indoDate(born)}?'),
        content: Text('Umurmu ${ageOn(born, DateTime.now())} tahun. Tanggal '
            'ini tidak bisa kamu ganti sendiri setelah disimpan.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Ubah')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Ya, simpan')),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final repo = ref.read(ageRepositoryProvider);
    try {
      AgeInfo info;
      try {
        info = await repo.save(born);
      } on BirthDateException catch (e) {
        // Bisa jadi sudah tersimpan: jawabannya hilang, atau dari HP lain.
        info = await repo.load();
        if (info.birthDate == null) {
          if (mounted) setState(() => _error = e.message);
          return;
        }
      }
      if (mounted) await _show(info);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _logout() async {
    setState(() => _busy = true);
    await _auth.logout();
    if (!mounted) return;
    forgetAccount(ref);
    context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    if (info == null) {
      return const Scaffold(
          appBar: AuthAppBar(),
          body: Center(
              child: CircularProgressIndicator(semanticsLabel: 'Memuat')));
    }
    return switch (info.access) {
      AiAccess.ageRestricted => _locked(info),
      AiAccess.birthDateRequired => _ask(),
      _ => _failed(),
    };
  }

  Widget _link(String label, VoidCallback onPressed) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: TextButton(
            style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                foregroundColor: AuthColors.blue,
                textStyle: Brand.text(14, weight: FontWeight.w600)),
            onPressed: _busy ? null : onPressed,
            child: Text(label, textAlign: TextAlign.center)),
      );

  Widget _failed() => Scaffold(
        appBar: const AuthAppBar(),
        body: SafeArea(
          top: false,
          child: AuthStatusView(
            art: const Rexi(RexiPose.galat, height: 150),
            title: 'Akunmu belum bisa dimuat',
            body: const Text('Periksa koneksi internetmu, lalu coba lagi.'),
            actions: [
              AuthPrimaryButton(
                  label: 'Coba lagi', onPressed: _busy ? null : _load),
              _link('Keluar', _logout),
            ],
          ),
        ),
      );

  Widget _ask() => BrandHeroPage(
        heading: 'Kapan tanggal lahirmu?',
        message: 'Cukup diisi sekali, sebelum mulai memakai REXTRA.',
        pose: RexiPose.sapa,
        child: Form(
          key: _form,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            BirthDateField(
                value: _born,
                enabled: !_busy,
                onChanged: (v) => setState(() => _born = v)),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Semantics(
                  liveRegion: true,
                  child: Text(_error!,
                      style: Brand.text(14, color: AuthColors.error))),
            ],
            const SizedBox(height: 24),
            AuthPrimaryButton(
                label: 'Lanjut', loading: _busy, onPressed: _save),
            _link('Keluar', _logout),
          ]),
        ),
      );

  Widget _locked(AgeInfo info) {
    final from = info.allowedFrom;
    return BrandHeroPage(
      heading: 'REXTRA untuk usia $minAge tahun ke atas',
      message:
          from == null ? null : 'Akunmu bisa dipakai mulai ${indoDate(from)}.',
      pose: RexiPose.aman,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
            'Sampai saat itu akunmu terkunci. Kamu tidak perlu mendaftar lagi: '
            'masuk saja dengan akun yang sama nanti.',
            style: Brand.text(15)),
        const SizedBox(height: 12),
        Text(
            'Kalau tidak ingin datamu disimpan, kamu bisa menghapus akun '
            'sekarang.',
            style: Brand.text(15)),
        const SizedBox(height: 24),
        AuthPrimaryButton(label: 'Keluar', loading: _busy, onPressed: _logout),
        const SizedBox(height: 12),
        AuthSecondaryButton(
            label: 'Hapus Akun',
            onPressed: _busy ? null : () => context.push('/profil/hapus-akun')),
        _link('Tanggal lahir salah? Hubungi Bantuan',
            () => askBirthDateSupport(context, ref)),
      ]),
    );
  }
}
