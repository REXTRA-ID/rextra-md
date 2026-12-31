import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/indo_date.dart';
import '../../../core/utils/nav_utils.dart';
import '../../../core/utils/rupiah.dart';
import '../../../core/widgets/date_input_field.dart';
import '../../../core/widgets/option_chip.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../data/checkout_repository.dart';
import 'transaction_widgets.dart';

const _text = TextStyle(fontFamily: 'Poppins', color: AuthColors.ink);

/// Rentang tanggal terpanjang di Riwayat Transaksi; server memakai batas yang
/// sama.
const historyDays = 31;

/// "1 Des 2026"
String _short(DateTime d) =>
    '${d.day} ${indoMonth(d.month).substring(0, 3)} ${d.year}';

typedef _Period = ({DateTime from, DateTime until});

_Period _latest() {
  final now = DateTime.now();
  return (
    from: DateTime(now.year, now.month, now.day - (historyDays - 1)),
    until: DateTime(now.year, now.month, now.day),
  );
}

/// Riwayat Transaksi Rextra Club dan token (UX Rextra Club 23): cari lewat
/// ID atau nama item, pilah Semua / Club / Token, lalu buka detailnya. Yang
/// tampil selalu satu rentang tanggal, paling lama [historyDays] hari
/// (keputusan pengguna, 2026-12-31).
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

  /// Filter status; null = semua status.
  TransactionStatus? _status;
  _Period _period = _latest();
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
    final page = await ref.read(checkoutRepositoryProvider).transactions(
        category: _category,
        search: _search.text,
        status: _status,
        from: _period.from,
        until: _period.until);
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
        category: _category,
        search: _search.text,
        status: _status,
        from: _period.from,
        until: _period.until,
        page: _page + 1);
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

  Future<void> _pickStatus() async {
    final picked = await showModalBottomSheet<(TransactionStatus?,)>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _StatusSheet(selected: _status),
    );
    if (picked == null || picked.$1 == _status || !mounted) return;
    setState(() => _status = picked.$1);
    _reload();
  }

  Future<void> _pickPeriod() async {
    final picked = await showModalBottomSheet<_Period>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _PeriodSheet(initial: _period),
    );
    if (picked == null || picked == _period || !mounted) return;
    setState(() => _period = picked);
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
        appBar: AuthAppBar(
            title: 'Riwayat Transaksi',
            onBack: () => popOrGo(context, '/club/status')),
        body: Column(
          children: [
            Container(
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
                  ActionChip(
                    onPressed: _pickPeriod,
                    tooltip: 'Ubah rentang tanggal',
                    avatar: const Icon(Icons.calendar_month_rounded,
                        size: 18, color: AuthColors.blue),
                    label: Text(
                        '${_short(_period.from)} – ${_short(_period.until)}'),
                    labelStyle: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AuthColors.blue),
                    backgroundColor: const Color(0xFFE8F0FF),
                    side: const BorderSide(color: AuthColors.blue),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final c in TransactionCategory.values)
                        OptionChip(
                            label: c.label,
                            selected: c == _category,
                            onSelected: () => _pick(c)),
                      _StatusButton(status: _status, onTap: _pickStatus),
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
    if (_status != null) {
      return HistoryMessage(
        icon: Icons.search_off_rounded,
        title: 'Transaksi tidak ditemukan',
        body: 'Coba ubah tanggal, filter status, atau kata kunci.',
        action: 'Ubah Tanggal',
        onAction: _pickPeriod,
      );
    }
    if (_search.text.trim().isNotEmpty) {
      return HistoryMessage(
        icon: Icons.search_off_rounded,
        title: 'Transaksi tidak ditemukan',
        body: 'Coba ubah tanggal, kata kunci lain, atau periksa ID transaksi.',
        action: 'Ubah Tanggal',
        onAction: _pickPeriod,
      );
    }
    return HistoryMessage(
      icon: Icons.receipt_long_rounded,
      title: switch (_category) {
        TransactionCategory.club => 'Tidak ada transaksi membership',
        TransactionCategory.token => 'Tidak ada transaksi token',
        TransactionCategory.all => 'Tidak ada transaksi',
      },
      body: 'Belum ada transaksi dari ${indoDate(_period.from)} sampai '
          '${indoDate(_period.until)}. Pilih tanggal lain untuk melihat '
          'transaksi sebelumnya.',
      action: 'Ubah Tanggal',
      onAction: _pickPeriod,
    );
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

/// Tombol filter status; menyala bila ada status yang dipilih.
class _StatusButton extends StatelessWidget {
  const _StatusButton({required this.status, required this.onTap});
  final TransactionStatus? status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final on = status != null;
    return ActionChip(
      onPressed: onTap,
      avatar: Icon(Icons.filter_list_rounded,
          size: 18, color: on ? AuthColors.blue : AuthColors.body),
      label: Text('Status: ${status?.label ?? 'Semua'}'),
      labelStyle: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: on ? AuthColors.blue : AuthColors.body),
      backgroundColor: on ? const Color(0xFFE8F0FF) : Colors.white,
      side: BorderSide(color: on ? AuthColors.blue : AuthColors.line),
    );
  }
}

class _StatusSheet extends StatelessWidget {
  const _StatusSheet({required this.selected});
  final TransactionStatus? selected;

  @override
  Widget build(BuildContext context) {
    void pick(TransactionStatus? s) => Navigator.of(context).pop((s,));
    Widget option(TransactionStatus? s) => RadioListTile<TransactionStatus?>(
          value: s,
          title: Text(s?.label ?? 'Semua status',
              style: _text.copyWith(fontSize: 15)),
        );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Text('Filter status',
                  style: _text.copyWith(
                      fontSize: 17, fontWeight: FontWeight.w700)),
            ),
            RadioGroup<TransactionStatus?>(
              groupValue: selected,
              onChanged: pick,
              child: Column(
                children: [
                  option(null),
                  for (final s in TransactionStatus.values) option(s),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Memilih rentang tanggal. Memindah satu tanggal ikut menggeser yang lain
/// bila rentangnya terbalik atau terlalu panjang, jadi pilihannya selalu sah.
class _PeriodSheet extends StatefulWidget {
  const _PeriodSheet({required this.initial});
  final _Period initial;

  @override
  State<_PeriodSheet> createState() => _PeriodSheetState();
}

class _PeriodSheetState extends State<_PeriodSheet> {
  late DateTime _from = widget.initial.from;
  late DateTime _until = widget.initial.until;

  void _setFrom(DateTime d) => setState(() {
        _from = d;
        final today = _latest().until;
        var last = DateTime(d.year, d.month, d.day + historyDays - 1);
        if (last.isAfter(today)) last = today;
        if (_until.isBefore(d) || _until.isAfter(last)) _until = last;
      });

  void _setUntil(DateTime d) => setState(() {
        _until = d;
        final first = DateTime(d.year, d.month, d.day - (historyDays - 1));
        if (_from.isAfter(d) || _from.isBefore(first)) _from = first;
      });

  @override
  Widget build(BuildContext context) {
    final today = _latest().until;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Rentang tanggal',
                style:
                    _text.copyWith(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('Paling lama 1 bulan ($historyDays hari).',
                style: _text.copyWith(fontSize: 13.5, color: AuthColors.body)),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: DateInputField(
                    fieldKey: const Key('period-from'),
                    label: 'Dari',
                    value: _from,
                    lastDate: today,
                    enabled: true,
                    onChanged: _setFrom,
                    validator: (_) => null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DateInputField(
                    fieldKey: const Key('period-until'),
                    label: 'Sampai',
                    value: _until,
                    lastDate: today,
                    enabled: true,
                    onChanged: _setUntil,
                    validator: (_) => null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            AuthPrimaryButton(
                label: 'Tampilkan',
                loading: false,
                onPressed: () =>
                    Navigator.of(context).pop((from: _from, until: _until))),
          ],
        ),
      ),
    );
  }
}
