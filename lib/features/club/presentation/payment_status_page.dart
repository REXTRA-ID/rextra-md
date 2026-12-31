import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/live/live_updates.dart';
import '../../../core/utils/nav_utils.dart';
import '../../../core/utils/rupiah.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../jejakstudi/domain/education_models.dart';
import '../../notifikasi/push_widgets.dart';
import '../data/checkout_repository.dart';
import '../data/club_repository.dart';
import 'cancel_payment_sheet.dart';
import 'membership_status_page.dart';
import 'service_fee.dart';
import 'payment_method_widgets.dart' show dangerRed;
import '../../panduan/guide_content.dart';
import '../../panduan/guide_spotlight.dart';

const _text = TextStyle(fontFamily: 'Poppins', color: AuthColors.ink);

bool _isVirtualAccount(String method) => method.endsWith('_VIRTUAL_ACCOUNT');

const _eWallets = {'DANA', 'SHOPEEPAY', 'OVO', 'GOPAY'};

/// Status satu tagihan Rextra Club. Status ikut berubah saat server mengabari
/// lewat Firestore, dan dicek ulang saat aplikasi kembali dibuka (mis. setelah
/// membayar di aplikasi bank) serta lewat tombol.
class PaymentStatusPage extends ConsumerStatefulWidget {
  const PaymentStatusPage({super.key, required this.transactionId});
  final String transactionId;

  @override
  ConsumerState<PaymentStatusPage> createState() => _PaymentStatusPageState();
}

class _PaymentStatusPageState extends ConsumerState<PaymentStatusPage> {
  late final AppLifecycleListener _lifecycle;
  bool _cancelling = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _recheck);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _recheck() => ref.invalidate(clubPaymentProvider(widget.transactionId));

  Future<void> _openPayment(String url) async {
    final ok =
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Halaman pembayaran tidak bisa dibuka.')));
    }
  }

  Future<void> _cancel() async {
    final repo = ref.read(checkoutRepositoryProvider);
    setState(() => _cancelling = true);
    final done = await showCancelPaymentSheet(context,
        cancel: (reason, note) =>
            repo.cancel(widget.transactionId, reason: reason, note: note));
    if (!mounted) return;
    setState(() => _cancelling = false);
    if (done) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Transaksi berhasil dibatalkan.')));
      _recheck();
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(clubPaymentProvider(widget.transactionId));
    ref.listen(clubPaymentProvider(widget.transactionId), (_, next) {
      // Paket baru aktif: status di Beranda, Profil, dan kartu membership
      // perlu dimuat ulang.
      if (next.valueOrNull?.state == PaymentState.paid) _refreshMembership();
    });
    ref.listen(livePaymentStatusProvider(widget.transactionId), (_, next) {
      if (next != null && paymentStateOf(next) != async.valueOrNull?.state) {
        _recheck();
      }
    });
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        appBar: AuthAppBar(
            title: 'Pembayaran',
            // Setelah lunas, halaman paket dan checkout di belakang sudah
            // usang: kembali langsung ke status membership.
            onBack: () {
              final p = async.valueOrNull;
              final home = p?.isTokenTopup == true ? '/token' : '/club/status';
              p?.state == PaymentState.paid
                  ? context.go(home)
                  : popOrGo(context, home);
            }),
        body: switch (async) {
          AsyncData(value: final ClubPayment p) => GuideHost(GuideId.pembayaran,
              ready: p.state == PaymentState.pending,
              child: RefreshIndicator(
                onRefresh: () => ref
                    .refresh(clubPaymentProvider(widget.transactionId).future),
                child: ListView(
                  scrollCacheExtent: const ScrollCacheExtent.pixels(1200),
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
                  children: [
                    _Header(payment: p),
                    const SizedBox(height: 20),
                    // Hanya QRIS: QR dari e-wallet (mis. ShopeePay) tidak bisa
                    // dipindai dari ponsel yang sama; e-wallet memakai tombol.
                    if (p.state == PaymentState.pending &&
                        p.method == 'QRIS' &&
                        p.qrString.isNotEmpty) ...[
                      _Qr(data: p.qrString),
                      const SizedBox(height: 16),
                    ],
                    GuideTarget('pembayaran.rincian',
                        child: _Details(payment: p)),
                    const SizedBox(height: 20),
                    // OVO tidak punya halaman bayar: tagihan masuk ke aplikasi
                    // OVO, dan status dicek ulang saat aplikasi ini dibuka lagi.
                    if (p.state == PaymentState.pending &&
                        p.method == 'OVO' &&
                        p.paymentUrl.isEmpty) ...[
                      Text(
                          'Buka aplikasi OVO dan setujui tagihan REXTRA dari notifikasinya.',
                          style: _text.copyWith(
                              fontSize: 14,
                              height: 1.5,
                              color: AuthColors.body)),
                      const SizedBox(height: 16),
                    ],
                    ..._actions(p),
                    if (p.state == PaymentState.pending)
                      const PushPrompt(
                          message: 'Mau dikabari saat pembayaranmu masuk?'),
                  ],
                ),
              )),
          AsyncLoading() => const Center(child: CircularProgressIndicator()),
          _ => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Status pembayaran gagal dimuat.',
                      style: _text.copyWith(fontSize: 14)),
                  TextButton(
                      onPressed: _recheck, child: const Text('Coba lagi')),
                ],
              ),
            ),
        },
      ),
    );
  }

  void _refreshMembership() {
    ref.invalidate(tokenBalanceProvider);
    ref.invalidate(tokenHistoryProvider);
    ref.invalidate(membershipStatusProvider);
    ref.invalidate(membershipOverviewProvider);
    ref.invalidate(planCatalogProvider);
  }

  List<Widget> _actions(ClubPayment p) {
    switch (p.state) {
      case PaymentState.pending:
        return [
          if (p.paymentUrl.isNotEmpty) ...[
            _primary(
                _eWallets.contains(p.method)
                    ? 'Bayar dengan ${methodName(p.method)}'
                    : 'Bayar sekarang',
                () => _openPayment(p.paymentUrl)),
            const SizedBox(height: 10),
          ],
          GuideTarget('pembayaran.cek',
              child: OutlinedButton(
                onPressed: _recheck,
                style: _outlined,
                child: const Text('Cek status pembayaran'),
              )),
          if (p.cancellable) ...[
            const SizedBox(height: 6),
            TextButton(
              onPressed: _cancelling ? null : _cancel,
              style: TextButton.styleFrom(
                  foregroundColor: dangerRed,
                  minimumSize: const Size.fromHeight(44)),
              child: const Text('Batalkan pembayaran'),
            ),
          ],
        ];
      case PaymentState.paid when p.isTokenTopup:
        return [
          _primary('Lihat saldo token', () {
            _refreshMembership();
            context.go('/token');
          }),
        ];
      case PaymentState.paid:
        return [
          _primary('Lihat status membership', () {
            _refreshMembership();
            context.go('/club/status');
          }),
        ];
      case PaymentState.failed:
      case PaymentState.expired:
      case PaymentState.canceled:
        return [
          p.isTokenTopup
              ? _primary('Beli token lagi', () => context.go('/token'))
              : _primary('Pilih paket lagi', () => context.go('/club/plans'))
        ];
    }
  }

  static final _outlined = OutlinedButton.styleFrom(
    foregroundColor: AuthColors.blue,
    side: const BorderSide(color: AuthColors.blue),
    minimumSize: const Size.fromHeight(48),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    textStyle: const TextStyle(
        fontFamily: 'Poppins', fontSize: 15, fontWeight: FontWeight.w600),
  );

  Widget _primary(String label, VoidCallback onPressed) => FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AuthColors.blue,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(48),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(
              fontFamily: 'Poppins', fontSize: 15, fontWeight: FontWeight.w600),
        ),
        child: Text(label),
      );
}

class _Header extends StatelessWidget {
  const _Header({required this.payment});
  final ClubPayment payment;

  @override
  Widget build(BuildContext context) {
    final (icon, color, title, body) = switch (payment.state) {
      PaymentState.pending => (
          Icons.hourglass_top_rounded,
          const Color(0xFFB25E00),
          'Menunggu pembayaran',
          'Selesaikan pembayaran lalu kembali ke sini. Status diperbarui '
              'otomatis saat kamu membuka aplikasi lagi.'
        ),
      PaymentState.paid => (
          Icons.check_circle_rounded,
          const Color(0xFF1A7F37),
          'Pembayaran berhasil',
          payment.isTokenTopup
              ? '${thousands(payment.tokenAmount)} token sudah masuk ke saldomu.'
              : 'Rextra Club ${payment.plan} aktif'
        ),
      PaymentState.canceled => (
          Icons.cancel_rounded,
          AuthColors.body,
          'Pembayaran dibatalkan',
          payment.cancelReasonText.isEmpty
              ? 'Tagihan ini sudah tidak berlaku.'
              : 'Tagihan ini sudah tidak berlaku.\n'
                  'Alasan pembatalan: ${payment.cancelReasonText}'
        ),
      PaymentState.expired => (
          Icons.timer_off_rounded,
          AuthColors.body,
          'Waktu pembayaran habis',
          'Tagihan ini sudah tidak berlaku.'
        ),
      PaymentState.failed => (
          Icons.error_rounded,
          AuthColors.error,
          'Pembayaran gagal',
          'Tidak ada dana yang ditagih untuk transaksi ini.'
        ),
    };
    return Column(
      children: [
        Icon(icon, size: 56, color: color),
        const SizedBox(height: 10),
        Text(title,
            textAlign: TextAlign.center,
            style: _text.copyWith(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(body,
            textAlign: TextAlign.center,
            style: _text.copyWith(
                fontSize: 14,
                height: 1.45,
                color: payment.state == PaymentState.paid
                    ? AuthColors.ink
                    : AuthColors.body,
                fontWeight: payment.state == PaymentState.paid
                    ? FontWeight.w600
                    : FontWeight.w400)),
      ],
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.payment});
  final ClubPayment payment;

  String _date(DateTime d) {
    final l = d.toLocal();
    final hh = l.hour.toString().padLeft(2, '0');
    final mm = l.minute.toString().padLeft(2, '0');
    return '${l.day} ${MonthYear.monthNames[l.month - 1]} ${l.year}, $hh.$mm';
  }

  @override
  Widget build(BuildContext context) {
    final p = payment;
    Widget row(String label, Widget value, {Widget? name}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            crossAxisAlignment: name == null
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 116,
                child: name ??
                    Text(label,
                        style: _text.copyWith(
                            fontSize: 13, color: AuthColors.body)),
              ),
              Expanded(child: value),
            ],
          ),
        );
    Text value(String s, {bool bold = false}) => Text(s,
        style: _text.copyWith(
            fontSize: 14,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500));
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AuthColors.line),
      ),
      child: Column(
        children: [
          if (p.isTokenTopup) ...[
            row('Pembelian', value('Token REXTRA')),
            row('Jumlah', value('${thousands(p.tokenAmount)} token')),
          ] else
            row('Paket', value('${p.plan} Plan · ${periodLabel(p.months)}')),
          if (p.method.isNotEmpty) row('Metode', value(methodName(p.method))),
          if (p.adminFee > 0)
            row('', value(rupiah(p.adminFee)),
                name: ServiceFeeLabel(fee: p.adminFee)),
          row('Total', value(rupiah(p.total), bold: true)),
          if (p.state == PaymentState.pending && p.payCode.isNotEmpty)
            row(
              _isVirtualAccount(p.method)
                  ? 'Nomor Virtual Account'
                  : 'Kode bayar',
              Row(
                children: [
                  Expanded(
                      child: SelectableText(p.payCode,
                          style: _text.copyWith(
                              fontSize: 15, fontWeight: FontWeight.w700))),
                  IconButton(
                    tooltip: _isVirtualAccount(p.method)
                        ? 'Salin nomor Virtual Account'
                        : 'Salin kode bayar',
                    icon: const Icon(Icons.copy_rounded, size: 20),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: p.payCode));
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text(_isVirtualAccount(p.method)
                              ? 'Nomor Virtual Account disalin'
                              : 'Kode bayar disalin')));
                    },
                  ),
                ],
              ),
            ),
          if (p.state == PaymentState.pending && p.expiresAt != null)
            row('Bayar sebelum', value(_date(p.expiresAt!))),
          row(
              'No. transaksi',
              Text(p.id,
                  style: _text.copyWith(fontSize: 12, color: AuthColors.body))),
        ],
      ),
    );
  }
}

/// Kode QRIS untuk dipindai dari aplikasi bank atau e-wallet lain.
class _Qr extends StatelessWidget {
  const _Qr({required this.data});
  final String data;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AuthColors.line),
        ),
        child: Column(
          children: [
            Semantics(
              container: true,
              image: true,
              label: 'Kode QR pembayaran',
              child: ExcludeSemantics(
                child: QrImageView(
                  data: data,
                  size: 220,
                  backgroundColor: Colors.white,
                  padding: EdgeInsets.zero,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text('Pindai dengan aplikasi bank atau e-wallet',
                textAlign: TextAlign.center,
                style: _text.copyWith(fontSize: 13, color: AuthColors.body)),
          ],
        ),
      );
}
