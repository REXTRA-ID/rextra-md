import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/brand/brand.dart';
import '../../../../core/brand/brand_widgets.dart';
import '../../../../core/utils/nav_utils.dart';
import '../../../../core/widgets/select_fields.dart';
import '../../../auth/presentation/widgets/auth_kit.dart';
import '../../domain/education_models.dart';

/// Halaman Jejak Studi: kepala biru dengan Rexi, isi di lembar terang.
class JsPage extends StatelessWidget {
  const JsPage({
    super.key,
    required this.heading,
    this.message,
    this.pose = RexiPose.wisuda,
    this.fallback = '/jejak-studi',
    this.bottom,
    required this.child,
  });
  final String heading;
  final String? message;
  final RexiPose pose;
  final String fallback;
  final Widget? bottom;
  final Widget child;

  @override
  Widget build(BuildContext context) => BrandHeroPage(
        title: 'Jejak Studi',
        heading: heading,
        message: message,
        pose: pose,
        onBack: () => popOrGo(context, fallback),
        bottom: bottom,
        child: child,
      );
}

/// Judul bagian di dalam halaman.
class JsSection extends StatelessWidget {
  const JsSection(this.text, {super.key, this.top = 28});
  final String text;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: top, bottom: 14),
        child:
            Semantics(header: true, child: Text(text, style: Brand.title(17))),
      );
}

/// Dialog Jejak Studi: judul, isi yang bisa digulir, lalu aksi bertumpuk.
class JsDialog extends StatelessWidget {
  const JsDialog({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                  header: true, child: Text(title, style: Brand.title(19))),
              const SizedBox(height: 10),
              ...children,
            ],
          ),
        ),
      );
}

/// Tombol untuk tindakan yang tidak bisa dikembalikan.
final jsDangerStyle = FilledButton.styleFrom(
  backgroundColor: AuthColors.error,
  foregroundColor: Colors.white,
  disabledBackgroundColor: Brand.line,
  disabledForegroundColor: Brand.body,
  minimumSize: const Size(double.infinity, 52),
  shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Brand.buttonRadius)),
  textStyle: Brand.text(15, weight: FontWeight.w600),
);

/// Label, isian, lalu pesan salah atau keterangan.
class JsField extends StatelessWidget {
  final String label;
  final Widget child;
  final String? error;
  final String? helper;

  const JsField({
    super.key,
    required this.label,
    required this.child,
    this.error,
    this.helper,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthLabel(label),
          child,
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(Icons.error_outline_rounded,
                        size: 16, color: AuthColors.error),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(error!,
                        style: Brand.text(12.5, color: AuthColors.error)),
                  ),
                ],
              ),
            )
          else if (helper != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(helper!, style: Brand.text(12.5)),
            ),
        ],
      ),
    );
  }
}

/// Menggulir ke [JsField] salah yang pertama setelah pesannya tampil.
void revealFirstError(BuildContext context) =>
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      Element? first;
      void visit(Element e) {
        if (first != null) return;
        final w = e.widget;
        if (w is JsField && w.error != null) {
          first = e;
        } else {
          e.visitChildElements(visit);
        }
      }

      context.visitChildElements(visit);
      if (first == null) return;
      Scrollable.ensureVisible(first!,
          alignment: 0.1,
          duration: Duration(
              milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 260));
    });

InputDecoration _decoration(String hint, bool hasError, {Widget? suffixIcon}) {
  final d = authInputDecoration(hint, suffixIcon: suffixIcon);
  return hasError
      ? d.copyWith(
          enabledBorder: d.errorBorder, focusedBorder: d.focusedErrorBorder)
      : d;
}

class JsTextField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final bool hasError;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;

  const JsTextField({
    super.key,
    required this.controller,
    required this.hint,
    this.hasError = false,
    this.keyboardType,
    this.inputFormatters,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        onChanged: onChanged,
        style: selectValueStyle,
        decoration: _decoration(hint, hasError),
      );
}

/// Dropdown yang membuka daftar pilihan di bawah isiannya.
class JsSelectField<T> extends StatefulWidget {
  final T? value;
  final List<T> options;
  final String Function(T) labelOf;
  final String hint;
  final bool hasError;
  final ValueChanged<T> onChanged;

  const JsSelectField({
    super.key,
    required this.value,
    required this.options,
    required this.labelOf,
    required this.hint,
    required this.onChanged,
    this.hasError = false,
  });

  @override
  State<JsSelectField<T>> createState() => _JsSelectFieldState<T>();
}

class _JsSelectFieldState<T> extends State<JsSelectField<T>> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final v = widget.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SelectFieldBox(
          open: _open,
          hasError: widget.hasError,
          onTap: () {
            FocusScope.of(context).unfocus();
            setState(() => _open = !_open);
          },
          child: Text(v == null ? widget.hint : widget.labelOf(v),
              style: v == null ? selectHintStyle : selectValueStyle),
        ),
        if (_open)
          SelectOptionsPanel(children: [
            for (final o in widget.options)
              SelectOptionRow(
                label: widget.labelOf(o),
                selected: o == v,
                trailingCheck: true,
                onTap: () {
                  setState(() => _open = false);
                  widget.onChanged(o);
                },
              ),
          ]),
      ],
    );
  }
}

/// Field teks dengan saran di bawahnya ("Cari dan pilih ..."). Teks bebas
/// tetap diterima karena belum ada data master kampus/negara dari backend.
class JsSuggestField extends StatefulWidget {
  final TextEditingController controller;
  final String hint;
  final List<String> suggestions;
  final bool hasError;

  const JsSuggestField({
    super.key,
    required this.controller,
    required this.hint,
    required this.suggestions,
    this.hasError = false,
  });

  @override
  State<JsSuggestField> createState() => _JsSuggestFieldState();
}

class _JsSuggestFieldState extends State<JsSuggestField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.controller.text.trim().toLowerCase();
    final matches = widget.suggestions
        .where((s) => q.isEmpty || s.toLowerCase().contains(q))
        .take(5)
        .toList();
    final showList = _focus.hasFocus && matches.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: widget.controller,
          focusNode: _focus,
          onChanged: (_) => setState(() {}),
          style: selectValueStyle,
          decoration: _decoration(widget.hint, widget.hasError,
              suffixIcon: Icon(
                  showList
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: Brand.ink)),
        ),
        if (showList)
          // Di web/desktop TextField melepas fokus saat mouse ditekan di luar
          // dirinya; tanpa region ini daftar tertutup sebelum klik selesai,
          // sehingga pilihan tidak pernah terisi.
          TextFieldTapRegion(
            child: SelectOptionsPanel(children: [
              for (final s in matches)
                SelectOptionRow(
                  label: s,
                  selected: s == widget.controller.text,
                  trailingCheck: true,
                  onTap: () {
                    widget.controller.text = s;
                    _focus.unfocus();
                  },
                ),
            ]),
          ),
      ],
    );
  }
}

/// Picker bulan dan tahun yang terbuka di bawah isiannya.
class JsMonthField extends StatefulWidget {
  final MonthYear? value;
  final String hint;
  final bool hasError;
  final bool enabled;
  final ValueChanged<MonthYear> onChanged;

  const JsMonthField({
    super.key,
    required this.value,
    required this.hint,
    required this.onChanged,
    this.hasError = false,
    this.enabled = true,
  });

  @override
  State<JsMonthField> createState() => _JsMonthFieldState();
}

class _JsMonthFieldState extends State<JsMonthField> {
  bool _open = false;
  late int _year = widget.value?.year ?? DateTime.now().year;

  @override
  Widget build(BuildContext context) {
    final v = widget.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SelectFieldBox(
          open: _open,
          hasError: widget.hasError,
          icon: Icons.calendar_today_outlined,
          onTap: widget.enabled
              ? () {
                  FocusScope.of(context).unfocus();
                  setState(() {
                    _open = !_open;
                    _year = widget.value?.year ?? _year;
                  });
                }
              : null,
          child: Text(v?.label ?? widget.hint,
              style: v == null ? selectHintStyle : selectValueStyle),
        ),
        if (_open)
          SelectOptionsPanel(children: [
            Row(
              children: [
                _arrow(Icons.chevron_left, 'Tahun sebelumnya', -1),
                Expanded(
                  child: Text('$_year',
                      textAlign: TextAlign.center, style: Brand.title(17)),
                ),
                _arrow(Icons.chevron_right, 'Tahun berikutnya', 1),
              ],
            ),
            GridView(
              padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisExtent: MediaQuery.textScalerOf(context)
                    .scale(44)
                    .clamp(44, 64)
                    .toDouble(),
                mainAxisSpacing: 6,
                crossAxisSpacing: 8,
              ),
              children: [
                for (var m = 1; m <= 12; m++)
                  _month(m, v == MonthYear(_year, m)),
              ],
            ),
          ]),
      ],
    );
  }

  Widget _arrow(IconData icon, String tooltip, int by) => IconButton(
        tooltip: tooltip,
        icon: Icon(icon, color: Brand.blue),
        onPressed: () => setState(() => _year += by),
      );

  Widget _month(int m, bool selected) => Semantics(
        button: true,
        selected: selected,
        label: '${MonthYear.monthNames[m - 1]} $_year',
        excludeSemantics: true,
        child: Material(
          color: selected ? Brand.blue : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              setState(() => _open = false);
              widget.onChanged(MonthYear(_year, m));
            },
            child: Center(
              child: Text(MonthYear.monthShort[m - 1],
                  style: Brand.text(14,
                      color: selected ? Colors.white : Brand.ink,
                      weight: selected ? FontWeight.w600 : FontWeight.w400)),
            ),
          ),
        ),
      );
}

/// Filter input IPK: angka dengan maksimal satu pemisah desimal.
final gpaInputFormatters = <TextInputFormatter>[
  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
  LengthLimitingTextInputFormatter(4),
];

final digitsOnly = <TextInputFormatter>[
  FilteringTextInputFormatter.digitsOnly,
  LengthLimitingTextInputFormatter(2),
];

/// Daftar saran (belum ada data master dari backend).
const kUniversitySuggestions = [
  'Universitas Indonesia',
  'Universitas Gadjah Mada',
  'Institut Teknologi Bandung',
  'Institut Teknologi Sepuluh Nopember',
  'Universitas Airlangga',
  'Universitas Brawijaya',
  'Universitas Diponegoro',
  'Universitas Padjadjaran',
  'Institut Pertanian Bogor',
  'Universitas Negeri Surabaya',
  'Universitas Telkom',
  'Universitas Bina Nusantara',
];

const kCountrySuggestions = [
  'Korea Selatan',
  'Jepang',
  'China',
  'Taiwan',
  'Singapura',
  'Malaysia',
  'Thailand',
  'Australia',
  'Belanda',
  'Jerman',
  'Prancis',
  'Inggris',
  'Amerika Serikat',
  'Kanada',
  'Turki',
];
