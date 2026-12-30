import 'package:flutter/material.dart';

import '../../core/brand/brand.dart';
import '../auth/presentation/widgets/auth_kit.dart';

/// Pilihan tunggal berupa kartu, dengan pesan galat di bawahnya seperti
/// kolom isian lain.
class StudyChoice<T extends Object> extends StatelessWidget {
  const StudyChoice(
      {super.key,
      required this.label,
      required this.options,
      required this.value,
      required this.onChanged,
      required this.error,
      this.enabled = true});

  final String label;

  /// (nilai, judul, keterangan)
  final List<(T, String, String)> options;
  final T? value;
  final ValueChanged<T> onChanged;
  final String error;
  final bool enabled;

  @override
  Widget build(BuildContext context) => FormField<T>(
        initialValue: value,
        validator: (v) => v == null ? error : null,
        builder: (field) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AuthLabel(label),
              RadioGroup<T>(
                groupValue: field.value,
                onChanged: (v) {
                  if (v == null || !enabled) return;
                  field.didChange(v);
                  onChanged(v);
                },
                child: Column(
                  children: [
                    for (final (option, title, note) in options)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color:
                              field.value == option ? Brand.tint : Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(Brand.fieldRadius),
                            side: BorderSide(
                                color: field.value == option
                                    ? AuthColors.blue
                                    : field.hasError
                                        ? AuthColors.error
                                        : AuthColors.line,
                                width: field.value == option ? 1.5 : 1),
                          ),
                          child: RadioListTile<T>(
                            value: option,
                            enabled: enabled,
                            activeColor: AuthColors.blue,
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 6),
                            shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(Brand.fieldRadius)),
                            title: Text(title,
                                style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AuthColors.ink)),
                            subtitle: Text(note,
                                style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 12,
                                    color: AuthColors.body)),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (field.hasError)
                Padding(
                  padding: const EdgeInsets.only(left: 14, bottom: 8),
                  child: Text(field.errorText!,
                      style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: AuthColors.error)),
                ),
            ],
          ),
        ),
      );
}
