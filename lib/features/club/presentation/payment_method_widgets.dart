import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/rupiah.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../data/checkout_repository.dart';
import 'service_fee.dart';

const _text = TextStyle(fontFamily: 'Poppins', color: AuthColors.ink);

/// Metode pembayaran yang dipilih dan nomor HP OVO, dipakai bersama oleh
/// checkout paket dan pembelian token.
mixin PaymentMethodState<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  PaymentChannel? channel;
  final phone = TextEditingController();
  String? phoneError;
  bool _phoneAsked = false;

  @override
  void dispose() {
    phone.dispose();
    super.dispose();
  }

  void selectChannel(PaymentChannel c) {
    setState(() => channel = c);
    if (c.needsPhone) _prefillPhone();
  }

  /// Sekali saja, dan tidak menimpa nomor yang sudah diketik.
  Future<void> _prefillPhone() async {
    if (_phoneAsked) return;
    _phoneAsked = true;
    final p = await ref.read(checkoutRepositoryProvider).profilePhone();
    if (mounted && p != null && phone.text.isEmpty) phone.text = p;
  }

  void onPhoneChanged(String _) {
    if (phoneError != null) setState(() => phoneError = null);
  }

  /// Nomor untuk tagihan (+62...), null bila metode ini tidak butuh nomor.
  /// Bila nomornya tidak valid, pesan di isian diisi dan hasilnya false.
  ({bool ok, String? phone}) checkPhone() {
    final c = channel;
    if (c == null || !c.needsPhone) return (ok: true, phone: null);
    final p = normalizePhone(phone.text);
    if (p == null) {
      setState(() => phoneError = phone.text.trim().isEmpty
          ? 'Masukkan nomor HP, contoh 081234567890'
          : 'Nomor HP tidak valid, contoh 081234567890');
      return (ok: false, phone: null);
    }
    return (ok: true, phone: p);
  }
}

/// Daftar metode dari server (dengan muat ulang bila gagal) dan, untuk OVO,
/// isian nomor HP.
class PaymentMethodPicker extends ConsumerWidget {
  const PaymentMethodPicker(
      {super.key,
      required this.total,
      required this.selected,
      required this.onSelect,
      required this.phone,
      required this.phoneError,
      required this.onPhoneChanged});

  /// Total tagihan sebelum biaya admin, untuk batas nominal tiap metode.
  final int total;
  final PaymentChannel? selected;
  final ValueChanged<PaymentChannel> onSelect;
  final TextEditingController phone;
  final String? phoneError;
  final ValueChanged<String> onPhoneChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final channels = ref.watch(paymentChannelsProvider);
    final c = selected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Metode Pembayaran',
            style: _text.copyWith(fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        switch (channels) {
          AsyncData(value: final List<PaymentChannel> list)
              when list.isNotEmpty =>
            _Channels(
                channels: list,
                total: total,
                selected: selected,
                onSelect: onSelect),
          AsyncData(value: final List<PaymentChannel> _) => Text(
              'Metode pembayaran belum tersedia.',
              style: _text.copyWith(fontSize: 14, color: AuthColors.body)),
          AsyncLoading() => const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator())),
          _ => Row(
              children: [
                Expanded(
                  child: Text('Metode pembayaran gagal dimuat.',
                      style: _text.copyWith(fontSize: 14)),
                ),
                TextButton(
                    onPressed: () => ref.invalidate(paymentChannelsProvider),
                    child: const Text('Coba lagi')),
              ],
            ),
        },
        if (c != null && c.needsPhone) ...[
          const SizedBox(height: 16),
          _PhoneField(
            channelName: c.name,
            controller: phone,
            error: phoneError,
            onChanged: onPhoneChanged,
          ),
        ],
      ],
    );
  }
}

/// Biaya admin yang sama untuk semua metode bisa ditampilkan sebelum metode
/// dipilih.
int adminFeeFor(WidgetRef ref, PaymentChannel? selected) {
  final fees = {
    ...?ref.watch(paymentChannelsProvider).valueOrNull?.map((c) => c.adminFee)
  };
  return selected?.adminFee ?? (fees.length == 1 ? fees.first : 0);
}

class _Channels extends StatelessWidget {
  const _Channels(
      {required this.channels,
      required this.total,
      required this.selected,
      required this.onSelect});
  final List<PaymentChannel> channels;
  final int total;
  final PaymentChannel? selected;
  final ValueChanged<PaymentChannel> onSelect;

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<PaymentChannel>>{};
    for (final c in channels) {
      groups.putIfAbsent(c.group, () => []).add(c);
    }
    return RadioGroup<String>(
      groupValue: selected?.code,
      onChanged: (code) => onSelect(channels.firstWhere((c) => c.code == code)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final g in groups.entries) ...[
            // QRIS berdiri sendiri: judul grup sama dengan namanya.
            if (g.key.isNotEmpty &&
                !(g.value.length == 1 && g.value.first.name == g.key))
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 6),
                child: Text(g.key,
                    style: _text.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AuthColors.body)),
              ),
            for (final c in g.value)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                        color: selected?.code == c.code
                            ? AuthColors.blue
                            : AuthColors.line,
                        width: selected?.code == c.code ? 1.5 : 1),
                  ),
                  child: RadioListTile<String>(
                    value: c.code,
                    enabled: c.allows(total + c.adminFee),
                    activeColor: AuthColors.blue,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    title: Text(c.name,
                        style: _text.copyWith(
                            fontSize: 14, fontWeight: FontWeight.w600)),
                    subtitle: Text(
                        !c.allows(total + c.adminFee)
                            ? 'Hanya untuk ${rupiah(c.minAmount)} sampai '
                                '${rupiah(c.maxAmount)}'
                            : c.adminFee > 0
                                ? 'Biaya layanan ${rupiah(c.adminFee)}'
                                : 'Tanpa biaya layanan',
                        style: _text.copyWith(
                            fontSize: 12, color: AuthColors.body)),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Rincian harga, total, dan tombol Bayar di bawah layar.
/// Tombol utama halaman Club: biru, dan abu-abu yang tetap terbaca saat
/// nonaktif. [color] untuk aksi lain, mis. merah untuk membatalkan.
ButtonStyle clubButtonStyle(
        {Color color = AuthColors.blue, double height = 50}) =>
    FilledButton.styleFrom(
      backgroundColor: color,
      foregroundColor: Colors.white,
      disabledBackgroundColor: const Color(0xFFE4E7EE),
      disabledForegroundColor: AuthColors.body,
      minimumSize: Size.fromHeight(height),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      textStyle: TextStyle(
          fontFamily: 'Poppins',
          fontSize: height < 44 ? 13 : 15,
          fontWeight: FontWeight.w600),
    );

const _saveGreen = Color(0xFF17803D);

/// Merah aksi membatalkan; lebih gelap dari AuthColors.error agar teks
/// putih di atasnya tetap terbaca (kontras di atas 4,5:1).
const dangerRed = Color(0xFFC62828);

class PaymentTotalBar extends StatelessWidget {
  const PaymentTotalBar(
      {super.key,
      required this.lines,
      required this.total,
      required this.fee,
      required this.paying,
      required this.onPay,
      this.saving = 0,
      this.busy = false});

  /// Baris rincian sebelum biaya admin, mis. ('Harga paket', 'Rp30.000').
  /// Nilai yang diawali "−" adalah potongan dan ditulis hijau.
  final List<(String, String)> lines;

  /// Potongan promo dan kredit; bila ada, tampil "Kamu hemat ...".
  final int saving;

  /// Total sedang dihitung ulang: nominal belum pasti.
  final bool busy;

  /// Total sebelum biaya admin.
  final int total;

  /// Biaya admin metode terpilih; tidak ditampilkan bila 0.
  final int fee;
  final bool paying;
  final VoidCallback? onPay;

  @override
  Widget build(BuildContext context) {
    Widget row(String label, String value, {bool bold = false, Widget? name}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: [
              Expanded(
                child: name ??
                    Text(label,
                        style: _text.copyWith(
                            fontSize: bold ? 15 : 13,
                            fontWeight:
                                bold ? FontWeight.w700 : FontWeight.w400,
                            color: bold ? AuthColors.ink : AuthColors.body)),
              ),
              Text(value,
                  style: _text.copyWith(
                      fontSize: bold ? 16 : 13,
                      fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                      color: value.startsWith('−') ? _saveGreen : null)),
            ],
          ),
        );
    return Container(
      padding: EdgeInsets.fromLTRB(
          16, 14, 16, 14 + MediaQuery.paddingOf(context).bottom),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AuthColors.line)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (saving > 0 && !busy)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFE9F7EE),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text('Kamu hemat ${rupiah(saving)} di transaksi ini',
                  style: _text.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _saveGreen)),
            ),
          for (final (label, value) in lines) row(label, value),
          if (fee > 0) row('', rupiah(fee), name: ServiceFeeLabel(fee: fee)),
          busy
              ? row('Total', 'Menghitung…', bold: true)
              : row('Total', rupiah(total + fee), bold: true),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: busy ? null : onPay,
            style: clubButtonStyle(),
            child: paying
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.5, color: AuthColors.body),
                  )
                : const Text('Bayar'),
          ),
        ],
      ),
    );
  }
}

/// Nomor HP e-wallet yang menerima tagihan (OVO). Format apa pun yang biasa
/// diketik diterima; aplikasi menormalkannya ke +62.
class _PhoneField extends StatelessWidget {
  const _PhoneField(
      {required this.channelName,
      required this.controller,
      required this.error,
      required this.onChanged});
  final String channelName;
  final TextEditingController controller;
  final String? error;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthLabel('Nomor HP $channelName'),
          TextField(
            controller: controller,
            onChanged: onChanged,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber],
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s-]')),
            ],
            style: _text.copyWith(fontSize: 15),
            decoration: authInputDecoration('Contoh: 081234567890').copyWith(
              errorText: error,
              helperText:
                  'Tagihan dikirim ke aplikasi $channelName dengan nomor ini.',
              helperStyle: const TextStyle(
                  fontFamily: 'Poppins', fontSize: 12, color: AuthColors.body),
              helperMaxLines: 2,
              errorMaxLines: 2,
            ),
          ),
        ],
      );
}

/// Setelah tagihan dibuat: buka halaman pembayaran, atau tawarkan pembayaran
/// yang belum selesai. [purchase] melengkapi kalimat "sebelum membeli ...".
Future<void> openCheckoutResult(BuildContext context, CheckoutResult result,
    {required String purchase}) async {
  switch (result) {
    case CheckoutStarted(:final transactionId):
      context.pushReplacement('/club/payment/$transactionId');
    case CheckoutPending(:final transactionId):
      final open = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Pembayaran sebelumnya belum selesai'),
          content: Text('Kamu masih punya pembayaran yang belum selesai. '
              'Selesaikan atau batalkan dulu sebelum membeli $purchase.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Nanti')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Lihat pembayaran')),
          ],
        ),
      );
      if (open == true && context.mounted) {
        context.pushReplacement('/club/payment/$transactionId');
      }
    case CheckoutFailed():
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Tagihan gagal dibuat. Coba lagi sebentar lagi.')));
  }
}
