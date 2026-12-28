import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../auth/presentation/widgets/auth_kit.dart';
import '../data/checkout_repository.dart';
import 'payment_method_widgets.dart';

const _text = TextStyle(fontFamily: 'Poppins', color: AuthColors.ink);

/// Panjang "Alasan lain" (UX Rextra Club, bottom sheet pembatalan).
const _noteMin = 5, _noteMax = 120;

/// Pembatalan tagihan dua tahap (UX Rextra Club, bagian 11): konfirmasi,
/// lalu pilih alasan. [cancel] mengirim alasannya; true bila berhasil.
/// Mengembalikan true bila tagihan dibatalkan.
Future<bool> showCancelPaymentSheet(BuildContext context,
    {required Future<bool> Function(CancelReason reason, String? note)
        cancel}) async {
  final done = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => _CancelSheet(cancel: cancel),
  );
  return done == true;
}

class _CancelSheet extends StatefulWidget {
  const _CancelSheet({required this.cancel});
  final Future<bool> Function(CancelReason, String?) cancel;

  @override
  State<_CancelSheet> createState() => _CancelSheetState();
}

class _CancelSheetState extends State<_CancelSheet> {
  bool _choosing = false;
  CancelReason? _reason;
  final _note = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _note.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool get _ready =>
      _reason != null &&
      (_reason != CancelReason.other || _note.text.trim().length >= _noteMin);

  Future<void> _submit() async {
    final r = _reason;
    if (r == null || !_ready || _sending) return;
    setState(() => _sending = true);
    final ok = await widget.cancel(
        r, r == CancelReason.other ? _note.text.trim() : null);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() => _sending = false);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Gagal membatalkan transaksi. Coba lagi.')));
  }

  Widget _header(String title) => Row(
        children: [
          Expanded(
            child: Text(title,
                style:
                    _text.copyWith(fontSize: 18, fontWeight: FontWeight.w700)),
          ),
          IconButton(
            tooltip: 'Tutup',
            onPressed: _sending ? null : () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close),
          ),
        ],
      );

  static final _secondary = OutlinedButton.styleFrom(
    foregroundColor: AuthColors.ink,
    side: const BorderSide(color: AuthColors.line),
    minimumSize: const Size.fromHeight(48),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    textStyle: const TextStyle(
        fontFamily: 'Poppins', fontSize: 15, fontWeight: FontWeight.w600),
  );

  List<Widget> _confirm() => [
        _header('Batalkan transaksi?'),
        Text(
            'Transaksi ini akan dibatalkan dan tidak dapat dilanjutkan. Jika '
            'kamu tetap ingin membayar, silakan lanjutkan proses pembayaran.',
            style: _text.copyWith(fontSize: 14, color: AuthColors.body)),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () => setState(() => _choosing = true),
          style: clubButtonStyle(height: 48),
          child: const Text('Pilih alasan pembatalan'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          style: _secondary,
          child: const Text('Lanjutkan pembayaran'),
        ),
      ];

  List<Widget> _choose() => [
        _header('Pilih alasan pembatalan'),
        Text('Bantu kami memahami alasan kamu agar layanan kami lebih baik.',
            style: _text.copyWith(fontSize: 13, color: AuthColors.body)),
        const SizedBox(height: 8),
        RadioGroup<CancelReason>(
          groupValue: _reason,
          onChanged: (r) {
            if (!_sending) setState(() => _reason = r);
          },
          child: Column(
            children: [
              for (final r in CancelReason.values)
                RadioListTile<CancelReason>(
                  value: r,
                  enabled: !_sending,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(r.label, style: _text.copyWith(fontSize: 14)),
                ),
            ],
          ),
        ),
        if (_reason == CancelReason.other) ...[
          const SizedBox(height: 4),
          Text('Tulis alasan',
              style: _text.copyWith(fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          TextField(
            key: const Key('cancel-note'),
            controller: _note,
            enabled: !_sending,
            maxLines: 2,
            inputFormatters: [LengthLimitingTextInputFormatter(_noteMax)],
            style: _text.copyWith(fontSize: 14),
            decoration: authInputDecoration(
                    'Contoh: ingin bayar nanti, salah pilih durasi, dll.')
                .copyWith(
              helperText: 'Minimal $_noteMin karakter',
              counterText: '${_note.text.length}/$_noteMax',
            ),
          ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _ready && !_sending ? _submit : null,
          style: clubButtonStyle(color: dangerRed, height: 48),
          child: _sending
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                      strokeWidth: 2.5, color: AuthColors.body))
              : const Text('Konfirmasi pembatalan'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _sending ? null : () => setState(() => _choosing = false),
          style: _secondary,
          child: const Text('Kembali'),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            20, 12, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _choosing ? _choose() : _confirm(),
        ),
      ),
    );
  }
}
