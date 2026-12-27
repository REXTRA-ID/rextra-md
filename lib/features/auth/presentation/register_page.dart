import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../auth/data/auth_service.dart';
import 'legal_document_page.dart';
import 'widgets/auth_kit.dart';

/// Daftar Akun, desain "Verifikasi Email + Registrasi".
class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key, this.auth});

  /// Untuk tes; tanpa ini memakai [AuthService] biasa.
  final AuthService? auth;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  static const _maxSemester = 14;

  final _formKey = GlobalKey<FormState>();
  final nameC = TextEditingController();
  final institutionC = TextEditingController();
  final emailC = TextEditingController();
  final phoneC = TextEditingController();
  final passC = TextEditingController();
  final confirmC = TextEditingController();

  int? semester;
  bool agree = false;
  bool showPass = false;
  bool showConfirm = false;
  bool loading = false;

  late final AuthService _auth = widget.auth ?? AuthService();

  @override
  void dispose() {
    for (final c in [nameC, institutionC, emailC, phoneC, passC, confirmC]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? v, String message) =>
      (v == null || v.trim().isEmpty) ? message : null;

  String? _emailValidator(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return 'Email wajib diisi';
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(s)) {
      return 'Format email tidak valid';
    }
    return null;
  }

  String? _phoneValidator(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return 'Nomor HP wajib diisi';
    if (!RegExp(r'^[0-9+()\-\s]{8,}$').hasMatch(s)) {
      return 'Format nomor HP tidak valid';
    }
    return null;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() => loading = true);
    try {
      await _auth.register(
        fullname: nameC.text.trim(),
        email: emailC.text.trim(),
        password: passC.text,
        phone: phoneC.text.trim(),
        institution: institutionC.text.trim(),
        semester: semester,
      );
      if (!mounted) return;
      final email = Uri.encodeQueryComponent(emailC.text.trim());
      context.go('/verify?mode=sent&email=$email');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Widget _field({
    required String label,
    required String keyName,
    required TextEditingController controller,
    required String hint,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    bool obscure = false,
    Widget? suffix,
    TextInputAction action = TextInputAction.next,
    int? maxLength,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AuthLabel(label),
          TextFormField(
            key: Key('register-$keyName'),
            controller: controller,
            enabled: !loading,
            obscureText: obscure,
            keyboardType: keyboardType,
            textInputAction: action,
            maxLength: maxLength,
            style: const TextStyle(
                fontFamily: 'Poppins', fontSize: 14, color: AuthColors.ink),
            decoration: authInputDecoration(hint, suffixIcon: suffix)
                .copyWith(counterText: ''),
            validator: validator,
            onFieldSubmitted:
                action == TextInputAction.done ? (_) => _submit() : null,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AuthAppBar(
        title: 'Daftar Akun',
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
              const SizedBox(height: 28),
              _field(
                label: 'Nama Lengkap',
                keyName: 'name',
                controller: nameC,
                hint: 'Masukkan nama lengkap anda',
                validator: (v) => _required(v, 'Nama wajib diisi'),
              ),
              _field(
                label: 'Institusi Pendidikan',
                keyName: 'institution',
                controller: institutionC,
                hint: 'Masukkan nama institusi pendidikan anda',
                maxLength: 150,
                validator: (v) =>
                    _required(v, 'Institusi pendidikan wajib diisi'),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const AuthLabel('Semester'),
                    DropdownButtonFormField<int>(
                      key: const Key('register-semester'),
                      initialValue: semester,
                      isExpanded: true,
                      menuMaxHeight: 280,
                      borderRadius: BorderRadius.circular(10),
                      dropdownColor: Colors.white,
                      icon: const Icon(Icons.keyboard_arrow_down_rounded,
                          color: AuthColors.ink),
                      style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 14,
                          color: AuthColors.ink),
                      decoration: authInputDecoration('Pilih semester'),
                      items: [
                        for (var i = 1; i <= _maxSemester; i++)
                          DropdownMenuItem(value: i, child: Text('$i')),
                      ],
                      onChanged:
                          loading ? null : (v) => setState(() => semester = v),
                      validator: (v) =>
                          v == null ? 'Pilih semester kamu' : null,
                    ),
                  ],
                ),
              ),
              _field(
                label: 'Alamat Email',
                keyName: 'email',
                controller: emailC,
                hint: 'Masukkan email anda',
                keyboardType: TextInputType.emailAddress,
                validator: _emailValidator,
              ),
              _field(
                label: 'Nomor HP',
                keyName: 'phone',
                controller: phoneC,
                hint: 'Masukkan nomor HP anda',
                keyboardType: TextInputType.phone,
                validator: _phoneValidator,
              ),
              _field(
                label: 'Kata Sandi',
                keyName: 'password',
                controller: passC,
                hint: 'Masukkan kata sandi anda',
                obscure: !showPass,
                suffix: passwordToggle(
                  visible: showPass,
                  onPressed: loading
                      ? null
                      : () => setState(() => showPass = !showPass),
                ),
                validator: (v) =>
                    (v ?? '').length < 8 ? 'Minimal 8 karakter' : null,
              ),
              _field(
                label: 'Konfirmasi Kata Sandi',
                keyName: 'confirm',
                controller: confirmC,
                hint: 'Masukkan ulang kata sandi anda',
                obscure: !showConfirm,
                action: TextInputAction.done,
                suffix: passwordToggle(
                  visible: showConfirm,
                  onPressed: loading
                      ? null
                      : () => setState(() => showConfirm = !showConfirm),
                ),
                validator: (v) => (v ?? '') != passC.text
                    ? 'Konfirmasi kata sandi tidak sama'
                    : null,
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 32,
                    height: 32,
                    child: Checkbox(
                      value: agree,
                      activeColor: AuthColors.blue,
                      side: const BorderSide(
                          color: AuthColors.blue, width: 1.5),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4)),
                      onChanged: loading
                          ? null
                          : (v) => setState(() => agree = v ?? false),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text.rich(
                        TextSpan(
                          text: 'Dengan mendaftar, saya menyetujui ',
                          style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 13,
                              height: 1.5,
                              color: AuthColors.body),
                          children: [
                            WidgetSpan(
                              alignment: PlaceholderAlignment.baseline,
                              baseline: TextBaseline.alphabetic,
                              child: GestureDetector(
                                key: const Key('register-terms'),
                                onTap: () => LegalDocumentPage.open(
                                    context, 'Syarat dan Ketentuan'),
                                child: const Text('syarat dan ketentuan',
                                    style: TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 13,
                                        height: 1.5,
                                        fontWeight: FontWeight.w600,
                                        color: AuthColors.blue)),
                              ),
                            ),
                            const TextSpan(text: ' yang berlaku'),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              AuthPrimaryButton(
                label: 'Daftar',
                loading: loading,
                onPressed: agree ? _submit : null,
              ),
              const SizedBox(height: 20),
              Center(
                child: Text.rich(
                  TextSpan(
                    text: 'Sudah punya akun? ',
                    style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14,
                        color: AuthColors.ink),
                    children: [
                      TextSpan(
                        text: 'Masuk Disini',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AuthColors.blue),
                        recognizer: TapGestureRecognizer()
                          ..onTap = () => context.go('/login'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
