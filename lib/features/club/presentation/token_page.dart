import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/live/live_updates.dart';
import '../../../core/utils/indo_date.dart';
import '../../../core/utils/nav_utils.dart';
import '../../../core/utils/rupiah.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../data/checkout_repository.dart';
import 'payment_method_widgets.dart';
import 'promo_page.dart';
import '../../panduan/guide_content.dart';
import '../../panduan/guide_spotlight.dart';

const _text = TextStyle(fontFamily: 'Poppins', color: AuthColors.ink);

/// Token Rextra (RFS Rextra Club G.2): saldo, beli paket token atau jumlah
/// lain dengan harga bertingkat, bayar lewat Xendit, dan riwayat token.
class TokenPage extends ConsumerStatefulWidget {
  const TokenPage({super.key, this.bundleId, this.tokens, this.promoCode});

  /// Pilihan awal, mis. dari Ulangi Transaksi: paket token, atau jumlah
  /// bebas bila tidak ada paket, dan kode promo.
  final String? bundleId;
  final int? tokens;
  final String? promoCode;

  @override
  ConsumerState<TokenPage> createState() => _TokenPageState();
}

class _TokenPageState extends ConsumerState<TokenPage>
    with PaymentMethodState<TokenPage> {
  TokenBundle? _bundle;
  final _custom = TextEditingController();
  bool _paying = false;

  /// Kode promo yang dipilih; server yang memutuskan berlaku atau tidak.
  String? _promo;

  /// Harga terakhir dari server, ditampilkan selama harga baru dihitung.
  TokenQuote? _last;

  @override
  void initState() {
    super.initState();
    final promo = widget.promoCode ?? '';
    if (promo.isNotEmpty) _promo = promo;
    final bundle = widget.bundleId ?? '';
    if (bundle.isNotEmpty) {
      ref.read(checkoutRepositoryProvider).tokenOptions().then((o) {
        if (!mounted || _bundle != null || _custom.text.isNotEmpty) return;
        for (final b in o?.bundles ?? const <TokenBundle>[]) {
          if (b.id == bundle) setState(() => _bundle = b);
        }
      });
    } else if ((widget.tokens ?? 0) > 0) {
      _custom.text = '${widget.tokens}';
    }
  }

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  int? get _customTokens => int.tryParse(_custom.text);

  String? _customError(TokenOptions o) {
    final n = _customTokens;
    if (_custom.text.isEmpty || n == null) return null;
    if (n < o.minTokens) return 'Minimal ${thousands(o.minTokens)} token';
    if (n > o.maxTokens) {
      return 'Maksimal ${thousands(o.maxTokens)} token sekali beli';
    }
    return null;
  }

  /// Token dan harga yang akan dibayar; null bila belum ada pilihan sah.
  (int tokens, int price)? _choice(TokenOptions o) {
    final b = _bundle;
    if (b != null) return (b.tokens, b.price);
    final n = _customTokens;
    if (n == null || _customError(o) != null) return null;
    return (n, o.priceFor(n));
  }

  void _pickBundle(TokenBundle b) {
    _custom.clear();
    setState(() => _bundle = b);
  }

  Future<void> _pay(TokenOptions o, TokenQuote? q) async {
    final c = channel;
    final pick = _choice(o);
    if (c == null || pick == null) return;
    final number = checkPhone();
    if (!number.ok) return;
    setState(() => _paying = true);
    final promo = q?.promoCode ?? '';
    final result = await ref.read(checkoutRepositoryProvider).topup(
          bundleId: _bundle?.id,
          tokens: _bundle == null ? pick.$1 : null,
          method: c.code,
          phone: number.phone,
          promoCode: promo.isEmpty ? null : promo,
        );
    if (!mounted) return;
    setState(() => _paying = false);
    await openCheckoutResult(context, result, purchase: 'token');
  }

  @override
  Widget build(BuildContext context) {
    final options = ref.watch(tokenOptionsProvider);
    void back() => popOrGo(context, '/club/status');
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        appBar: AuthAppBar(title: 'Token Rextra', onBack: back),
        body: switch (options) {
          AsyncData(value: final TokenOptions o) => _body(o),
          AsyncLoading() => const Center(child: CircularProgressIndicator()),
          _ => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Pilihan token gagal dimuat.',
                      style: _text.copyWith(fontSize: 14)),
                  TextButton(
                      onPressed: () => ref.invalidate(tokenOptionsProvider),
                      child: const Text('Coba lagi')),
                ],
              ),
            ),
        },
      ),
    );
  }

  Widget _body(TokenOptions o) {
    final pick = _choice(o);
    final c = channel;
    // Dengan kode promo, harga dihitung server; tanpa itu cukup dari tier.
    final promo = _promo;
    final bundleId = _bundle?.id;
    final tokens = _bundle == null ? pick?.$1 : null;
    TokenQuote? q;
    var busy = false;
    if (pick != null && promo != null) {
      final async = ref.watch(tokenQuoteProvider((bundleId, tokens, promo)));
      q = async.valueOrNull;
      if (q != null) _last = q;
      busy = async.isLoading;
      if (busy) q = _last;
    }
    final discount = busy ? 0 : q?.discount ?? 0;
    final total = (pick?.$2 ?? 0) - discount;
    final fee = adminFeeFor(ref, c);
    final usable = pick != null && c != null && c.allows(total + fee) && !busy;
    final n = _customTokens;
    final query = PromoQuery(bundleId: bundleId, tokens: tokens);
    return GuideHost(GuideId.token,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                // Riwayat di ujung ikut dibangun, untuk Panduan Rexi.
                scrollCacheExtent: const ScrollCacheExtent.pixels(4000),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  const GuideTarget('token.saldo', child: _Balance()),
                  const SizedBox(height: 22),
                  _heading('Pilih paket'),
                  const SizedBox(height: 10),
                  GuideTarget('token.paket',
                      child: _Bundles(
                          bundles: o.bundles,
                          selected: _bundle,
                          onPick: _pickBundle)),
                  const SizedBox(height: 18),
                  _heading('Atau jumlah lain'),
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('custom-tokens'),
                    controller: _custom,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(5),
                    ],
                    onChanged: (_) => setState(() => _bundle = null),
                    style: _text.copyWith(fontSize: 15),
                    decoration: authInputDecoration('Mis. 30').copyWith(
                      suffixText: 'token',
                      errorText: _customError(o),
                      helperText: '${thousands(o.minTokens)} sampai '
                          '${thousands(o.maxTokens)} token. Makin banyak, '
                          'makin murah per token.',
                      helperMaxLines: 2,
                      helperStyle: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: AuthColors.body),
                    ),
                  ),
                  if (_bundle == null &&
                      n != null &&
                      _customError(o) == null) ...[
                    const SizedBox(height: 8),
                    Text(
                        '${thousands(n)} token × ${rupiah(o.pricePerToken(n))}',
                        style: _text.copyWith(
                            fontSize: 13, fontWeight: FontWeight.w600)),
                  ],
                  if (o.tiers.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    _TierScheme(
                        tiers: o.tiers,
                        active: _bundle == null && _customError(o) == null
                            ? n
                            : null),
                  ],
                  const SizedBox(height: 22),
                  PaymentMethodPicker(
                    total: total,
                    selected: c,
                    onSelect: selectChannel,
                    phone: phone,
                    phoneError: phoneError,
                    onPhoneChanged: onPhoneChanged,
                  ),
                  if (pick != null) ...[
                    const SizedBox(height: 22),
                    PromoRow(
                      query: query,
                      code: promo,
                      discount: discount,
                      error: busy ? '' : q?.promoError ?? '',
                      onPick: () async {
                        final code = await openPromoPage(context,
                            query: query, selected: promo);
                        if (code != null && mounted)
                          setState(() => _promo = code);
                      },
                      onRemove: () => setState(() => _promo = null),
                    ),
                  ],
                  const SizedBox(height: 22),
                  _heading('Riwayat token'),
                  const SizedBox(height: 10),
                  const _History(),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: GuideTarget('token.riwayat',
                        child: TextButton.icon(
                          onPressed: () =>
                              context.push('/club/transactions?category=token'),
                          style: TextButton.styleFrom(
                            foregroundColor: AuthColors.blue,
                            minimumSize: const Size(0, 44),
                            textStyle: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 14,
                                fontWeight: FontWeight.w600),
                          ),
                          icon:
                              const Icon(Icons.receipt_long_rounded, size: 20),
                          label: const Text('Lihat riwayat transaksi'),
                        )),
                  ),
                ],
              ),
            ),
            PaymentTotalBar(
              lines: [
                if (pick != null)
                  ('${thousands(pick.$1)} token', rupiah(pick.$2)),
                if (discount > 0)
                  ('Diskon (${q!.promoCode})', '−${rupiah(discount)}'),
              ],
              total: total,
              fee: pick == null ? 0 : fee,
              saving: discount,
              busy: busy,
              paying: _paying,
              onPay: usable && !_paying ? () => _pay(o, q) : null,
            ),
          ],
        ));
  }

  static Widget _heading(String s) =>
      Text(s, style: _text.copyWith(fontSize: 16, fontWeight: FontWeight.w700));
}

class _Balance extends ConsumerWidget {
  const _Balance();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = ref.watch(tokenBalanceProvider);
    ref.listen(liveBalanceProvider, (_, next) {
      if (next == null || next == balance.valueOrNull) return;
      ref.invalidate(tokenBalanceProvider);
      ref.invalidate(tokenHistoryProvider);
    });
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AuthColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Saldo token',
              style: _text.copyWith(fontSize: 13, color: AuthColors.body)),
          const SizedBox(height: 4),
          switch (balance) {
            AsyncData(value: final int b) => Text(thousands(b),
                style: _text.copyWith(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: AuthColors.blue)),
            AsyncLoading() => const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.5))),
            _ => Row(
                children: [
                  Text('Saldo gagal dimuat.',
                      style: _text.copyWith(fontSize: 14)),
                  TextButton(
                      onPressed: () => ref.invalidate(tokenBalanceProvider),
                      child: const Text('Coba lagi')),
                ],
              ),
          },
          const SizedBox(height: 4),
          Text(
              'Token dipakai untuk fitur berbasis AI dan tidak punya batas '
              'waktu.',
              style: _text.copyWith(
                  fontSize: 13, height: 1.5, color: AuthColors.body)),
        ],
      ),
    );
  }
}

class _Bundles extends StatelessWidget {
  const _Bundles(
      {required this.bundles, required this.selected, required this.onPick});
  final List<TokenBundle> bundles;
  final TokenBundle? selected;
  final ValueChanged<TokenBundle> onPick;

  @override
  Widget build(BuildContext context) {
    if (bundles.isEmpty) {
      return Text('Belum ada paket token. Isi jumlah lain di bawah.',
          style: _text.copyWith(fontSize: 14, color: AuthColors.body));
    }
    return LayoutBuilder(builder: (context, box) {
      final width = (box.maxWidth - 10) / 2;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final b in bundles)
            SizedBox(
              width: width,
              child: _BundleCard(
                  bundle: b,
                  selected: selected?.id == b.id,
                  onTap: () => onPick(b)),
            ),
        ],
      );
    });
  }
}

class _BundleCard extends StatelessWidget {
  const _BundleCard(
      {required this.bundle, required this.selected, required this.onTap});
  final TokenBundle bundle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? const Color(0xFFEEF3FF) : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
                color: selected ? AuthColors.blue : AuthColors.line,
                width: selected ? 1.5 : 1),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (bundle.name.isNotEmpty)
                        Text(bundle.name,
                            style: _text.copyWith(
                                fontSize: 12, color: AuthColors.body)),
                      if (bundle.label.isNotEmpty)
                        Container(
                          key: const Key('bundle-badge'),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AuthColors.blue,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(bundle.label,
                              style: _text.copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('${thousands(bundle.tokens)} token',
                      style: _text.copyWith(
                          fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(rupiah(bundle.price),
                      style: _text.copyWith(
                          fontSize: 14, fontWeight: FontWeight.w600)),
                  Text('${rupiah(bundle.pricePerToken)} per token',
                      style:
                          _text.copyWith(fontSize: 12, color: AuthColors.body)),
                ],
              ),
            ),
          ),
        ),
      );
}

/// Harga bertingkat untuk jumlah lain: makin banyak, makin murah per token.
/// Hemat dihitung terhadap harga tier pertama.
class _TierScheme extends StatelessWidget {
  const _TierScheme({required this.tiers, required this.active});
  final List<TokenTier> tiers;

  /// Jumlah yang sedang diisi; tier yang memuatnya ditandai.
  final int? active;

  static String _range(TokenTier t) {
    if (t.to == 0) return '${thousands(t.from)}+ token';
    if (t.to == t.from) return '${thousands(t.from)} token';
    return '${thousands(t.from)}–${thousands(t.to)} token';
  }

  @override
  Widget build(BuildContext context) {
    final base = tiers.first.price;
    final n = active;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AuthColors.line),
      ),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Skema Harga Token',
              style: _text.copyWith(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text('Berlaku untuk jumlah lain, dihitung dari jumlah sekali beli.',
              style: _text.copyWith(fontSize: 12, color: AuthColors.body)),
          const SizedBox(height: 6),
          for (final t in tiers)
            _tierRow(
              t,
              base,
              n != null && n >= t.from && (t.to == 0 || n <= t.to),
            ),
        ],
      ),
    );
  }

  Widget _tierRow(TokenTier t, int base, bool on) {
    final save = base > 0 ? ((base - t.price) * 100 / base).round() : 0;
    return Container(
      key: on ? const Key('tier-active') : null,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: on ? const Color(0xFFEEF3FF) : null,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: on ? AuthColors.blue : Colors.transparent),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_range(t),
                    style: _text.copyWith(
                        fontSize: 13, fontWeight: FontWeight.w600)),
                Text(save > 0 ? 'Hemat $save%' : 'Harga dasar',
                    style: _text.copyWith(
                        fontSize: 12,
                        color: save > 0
                            ? const Color(0xFF1B7A3E)
                            : AuthColors.body)),
              ],
            ),
          ),
          Text('${rupiah(t.price)}/token',
              style: _text.copyWith(fontSize: 13, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _History extends ConsumerWidget {
  const _History();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(tokenHistoryProvider);
    return switch (history) {
      AsyncData(value: final List<TokenHistoryEntry> list) when list.isEmpty =>
        Text('Belum ada riwayat token.',
            style: _text.copyWith(fontSize: 14, color: AuthColors.body)),
      AsyncData(value: final List<TokenHistoryEntry> list) => Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AuthColors.line),
          ),
          child: Column(
            children: [
              for (final (i, e) in list.indexed) ...[
                if (i > 0) const Divider(height: 1, color: AuthColors.line),
                _HistoryRow(entry: e),
              ],
            ],
          ),
        ),
      AsyncLoading() => const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator())),
      _ => Row(
          children: [
            Expanded(
                child: Text('Riwayat token gagal dimuat.',
                    style: _text.copyWith(fontSize: 14))),
            TextButton(
                onPressed: () => ref.invalidate(tokenHistoryProvider),
                child: const Text('Coba lagi')),
          ],
        ),
    };
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.entry});
  final TokenHistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final at = entry.at;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    entry.description.isEmpty
                        ? (entry.incoming ? 'Token masuk' : 'Token terpakai')
                        : entry.description,
                    style: _text.copyWith(
                        fontSize: 14, fontWeight: FontWeight.w500)),
                if (at != null)
                  Text(indoDate(at),
                      style:
                          _text.copyWith(fontSize: 12, color: AuthColors.body)),
              ],
            ),
          ),
          Text(
              entry.incoming
                  ? '+${thousands(entry.amount)}'
                  : '−${thousands(entry.amount)}',
              style: _text.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: entry.incoming
                      ? const Color(0xFF15803D)
                      : AuthColors.ink)),
        ],
      ),
    );
  }
}
