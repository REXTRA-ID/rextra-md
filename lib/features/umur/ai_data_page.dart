import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/brand/brand.dart';
import '../../core/brand/brand_widgets.dart';
import '../../core/utils/nav_utils.dart';
import '../auth/presentation/widgets/auth_kit.dart';
import '../kenalidiri/presentation/kenali_widgets.dart';
import 'age_info.dart';
import 'ai_consent_text.dart';
import 'ai_gate.dart';

/// Profil > Fitur AI dan datamu: melihat, memberi, dan menarik persetujuan.
class AiDataPage extends ConsumerStatefulWidget {
  const AiDataPage({super.key});

  @override
  ConsumerState<AiDataPage> createState() => _AiDataPageState();
}

class _AiDataPageState extends ConsumerState<AiDataPage> {
  AgeInfo? _info;
  bool _saving = false;
  bool _confirm = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _info = null);
    final info = await ref.read(ageRepositoryProvider).load();
    if (mounted) setState(() => _info = info);
  }

  Future<void> _set(bool agree) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final info = await ref.read(ageRepositoryProvider).setConsent(agree);
      if (mounted) setState(() => _info = info);
    } on AiConsentException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
          _confirm = false;
        });
      }
    }
  }

  Future<void> _askBirthDate() async {
    await ensureAiAccess(context, ref);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: BrandAppBar(
            title: 'Fitur AI dan datamu',
            onBack: _saving ? null : () => popOrGo(context, '/home')),
        body: SafeArea(
          top: false,
          child: switch (_info?.access) {
            null => const KdLoading(),
            AiAccess.unknown => KdErrorView(
                message: 'Periksa koneksi internetmu, lalu coba lagi.',
                onRetry: _load),
            final access => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: _content(access))),
          },
        ),
      );

  List<Widget> _content(AiAccess access) {
    final (title, body) = switch (access) {
      AiAccess.allowed => (
          'Kamu sudah setuju',
          'Persetujuan ini bisa kamu tarik kapan saja.'
        ),
      AiAccess.consentRequired => (
          'Kamu belum setuju',
          'Fitur AI tertutup sampai kamu setuju. Hasil yang sudah ada tetap '
              'bisa dibuka.'
        ),
      AiAccess.ageRestricted => (
          AgeCopy.ai.restrictedTitle,
          'Tidak ada tulisanmu yang dikirim ke penyedia AI. Fitur lain tetap '
              'bisa dipakai.'
        ),
      _ => (
          'Fitur AI belum aktif',
          'Isi tanggal lahirmu dulu. Fitur AI hanya untuk usia $aiMinAge '
              'tahun ke atas.'
        ),
    };
    return [
      Semantics(
          liveRegion: true,
          header: true,
          child: Text(title, style: Brand.title(22))),
      const SizedBox(height: 8),
      Text(body, style: Brand.text(15)),
      const SizedBox(height: 12),
      Text(aiConsentIntro, style: Brand.text(15)),
      const SizedBox(height: 20),
      const AiConsentText(),
      const SizedBox(height: 24),
      if (_error != null) ...[
        Semantics(
            liveRegion: true,
            child:
                Text(_error!, style: Brand.text(14, color: AuthColors.error))),
        const SizedBox(height: 12),
      ],
      ...switch (access) {
        AiAccess.allowed => _withdraw(),
        AiAccess.consentRequired => [
            AuthPrimaryButton(
                label: 'Setuju', loading: _saving, onPressed: () => _set(true)),
          ],
        AiAccess.birthDateRequired => [
            AuthPrimaryButton(
                label: 'Isi tanggal lahir', onPressed: _askBirthDate),
          ],
        _ => const [],
      },
    ];
  }

  List<Widget> _withdraw() => [
        if (_confirm) ...[
          Text(
              'Fitur AI akan tertutup sampai kamu setuju lagi. Hasil yang sudah '
              'ada tetap bisa dibuka.',
              style: Brand.text(14)),
          const SizedBox(height: 12),
          AuthPrimaryButton(
              label: 'Ya, tarik persetujuan',
              loading: _saving,
              onPressed: () => _set(false)),
          const SizedBox(height: 4),
          TextButton(
              onPressed:
                  _saving ? null : () => setState(() => _confirm = false),
              style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: AuthColors.blue,
                  textStyle: Brand.text(14, weight: FontWeight.w600)),
              child: const Text('Batal')),
        ] else
          AuthSecondaryButton(
              label: 'Tarik persetujuan',
              onPressed: () => setState(() => _confirm = true)),
      ];
}
