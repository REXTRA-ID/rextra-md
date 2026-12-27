import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../../core/utils/rupiah.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../data/checkout_repository.dart';
import 'membership_widgets.dart';
import 'payment_method_widgets.dart';

const _text = TextStyle(fontFamily: 'Poppins', color: AuthColors.ink);

/// Ringkasan pembelian satu paket dan durasi, pilih metode pembayaran,
/// lalu buat tagihan Xendit (`POST /checkout/initiate`). Pindah paket
/// memakai kredit sisa hari yang dihitung server (`/checkout/calculate`).
class CheckoutPage extends ConsumerStatefulWidget {
  const CheckoutPage(
      {super.key, required this.planId, required this.durationId});
  final String planId;
  final String durationId;

  @override
  ConsumerState<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends ConsumerState<CheckoutPage>
    with PaymentMethodState<CheckoutPage> {
  bool _paying = false;

  Future<void> _pay(ClubPlan plan, PlanPrice price) async {
    final c = channel;
    if (c == null) return;
    final number = checkPhone();
    if (!number.ok) return;
    setState(() => _paying = true);
    final result = await ref.read(checkoutRepositoryProvider).initiate(
          planId: plan.id,
          durationId: price.id,
          changeType: plan.changeType,
          method: c.code,
          phone: number.phone,
        );
    if (!mounted) return;
    setState(() => _paying = false);
    await openCheckoutResult(context, result, purchase: 'paket lain');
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
              if (!plan.isSwitch) {
                return _body(plan, price, null, _current(c));
              }
              final quote = ref.watch(switchQuoteProvider((plan.id, price.id)));
              return switch (quote) {
                AsyncData(value: final SwitchQuoted q) =>
                  _body(plan, price, q, _current(c)),
                AsyncData(value: SwitchRefused(:final message)) => _Message(
                    text: _sentence(message),
                    action: 'Lihat paket lain',
                    onAction: () => context.go('/club/plans')),
                AsyncLoading() =>
                  const Center(child: CircularProgressIndicator()),
                _ => _Message(
                    text: 'Rincian harga gagal dimuat.',
                    action: 'Coba lagi',
                    onAction: () => ref
                        .invalidate(switchQuoteProvider((plan.id, price.id)))),
              };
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

  static String? _current(PlanCatalog c) {
    for (final p in c.plans) {
      if (p.isCurrent) return p.name;
    }
    return null;
  }

  /// Pesan server diawali huruf kecil; tampilkan sebagai kalimat.
  static String _sentence(String s) => s.isEmpty
      ? s
      : '${s[0].toUpperCase()}${s.substring(1)}${s.endsWith('.') ? '' : '.'}';

  Widget _body(
      ClubPlan plan, PlanPrice price, SwitchQuoted? quote, String? current) {
    final total = quote?.total ?? price.finalPrice;
    final c = channel;
    final fee = adminFeeFor(ref, c);
    final usable = c != null && c.allows(total + fee);
    final credit = quote?.credit ?? 0;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              _Summary(plan: plan, price: price, current: current),
              const SizedBox(height: 22),
              PaymentMethodPicker(
                total: total,
                selected: c,
                onSelect: selectChannel,
                phone: phone,
                phoneError: phoneError,
                onPhoneChanged: onPhoneChanged,
              ),
            ],
          ),
        ),
        PaymentTotalBar(
          lines: [
            ('Harga paket', rupiah(quote?.price ?? price.finalPrice)),
            if (credit > 0)
              (
                'Kredit sisa paket (${quote?.remainingDays ?? 0} hari)',
                '−${rupiah(credit)}'
              ),
          ],
          total: total,
          fee: fee,
          paying: _paying,
          onPay: usable && !_paying ? () => _pay(plan, price) : null,
        ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary(
      {required this.plan, required this.price, required this.current});
  final ClubPlan plan;
  final PlanPrice price;

  /// Paket yang sedang aktif, kalau ada.
  final String? current;

  String get _note => switch (plan.changeType) {
        // Perpanjang di masa tenggang: paketnya sudah berakhir.
        'RENEWAL' when !plan.isCurrent =>
          'Paket aktif lagi mulai saat pembayaran berhasil.',
        'RENEWAL' => 'Masa aktif ditambahkan ke sisa paketmu sekarang.',
        'UPGRADE' || 'DOWNGRADE' => 'Paket ${current ?? 'lamamu'} berakhir '
            'saat pembayaran berhasil dan sisa harinya menjadi potongan '
            'harga. Sisa tokenmu tetap tersimpan dan ditambah token '
            '${plan.name} Plan.',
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
              Expanded(
                child: Text(tokenLine(price.tokens, price.months),
                    style: _text.copyWith(
                        fontSize: 14, fontWeight: FontWeight.w600)),
              ),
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
