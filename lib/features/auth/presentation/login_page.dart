import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../auth/data/auth_service.dart';
import '../../../core/utils/nav_utils.dart';
import '../../profil_studi/study_profile.dart';
import '../../persona/presentation/providers/persona_provider.dart';
import 'widgets/auth_kit.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key, this.auth});

  /// Untuk tes; tanpa ini memakai [AuthService] biasa.
  final AuthService? auth;

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final emailC = TextEditingController();
  final passC = TextEditingController();

  bool showPass = false;
  bool loading = false;

  late final AuthService _auth = widget.auth ?? AuthService();

  @override
  void dispose() {
    emailC.dispose();
    passC.dispose();
    super.dispose();
  }

  /// Setelah login berhasil: kalau persona sudah ditetapkan, langsung ke
  /// dashboard (halaman persona tetap bisa dibuka dari Profil). Kalau
  /// belum, mulai alur asesmen persona; hasil pertamanya tampil di halaman
  /// persona lewat alur asesmen itu sendiri.
  Future<void> _goAfterLogin() async {
    final existing =
        await ref.read(personaProvider.notifier).fetchExistingPersona();
    if (!mounted) return;
    final next = existing != null ? '/home' : '/persona/welcome';
    final ask = await _studyMissing();
    if (!mounted) return;
    context.go(ask
        ? Uri(path: '/profil/lengkapi', queryParameters: {'next': next})
            .toString()
        : next);
  }

  /// Data studi belum lengkap. Gagal memeriksa tidak boleh menahan login.
  Future<bool> _studyMissing() async {
    try {
      return StudyProfile.fromMe(await _auth.me()).complete == false;
    } catch (_) {
      return false;
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => loading = true);

    try {
      await _auth.login(
        email: emailC.text.trim(),
        password: passC.text.trim(),
      );

      if (!mounted) return;
      await _goAfterLogin();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _google() async {
    setState(() => loading = true);
    try {
      await _auth.loginWithGoogle();
      if (!mounted) return;
      await _goAfterLogin();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Masuk dengan Google gagal: $e')));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const linkStyle = TextStyle(
        fontFamily: 'Poppins', fontSize: 14, fontWeight: FontWeight.w700);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AuthAppBar(
        title: 'Masuk Akun',
        onBack: () => popOrGo(context, '/onboarding'),
      ),
      body: SafeArea(
        top: false,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
            children: [
              Center(
                child: Image.asset('assets/images/logo_icon.png',
                    height: 88, excludeFromSemantics: true),
              ),
              const SizedBox(height: 20),
              const Text('Senang bertemu lagi, Sobat REXTRA!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AuthColors.ink)),
              const SizedBox(height: 6),
              const Text('Masuk untuk melanjutkan persiapan karier digitalmu.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      height: 1.5,
                      color: AuthColors.body)),
              const SizedBox(height: 28),
              const AuthLabel('Alamat Email'),
              TextFormField(
                controller: emailC,
                enabled: !loading,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Email wajib diisi'
                    : null,
                decoration: authInputDecoration('Masukkan alamat email anda'),
              ),
              const SizedBox(height: 18),
              const AuthLabel('Kata Sandi'),
              TextFormField(
                controller: passC,
                enabled: !loading,
                obscureText: !showPass,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => loading ? null : _submit(),
                style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                validator: (v) =>
                    (v == null || v.isEmpty) ? 'Kata sandi wajib diisi' : null,
                decoration: authInputDecoration(
                  'Masukkan kata sandi anda',
                  suffixIcon: passwordToggle(
                      visible: showPass,
                      onPressed: () => setState(() => showPass = !showPass)),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: loading ? null : () => context.go('/forgot'),
                  style: TextButton.styleFrom(
                      foregroundColor: AuthColors.blue,
                      textStyle: linkStyle.copyWith(fontSize: 13),
                      padding: const EdgeInsets.symmetric(horizontal: 4)),
                  child: const Text('Lupa Kata Sandi?'),
                ),
              ),
              const SizedBox(height: 8),
              AuthPrimaryButton(
                  label: 'Masuk', loading: loading, onPressed: _submit),
              const SizedBox(height: 22),
              const Row(
                children: [
                  Expanded(child: Divider(color: AuthColors.line)),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text('atau',
                        style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            color: AuthColors.hint)),
                  ),
                  Expanded(child: Divider(color: AuthColors.line)),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 48,
                child: OutlinedButton(
                  onPressed: loading ? null : _google,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AuthColors.ink,
                    side: const BorderSide(color: AuthColors.line),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    textStyle: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 15,
                        fontWeight: FontWeight.w600),
                  ),
                  child: const Text('Masuk dengan Google'),
                ),
              ),
              const SizedBox(height: 20),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('Belum punya akun?',
                      style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 14,
                          color: AuthColors.ink)),
                  TextButton(
                    onPressed: loading ? null : () => context.push('/register'),
                    style: TextButton.styleFrom(
                        foregroundColor: AuthColors.blue,
                        textStyle: linkStyle,
                        padding: const EdgeInsets.symmetric(horizontal: 4)),
                    child: const Text('Daftar Disini'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
