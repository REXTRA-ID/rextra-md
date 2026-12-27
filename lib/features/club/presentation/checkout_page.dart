import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../../core/utils/rupiah.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../data/checkout_repository.dart';
import 'membership_widgets.dart';

const _text = TextStyle(fontFamily: 'Poppins', color: AuthColors.ink);

/// Ringkasan pembelian satu paket dan durasi, pilih metode pembayaran,
/// lalu buat tagihan Tripay (`POST /checkout/initiate`).
class CheckoutPage extends ConsumerStatefulWidget {
  const CheckoutPage(
      {super.key, required this.planId, required this.durationId});
  final String planId;
  final String durationId;

  @override
  ConsumerState<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends ConsumerState<CheckoutPage> {
  PaymentChannel? _channel;
  bool _paying = false;

  Future<void> _pay(ClubPlan plan, PlanPrice price) async {
    final channel = _channel;
    if (channel == null) return;
    setState(() => _paying = true);
    final result = await ref.read(checkoutRepositoryProvider).initiate(
          planId: plan.id,
          durationId: price.id,
          changeType: plan.changeType,
          method: channel.code,
        );
    if (!mounted) return;
    setState(() => _paying = false);
    switch (result) {
      case CheckoutStarted(:final transactionId):
        context.pushReplacement('/club/payment/$transactionId');
      case CheckoutPending(:final transactionId):
        final open = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Pembayaran sebelumnya belum selesai'),
            content: const Text(
                'Kamu masih punya pembayaran yang belum selesai. Selesaikan '
                'atau batalkan dulu sebelum membeli paket lain.'),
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
        if (open == true && mounted) {
          context.pushReplacement('/club/payment/$transactionId');
        }
      case CheckoutFailed():
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Tagihan gagal dibuat. Coba lagi sebentar lagi.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(planCatalogProvider);
    void back() => popOrGo(context, '/club/plans');
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F7FB),
        appBar: AuthAppBar(title: 'Ringkasan Pembelian', onBack: back),
        body: switch (catalog) {
          AsyncData(value: final PlanCatalog c) => () {
              final plan = c.plan(widget.planId);
              final price = plan?.priceById(widget.durationId);
              if (plan == null || price == null) {
                return _Message(
                    text: 'Paket ini tidak ditemukan.',
                    action: 'Pilih paket',
                    onAction: () => context.go('/club/plans'));
              }
              if (plan.isSwitch) {
                return _Message(
                    text: 'Pindah paket belum tersedia selama paketmu '
                        'masih aktif.',
                    action: 'Lihat paket',
                    onAction: () => context.go('/club/plans'));
              }
              return _body(plan, price);
            }(),
          AsyncLoading() => const Center(child: CircularProgressIndicator()),
          _ => _Message(
              text: 'Ringkasan pembelian gagal dimuat.',
              action: 'Coba lagi',
              onAction: () => ref.invalidate(planCatalogProvider)),
        },
      ),
    );
  }

  Widget _body(ClubPlan plan, PlanPrice price) {
    final channels = ref.watch(paymentChannelsProvider);
    final fee = _channel?.adminFee ?? 0;
    final available = channels.valueOrNull?.isNotEmpty ?? false;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              _Summary(plan: plan, price: price),
              const SizedBox(height: 22),
              Text('Metode Pembayaran',
                  style: _text.copyWith(
                      fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              switch (channels) {
                AsyncData(value: final List<PaymentChannel> list)
                    when list.isNotEmpty =>
                  _Channels(
                      channels: list,
                      selected: _channel,
                      onSelect: (c) => setState(() => _channel = c)),
                AsyncData(value: final List<PaymentChannel> _) => Text(
                    'Metode pembayaran belum tersedia.',
                    style:
                        _text.copyWith(fontSize: 14, color: AuthColors.body)),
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
                          onPressed: () =>
                              ref.invalidate(paymentChannelsProvider),
                          child: const Text('Coba lagi')),
                    ],
                  ),
              },
            ],
          ),
        ),
        _Total(
          price: price.finalPrice,
          fee: _channel == null ? null : fee,
          paying: _paying,
          onPay: available && _channel != null && !_paying
              ? () => _pay(plan, price)
              : null,
        ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.plan, required this.price});
  final ClubPlan plan;
  final PlanPrice price;

  String get _note => switch (plan.changeType) {
        'RENEWAL' => 'Masa aktif ditambahkan ke sisa paketmu sekarang.',
        _ => 'Paket aktif segera setelah pembayaran berhasil.',
      };

  @override
  Widget build(BuildContext context) {
    final style = planStyle(plan.name);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AuthColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Image.asset(style.emblem,
                  width: 44, height: 44, excludeFromSemantics: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${plan.name} Plan · ${periodLabel(price.months)}',
                        style: _text.copyWith(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                    Text(
                        price.months == 1
                            ? 'Berlaku 1 bulan'
                            : 'Berlaku ${price.months} bulan',
                        style: _text.copyWith(
                            fontSize: 13, color: AuthColors.body)),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 24, color: Color(0xFFEEF0F3)),
          Row(
            children: [
              const TokenIcon(size: 20),
              const SizedBox(width: 8),
              Text('${price.tokens} token AI',
                  style: _text.copyWith(
                      fontSize: 14, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 8),
          Text(_note,
              style: _text.copyWith(fontSize: 13, color: AuthColors.body)),
        ],
      ),
    );
  }
}

class _Channels extends StatelessWidget {
  const _Channels(
      {required this.channels, required this.selected, required this.onSelect});
  final List<PaymentChannel> channels;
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
            if (g.key.isNotEmpty)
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
                    activeColor: AuthColors.blue,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    title: Text(c.name,
                        style: _text.copyWith(
                            fontSize: 14, fontWeight: FontWeight.w600)),
                    subtitle: Text(
                        c.adminFee > 0
                            ? 'Biaya admin ${rupiah(c.adminFee)}'
                            : 'Tanpa biaya admin',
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

class _Total extends StatelessWidget {
  const _Total(
      {required this.price,
      required this.fee,
      required this.paying,
      required this.onPay});
  final int price;

  /// Null selama metode pembayaran belum dipilih.
  final int? fee;
  final bool paying;
  final VoidCallback? onPay;

  @override
  Widget build(BuildContext context) {
    Widget row(String label, String value, {bool bold = false}) => Padding(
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
                      fontWeight: bold ? FontWeight.w700 : FontWeight.w500)),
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
          row('Harga paket', rupiah(price)),
          row('Biaya admin', fee == null ? '-' : rupiah(fee!)),
          row('Total', rupiah(price + (fee ?? 0)), bold: true),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: onPay,
            style: FilledButton.styleFrom(
              backgroundColor: AuthColors.blue,
              foregroundColor: Colors.white,
              disabledBackgroundColor: const Color(0xFFE4E7EE),
              disabledForegroundColor: AuthColors.body,
              minimumSize: const Size.fromHeight(50),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              textStyle: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 15,
                  fontWeight: FontWeight.w600),
            ),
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

class _Message extends StatelessWidget {
  const _Message(
      {required this.text, required this.action, required this.onAction});
  final String text;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(text,
                  textAlign: TextAlign.center,
                  style: _text.copyWith(fontSize: 14)),
              TextButton(onPressed: onAction, child: Text(action)),
            ],
          ),
        ),
      );
}
