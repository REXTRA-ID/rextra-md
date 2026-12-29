import 'package:flutter/material.dart';

/// Gaya bersama halaman akun (daftar, verifikasi, kata sandi) menurut
/// desain REXTRA NEW 2025: putih bersih, aksen biru #0057FF, Poppins.
abstract final class AuthColors {
  static const blue = Color(0xFF0057FF);
  static const ink = Color(0xFF1F2328);
  static const body = Color(0xFF4A4F57);
  static const hint = Color(0xFF8B919A);
  static const line = Color(0xFFDCE0E6);
  static const error = Color(0xFFE5484D);
}

/// App bar putih dengan tombol kembali dan garis bawah tipis. Tanpa [title]
/// yang tampil adalah logo REXTRA.
class AuthAppBar extends StatelessWidget implements PreferredSizeWidget {
  const AuthAppBar({super.key, this.title, this.onBack});

  final String? title;
  final VoidCallback? onBack;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 1);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 0,
      centerTitle: true,
      automaticallyImplyLeading: false,
      leading: onBack == null
          ? null
          : IconButton(
              tooltip: 'Kembali',
              icon: const Icon(Icons.arrow_back_ios_new_rounded,
                  size: 20, color: AuthColors.ink),
              onPressed: onBack,
            ),
      title: title != null
          ? Text(title!,
              style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AuthColors.blue))
          : Semantics(
              label: 'REXTRA',
              child: Image.asset('assets/images/rextra.png',
                  height: 22, excludeFromSemantics: true),
            ),
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(height: 1, thickness: 1, color: Color(0xFFEEF0F3)),
      ),
    );
  }
}

/// Label kolom di atas isian.
class AuthLabel extends StatelessWidget {
  const AuthLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AuthColors.ink)),
      );
}

InputDecoration authInputDecoration(String hint, {Widget? suffixIcon}) {
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: c, width: w),
      );
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(
        fontFamily: 'Poppins', fontSize: 14, color: AuthColors.hint),
    filled: true,
    fillColor: Colors.white,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    suffixIcon: suffixIcon,
    enabledBorder: border(AuthColors.line),
    disabledBorder: border(const Color(0xFFE8EAEE)),
    focusedBorder: border(AuthColors.blue, 1.5),
    errorBorder: border(AuthColors.error),
    focusedErrorBorder: border(AuthColors.error, 1.5),
    errorStyle: const TextStyle(fontFamily: 'Poppins', fontSize: 12),
  );
}

/// Ikon mata untuk menampilkan/menyembunyikan kata sandi.
Widget passwordToggle({
  required bool visible,
  required VoidCallback? onPressed,
}) =>
    IconButton(
      tooltip: visible ? 'Sembunyikan kata sandi' : 'Tampilkan kata sandi',
      icon: Icon(
          visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          color: AuthColors.ink,
          size: 22),
      onPressed: onPressed,
    );

/// Tombol utama biru selebar layar, dengan status memuat.
class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    // Grows with large text instead of cutting the label.
    return ConstrainedBox(
      constraints:
          const BoxConstraints(minWidth: double.infinity, minHeight: 48),
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AuthColors.blue,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFF9DBBFF),
          disabledForegroundColor: Colors.white,
          elevation: 0,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(
              fontFamily: 'Poppins', fontSize: 15, fontWeight: FontWeight.w600),
        ),
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                    strokeWidth: 2.4, color: Colors.white),
              )
            : Text(label, textAlign: TextAlign.center),
      ),
    );
  }
}

/// Layar status di tengah: ilustrasi, judul, isi, lalu aksi.
class AuthStatusView extends StatelessWidget {
  const AuthStatusView({
    super.key,
    required this.art,
    required this.title,
    required this.body,
    this.titleColor = AuthColors.ink,
    this.actions = const [],
  });

  final Widget art;
  final String title;
  final Widget body;
  final Color titleColor;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: c.maxHeight - 48),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              art,
              const SizedBox(height: 28),
              Text(title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 22,
                      height: 1.35,
                      fontWeight: FontWeight.w700,
                      color: titleColor)),
              const SizedBox(height: 12),
              DefaultTextStyle.merge(
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    height: 1.6,
                    color: AuthColors.body),
                child: body,
              ),
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 28),
                ...actions,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Lingkaran biru muda dengan tanda centang bergradasi: "berhasil".
class AuthSuccessArt extends StatelessWidget {
  const AuthSuccessArt({super.key});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: 168,
        height: 168,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0xFFC7E3F6),
        ),
        alignment: Alignment.center,
        child: ShaderMask(
          shaderCallback: (r) => const LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF1E9BFF), Color(0xFF0050F0)],
          ).createShader(r),
          child: const Icon(Icons.check_rounded, size: 132, color: Colors.white),
        ),
      ),
    );
  }
}

/// Amplop dengan pesawat kertas: email verifikasi.
class AuthMailArt extends StatelessWidget {
  const AuthMailArt({super.key});

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/images/design2025/mail_sent.png',
        width: 176,
        excludeFromSemantics: true,
      );
}
