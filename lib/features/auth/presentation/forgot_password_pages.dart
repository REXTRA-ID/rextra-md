import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../data/auth_service.dart';
import '../data/link_token.dart';
import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../../core/utils/nav_utils.dart';
import '../../kenalidiri/kenalidiri_controller.dart' show forgetAccount;
import 'widgets/auth_kit.dart';

/// 1) Lupa kata sandi: minta email.
class ForgotPasswordRequestPage extends StatefulWidget {
  const ForgotPasswordRequestPage({super.key});

  @override
  State<ForgotPasswordRequestPage> createState() =>
      _ForgotPasswordRequestPageState();
}

class _ForgotPasswordRequestPageState extends State<ForgotPasswordRequestPage> {
  final _formKey = GlobalKey<FormState>();
  final emailC = TextEditingController();
  final _auth = AuthService();
  bool loading = false;

  @override
  void dispose() {
    emailC.dispose();
    super.dispose();
  }

  String? _emailValidator(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return 'Email wajib diisi';
    final ok = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(s);
    if (!ok) return 'Format email tidak valid';
    return null;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() => loading = true);
    try {
      await _auth.requestPasswordReset(emailC.text.trim());
      if (!mounted) return;
      final q = Uri.encodeQueryComponent(emailC.text.trim());
      context.go('/forgot/sent?email=$q');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengirim tautan: $e')),
      );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BrandHeroPage(
      heading: 'Lupa Password',
      message:
          'Masukkan alamat email akun kamu yang terdaftar di aplikasi REXTRA.',
      pose: RexiPose.aman,
      onBack: () => context.canPop() ? context.pop() : context.go('/login'),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AuthLabel('Alamat Email'),
            TextFormField(
              controller: emailC,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.email],
              onFieldSubmitted: (_) => loading ? null : _submit(),
              validator: _emailValidator,
              enabled: !loading,
              style: const TextStyle(
                  fontFamily: 'Poppins', fontSize: 14, color: AuthColors.ink),
              decoration: authInputDecoration('Masukkan alamat email anda'),
            ),
            const SizedBox(height: 28),
            AuthPrimaryButton(
                label: 'Kirim', loading: loading, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}

/// 2) Tautan reset terkirim.
class ForgotPasswordSentPage extends StatefulWidget {
  final String email;
  const ForgotPasswordSentPage({super.key, required this.email});

  @override
  State<ForgotPasswordSentPage> createState() => _ForgotPasswordSentPageState();
}

class _ForgotPasswordSentPageState extends State<ForgotPasswordSentPage> {
  final _auth = AuthService();
  bool loading = false;

  Future<void> _resend() async {
    setState(() => loading = true);
    try {
      await _auth.requestPasswordReset(widget.email);
      if (!mounted) return;
      // Optional: pindah ke screen "sent" tetap sama, cukup snackbar
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tautan reset dikirim ulang')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal kirim ulang: $e')),
      );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AuthAppBar(onBack: () => popOrGo(context, '/login')),
      body: SafeArea(
        top: false,
        child: AuthStatusView(
          art: const Rexi(RexiPose.surat, height: 180),
          title: 'Reset Password Terkirim',
          body: Text.rich(TextSpan(children: [
            const TextSpan(text: 'Kami telah mengirim tautan reset sandi ke '),
            TextSpan(
                text: widget.email,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, color: AuthColors.ink)),
            const TextSpan(
                text: '. Periksa kotak masuk atau folder spam, lalu klik '
                    'dalam 24 jam sebelum kedaluwarsa.'),
          ])),
          actions: [
            Text('Belum menerima tautan reset?',
                textAlign: TextAlign.center,
                style: Brand.text(14,
                    color: AuthColors.ink, weight: FontWeight.w600)),
            const SizedBox(height: 14),
            AuthPrimaryButton(
                label: 'Kirim Ulang', loading: loading, onPressed: _resend),
            const SizedBox(height: 12),
            AuthSecondaryButton(
                label: 'Ganti Email', onPressed: () => context.go('/forgot')),
          ],
        ),
      ),
    );
  }
}

/// 3) Tautan reset kedaluwarsa.
class ForgotPasswordExpiredPage extends StatefulWidget {
  final String email;
  const ForgotPasswordExpiredPage({super.key, required this.email});

  @override
  State<ForgotPasswordExpiredPage> createState() =>
      _ForgotPasswordExpiredPageState();
}

class _ForgotPasswordExpiredPageState extends State<ForgotPasswordExpiredPage> {
  final _auth = AuthService();
  bool loading = false;

  Future<void> _resend() async {
    setState(() => loading = true);
    try {
      await _auth.requestPasswordReset(widget.email);
      if (!mounted) return;
      final q = Uri.encodeQueryComponent(widget.email);
      context.go('/forgot/sent?email=$q');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal kirim ulang: $e')));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AuthAppBar(onBack: () => popOrGo(context, '/login')),
      body: SafeArea(
        top: false,
        child: AuthStatusView(
          art: const Rexi(RexiPose.gagal, height: 190),
          title: 'Reset Kata Sandi Gagal',
          titleColor: AuthColors.error,
          body: const Text(
              'Maaf, tautan ini sudah dipakai atau kedaluwarsa. Kamu masih dapat '
              'memperoleh tautan baru dengan mengklik tombol di bawah ini.'),
          actions: [
            AuthPrimaryButton(
                label: 'Kirim Ulang', loading: loading, onPressed: _resend),
            const SizedBox(height: 12),
            AuthSecondaryButton(
                label: 'Ganti Email', onPressed: () => context.go('/forgot')),
          ],
        ),
      ),
    );
  }
}

/// 4) Buat kata sandi baru. Dibuka oleh halaman tautan reset milik backend
/// (rextra://app/forgot/new?token=...).
class NewPasswordPage extends ConsumerStatefulWidget {
  final String token;

  /// Untuk tes; tanpa ini memakai [AuthService] biasa.
  final AuthService? auth;
  const NewPasswordPage({super.key, required this.token, this.auth});

  @override
  ConsumerState<NewPasswordPage> createState() => _NewPasswordPageState();
}

/// Buat Kata Sandi Baru, desain "Verifikasi Email + Registrasi".
class _NewPasswordPageState extends ConsumerState<NewPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final passC = TextEditingController();
  final confirmC = TextEditingController();
  late final AuthService _auth = widget.auth ?? AuthService();

  bool show1 = false;
  bool show2 = false;
  bool loading = false;

  @override
  void initState() {
    super.initState();
    if (widget.token.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go('/forgot');
      });
    }
  }

  @override
  void dispose() {
    passC.dispose();
    confirmC.dispose();
    super.dispose();
  }

  String? _passwordValidator(String? v) {
    final s = v ?? '';
    if (s.trim().isEmpty) return 'Kata sandi wajib diisi';
    if (s.length < 8) return 'Minimal 8 karakter';
    return null;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() => loading = true);
    try {
      final signedOut = await _auth.changePassword(
          token: widget.token, newPassword: passC.text);
      if (!mounted) return;
      if (signedOut) forgetAccount(ref);
      context.go('/forgot/success');
    } on ExpiredLinkException {
      if (!mounted) return;
      final email = emailInToken(widget.token);
      context.go(email == null
          ? '/forgot'
          : '/forgot/expired?email=${Uri.encodeQueryComponent(email)}');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              'Gagal mengganti kata sandi: ${e.toString().replaceFirst('Exception: ', '')}')));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BrandHeroPage(
      heading: 'Buat Kata Sandi Baru',
      message: 'Perbarui kata sandi akun kamu di sini.',
      pose: RexiPose.aman,
      onBack: () => context.canPop() ? context.pop() : context.go('/login'),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AuthLabel('Kata Sandi Baru'),
            TextFormField(
              controller: passC,
              validator: _passwordValidator,
              obscureText: !show1,
              enabled: !loading,
              textInputAction: TextInputAction.next,
              style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
              decoration: authInputDecoration(
                'Masukkan kata sandi baru',
                suffixIcon: passwordToggle(
                    visible: show1,
                    onPressed: () => setState(() => show1 = !show1)),
              ),
            ),
            const SizedBox(height: 20),
            const AuthLabel('Konfirmasi Kata Sandi Baru'),
            TextFormField(
              controller: confirmC,
              validator: (v) {
                if ((v ?? '').trim().isEmpty) return 'Wajib diisi';
                if (v != passC.text) {
                  return 'Konfirmasi kata sandi tidak sama';
                }
                return null;
              },
              obscureText: !show2,
              enabled: !loading,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => loading ? null : _submit(),
              style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
              decoration: authInputDecoration(
                'Masukkan ulang kata sandi',
                suffixIcon: passwordToggle(
                    visible: show2,
                    onPressed: () => setState(() => show2 = !show2)),
              ),
            ),
            const SizedBox(height: 28),
            AuthPrimaryButton(
              label: 'Reset Password',
              loading: loading,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}

/// Kata sandi berhasil diperbarui.
class PasswordResetSuccessPage extends StatelessWidget {
  const PasswordResetSuccessPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AuthAppBar(onBack: () => context.go('/login')),
      body: SafeArea(
        top: false,
        child: AuthStatusView(
          art: const Rexi(RexiPose.kunci, height: 170),
          title: 'Kata Sandi Berhasil Diperbarui',
          body: const Text('Demi keamanan, akunmu keluar dari semua '
              'perangkat. Masuk lagi dengan kata sandi yang baru.'),
          actions: [
            AuthPrimaryButton(
              label: 'Kembali',
              onPressed: () => context.go('/login'),
            ),
          ],
        ),
      ),
    );
  }
}
