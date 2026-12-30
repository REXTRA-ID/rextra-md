import 'package:flutter/material.dart';

import '../../../../core/brand/brand.dart';
import '../../../../core/brand/brand_widgets.dart';

/// Gaya bersama isian dan tombol di seluruh aplikasi, memakai token [Brand].
abstract final class AuthColors {
  static const blue = Brand.blue;
  static const ink = Brand.ink;
  static const body = Brand.body;

  /// Teks contoh di isian; tetap terbaca di atas putih.
  static const hint = Color(0xFF667096);
  static const line = Color(0xFFC3D2EE);
  static const error = Color(0xFFCB2F3A);
}

/// App bar merek dengan tombol kembali. Tanpa [title] yang tampil adalah
/// logo REXTRA.
class AuthAppBar extends StatelessWidget implements PreferredSizeWidget {
  const AuthAppBar({super.key, this.title, this.onBack});

  final String? title;
  final VoidCallback? onBack;

  @override
  Size get preferredSize => const BrandAppBar().preferredSize;

  @override
  Widget build(BuildContext context) =>
      BrandAppBar(title: title, onBack: onBack);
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
        borderRadius: BorderRadius.circular(Brand.fieldRadius),
        borderSide: BorderSide(color: c, width: w),
      );
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(
        fontFamily: 'Poppins',
        fontSize: 14,
        letterSpacing: 0,
        color: AuthColors.hint),
    filled: true,
    fillColor: Colors.white,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    suffixIcon: suffixIcon,
    enabledBorder: border(AuthColors.line),
    disabledBorder: border(Brand.line),
    focusedBorder: border(AuthColors.blue, 1.5),
    errorBorder: border(AuthColors.error),
    focusedErrorBorder: border(AuthColors.error, 1.5),
    errorMaxLines: 3,
    errorStyle: const TextStyle(
        fontFamily: 'Poppins', fontSize: 12, color: AuthColors.error),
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
          const BoxConstraints(minWidth: double.infinity, minHeight: 52),
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AuthColors.blue,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFF9DBBFF),
          disabledForegroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(double.infinity, 52),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Brand.buttonRadius)),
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

/// Aksi kedua di bawah [AuthPrimaryButton].
class AuthSecondaryButton extends StatelessWidget {
  const AuthSecondaryButton(
      {super.key, required this.label, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: Brand.tint,
          foregroundColor: Brand.blue,
          minimumSize: const Size(double.infinity, 52),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Brand.buttonRadius)),
          textStyle: Brand.text(15, weight: FontWeight.w600),
        ),
        child: Text(label, textAlign: TextAlign.center),
      );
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
              Semantics(
                header: true,
                child: Text(title,
                    textAlign: TextAlign.center,
                    style: Brand.title(22, color: titleColor)),
              ),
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
