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
                    _QuickActions(status: o.status),
                    if (o.status.expiryAt(DateTime.now()) !=
                        MembershipExpiry.active) ...[
                      const SizedBox(height: 14),
                      MembershipExpiryAlert(status: o.status),
                    ],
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

String _date(DateTime d) {
  final l = d.toLocal();
  return '${l.day} ${MonthYear.monthNames[l.month - 1]} ${l.year}';
}

/// Masa aktif: tanggal berakhir dan sisa hari (amber saat ≤ 7 hari).
class _Validity extends StatelessWidget {
  const _Validity({required this.status});
  final MembershipStatus status;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final until = status.expiredAt;
    final expiry = status.expiryAt(now);
    final (String? pill, Color fg, Color bg) = switch (expiry) {
      _ when until == null => (null, AuthColors.body, Colors.white),
      MembershipExpiry.ended => (
          'Berakhir',
          const Color(0xFFB42318),
          const Color(0xFFFDECEC)
        ),
      MembershipExpiry.ending => (
          'Sisa ${status.daysLeft(now)} hari',
          const Color(0xFF9A4F00),
          const Color(0xFFFFF1DF)
        ),
      MembershipExpiry.active => (
          'Sisa ${status.daysLeft(now)} hari',
          AuthColors.blue,
          const Color(0xFFE8F0FF)
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE4E7EE)),
      ),
      child: Row(
        children: [
          const Icon(Icons.event_available_rounded,
              color: AuthColors.blue, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
                until == null
                    ? 'Standard berlaku tanpa batas waktu.'
                    : expiry == MembershipExpiry.ended
                        ? 'Berakhir ${_date(until)}'
                        : 'Aktif hingga ${_date(until)}',
                style: _text.copyWith(fontSize: 14, color: AuthColors.body)),
          ),
          if (pill != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                  color: bg, borderRadius: BorderRadius.circular(999)),
              child: Text(pill,
                  style: _text.copyWith(
                      fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
            ),
        ],
      ),
    );
  }
}

/// Tombol cepat: Top Up Token, kelola paket (labelnya mengikuti keadaan),
/// dan Riwayat Transaksi.
class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.status});
  final MembershipStatus status;

  @override
  Widget build(BuildContext context) {
    final plan = status.planName;
    final planLabel = switch (status.expiryAt(DateTime.now())) {
      _ when plan == 'Standard' || plan == 'Starter' => 'Pilih Paket',
      MembershipExpiry.ending || MembershipExpiry.ended => 'Perpanjang',
      _ when plan == 'Max' => 'Kelola Paket',
      _ => 'Upgrade Paket',
    };
    return IntrinsicHeight(
        child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _QuickAction(
            icon: Icons.toll_rounded,
            label: 'Top Up Token',
            onTap: () => context.push('/token')),
        const SizedBox(width: 8),
        _QuickAction(
            icon: Icons.workspace_premium_rounded,
            label: planLabel,
            onTap: () => context.push('/club/plans')),
        const SizedBox(width: 8),
        _QuickAction(
            icon: Icons.receipt_long_rounded,
            label: 'Riwayat Transaksi',
            onTap: () => context.push('/club/transactions')),
      ],
    ));
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction(
      {required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              constraints: const BoxConstraints(minHeight: 88),
              padding: const EdgeInsets.fromLTRB(3, 12, 3, 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE4E7EE)),
              ),
              child: Column(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(
                        color: Color(0xFFE8F0FF), shape: BoxShape.circle),
                    child: Icon(icon, color: AuthColors.blue, size: 21),
                  ),
                  const SizedBox(height: 8),
                  Text(label,
                      textAlign: TextAlign.center,
                      style: _text.copyWith(
                          fontSize: 12,
                          height: 1.3,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        ),
      );
}

/// Pengingat masa aktif (UX Rextra Club 2): amber lembut saat sisa ≤ 7
/// hari, merah lembut setelah berakhir. Nadanya mengingatkan, tidak
/// menekan.
class MembershipExpiryAlert extends StatelessWidget {
  const MembershipExpiryAlert({super.key, required this.status});
  final MembershipStatus status;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final ended = status.expiryAt(now) == MembershipExpiry.ended;
    final trial = status.planName == 'Starter';
    final days = status.daysLeft(now) ?? 0;
    final when = days == 0 ? 'hari ini' : 'dalam $days hari';
    final until = status.expiredAt;
    final grace = status.graceUntil;
    final (String title, String body) = switch ((trial, ended)) {
      (true, false) => (
          'Masa uji coba kamu akan segera berakhir',
          'Masa uji coba Starter kamu akan berakhir $when. Pilih paket '
              'REXTRA CLUB untuk tetap menikmati akses fitur tanpa gangguan.'
        ),
      (true, true) => (
          'Masa uji coba kamu sudah berakhir',
          'Pilih paket REXTRA CLUB untuk kembali menikmati akses fitur.'
        ),
      (false, false) => (
          'Membership kamu akan segera berakhir',
          'Langganan REXTRA CLUB kamu akan berakhir $when. Perpanjang '
              'sekarang untuk tetap menikmati akses fitur tanpa gangguan.'
        ),
      (false, true) => (
          'Membership kamu sudah berakhir',
          grace != null && until != null
              ? 'Paket ${status.planName} berakhir ${_date(until)}. '
                  'Perpanjang sebelum ${_date(grace)} agar tidak kembali ke '
                  'Standard.'
              : 'Perpanjang untuk kembali menikmati akses fitur REXTRA.'
        ),
    };
    final (Color bg, Color line, Color accent) = ended
        ? (
            const Color(0xFFFDECEC),
            const Color(0xFFF3B4B4),
            const Color(0xFFB42318)
          )
        : (
            const Color(0xFFFFF7E6),
            const Color(0xFFF5C26B),
            const Color(0xFF9A4F00)
          );
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                    ended
                        ? Icons.event_busy_rounded
                        : Icons.hourglass_bottom_rounded,
                    color: accent,
                    size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: _text.copyWith(
                              fontSize: 15, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(body,
                          style: _text.copyWith(
                              fontSize: 13.5,
                              height: 1.45,
                              color: AuthColors.ink)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => context.push('/club/plans'),
              style: FilledButton.styleFrom(
                backgroundColor: AuthColors.blue,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                textStyle: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600),
              ),
              child:
                  Text(trial ? 'Pilih Paket Sekarang' : 'Perpanjang Sekarang'),
            ),
          ],
        ),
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
