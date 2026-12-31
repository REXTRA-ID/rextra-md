import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/presentation/widgets/auth_kit.dart';
import '../../jejakstudi/domain/education_models.dart';
import '../data/club_repository.dart';

/// Penawaran Free Trial setelah hasil persona (RFS Rextra Club 1.1.1 dan
/// 1.2.3). User memilih klaim Starter Plan atau tetap di Standard, lalu
/// lanjut ke [next]. User yang tidak berhak, atau statusnya gagal dimuat,
/// langsung diteruskan supaya onboarding tidak tertahan.
class FreeTrialOfferPage extends ConsumerStatefulWidget {
  const FreeTrialOfferPage({super.key, required this.next});

  /// Rute tujuan sesudah halaman ini (rute internal, diawali "/").
  final String next;

  @override
  ConsumerState<FreeTrialOfferPage> createState() => _FreeTrialOfferPageState();
}

enum _Phase { loading, offer, claiming, claimed }

class _FreeTrialOfferPageState extends ConsumerState<FreeTrialOfferPage> {
  _Phase _phase = _Phase.loading;
  bool _failed = false;
  DateTime? _until;
  int _days = 30;

  String get _next => widget.next.startsWith('/') ? widget.next : '/home';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final status = await ref.read(clubRepositoryProvider).fetch();
    if (!mounted) return;
    if (status == null || !status.canClaimStarter) {
      context.go(_next);
      return;
    }
    setState(() {
      _days = status.trialDays;
      _phase = _Phase.offer;
    });
  }

  Future<void> _claim() async {
    setState(() {
      _phase = _Phase.claiming;
      _failed = false;
    });
    final repo = ref.read(clubRepositoryProvider);
    if (!await repo.claimStarter()) {
      if (mounted) {
        setState(() {
          _phase = _Phase.offer;
          _failed = true;
        });
      }
      return;
    }
    final status = await repo.fetch();
    ref.invalidate(membershipStatusProvider);
    if (!mounted) return;
    setState(() {
      _until = status?.expiredAt?.toLocal();
      _phase = _Phase.claimed;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: SafeArea(
          child: switch (_phase) {
            _Phase.loading => const Center(child: CircularProgressIndicator()),
            _Phase.claimed => _Claimed(
                until: _until,
                days: _days,
                onContinue: () => context.go(_next)),
            _ => _Offer(
                days: _days,
                claiming: _phase == _Phase.claiming,
                failed: _failed,
                onClaim: _claim,
                onSkip: () => context.go(_next),
              ),
          },
        ),
      ),
    );
  }
}

const _ink = AuthColors.ink;
const _text = TextStyle(fontFamily: 'Poppins', color: _ink);

class _Offer extends StatelessWidget {
  const _Offer({
    required this.days,
    required this.claiming,
    required this.failed,
    required this.onClaim,
    required this.onSkip,
  });

  final int days;
  final bool claiming, failed;
  final VoidCallback onClaim, onSkip;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            children: [
              _Banner(days: days),
              const SizedBox(height: 24),
              _Point(
                icon: Icons.explore_outlined,
                text:
                    'Jelajahi fitur unggulan REXTRA dengan akses terbatas selama $days hari.',
              ),
              const _Point(
                icon: Icons.redeem_outlined,
                text:
                    'Hanya bisa diklaim sekali per akun dan tidak termasuk token.',
              ),
              if (days < 30)
                _Point(
                  icon: Icons.info_outline_rounded,
                  text: 'Uji cobanya $days hari karena akun dengan email ini '
                      'dihapus kurang dari 1 bulan yang lalu.',
                ),
              _Point(
                icon: Icons.update_rounded,
                text:
                    'Setelah $days hari, status kembali ke Standard secara otomatis. Kamu bisa berlangganan Rextra Club kapan saja.',
              ),
              if (failed)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('Free Trial belum bisa diklaim. Coba lagi.',
                      style: _text.copyWith(
                          fontSize: 13, color: AuthColors.error)),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: Column(
            children: [
              AuthPrimaryButton(
                  label: 'Klaim Free Trial',
                  loading: claiming,
                  onPressed: onClaim),
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: TextButton(
                  onPressed: claiming ? null : onSkip,
                  style: TextButton.styleFrom(
                      foregroundColor: AuthColors.body,
                      textStyle: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 14,
                          fontWeight: FontWeight.w500)),
                  child: const Text('Nanti saja'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.days});
  final int days;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF015DFC), Color(0xFF0A7BF0), Color(0xFF20D4E2)],
          stops: [0, .6, 1],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.workspace_premium_rounded,
                color: Colors.white, size: 28),
          ),
          const SizedBox(height: 16),
          Text('Persona selesai',
              style: _text.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withValues(alpha: .9))),
          const SizedBox(height: 4),
          Text('Coba Starter Plan gratis $days\u00A0hari',
              style: _text.copyWith(
                  fontSize: 21,
                  height: 1.3,
                  fontWeight: FontWeight.w700,
                  color: Colors.white)),
          const SizedBox(height: 8),
          Text(
              'Klaim Free Trial sekarang, atau tetap di Standard dan putuskan nanti.',
              style: _text.copyWith(
                  fontSize: 13.5, height: 1.5, color: Colors.white)),
        ],
      ),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF1FF),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: AuthColors.blue, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Text(text,
                  style: _text.copyWith(
                      fontSize: 14, height: 1.5, color: AuthColors.body)),
            ),
          ),
        ],
      ),
    );
  }
}

class _Claimed extends StatelessWidget {
  const _Claimed(
      {required this.until, required this.days, required this.onContinue});
  final int days;
  final DateTime? until;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final d = until;
    final validity = d == null
        ? 'Berlaku $days hari mulai hari ini'
        : 'Berlaku sampai ${d.day} ${MonthYear.monthNames[d.month - 1]} ${d.year}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: const BoxDecoration(
                          color: Color(0xFFEAF1FF), shape: BoxShape.circle),
                      child: const Icon(Icons.check_rounded,
                          color: AuthColors.blue, size: 40),
                    ),
                    const SizedBox(height: 20),
                    Text('Free Trial aktif',
                        textAlign: TextAlign.center,
                        style: _text.copyWith(
                            fontSize: 20, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Text(validity,
                        textAlign: TextAlign.center,
                        style: _text.copyWith(
                            fontSize: 14, color: AuthColors.body)),
                    const SizedBox(height: 4),
                    Text('Status Starter Plan sudah aktif di akunmu.',
                        textAlign: TextAlign.center,
                        style: _text.copyWith(
                            fontSize: 14, height: 1.5, color: AuthColors.body)),
                  ],
                ),
              ),
            ),
          ),
          AuthPrimaryButton(label: 'Lanjutkan', onPressed: onContinue),
        ],
      ),
    );
  }
}
