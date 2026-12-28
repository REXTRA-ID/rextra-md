import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/indo_date.dart';
import '../../../core/utils/rupiah.dart';
import '../../../core/widgets/option_chip.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../data/checkout_repository.dart';
import 'payment_method_widgets.dart';

const _text = TextStyle(fontFamily: 'Poppins', color: AuthColors.ink);
const _green = Color(0xFF17803D);

/// Buka Promo REXTRA untuk pembelian [query]. Mengembalikan kode yang
/// dipilih, atau null bila ditutup tanpa memilih.
Future<String?> openPromoPage(BuildContext context,
        {required PromoQuery query, String? selected}) =>
    Navigator.of(context).push<String>(MaterialPageRoute(
        builder: (_) => PromoPage(query: query, selected: selected)));

/// Promo REXTRA (UX Rextra Club, bagian 7): promo publik untuk pembelian ini
/// dengan filter Semua/Club/Token, syarat yang bisa dibuka, dan kolom
/// untuk kode promo yang tidak ada di daftar. Satu transaksi satu kode.
class PromoPage extends ConsumerStatefulWidget {
  const PromoPage({super.key, required this.query, this.selected});
  final PromoQuery query;

  /// Kode yang sedang dipakai di checkout.
  final String? selected;

  @override
  ConsumerState<PromoPage> createState() => _PromoPageState();
}

class _PromoPageState extends ConsumerState<PromoPage> {
  PromoScope _filter = PromoScope.all;
  String? _open;

  void _use(String code) => Navigator.of(context).pop(code);

  Future<void> _enterCode() async {
    final code = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _RedeemSheet(query: widget.query),
    );
    if (code != null && mounted) _use(code);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(promoListProvider(widget.query));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F7FB),
        appBar: AuthAppBar(
            title: 'Promo REXTRA', onBack: () => Navigator.of(context).pop()),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            OutlinedButton.icon(
              onPressed: _enterCode,
              icon: const Icon(Icons.confirmation_number_outlined, size: 20),
              label: const Text('Masukkan kode promo'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AuthColors.blue,
                side: const BorderSide(color: AuthColors.blue),
                minimumSize: const Size.fromHeight(46),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                textStyle: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              children: [
                for (final (scope, label) in const [
                  (PromoScope.all, 'Semua'),
                  (PromoScope.club, 'Club'),
                  (PromoScope.token, 'Token'),
                ])
                  OptionChip(
                      label: label,
                      selected: _filter == scope,
                      onSelected: () => setState(() => _filter = scope)),
              ],
            ),
            const SizedBox(height: 12),
            ...switch (async) {
              AsyncData(value: final List<Promo> all) => () {
                  final shown = [
                    for (final p in all)
                      if (p.shownIn(_filter)) p
                  ];
                  if (shown.isEmpty) return [_Empty(filter: _filter)];
                  return [
                    for (final p in shown)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: PromoCard(
                          promo: p,
                          selected: p.code == widget.selected,
                          open: _open == p.code,
                          onToggle: () => setState(
                              () => _open = _open == p.code ? null : p.code),
                          onUse: () => _use(p.code),
                        ),
                      ),
                  ];
                }(),
              AsyncLoading() => const [
                  Padding(
                    padding: EdgeInsets.only(top: 48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                ],
              _ => [
                  const SizedBox(height: 32),
                  Text('Promo gagal dimuat.',
                      textAlign: TextAlign.center,
                      style: _text.copyWith(fontSize: 14)),
                  TextButton(
                      onPressed: () =>
                          ref.invalidate(promoListProvider(widget.query)),
                      child: const Text('Coba lagi')),
                ],
            },
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.filter});
  final PromoScope filter;

  @override
  Widget build(BuildContext context) {
    final (title, body) = switch (filter) {
      PromoScope.all => (
          'Tidak ada voucher tersedia',
          'Saat ini belum ada promo yang bisa digunakan. Coba cek lagi nanti.'
        ),
      PromoScope.club => (
          'Tidak ada voucher membership',
          'Saat ini belum ada promo untuk langganan REXTRA Club.'
        ),
      PromoScope.token => (
          'Tidak ada voucher top up token',
          'Saat ini belum ada promo untuk top up token.'
        ),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 40, 16, 0),
      child: Column(
        children: [
          const Icon(Icons.local_offer_outlined,
              size: 44, color: AuthColors.hint),
          const SizedBox(height: 12),
          Text(title,
              textAlign: TextAlign.center,
              style: _text.copyWith(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(body,
              textAlign: TextAlign.center,
              style: _text.copyWith(fontSize: 13, color: AuthColors.body)),
        ],
      ),
    );
  }
}

/// Kartu satu promo: ringkas, atau terbuka dengan syaratnya.
class PromoCard extends StatelessWidget {
  const PromoCard({
    super.key,
    required this.promo,
    required this.selected,
    required this.open,
    required this.onToggle,
    required this.onUse,
  });
  final Promo promo;
  final bool selected;
  final bool open;
  final VoidCallback onToggle;
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    final p = promo;
    final small = _text.copyWith(fontSize: 12, color: AuthColors.body);
    final ends = p.endsAt;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
            color: selected ? AuthColors.blue : AuthColors.line,
            width: selected ? 1.5 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE8F0FF),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(p.code,
                                  style: _text.copyWith(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AuthColors.blue)),
                            ),
                            if (ends != null)
                              Text('Berakhir ${indoDate(ends)}', style: small),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(p.name,
                            style: _text.copyWith(
                                fontSize: 15, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(p.scopeLine, style: small),
                        Text(
                            p.remaining == null
                                ? 'Tanpa batas kuota'
                                : 'Tersisa ${thousands(p.remaining!)} voucher',
                            style: small),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 84,
                    child: Column(
                      children: [
                        Text(p.typeLabel, style: small),
                        Text(p.valueLabel,
                            style: _text.copyWith(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: AuthColors.blue)),
                        const SizedBox(height: 4),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: p.eligible && !selected ? onUse : null,
                            style: clubButtonStyle(height: 36),
                            child: Text(selected ? 'Dipakai' : 'Pakai'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (!p.eligible && p.reason.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline,
                        size: 16, color: AuthColors.body),
                    const SizedBox(width: 6),
                    Expanded(child: Text(p.reason, style: small)),
                  ],
                ),
              ] else if (p.eligible && p.discount > 0 && !selected) ...[
                const SizedBox(height: 8),
                Text('Hemat ${rupiah(p.discount)} untuk pembelian ini',
                    style: small.copyWith(
                        color: _green, fontWeight: FontWeight.w600)),
              ],
              const SizedBox(height: 6),
              Row(
                children: [
                  Text(open ? 'Tutup syarat' : 'Lihat syarat',
                      style: small.copyWith(
                          color: AuthColors.blue, fontWeight: FontWeight.w600)),
                  Icon(open ? Icons.expand_less : Icons.expand_more,
                      size: 18, color: AuthColors.blue),
                ],
              ),
              if (open) ...[
                const SizedBox(height: 6),
                Text('Syarat dan ketentuan voucher:',
                    style: _text.copyWith(
                        fontSize: 13, fontWeight: FontWeight.w600)),
                if (p.description.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(p.description, style: small),
                ],
                const SizedBox(height: 4),
                for (final t in p.terms)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('•  ', style: small),
                        Expanded(child: Text(t, style: small)),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Masukkan kode promo; ditutup dengan kodenya bila berlaku untuk
/// pembelian ini.
class _RedeemSheet extends ConsumerStatefulWidget {
  const _RedeemSheet({required this.query});
  final PromoQuery query;

  @override
  ConsumerState<_RedeemSheet> createState() => _RedeemSheetState();
}

class _RedeemSheetState extends ConsumerState<_RedeemSheet> {
  final _code = TextEditingController();
  bool _checking = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _code.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  /// Kode yang berlaku menurut server, atau pesan kenapa tidak.
  Future<(String code, String error)> _check(String code) async {
    final repo = ref.read(checkoutRepositoryProvider);
    final q = widget.query;
    if (q.isClub) {
      final r = await repo.calculate(
          planId: q.planId ?? '',
          durationId: q.durationId!,
          bundleId: q.bundleId,
          promoCode: code);
      return switch (r) {
        CheckoutQuoted(:final promoCode, :final promoError) => (
            promoCode,
            promoError
          ),
        _ => ('', ''),
      };
    }
    final r = await repo.tokenQuote(
        bundleId: q.bundleId, tokens: q.tokens, promoCode: code);
    return (r?.promoCode ?? '', r?.promoError ?? '');
  }

  Future<void> _submit() async {
    final code = _code.text.trim();
    if (_checking || code.isEmpty) return;
    setState(() {
      _checking = true;
      _error = null;
    });
    final (applied, error) = await _check(code);
    if (!mounted) return;
    if (applied.isNotEmpty) {
      // Kodenya langsung tampil di baris Kode Promo checkout; snackbar di
      // sini akan menutupi tombol Bayar.
      Navigator.of(context).pop(applied);
      return;
    }
    setState(() {
      _checking = false;
      _error = error.isNotEmpty
          ? error
          : 'Kode promo belum bisa diperiksa. Coba lagi.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final canSend = !_checking && _code.text.trim().isNotEmpty;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 12, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Redeem Voucher',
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
          Text('Masukkan kode promo yang kamu miliki untuk menerapkan voucher.',
              style: _text.copyWith(fontSize: 13, color: AuthColors.body)),
          const SizedBox(height: 14),
          TextField(
            key: const Key('promo-code'),
            controller: _code,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            inputFormatters: [LengthLimitingTextInputFormatter(50)],
            style: _text.copyWith(fontSize: 15),
            decoration:
                authInputDecoration('Masukkan kode promo, mis. DISKON10')
                    .copyWith(errorText: _error, errorMaxLines: 3),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: canSend ? _submit : null,
              style: clubButtonStyle(),
              child: _checking
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.5, color: AuthColors.body))
                  : const Text('Terapkan'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Baris "Kode Promo" di checkout: jumlah promo yang bisa dipakai, atau
/// kode yang sedang dipakai beserta potongannya.
class PromoRow extends ConsumerWidget {
  const PromoRow({
    super.key,
    required this.query,
    required this.code,
    required this.discount,
    required this.error,
    required this.onPick,
    required this.onRemove,
  });
  final PromoQuery query;

  /// Kode yang dipilih pengguna; null bila belum.
  final String? code;

  /// Potongan dari server untuk [code].
  final int discount;

  /// Alasan [code] tidak berlaku; kosong bila berlaku.
  final String error;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = code;
    final String value;
    if (c != null) {
      value =
          error.isEmpty && discount > 0 ? '$c • Hemat ${rupiah(discount)}' : c;
    } else {
      final list = ref.watch(promoListProvider(query)).valueOrNull;
      final n = list?.where((p) => p.eligible).length ?? 0;
      value = n > 0 ? 'Ada $n voucher tersedia' : 'Pilih atau masukkan kode';
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Kode Promo',
            style: _text.copyWith(fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
                color: c != null && error.isNotEmpty
                    ? AuthColors.error
                    : AuthColors.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPick,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
              child: Row(
                children: [
                  const Icon(Icons.local_offer_outlined,
                      size: 22, color: AuthColors.blue),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(value,
                        style: _text.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: c != null && error.isEmpty && discount > 0
                                ? _green
                                : AuthColors.ink)),
                  ),
                  if (c != null)
                    IconButton(
                      tooltip: 'Hapus kode promo',
                      onPressed: onRemove,
                      icon: const Icon(Icons.close,
                          size: 20, color: AuthColors.body),
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Icon(Icons.chevron_right,
                          size: 22, color: AuthColors.body),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (c != null && error.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(error,
              style: _text.copyWith(fontSize: 12, color: AuthColors.error)),
        ],
      ],
    );
  }
}
