import 'package:flutter/material.dart';

import '../../features/auth/presentation/widgets/auth_kit.dart';

/// Pilihan berbentuk chip untuk filter dan pilihan singkat (mis. filter
/// kegiatan Eksplorasi, kategori promo).
class OptionChip extends StatelessWidget {
  const OptionChip(
      {super.key,
      required this.label,
      required this.selected,
      required this.onSelected});
  final String label;
  final bool selected;
  final VoidCallback? onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: onSelected == null ? null : (_) => onSelected!(),
      labelStyle: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: selected ? AuthColors.blue : AuthColors.body),
      selectedColor: const Color(0xFFE8F0FF),
      backgroundColor: Colors.white,
      side: BorderSide(color: selected ? AuthColors.blue : AuthColors.line),
      shape: const StadiumBorder(),
      showCheckmark: false,
    );
  }
}
