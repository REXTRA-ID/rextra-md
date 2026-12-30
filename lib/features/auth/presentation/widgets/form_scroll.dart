import 'package:flutter/material.dart';

/// Isi formulir yang bisa digulir. Berbeda dengan ListView, semua kolom tetap
/// dibangun walau di luar layar, sehingga `Form` memeriksa semuanya.
class FormScroll extends StatelessWidget {
  const FormScroll({super.key, required this.padding, required this.children});
  final EdgeInsets padding;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: padding,
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );
}

/// Memeriksa formulir. Kalau ada yang salah, layar digulir ke kolom salah
/// yang pertama supaya pesannya terlihat, lalu mengembalikan false.
bool validateAndReveal(GlobalKey<FormState> formKey) {
  final wrong = formKey.currentState!.validateGranularly();
  if (wrong.isEmpty) return true;
  final field = wrong.first.context;
  Scrollable.ensureVisible(field,
      alignment: 0.2,
      duration: Duration(
          milliseconds: MediaQuery.disableAnimationsOf(field) ? 0 : 260));
  return false;
}
