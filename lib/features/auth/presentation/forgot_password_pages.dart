import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../data/auth_service.dart';
import '../../../core/utils/nav_utils.dart';
import 'widgets/auth_kit.dart';

class _AuthUi {
  static const primaryBlue = Color(0xFF1E4ED8);
  static const softBlue = Color(0xFFDDE7FF);

  static PreferredSizeWidget appBar(BuildContext context) {
    return AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 0,
      centerTitle: true,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new),
        onPressed: () => popOrGo(context, '/login'),
      ),
      title: Image.asset('assets/images/rextra.png', height: 26),
    );
  }

  static Widget hero({
    required String asset,
    required String title,
    required String subtitle,
  }) {
    return Column(
      children: [
        const SizedBox(height: 8),
        Image.asset(asset, height: 260, fit: BoxFit.contain),
        const SizedBox(height: 26),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 16,
            height: 1.5,
            color: Color(0xFF111827),
          ),
        ),
      ],
    );
  }

  static Widget primaryButton({
    required bool loading,
    required String text,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryBlue,
          disabledBackgroundColor: primaryBlue.withOpacity(0.6),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          elevation: 0,
        ),
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Text(
                text,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
      ),
    );
  }

  static Widget secondaryButton({
    required String text,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: softBlue,
          foregroundColor: primaryBlue,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

/// 1) Lupa kata sandi – minta email (UI: ForgotPasswordd.png)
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
    return Scaffold(
      backgroundColor: Colors.white,
      // Desain REXTRA NEW 2025 "Lupa Password".
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          tooltip: 'Kembali',
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/login'),
        ),
        title: Image.asset('assets/images/rextra.png',
            height: 22, semanticLabel: 'REXTRA'),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: Color(0xFFE6E8EC)),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 36, 24, 24),
            children: [
              const Text('Lupa Password',
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1B1B1F))),
              const SizedBox(height: 12),
              const Text(
                'Masukkan alamat email akun anda yang terdaftar di aplikasi Rextra',
                style: TextStyle(
                    fontSize: 13, height: 1.6, color: Color(0xFF4A4A52)),
              ),
              const SizedBox(height: 26),
              const Text('Alamat Email',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF1B1B1F))),
              const SizedBox(height: 8),
              TextFormField(
                controller: emailC,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.email],
                onFieldSubmitted: (_) => loading ? null : _submit(),
                validator: _emailValidator,
                enabled: !loading,
                style: const TextStyle(fontSize: 15, color: Color(0xFF1B1B1F)),
                decoration: InputDecoration(
                  hintText: 'Masukkan alamat email anda',
                  hintStyle:
                      const TextStyle(fontSize: 15, color: Color(0xFF55555C)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  enabledBorder: _border(const Color(0xFFDADDE2)),
                  disabledBorder: _border(const Color(0xFFDADDE2)),
                  focusedBorder: _border(const Color(0xFF0057FF), 1.4),
                  errorBorder: _border(const Color(0xFFD93025)),
                  focusedErrorBorder: _border(const Color(0xFFD93025), 1.4),
                ),
              ),
              const SizedBox(height: 30),
              ElevatedButton(
                onPressed: loading ? null : _submit,
                style: ElevatedButton.styleFrom(
                  elevation: 0,
                  backgroundColor: const Color(0xFF0057FF),
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: const Color(0xFF7FA8FF),
                  minimumSize: const Size.fromHeight(44),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                  textStyle: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      fontWeight: FontWeight.w500),
                ),
                child: loading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Text('Kirim'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static OutlineInputBorder _border(Color c, [double w = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: c, width: w),
      );
}

/// 2) Reset password terkirim (UI: ResetPasswordDikirim.png)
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
      backgroundColor: Colors.white,
      appBar: _AuthUi.appBar(context),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          children: [
            _AuthUi.hero(
              asset: 'assets/images/ResetPasswordDikirim.png',
              title: 'Reset Password Terkirim',
              subtitle: 'Kami telah mengirim tautan reset sandi ke\n'
                  '${widget.email}. Periksa kotak masuk/spam\n'
                  'dan klik dalam 24 jam sebelum kadaluarsa',
            ),
            const SizedBox(height: 28),
            const Text(
              'Belum menerima tautan reset?',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 18),
            _AuthUi.primaryButton(
              loading: loading,
              text: 'Kirim Ulang',
              onPressed: _resend,
            ),
            const SizedBox(height: 14),
            _AuthUi.secondaryButton(
              text: 'Ganti Email',
              onPressed: () => context.go('/forgot'),
            ),
          ],
        ),
      ),
    );
  }
}

/// 3) Reset kata sandi gagal/kadaluarsa (UI: ResetKataSandiGagal.png)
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
      backgroundColor: Colors.white,
      appBar: _AuthUi.appBar(context),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          children: [
            _AuthUi.hero(
              asset: 'assets/images/ResetKataSandiGagal.png',
              title: 'Reset Kata Sandi Gagal',
              subtitle: 'Maaf, tautan telah kadaluarsa. Kamu masih\n'
                  'dapat memperoleh tautan baru dengan\n'
                  'mengklik tombol di bawah ini.',
            ),
            const SizedBox(height: 28),
            _AuthUi.primaryButton(
              loading: loading,
              text: 'Kirim Ulang',
              onPressed: _resend,
            ),
            const SizedBox(height: 14),
            _AuthUi.secondaryButton(
              text: 'Ganti Email',
              onPressed: () => context.go('/forgot'),
            ),
          ],
        ),
      ),
    );
  }
}

/// 4) Buat password baru (UI: PasswordBaru.png)
class NewPasswordPage extends StatefulWidget {
  final String token;

  /// Untuk tes; tanpa ini memakai [AuthService] biasa.
  final AuthService? auth;
  const NewPasswordPage({super.key, required this.token, this.auth});

  @override
  State<NewPasswordPage> createState() => _NewPasswordPageState();
}

/// Buat Kata Sandi Baru, desain "Verifikasi Email + Registrasi".
class _NewPasswordPageState extends State<NewPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final passC = TextEditingController();
  final confirmC = TextEditingController();
  late final AuthService _auth = widget.auth ?? AuthService();

  bool show1 = false;
  bool show2 = false;
  bool loading = false;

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
      await _auth.changePassword(token: widget.token, newPassword: passC.text);
      if (!mounted) return;
      context.go('/forgot/success');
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
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AuthAppBar(
        onBack: () =>
            context.canPop() ? context.pop() : context.go('/login'),
      ),
      body: SafeArea(
        top: false,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
            children: [
              const Text('Buat Kata Sandi Baru',
                  style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: AuthColors.ink)),
              const SizedBox(height: 6),
              const Text('Perbarui kata sandi akun kamu di sini.',
                  style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      color: AuthColors.body)),
              const SizedBox(height: 28),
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
      backgroundColor: Colors.white,
      appBar: AuthAppBar(onBack: () => context.go('/login')),
      body: SafeArea(
        top: false,
        child: AuthStatusView(
          art: const AuthSuccessArt(),
          title: 'Kata Sandi Berhasil Diperbarui',
          body: const Text('Kata sandi kamu berhasil diperbarui. Silakan '
              'kembali ke halaman login untuk masuk.'),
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
