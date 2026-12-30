import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand_widgets.dart';
import '../data/auth_service.dart';
import 'widgets/auth_kit.dart';

/// Status email verifikasi, desain "Verifikasi Email + Registrasi".
/// [mode]: `sent` (setelah daftar), `resent` (setelah kirim ulang), atau
/// `expired` (tautan kedaluwarsa).
class VerifyEmailPage extends StatefulWidget {
  const VerifyEmailPage({
    super.key,
    required this.mode,
    required this.email,
    this.auth,
  });

  final String mode;
  final String email;

  /// Untuk tes; tanpa ini memakai [AuthService] biasa.
  final AuthService? auth;

  @override
  State<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends State<VerifyEmailPage> {
  late final AuthService _auth = widget.auth ?? AuthService();
  bool loading = false;

  /// Kirim ulang ditolak server: tampilkan layar "Gagal Terkirim".
  bool failed = false;

  Future<void> _resend() async {
    setState(() => loading = true);
    try {
      await _auth.resendVerification(widget.email);
      if (!mounted) return;
      final email = Uri.encodeQueryComponent(widget.email);
      context.go('/verify?mode=resent&email=$email');
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Widget _emailSentBody(String lead) => Text.rich(TextSpan(children: [
        TextSpan(text: '$lead '),
        TextSpan(
            text: widget.email,
            style: const TextStyle(
                fontWeight: FontWeight.w600, color: AuthColors.ink)),
        const TextSpan(
            text: '. Silakan periksa kotak masuk atau folder spam untuk '
                'melanjutkan proses pembuatan akun kamu. Pastikan untuk '
                'mengklik tautan tersebut dalam waktu 24 jam, ya! Setelah '
                'itu, tautan akan kedaluwarsa.'),
      ]));

  Widget _resendLink() => Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text('Belum menerima tautan verifikasi?',
              style: TextStyle(color: AuthColors.ink)),
          TextButton(
            key: const Key('verify-resend'),
            onPressed: loading ? null : _resend,
            style: TextButton.styleFrom(
              foregroundColor: AuthColors.blue,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              minimumSize: const Size(48, 40),
              textStyle: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  fontWeight: FontWeight.w700),
            ),
            child: Text(loading ? 'Mengirim…' : 'Kirim Ulang'),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final Widget content;
    if (failed) {
      content = AuthStatusView(
        art: const Rexi(RexiPose.gagal, height: 180),
        title: 'Verifikasi Email Gagal Terkirim',
        titleColor: AuthColors.error,
        body: const Text(
            'Tunggu sebentar! Permintaan verifikasi email sebelumnya sudah '
            'kami terima. Agar tidak dianggap spam, coba minta tautan baru '
            'beberapa saat lagi, lalu periksa kembali email kamu. Terima '
            'kasih atas kesabaranmu!'),
        actions: [
          AuthPrimaryButton(
            label: 'Kembali',
            onPressed: () => setState(() => failed = false),
          ),
        ],
      );
    } else if (widget.mode == 'expired') {
      content = AuthStatusView(
        art: const Rexi(RexiPose.gagal, height: 180),
        title: 'Tautan Verifikasi Kedaluwarsa',
        titleColor: AuthColors.error,
        body: const Text('Tautan verifikasi ini sudah tidak berlaku. Minta '
            'tautan baru, lalu klik dalam waktu 24 jam.'),
        actions: [
          AuthPrimaryButton(
            label: 'Kirim Tautan Baru',
            loading: loading,
            onPressed: _resend,
          ),
        ],
      );
    } else {
      final resent = widget.mode == 'resent';
      content = AuthStatusView(
        art: const Rexi(RexiPose.surat, height: 180),
        title: resent
            ? 'Verifikasi Email Dikirim Ulang'
            : 'Verifikasi Email Berhasil Terkirim!',
        body: _emailSentBody(resent
            ? 'Kami telah mengirim ulang email berisi tautan verifikasi ke'
            : 'Kami telah mengirimkan email berisi tautan verifikasi ke'),
        actions: [
          _resendLink(),
          const SizedBox(height: 14),
          AuthPrimaryButton(
            label: 'Ganti Email',
            onPressed: loading ? null : () => context.go('/register'),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AuthAppBar(onBack: () => context.go('/login')),
      body: SafeArea(top: false, child: content),
    );
  }
}
