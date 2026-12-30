import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand_widgets.dart';
import '../data/auth_service.dart';
import 'widgets/auth_kit.dart';

/// Halaman yang dibuka dari link verifikasi di email
/// (contoh: https://rextra.io/verifikasi-akun?token=...).
/// Memanggil endpoint verify ke backend lalu menampilkan hasilnya.
class VerificationResultPage extends StatefulWidget {
  final String token;

  const VerificationResultPage({super.key, required this.token});

  @override
  State<VerificationResultPage> createState() => _VerificationResultPageState();
}

enum _VerifyState { loading, success, failed }

class _VerificationResultPageState extends State<VerificationResultPage> {
  final _auth = AuthService();
  _VerifyState _state = _VerifyState.loading;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _verify();
  }

  Future<void> _verify() async {
    if (widget.token.isEmpty) {
      setState(() {
        _state = _VerifyState.failed;
        _errorMessage = 'Tautan verifikasi tidak valid.';
      });
      return;
    }
    try {
      await _auth.verifyEmail(token: widget.token);
      if (!mounted) return;
      setState(() => _state = _VerifyState.success);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _state = _VerifyState.failed;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ok = _state == _VerifyState.success;
    return Scaffold(
      appBar: const BrandAppBar(),
      body: SafeArea(
        top: false,
        child: _state == _VerifyState.loading
            ? Center(
                child: Semantics(
                    label: 'Memeriksa tautan verifikasi',
                    child: const CircularProgressIndicator()))
            : AuthStatusView(
                art: Rexi(ok ? RexiPose.terverifikasi : RexiPose.galat,
                    height: 190),
                title: ok ? 'Verifikasi Berhasil!' : 'Verifikasi Gagal',
                titleColor: ok ? AuthColors.ink : AuthColors.error,
                body: Text(ok
                    ? 'Akun kamu sudah terverifikasi. Yuk, mulai jelajahi '
                        'REXTRA sekarang!'
                    : (_errorMessage ??
                        'Tautan verifikasi sudah tidak berlaku.')),
                actions: [
                  AuthPrimaryButton(
                    label: ok ? 'Masuk Sekarang' : 'Kembali ke Login',
                    onPressed: () => context.go('/login'),
                  ),
                ],
              ),
      ),
    );
  }
}
