import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../jejakstudi/domain/education_models.dart';
import '../data/club_repository.dart';
import 'membership_widgets.dart';

/// Dimuat ulang setelah pembayaran berhasil.
final membershipOverviewProvider =
    FutureProvider.autoDispose<MembershipOverview?>(
        (ref) => ref.watch(clubRepositoryProvider).overview());

const _text = TextStyle(fontFamily: 'Poppins', color: AuthColors.ink);

/// Status membership: banner paket, masa berlaku, dan hak akses
/// (`/my/membership` + `/my/membership/dashboard`).
class MembershipStatusPage extends ConsumerWidget {
  const MembershipStatusPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(membershipOverviewProvider);
    void back() => popOrGo(context, '/home');
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F7FB),
        body: SafeArea(
          child: switch (async) {
            AsyncData(value: final MembershipOverview o) => RefreshIndicator(
                onRefresh: () => ref.refresh(membershipOverviewProvider.future),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  children: [
                    MembershipBanner(
                        status: o.status, tokens: o.tokenBalance, onBack: back),
                    const SizedBox(height: 14),
                    _Validity(status: o.status),
                    const SizedBox(height: 14),
                    _PlansButton(status: o.status),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => context.push('/token'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AuthColors.blue,
                        side: const BorderSide(color: AuthColors.blue),
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        textStyle: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 15,
                            fontWeight: FontWeight.w600),
                      ),
                      icon: const Icon(Icons.toll_rounded, size: 20),
                      label: const Text('Beli token'),
                    ),
                    const SizedBox(height: 4),
                    TextButton.icon(
                      onPressed: () => context.push('/club/transactions'),
                      style: TextButton.styleFrom(
                        foregroundColor: AuthColors.blue,
                        minimumSize: const Size.fromHeight(44),
                        textStyle: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 14,
                            fontWeight: FontWeight.w600),
                      ),
                      icon: const Icon(Icons.receipt_long_rounded, size: 20),
                      label: const Text('Riwayat Transaksi'),
                    ),
                    const SizedBox(height: 22),
                    Text('Hak Akses Paket',
                        style: _text.copyWith(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    _PlanAccess(overview: o),
                    for (final b in o.benefits) _BenefitTile(benefit: b),
                  ],
                ),
              ),
            AsyncLoading() => const Center(child: CircularProgressIndicator()),
            _ => _Failed(
                onBack: back,
                onRetry: () => ref.invalidate(membershipOverviewProvider)),
          },
        ),
      ),
    );
  }
}

/// Hak akses paket Club dalam kartu bergaya slide REXTRA Club. Non-Club
/// tanpa daftar fitur dari server melihat ajakan memilih paket.
class _PlanAccess extends StatelessWidget {
  const _PlanAccess({required this.overview});
  final MembershipOverview overview;

  @override
  Widget build(BuildContext context) {
    final plan = overview.status.planName;
    final benefits = benefitsForPeriod(
        overview.planBenefits.isNotEmpty
            ? overview.planBenefits
            : planBenefits[plan] ?? const <String>[],
        overview.status.durationMonths ?? 1);
    if (benefits.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: PlanSlideCard(plan: plan, benefits: benefits),
      );
    }
    if (overview.benefits.isNotEmpty) return const SizedBox.shrink();
    return Text(
        plan == 'Standard'
            ? 'Kamu belum berlangganan Rextra Club. Pilih paket untuk '
                'mendapatkan token AI dan akses fitur unggulan REXTRA.'
            : 'Hak akses paketmu belum tersedia.',
        style:
            _text.copyWith(fontSize: 14, height: 1.5, color: AuthColors.body));
  }
}

/// Jalan ke pemilihan paket: membeli Rextra Club, atau bagi pelanggan
/// memperpanjang dan pindah paket.
class _PlansButton extends StatelessWidget {
  const _PlansButton({required this.status});
  final MembershipStatus status;

  @override
  Widget build(BuildContext context) {
    final club = status.planName != 'Standard' && status.planName != 'Starter';
    return FilledButton.icon(
      onPressed: () => context.push('/club/plans'),
      style: FilledButton.styleFrom(
        backgroundColor: AuthColors.blue,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(
            fontFamily: 'Poppins', fontSize: 15, fontWeight: FontWeight.w600),
      ),
      icon: const Icon(Icons.workspace_premium_rounded, size: 20),
      label:
          Text(club ? 'Perpanjang atau ubah paket' : 'Pilih Paket Rextra Club'),
    );
  }
}

class _Validity extends StatelessWidget {
  const _Validity({required this.status});
  final MembershipStatus status;

  @override
  Widget build(BuildContext context) {
    String date(DateTime d) {
      final l = d.toLocal();
      return '${l.day} ${MonthYear.monthNames[l.month - 1]} ${l.year}';
    }

    final until = status.expiredAt;
    final grace = status.graceUntil;
    final text = grace != null && until != null
        ? 'Paket ${status.planName} berakhir ${date(until)}. Perpanjang '
            'sebelum ${date(grace)} agar tidak kembali ke Standard.'
        : until == null
            ? 'Standard berlaku tanpa batas waktu.'
            : 'Berlaku sampai ${date(until)}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE4E7EE)),
      ),
      child: Row(
        children: [
          grace != null
              ? const Icon(Icons.warning_amber_rounded,
                  color: Color(0xFFB25E00), size: 22)
              : const Icon(Icons.event_available_rounded,
                  color: AuthColors.blue, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: _text.copyWith(fontSize: 14, color: AuthColors.body)),
          ),
        ],
      ),
    );
  }
}

/// Komponen "Sub Fitur": kartu hak akses, terbuka untuk deskripsi/subfitur.
class _BenefitTile extends StatefulWidget {
  const _BenefitTile({required this.benefit});
  final Benefit benefit;

  @override
  State<_BenefitTile> createState() => _BenefitTileState();
}

class _BenefitTileState extends State<_BenefitTile> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final b = widget.benefit;
    final canOpen = b.description.isNotEmpty || b.subFeatures.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: canOpen ? () => setState(() => _open = !_open) : null,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE4E7EE)),
            ),
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF1FF),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.work_rounded,
                          color: AuthColors.blue, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(b.name,
                              style: _text.copyWith(
                                  fontSize: 14, fontWeight: FontWeight.w600)),
                          Text(b.accessLabel,
                              style: _text.copyWith(
                                  fontSize: 12, color: AuthColors.body)),
                        ],
                      ),
                    ),
                    if (b.accessType == 'unlimited')
                      const _AccessPill()
                    else if (canOpen)
                      Icon(
                          _open
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          color: AuthColors.body),
                  ],
                ),
                if (_open) ...[
                  if (b.description.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(b.description,
                          style: _text.copyWith(
                              fontSize: 12.5,
                              height: 1.5,
                              color: AuthColors.body)),
                    ),
                  for (final s in b.subFeatures)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(
                        children: [
                          const SizedBox(width: 46),
                          Expanded(
                            child: Text(s.name,
                                style: _text.copyWith(fontSize: 13)),
                          ),
                          Text(s.accessLabel,
                              style: _text.copyWith(
                                  fontSize: 12, color: AuthColors.body)),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AccessPill extends StatelessWidget {
  const _AccessPill();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F3F7),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.all_inclusive_rounded,
              size: 14, color: AuthColors.ink),
          const SizedBox(width: 4),
          Text('Akses', style: _text.copyWith(fontSize: 11.5)),
        ],
      ),
    );
  }
}

class _Failed extends StatelessWidget {
  const _Failed({required this.onBack, required this.onRetry});
  final VoidCallback onBack, onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: IconButton(
            onPressed: onBack,
            tooltip: 'Kembali',
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          ),
        ),
        Expanded(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Status membership gagal dimuat.',
                    style: _text.copyWith(fontSize: 14)),
                TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
