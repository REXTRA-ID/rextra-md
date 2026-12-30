import 'package:flutter/material.dart';

import '../../features/auth/presentation/widgets/auth_kit.dart';
import '../brand/brand.dart';

/// Kotak kolom yang bisa diketuk untuk membuka daftar pilihan tepat di
/// bawahnya (gaya desain REXTRA NEW 2025).
class _SelectBox extends StatelessWidget {
  const _SelectBox({
    required this.fieldKey,
    required this.open,
    required this.hasError,
    required this.onTap,
    required this.child,
  });

  final Key? fieldKey;
  final bool open;
  final bool hasError;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final color = hasError
        ? AuthColors.error
        : open
            ? AuthColors.blue
            : AuthColors.line;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Brand.fieldRadius),
        side: BorderSide(color: color, width: open || hasError ? 1.5 : 1),
      ),
      child: InkWell(
        key: fieldKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(Brand.fieldRadius),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 50),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
            child: Row(
              children: [
                Expanded(child: child),
                Icon(
                  open
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: AuthColors.ink,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OptionsPanel extends StatelessWidget {
  const _OptionsPanel({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(Brand.fieldRadius),
        border: Border.all(color: AuthColors.line),
        boxShadow: const [
          BoxShadow(
              color: Color(0x14102A5C), blurRadius: 14, offset: Offset(0, 6)),
        ],
      ),
      child: Column(children: children),
    );
  }
}

Widget _errorText(String? error) => error == null
    ? const SizedBox.shrink()
    : Padding(
        padding: const EdgeInsets.only(top: 6, left: 4),
        child: Text(error,
            style: const TextStyle(
                fontFamily: 'Poppins', fontSize: 12, color: AuthColors.error)),
      );

const _valueStyle =
    TextStyle(fontFamily: 'Poppins', fontSize: 14, color: AuthColors.ink);
const _hintStyle =
    TextStyle(fontFamily: 'Poppins', fontSize: 14, color: AuthColors.hint);

/// Pilih satu, daftar terbuka di bawah kolom dengan tanda centang.
class InlineSelectField<T> extends FormField<T> {
  InlineSelectField({
    super.key,
    Key? fieldKey,
    required List<T> options,
    required String Function(T) labelOf,
    required String hint,
    T? initialValue,
    ValueChanged<T>? onChanged,
    String? requiredMessage,
    bool enabled = true,
  }) : super(
          initialValue: initialValue,
          validator: (v) => v == null ? requiredMessage : null,
          builder: (state) => _InlineSelect<T>(
            state: state,
            fieldKey: fieldKey,
            options: options,
            labelOf: labelOf,
            hint: hint,
            onChanged: onChanged,
            enabled: enabled,
          ),
        );
}

class _InlineSelect<T> extends StatefulWidget {
  const _InlineSelect({
    required this.state,
    required this.fieldKey,
    required this.options,
    required this.labelOf,
    required this.hint,
    required this.onChanged,
    required this.enabled,
  });

  final FormFieldState<T> state;
  final Key? fieldKey;
  final List<T> options;
  final String Function(T) labelOf;
  final String hint;
  final ValueChanged<T>? onChanged;
  final bool enabled;

  @override
  State<_InlineSelect<T>> createState() => _InlineSelectState<T>();
}

class _InlineSelectState<T> extends State<_InlineSelect<T>> {
  bool open = false;

  @override
  Widget build(BuildContext context) {
    final value = widget.state.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SelectBox(
          fieldKey: widget.fieldKey,
          open: open,
          hasError: widget.state.hasError,
          onTap: widget.enabled ? () => setState(() => open = !open) : null,
          child: Text(
            value == null ? widget.hint : widget.labelOf(value),
            style: value == null ? _hintStyle : _valueStyle,
          ),
        ),
        if (open)
          _OptionsPanel(children: [
            for (final o in widget.options)
              _OptionRow(
                label: widget.labelOf(o),
                selected: o == value,
                trailingCheck: true,
                onTap: () {
                  widget.state.didChange(o);
                  widget.onChanged?.call(o);
                  setState(() => open = false);
                },
              ),
          ]),
        _errorText(widget.state.errorText),
      ],
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.label,
    required this.selected,
    required this.onTap,
    this.trailingCheck = false,
  });

  final String label;
  final bool selected;
  final bool trailingCheck;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected && trailingCheck
          ? const Color(0xFFF3F5F8)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Semantics(
          selected: selected,
          button: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
            child: Row(
              children: [
                if (!trailingCheck) ...[
                  Icon(
                    selected
                        ? Icons.check_box_rounded
                        : Icons.check_box_outline_blank_rounded,
                    size: 22,
                    color: selected ? AuthColors.blue : const Color(0xFFB8BEC7),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(child: Text(label, style: _valueStyle)),
                if (trailingCheck && selected)
                  const Icon(Icons.check_rounded,
                      size: 20, color: AuthColors.ink),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Pilih banyak: pilihan tampil sebagai chip di kolom, daftar centang di
/// bawahnya. Nilai yang tidak ada di [options] (mis. dari Kenali Diri)
/// tetap ditampilkan dan bisa dihapus.
class ChipMultiSelectField extends FormField<List<String>> {
  ChipMultiSelectField({
    super.key,
    Key? fieldKey,
    required List<String> options,
    required String hint,
    List<String> initialValue = const [],
    ValueChanged<List<String>>? onChanged,
    String? requiredMessage,
    int maxItems = 10,
    bool enabled = true,
  }) : super(
          initialValue: initialValue,
          validator: (v) => requiredMessage != null && (v == null || v.isEmpty)
              ? requiredMessage
              : null,
          builder: (state) => _ChipMultiSelect(
            state: state,
            fieldKey: fieldKey,
            options: options,
            hint: hint,
            onChanged: onChanged,
            maxItems: maxItems,
            enabled: enabled,
          ),
        );
}

class _ChipMultiSelect extends StatefulWidget {
  const _ChipMultiSelect({
    required this.state,
    required this.fieldKey,
    required this.options,
    required this.hint,
    required this.onChanged,
    required this.maxItems,
    required this.enabled,
  });

  final FormFieldState<List<String>> state;
  final Key? fieldKey;
  final List<String> options;
  final String hint;
  final ValueChanged<List<String>>? onChanged;
  final int maxItems;
  final bool enabled;

  @override
  State<_ChipMultiSelect> createState() => _ChipMultiSelectState();
}

class _ChipMultiSelectState extends State<_ChipMultiSelect> {
  /// Daftar yang lebih panjang dari ini mendapat kolom pencarian dan tinggi
  /// tetap, supaya isian di bawahnya tetap dekat.
  static const _longList = 15;

  bool open = false;
  String query = '';

  List<String> get _value => widget.state.value ?? const [];

  void _set(List<String> next) {
    widget.state.didChange(next);
    widget.onChanged?.call(next);
  }

  void _toggle(String o) {
    final v = [..._value];
    if (v.contains(o)) {
      v.remove(o);
    } else {
      if (v.length >= widget.maxItems) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Maksimal ${widget.maxItems} pilihan')));
        return;
      }
      v.add(o);
    }
    _set(v);
  }

  @override
  Widget build(BuildContext context) {
    final extra = _value.where((v) => !widget.options.contains(v));
    final all = [...extra, ...widget.options];
    final long = widget.options.length > _longList;
    final q = query.trim().toLowerCase();
    final rows = [
      for (final o in all)
        if (!long || o.toLowerCase().contains(q))
          _OptionRow(
            label: o,
            selected: _value.contains(o),
            onTap: () => _toggle(o),
          ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SelectBox(
          fieldKey: widget.fieldKey,
          open: open,
          hasError: widget.state.hasError,
          onTap: widget.enabled
              ? () => setState(() {
                    open = !open;
                    query = '';
                  })
              : null,
          child: _value.isEmpty
              ? Text(widget.hint, style: _hintStyle)
              : Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final v in _value)
                      InputChip(
                        label: Text(v),
                        labelStyle: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12.5,
                            color: AuthColors.ink),
                        backgroundColor: const Color(0xFFF3F5F8),
                        side: const BorderSide(color: Color(0xFFD5DAE1)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6)),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        deleteIcon: const Icon(Icons.close_rounded, size: 14),
                        deleteButtonTooltipMessage: 'Hapus $v',
                        onDeleted: widget.enabled
                            ? () => _set([..._value]..remove(v))
                            : null,
                      ),
                  ],
                ),
        ),
        if (open)
          _OptionsPanel(
              children: long
                  ? [
                      TextField(
                        onChanged: (v) => setState(() => query = v),
                        textInputAction: TextInputAction.search,
                        style: _valueStyle,
                        decoration: authInputDecoration('Cari pilihan',
                            suffixIcon: const Icon(Icons.search_rounded,
                                color: AuthColors.ink)),
                      ),
                      const SizedBox(height: 4),
                      if (rows.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(12),
                          child: Text('Tidak ada pilihan yang cocok',
                              style: _valueStyle),
                        )
                      else
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 280),
                          child: SingleChildScrollView(
                              child: Column(children: rows)),
                        ),
                    ]
                  : rows),
        _errorText(widget.state.errorText),
      ],
    );
  }
}
