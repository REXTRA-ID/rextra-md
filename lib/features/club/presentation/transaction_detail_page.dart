import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../../core/utils/rupiah.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../data/checkout_repository.dart';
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

  Future<void> _repeat() async {
    setState(() => _repeating = true);
    final order =
        await ref.read(checkoutRepositoryProvider).repeat(widget.transactionId);
    if (!mounted) return;
    setState(() => _repeating = false);
    final messenger = ScaffoldMessenger.of(context);
    if (order == null) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Transaksi ini belum bisa diulang. Coba lagi nanti.')));
      return;
    }
    if (order.promoExpired) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Kode promo sebelumnya sudah tidak berlaku.')));
    }
    if (order.isTokenTopup) {
      context.push('/token');
      return;
    }
    final query = {
      'plan': order.planId!,
      'duration': order.durationId ?? '',
      if (order.bundleId != null) 'bundle': order.bundleId!,
      if (order.promoCode != null) 'promo': order.promoCode!,
    };
    context
        .push(Uri(path: '/club/checkout', queryParameters: query).toString());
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
                  if (p.adminFee > 0) _Line('Biaya admin', rupiah(p.adminFee)),
                  const SizedBox(height: 4),
                  _Line('Total Transaksi', rupiah(p.total), bold: true),
                ],
              ),
            ],
          ),
        ),
        if (status == TransactionStatus.pending)
          _ActionBar(
              label: 'Lanjutkan pembayaran',
              onPressed: () => context.push('/club/payment/${p.id}'))
        else if (p.repeatable)
          _ActionBar(
              label: 'Ulangi Transaksi',
              busy: _repeating,
              onPressed: _repeating ? null : _repeat),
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
  const _Line(this.label, this.value, {this.bold = false, this.saving = false});
  final String label;
  final String value;
  final bool bold;
  final bool saving;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: [
            Expanded(
              child: Text(label,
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

class _ActionBar extends StatelessWidget {
  const _ActionBar(
      {required this.label, required this.onPressed, this.busy = false});
  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AuthColors.line)),
        ),
        child: SafeArea(
          top: false,
          child: FilledButton(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              backgroundColor: AuthColors.blue,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              textStyle: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 15,
                  fontWeight: FontWeight.w600),
            ),
            child: busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.4, color: Colors.white))
                : Text(label),
          ),
        ),
      );
}
