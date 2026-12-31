import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../../core/utils/rupiah.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../data/checkout_repository.dart';
import 'membership_widgets.dart';
import 'payment_method_widgets.dart';
import 'promo_page.dart';
import '../../panduan/guide_content.dart';
import '../../panduan/guide_spotlight.dart';

const _text = TextStyle(fontFamily: 'Poppins', color: AuthColors.ink);

/// Ringkasan pembelian satu paket dan durasi, pilih metode pembayaran,
/// lalu buat tagihan Xendit (`POST /checkout/initiate`). Pindah paket
/// memakai kredit sisa hari yang dihitung server (`/checkout/calculate`).
class CheckoutPage extends ConsumerStatefulWidget {
  const CheckoutPage(
      {super.key,
      required this.planId,
      required this.durationId,
      this.bundleId,
      this.promoCode});
  final String planId;
  final String durationId;

  /// Paket token dan kode promo yang langsung dipilih, mis. dari Ulangi
  /// Transaksi.
  final String? bundleId;
  final String? promoCode;

  @override
  ConsumerState<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends ConsumerState<CheckoutPage>
    with PaymentMethodState<CheckoutPage> {
  bool _paying = false;

  /// Paket token yang ikut dibeli; null = tanpa top up token.
  TokenBundle? _bundle;

  /// Kode promo yang dipilih; server yang memutuskan berlaku atau tidak.
  String? _promo;

  /// Rincian terakhir, ditampilkan selama rincian baru dihitung.
  CheckoutQuoted? _last;

  @override
  void initState() {
    super.initState();
    final promo = widget.promoCode ?? '';
    if (promo.isNotEmpty) _promo = promo;
    final bundle = widget.bundleId ?? '';
    if (bundle.isNotEmpty) {
      ref.read(checkoutRepositoryProvider).tokenOptions().then((o) {
        if (!mounted || _bundle != null) return;
        for (final b in o?.bundles ?? const <TokenBundle>[]) {
          if (b.id == bundle) setState(() => _bundle = b);
        }
      });
    }
  }

  Future<void> _pay(ClubPlan plan, PlanPrice price, CheckoutQuoted? q) async {
    final c = channel;
    if (c == null) return;
    final number = checkPhone();
    if (!number.ok) return;
    setState(() => _paying = true);
    final promo = q?.promoCode ?? '';
    final result = await ref.read(checkoutRepositoryProvider).initiate(
          planId: plan.id,
          durationId: price.id,
          changeType: plan.changeType,
          method: c.code,
          phone: number.phone,
          bundleId: _bundle?.id,
          promoCode: promo.isEmpty ? null : promo,
        );
    if (!mounted) return;
    setState(() => _paying = false);
    await openCheckoutResult(context, result, purchase: 'paket lain');
  }

  Future<void> _pickBundle() async {
    final picked = await showModalBottomSheet<(TokenBundle?,)>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _BundleSheet(selected: _bundle),
    );
    if (picked != null && mounted) setState(() => _bundle = picked.$1);
  }

  Future<void> _pickPromo(PromoQuery query) async {
    final code = await openPromoPage(context, query: query, selected: _promo);
    if (code != null && mounted) setState(() => _promo = code);
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(planCatalogProvider);
    void back() => popOrGo(context, '/club/plans');
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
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
              // Harga dasar tanpa token, promo, atau pindah paket cukup dari
              // katalog; selebihnya dihitung server.
              if (!plan.isSwitch && _bundle == null && _promo == null) {
                return _body(plan, price, null, _current(c), busy: false);
              }
              final key = (plan.id, price.id, _bundle?.id, _promo);
              final quote = ref.watch(checkoutQuoteProvider(key));
              return switch (quote) {
                AsyncData(value: final CheckoutQuoted q) => () {
                    _last = q;
                    return _body(plan, price, q, _current(c), busy: false);
                  }(),
                AsyncData(value: CheckoutRefused(:final message)) => _Message(
                    text: _sentence(message),
                    action: 'Lihat paket lain',
                    onAction: () => context.go('/club/plans')),
                AsyncLoading() when _last != null =>
                  _body(plan, price, _last, _current(c), busy: true),
                AsyncLoading() =>
                  const Center(child: CircularProgressIndicator()),
                _ => _Message(
                    text: 'Rincian harga gagal dimuat.',
                    action: 'Coba lagi',
                    onAction: () => ref.invalidate(checkoutQuoteProvider(key))),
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
      ClubPlan plan, PlanPrice price, CheckoutQuoted? q, String? current,
      {required bool busy}) {
    final bundle = _bundle;
    final total = q?.total ?? price.finalPrice;
    final c = channel;
    final fee = adminFeeFor(ref, c);
    final usable = c != null && c.allows(total + fee);
    final discount = q?.discount ?? 0;
    final credit = q?.credit ?? 0;
    final query =
        PromoQuery(planId: plan.id, durationId: price.id, bundleId: bundle?.id);
    return GuideHost(GuideId.ringkasan,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                scrollCacheExtent: const ScrollCacheExtent.pixels(1200),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  _Summary(plan: plan, price: price, current: current),
                  const SizedBox(height: 22),
                  _TokenAddOn(bundle: bundle, onTap: _pickBundle),
                  const SizedBox(height: 22),
                  GuideTarget('ringkasan.metode',
                      child: PaymentMethodPicker(
                        total: total,
                        selected: c,
                        onSelect: selectChannel,
                        phone: phone,
                        phoneError: phoneError,
                        onPhoneChanged: onPhoneChanged,
                      )),
                  const SizedBox(height: 22),
                  PromoRow(
                    query: query,
                    code: _promo,
                    discount: discount,
                    error: busy ? '' : q?.promoError ?? '',
                    onPick: () => _pickPromo(query),
                    onRemove: () => setState(() => _promo = null),
                  ),
                ],
              ),
            ),
            GuideTarget('ringkasan.total',
                child: PaymentTotalBar(
                  lines: [
                    ('Harga paket', rupiah(q?.price ?? price.finalPrice)),
                    if (bundle != null)
                      (
                        'Top up ${thousands(bundle.tokens)} token',
                        rupiah(q?.tokenPrice ?? bundle.price)
                      ),
                    if (discount > 0)
                      ('Diskon (${q!.promoCode})', '−${rupiah(discount)}'),
                    if (credit > 0)
                      (
                        'Kredit sisa paket (${q?.remainingDays ?? 0} hari)',
                        '−${rupiah(credit)}'
                      ),
                  ],
                  total: total,
                  fee: fee,
                  saving: discount + credit,
                  busy: busy,
                  paying: _paying,
                  onPay: usable && !_paying ? () => _pay(plan, price, q) : null,
                )),
          ],
        ));
  }
}

/// "Top up Token" di checkout: tambah token di luar alokasi paket.
class _TokenAddOn extends StatelessWidget {
  const _TokenAddOn({required this.bundle, required this.onTap});
  final TokenBundle? bundle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final b = bundle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Top up Token',
            style: _text.copyWith(fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text('Tambahkan token di luar alokasi plan (opsional).',
            style: _text.copyWith(fontSize: 13, color: AuthColors.body)),
        const SizedBox(height: 10),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
                color: b == null ? AuthColors.line : AuthColors.blue),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const TokenIcon(size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                        b == null
                            ? 'Tanpa top up token'
                            : '${b.name} — ${thousands(b.tokens)} token',
                        style: _text.copyWith(
                            fontSize: 14, fontWeight: FontWeight.w600)),
                  ),
                  if (b != null)
                    Text(rupiah(b.price),
                        style: _text.copyWith(
                            fontSize: 13, color: AuthColors.body)),
                  const Icon(Icons.chevron_right,
                      size: 22, color: AuthColors.body),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Pilih paket token untuk ikut dibeli. Mengembalikan (paket,) — (null,)
/// berarti tanpa top up token.
class _BundleSheet extends ConsumerWidget {
  const _BundleSheet({required this.selected});
  final TokenBundle? selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final options = ref.watch(tokenOptionsProvider);
    void pick(TokenBundle? b) => Navigator.of(context).pop((b,));
    Widget tile(TokenBundle? b) {
      final on = b?.id == selected?.id;
      return ListTile(
        onTap: () => pick(b),
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        leading: Icon(
            on ? Icons.radio_button_checked : Icons.radio_button_unchecked,
            color: on ? AuthColors.blue : AuthColors.body),
        title: Text(
            b == null
                ? 'Tanpa top up token'
                : '${b.name} — ${thousands(b.tokens)} token',
            style: _text.copyWith(fontSize: 14, fontWeight: FontWeight.w600)),
        subtitle: b == null
            ? null
            : Text('${rupiah(b.pricePerToken)} / token',
                style: _text.copyWith(fontSize: 12, color: AuthColors.body)),
        trailing: b == null
            ? null
            : Text(rupiah(b.price),
                style:
                    _text.copyWith(fontSize: 14, fontWeight: FontWeight.w600)),
      );
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Pilih Paket Top up Token',
                      style: _text.copyWith(
                          fontSize: 18, fontWeight: FontWeight.w700)),
                ),
                IconButton(
                  tooltip: 'Tutup',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Flexible(
              child: switch (options) {
                AsyncData(value: final TokenOptions o) => ListView(
                    shrinkWrap: true,
                    children: [
                      tile(null),
                      for (final b in o.bundles) tile(b),
                    ],
                  ),
                AsyncLoading() => const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                _ => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Paket token gagal dimuat.',
                          style: _text.copyWith(fontSize: 14)),
                      TextButton(
                          onPressed: () => ref.invalidate(tokenOptionsProvider),
                          child: const Text('Coba lagi')),
                    ],
                  ),
              },
            ),
          ],
        ),
      ),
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
