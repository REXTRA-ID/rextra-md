import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/external_link.dart';
import '../../../core/utils/nav_utils.dart';
import '../../../core/utils/rupiah.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../data/checkout_repository.dart';
import 'service_fee.dart';
import 'transaction_widgets.dart';

const _text = TextStyle(fontFamily: 'Poppins', color: AuthColors.ink);

/// Detail Transaksi (UX Rextra Club 24): informasi transaksi sesuai status,
/// item dan rincian biaya, dan Ulangi Transaksi untuk yang dibatalkan atau
/// gagal.
class TransactionDetailPage extends ConsumerStatefulWidget {
  const TransactionDetailPage({super.key, required this.transactionId});
  final String transactionId;

  @override
  ConsumerState<TransactionDetailPage> createState() =>
      _TransactionDetailPageState();
}

class _TransactionDetailPageState extends ConsumerState<TransactionDetailPage> {
  bool _repeating = false;

  bool _invoicing = false;

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  /// Ulangi Transaksi: isi yang sama dibeli lagi, disesuaikan dengan yang
  /// masih dijual. Tagihan yang masih menunggu dibuka lebih dulu karena
  /// tagihan baru belum bisa dibuat.
  Future<void> _repeat() async {
    setState(() => _repeating = true);
    final order =
        await ref.read(checkoutRepositoryProvider).repeat(widget.transactionId);
    if (!mounted) return;
    setState(() => _repeating = false);
    if (order == null) {
      _say('Transaksi ini belum bisa diulang. Coba lagi nanti.');
      return;
    }
    final waiting = order.pendingId;
    if (waiting != null) {
      _say('Kamu masih punya tagihan yang menunggu pembayaran. '
          'Selesaikan atau batalkan dulu.');
      context.push('/club/payment/$waiting');
      return;
    }
    final notes = [
      if (order.promoExpired) 'Kode promo sebelumnya sudah tidak berlaku.',
      if (!order.bundleAvailable && !order.isTokenTopup)
        'Paket token sebelumnya sudah tidak dijual, jadi tidak ikut dibeli.',
    ];
    if (order.isTokenTopup) {
      final query = {
        if (order.bundleId != null)
          'bundle': order.bundleId!
        else if (order.tokenAmount > 0)
          'amount': '${order.tokenAmount}',
        if (order.promoCode != null) 'promo': order.promoCode!,
      };
      if (notes.isNotEmpty) _say(notes.join(' '));
      context.push(Uri(path: '/token', queryParameters: query).toString());
      return;
    }
    if (!order.planAvailable) {
      _say('Paket sebelumnya sudah tidak tersedia. Pilih paket lain.');
      context.push('/club/plans');
      return;
    }
    if (notes.isNotEmpty) _say(notes.join(' '));
    final query = {
      'plan': order.planId!,
      'duration': order.durationId ?? '',
      if (order.bundleId != null) 'bundle': order.bundleId!,
      if (order.promoCode != null) 'promo': order.promoCode!,
    };
    context
        .push(Uri(path: '/club/checkout', queryParameters: query).toString());
  }

  Future<void> _help() async {
    final ok = await ref.read(openExternalProvider)(
        supportWhatsApp(transactionId: widget.transactionId));
    if (!ok && mounted) {
      _say('WhatsApp tidak bisa dibuka. Hubungi REXTRA di $supportPhone.');
    }
  }

  /// Faktur: unduh PDF (dibuka di browser) atau kirim ke email akun.
  Future<void> _invoice() async {
    final choice = await showModalBottomSheet<_InvoiceChoice>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => const _InvoiceSheet(),
    );
    if (choice == null || !mounted) return;
    final repo = ref.read(checkoutRepositoryProvider);
    setState(() => _invoicing = true);
    if (choice == _InvoiceChoice.download) {
      final link = await repo.invoiceLink(widget.transactionId);
      final opened =
          link != null && await ref.read(openExternalProvider)(Uri.parse(link));
      if (!mounted) return;
      setState(() => _invoicing = false);
      if (!opened) _say('Faktur gagal dibuat. Coba lagi.');
    } else {
      final email = await repo.emailInvoice(widget.transactionId);
      if (!mounted) return;
      setState(() => _invoicing = false);
      _say(email == null
          ? 'Email faktur gagal dikirim. Coba lagi nanti.'
          : 'Faktur dikirim ke $email.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(clubPaymentProvider(widget.transactionId));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F7FB),
        appBar: AuthAppBar(
            title: 'Detail Transaksi',
            onBack: () => popOrGo(context, '/club/transactions')),
        body: switch (async) {
          AsyncData(value: final ClubPayment p) => _body(p),
          AsyncLoading() => const Center(child: CircularProgressIndicator()),
          _ => HistoryMessage(
              icon: Icons.cloud_off_rounded,
              title: 'Gagal memuat transaksi',
              body: 'Terjadi kesalahan. Silakan coba lagi.',
              action: 'Coba Lagi',
              onAction: () =>
                  ref.invalidate(clubPaymentProvider(widget.transactionId)),
            ),
        },
      ),
    );
  }

  Widget _body(ClubPayment p) {
    final status = TransactionStatus.from(
        switch (p.state) {
          PaymentState.paid => 'paid',
          PaymentState.failed => 'failed',
          PaymentState.expired => 'expired',
          PaymentState.canceled => 'cancelled',
          PaymentState.pending => 'pending',
        },
        p.expiresAt,
        DateTime.now());
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              _Section(
                title: 'Informasi Transaksi',
                children: [
                  _Field('ID Transaksi', SelectableText(p.id, style: _value)),
                  _Field(
                      'Status Transaksi',
                      Align(
                          alignment: Alignment.centerLeft,
                          child: StatusBadge(status: status))),
                  if (p.createdAt != null)
                    _Field('Mulai Transaksi',
                        Text(transactionTime(p.createdAt!), style: _value)),
                  if (p.method.isNotEmpty)
                    _Field('Kanal Pembayaran',
                        Text(methodName(p.method), style: _value)),
                  if (status == TransactionStatus.success && p.paidAt != null)
                    _Field('Penyelesaian',
                        Text(transactionTime(p.paidAt!), style: _value)),
                  if (status == TransactionStatus.cancelled &&
                      p.cancelReasonText.isNotEmpty)
                    _Field('Alasan Pembatalan',
                        Text(p.cancelReasonText, style: _value)),
                ],
              ),
              const SizedBox(height: 14),
              _Section(
                title: 'Item Transaksi',
                children: [
                  for (final item in p.items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TransactionItemRow(
                        title: item.titleFor(p.changeType),
                        subtitle: item.detailSubtitle,
                        kind: item.kind,
                        price: rupiah(item.price),
                      ),
                    ),
                  const Divider(height: 8, color: AuthColors.line),
                  const SizedBox(height: 6),
                  _Line(
                      'Subtotal (${p.items.length} item)', rupiah(p.subtotal)),
                  if (p.discount > 0)
                    _Line('Diskon', '−${rupiah(p.discount)}', saving: true),
                  if (p.credit > 0)
                    _Line('Kredit sisa paket', '−${rupiah(p.credit)}',
                        saving: true),
                  if (p.adminFee > 0)
                    _Line('', rupiah(p.adminFee),
                        name: ServiceFeeLabel(fee: p.adminFee)),
                  const SizedBox(height: 4),
                  _Line('Total Transaksi', rupiah(p.total), bold: true),
                ],
              ),
            ],
          ),
        ),
        _ActionBar(
          primary: switch (status) {
            TransactionStatus.success => (
                'Unduh Faktur Transaksi',
                _invoicing ? null : _invoice,
                _invoicing
              ),
            TransactionStatus.pending => (
                'Lanjutkan pembayaran',
                () => context.push('/club/payment/${p.id}'),
                false
              ),
            _ when p.repeatable => (
                'Ulangi Transaksi',
                _repeating ? null : _repeat,
                _repeating
              ),
            _ => null,
          },
          onHelp: _help,
        ),
      ],
    );
  }

  static final _value =
      _text.copyWith(fontSize: 14, fontWeight: FontWeight.w500);
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AuthColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(title,
                  style: _text.copyWith(
                      fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      );
}

class _Field extends StatelessWidget {
  const _Field(this.label, this.value);
  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) {
    final name = Text(label,
        style: _text.copyWith(fontSize: 13, color: AuthColors.body));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      // Layar sempit: label di atas nilai agar ID dan tanggal tidak patah.
      child: LayoutBuilder(
        builder: (_, c) => c.maxWidth < 300
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [name, const SizedBox(height: 2), value],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 128, child: name),
                  Expanded(child: value),
                ],
              ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value,
      {this.bold = false, this.saving = false, this.name});
  final String label;

  /// Pengganti [label], mis. label yang bisa diketuk.
  final Widget? name;
  final String value;
  final bool bold;
  final bool saving;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: [
            Expanded(
              child: name ??
                  Text(label,
                      style: _text.copyWith(
                          fontSize: bold ? 15 : 13,
                          fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                          color: bold ? AuthColors.ink : AuthColors.body)),
            ),
            Text(value,
                style: _text.copyWith(
                    fontSize: bold ? 16 : 13,
                    fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                    color: saving ? const Color(0xFF17803D) : AuthColors.ink)),
          ],
        ),
      );
}

/// Aksi tetap di bawah: aksi utama sesuai status, lalu Hubungi Bantuan.
class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.primary, required this.onHelp});

  /// (label, aksi, sedang berjalan); null bila tidak ada aksi utama.
  final (String, VoidCallback?, bool)? primary;
  final VoidCallback onHelp;

  static const _label = TextStyle(
      fontFamily: 'Poppins', fontSize: 15, fontWeight: FontWeight.w600);

  @override
  Widget build(BuildContext context) {
    final main = primary;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AuthColors.line)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (main != null) ...[
              FilledButton(
                onPressed: main.$2,
                style: FilledButton.styleFrom(
                  backgroundColor: AuthColors.blue,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  textStyle: _label,
                ),
                child: main.$3
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.4, color: Colors.white))
                    : Text(main.$1),
              ),
              const SizedBox(height: 10),
            ],
            OutlinedButton.icon(
              onPressed: onHelp,
              style: OutlinedButton.styleFrom(
                foregroundColor: AuthColors.blue,
                side: const BorderSide(color: AuthColors.blue),
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                textStyle: _label,
              ),
              icon: const Icon(Icons.chat_rounded, size: 20),
              label: const Text('Hubungi Bantuan'),
            ),
          ],
        ),
      ),
    );
  }
}

enum _InvoiceChoice { download, email }

class _InvoiceSheet extends StatelessWidget {
  const _InvoiceSheet();

  @override
  Widget build(BuildContext context) {
    Widget option(IconData icon, String title, String body, _InvoiceChoice c) =>
        ListTile(
          minVerticalPadding: 12,
          leading: Icon(icon, color: AuthColors.blue),
          title: Text(title,
              style: _text.copyWith(fontSize: 15, fontWeight: FontWeight.w600)),
          subtitle: Text(body,
              style: _text.copyWith(fontSize: 13, color: AuthColors.body)),
          onTap: () => Navigator.of(context).pop(c),
        );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text('Faktur Transaksi',
                  style: _text.copyWith(
                      fontSize: 17, fontWeight: FontWeight.w700)),
            ),
            option(
                Icons.download_rounded,
                'Unduh PDF',
                'Faktur dibuka di browser untuk disimpan.',
                _InvoiceChoice.download),
            option(Icons.mail_outline_rounded, 'Kirim ke email',
                'Faktur PDF dikirim ke email akunmu.', _InvoiceChoice.email),
          ],
        ),
      ),
    );
  }
}
