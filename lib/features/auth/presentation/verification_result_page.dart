import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/brand_widgets.dart';
import '../data/auth_service.dart';
import 'widgets/auth_kit.dart';

/// Dibuka oleh tombol "Buka aplikasi REXTRA" di halaman verifikasi backend
/// (rextra://app/verifikasi-akun?token=...).
/// Memanggil endpoint verify ke backend lalu menampilkan hasilnya.
class VerificationResultPage extends StatefulWidget {
  final String token;

  /// Untuk tes; tanpa ini memakai [AuthService] biasa.
  final AuthService? auth;

  const VerificationResultPage({super.key, required this.token, this.auth});

  @override
  State<VerificationResultPage> createState() => _VerificationResultPageState();
}

enum _VerifyState { loading, success, failed }

class _VerificationResultPageState extends State<VerificationResultPage> {
  late final _auth = widget.auth ?? AuthService();
  _VerifyState _state = _VerifyState.loading;
  String? _errorMessage;
  bool _expired = false;

  @override
  void initState() {
    super.initState();
    _verify();
  }

  Future<void> _verify() async {
    if (widget.token.isEmpty) {
      setState(() {
        _state = _VerifyState.failed;
        _expired = true;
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
        _expired = e is ExpiredLinkException;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  /// Email pemilik tautan, supaya bisa langsung minta yang baru. Isi token
  /// hanya dibaca, tidak dipercaya; server yang memutuskan.
  String? get _email {
    try {
      final claims = jsonDecode(utf8.decode(
          base64Url.decode(base64Url.normalize(widget.token.split('.')[1]))));
      final email = claims is Map ? claims['email'] : null;
      return email is String && email.isNotEmpty ? email : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ok = _state == _VerifyState.success;
    final email = _expired ? _email : null;
    final retry = !ok && !_expired;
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
                  if (email != null || retry) ...[
                    if (retry)
                      AuthPrimaryButton(
                        label: 'Coba Lagi',
                        onPressed: () {
                          setState(() => _state = _VerifyState.loading);
                          _verify();
                        },
                      )
                    else
                      AuthPrimaryButton(
                        label: 'Minta Tautan Baru',
                        onPressed: () =>
                            context.go('/verify?mode=expired&email='
                                '${Uri.encodeQueryComponent(email!)}'),
                      ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => context.go('/login'),
                      child: const Text('Kembali ke Login'),
                    ),
                  ] else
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
