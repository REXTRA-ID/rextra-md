import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../../core/utils/rupiah.dart';
import '../../../core/widgets/option_chip.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../data/checkout_repository.dart';
import 'transaction_widgets.dart';

const _text = TextStyle(fontFamily: 'Poppins', color: AuthColors.ink);

/// Riwayat Transaksi Rextra Club dan token (UX Rextra Club 23): cari lewat
/// ID atau nama item, pilah Semua / Club / Token, lalu buka detailnya.
class TransactionHistoryPage extends ConsumerStatefulWidget {
  const TransactionHistoryPage(
      {super.key, this.initial = TransactionCategory.all});
  final TransactionCategory initial;

  @override
  ConsumerState<TransactionHistoryPage> createState() =>
      _TransactionHistoryPageState();
}

enum _Load { loading, ready, failed }

class _TransactionHistoryPageState
    extends ConsumerState<TransactionHistoryPage> {
  late TransactionCategory _category = widget.initial;
  final _search = TextEditingController();
  Timer? _debounce;

  _Load _load = _Load.loading;
  final List<TransactionSummary> _items = [];
  int _total = 0;
  int _page = 0;
  bool _loadingMore = false;
  bool _moreFailed = false;

  /// Menandai permintaan terakhir; jawaban permintaan lama diabaikan.
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final request = ++_request;
    setState(() {
      _load = _Load.loading;
      _moreFailed = false;
    });
    final page = await ref
        .read(checkoutRepositoryProvider)
        .transactions(category: _category, search: _search.text);
    if (!mounted || request != _request) return;
    setState(() {
      if (page == null) {
        _load = _Load.failed;
        return;
      }
      _items
        ..clear()
        ..addAll(page.items);
      _total = page.total;
      _page = 0;
      _load = _Load.ready;
    });
  }

  Future<void> _more() async {
    if (_loadingMore || _items.length >= _total) return;
    final request = _request;
    setState(() {
      _loadingMore = true;
      _moreFailed = false;
    });
    final page = await ref.read(checkoutRepositoryProvider).transactions(
        category: _category, search: _search.text, page: _page + 1);
    if (!mounted || request != _request) return;
    setState(() {
      _loadingMore = false;
      if (page == null) {
        _moreFailed = true;
        return;
      }
      _page++;
      _items.addAll(page.items);
      _total = page.total;
    });
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _reload);
  }

  void _pick(TransactionCategory c) {
    if (c == _category) return;
    setState(() => _category = c);
    _reload();
  }

  void _open(TransactionSummary t) => t.status == TransactionStatus.pending
      ? context.push('/club/payment/${t.id}')
      : context.push('/club/transactions/${t.id}');

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F7FB),
        appBar: AuthAppBar(
            title: 'Riwayat Transaksi',
            onBack: () => popOrGo(context, '/club/status')),
        body: Column(
          children: [
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _search,
                    onChanged: _onSearch,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) {
                      _debounce?.cancel();
                      _reload();
                    },
                    style: _text.copyWith(fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Cari transaksi',
                      hintStyle:
                          _text.copyWith(fontSize: 14, color: AuthColors.body),
                      prefixIcon: const Icon(Icons.search_rounded),
                      isDense: true,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final c in TransactionCategory.values)
                        OptionChip(
                            label: c.label,
                            selected: c == _category,
                            onSelected: () => _pick(c)),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    switch (_load) {
      case _Load.loading:
        return ListView(
          padding: const EdgeInsets.all(16),
          physics: const NeverScrollableScrollPhysics(),
          children: const [
            TransactionCardSkeleton(),
            TransactionCardSkeleton(),
            TransactionCardSkeleton(),
          ],
        );
      case _Load.failed:
        return HistoryMessage(
          icon: Icons.cloud_off_rounded,
          title: 'Gagal memuat transaksi',
          body: 'Terjadi kesalahan. Silakan coba lagi.',
          action: 'Coba Lagi',
          onAction: _reload,
        );
      case _Load.ready:
        if (_items.isEmpty) return _empty();
        final more = _items.length < _total;
        return RefreshIndicator(
          onRefresh: _reload,
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (more &&
                  !_moreFailed &&
                  n.metrics.pixels > n.metrics.maxScrollExtent - 300) {
                _more();
              }
              return false;
            },
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: _items.length + (more ? 1 : 0),
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                if (i < _items.length) {
                  final t = _items[i];
                  return TransactionCard(
                      transaction: t, onOpen: () => _open(t));
                }
                return Center(
                  child: _moreFailed
                      ? TextButton(
                          onPressed: _more,
                          child: const Text('Gagal memuat. Coba lagi'))
                      : const Padding(
                          padding: EdgeInsets.all(8),
                          child: CircularProgressIndicator()),
                );
              },
            ),
          ),
        );
    }
  }

  Widget _empty() {
    if (_search.text.trim().isNotEmpty) {
      return const HistoryMessage(
        icon: Icons.search_off_rounded,
        title: 'Transaksi tidak ditemukan',
        body: 'Coba kata kunci lain atau periksa ID transaksi.',
      );
    }
    return switch (_category) {
      TransactionCategory.club => HistoryMessage(
          icon: Icons.receipt_long_rounded,
          title: 'Belum ada transaksi membership',
          body: 'Transaksi membership akan muncul setelah kamu '
              'berlangganan REXTRA Club.',
          action: 'Lihat Paket Membership',
          onAction: () => context.push('/club/plans'),
        ),
      TransactionCategory.token => HistoryMessage(
          icon: Icons.receipt_long_rounded,
          title: 'Belum ada transaksi token',
          body: 'Transaksi top up token akan muncul setelah kamu '
              'membeli token.',
          action: 'Top up Token',
          onAction: () => context.push('/token'),
        ),
      TransactionCategory.all => HistoryMessage(
          icon: Icons.receipt_long_rounded,
          title: 'Belum ada transaksi',
          body: 'Transaksi akan muncul setelah kamu membeli membership '
              'atau top up token.',
          action: 'Lihat Paket Membership',
          onAction: () => context.push('/club/plans'),
        ),
    };
  }
}

/// Satu transaksi di daftar: ID dan status, paling banyak dua item, lalu
/// total, waktu, dan tombol Detail.
class TransactionCard extends StatelessWidget {
  const TransactionCard(
      {super.key, required this.transaction, required this.onOpen});
  final TransactionSummary transaction;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final t = transaction;
    final status = t.status;
    final helper = switch (status) {
      TransactionStatus.pending => 'Selesaikan pembayaran sebelum kedaluwarsa.',
      TransactionStatus.failed when t.paymentStatus != 'failed' =>
        'Batas waktu pembayaran telah berakhir.',
      _ => null,
    };
    final when = t.shownAt;
    return Card(
      margin: EdgeInsets.zero,
      color: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AuthColors.line)),
      child: InkWell(
        onTap: onOpen,
        highlightColor: const Color(0x140057FF),
        splashColor: const Color(0x1F0057FF),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ID tidak boleh terpotong: badge turun ke baris berikutnya
              // bila tidak muat.
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TransactionIdChip(id: t.id),
                  StatusBadge(status: status),
                ],
              ),
              if (helper != null) ...[
                const SizedBox(height: 6),
                Text(helper,
                    style: _text.copyWith(
                        fontSize: 12, height: 1.4, color: AuthColors.body)),
              ],
              const SizedBox(height: 10),
              for (final item in t.items.take(2))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TransactionItemRow(
                      title: item.title,
                      subtitle: item.subtitle,
                      kind: item.kind),
                ),
              const Divider(height: 12, color: AuthColors.line),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(rupiah(t.total),
                            style: _text.copyWith(
                                fontSize: 15, fontWeight: FontWeight.w700)),
                        if (when != null)
                          Text(transactionTime(when),
                              style: _text.copyWith(
                                  fontSize: 12, color: AuthColors.body)),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    onPressed: onOpen,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AuthColors.blue,
                      side: const BorderSide(color: AuthColors.blue),
                      minimumSize: const Size(88, 44),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                      textStyle: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 14,
                          fontWeight: FontWeight.w600),
                    ),
                    child: const Text('Detail'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
