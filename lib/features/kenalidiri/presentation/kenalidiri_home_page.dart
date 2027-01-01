import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/live/live_updates.dart';
import '../../../core/brand/brand.dart';
import '../../../core/brand/brand_widgets.dart';
import '../../../core/utils/nav_utils.dart';
import '../../club/data/club_repository.dart';
import '../../club/presentation/membership_widgets.dart';
import '../../persona/presentation/providers/persona_provider.dart';
import '../kenalidiri_controller.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../auth/presentation/widgets/brand_sky.dart';
import 'access_code_sheet.dart';
import 'kenali_hero.dart';
import 'kenali_widgets.dart';
import '../../panduan/guide_content.dart';
import '../../panduan/guide_spotlight.dart';

class KenaliDiriHomePage extends ConsumerStatefulWidget {
  const KenaliDiriHomePage({super.key});

  @override
  ConsumerState<KenaliDiriHomePage> createState() => _KenaliDiriHomePageState();
}

class _KenaliDiriHomePageState extends ConsumerState<KenaliDiriHomePage> {
  /// True until the persona (and its education mission) has been re-read,
  /// so the gate never flashes "needs persona" for a user who has one.
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    Future.microtask(_refresh);
  }

  Future<void> _refresh() async {
    await ref.read(personaProvider.notifier).fetchExistingPersona();
    if (!mounted) return;
    setState(() => _checking = false);
    if (ref.read(kenaliDiriProvider).gate == KenaliGate.open) {
      await ref.read(kenaliDiriProvider.notifier).load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(kenaliDiriProvider);
    ref.listen(liveBalanceProvider, (_, next) {
      if (next != null) {
        ref.read(kenaliDiriProvider.notifier).balanceChanged(next);
      }
    });

    if (_checking) return _page(const KdLoading());

    switch (state.gate) {
      case KenaliGate.needsPersona:
        return _GatePage(
          pose: RexiPose.peta,
          title: 'Kenali persona kariermu dulu',
          body: 'Selesaikan tes persona dulu untuk membuka Kenali Diri.',
          action: 'Mulai Tes Persona',
          onAction: () async {
            await context.push('/persona/welcome');
            if (mounted) _refresh();
          },
        );
      case KenaliGate.needsEducation:
        return _GatePage(
          pose: RexiPose.wisuda,
          title: 'Lengkapi data pendidikan',
          body: 'Simpan data pendidikanmu di Jejak Studi dulu.',
          action: 'Buka Jejak Studi',
          onAction: () async {
            await context.push('/jejak-studi');
            if (mounted) _refresh();
          },
        );
      case KenaliGate.open:
        break;
    }

    final cards = <Widget>[
      _AssessmentCard(
        title: 'Tes Profil Karier',
        description:
            'Kenali minat kariermu lewat RIASEC (gratis), lalu buka Ikigai untuk rekomendasi profesi yang lebih tepat.',
        badge: state.careerProfileBadge,
        price: 'RIASEC gratis · Ikigai 3 token',
        onTap: () => context.push('/kenali/info'),
      ),
      const _AssessmentCard(
        title: 'Tes Gaya Kerja',
        badge: AssessmentBadgeType.penguat,
        price: 'Segera hadir',
        onTap: null,
      ),
    ];

    return GuideHost(GuideId.kenaliDiri,
        ready: !state.loading,
        child: _page(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GuideTarget('kenali.token',
                  child: MembershipStatusCard(
                    status: ref.watch(membershipStatusProvider).valueOrNull,
                    tokenOwned: state.balance,
                    onAddToken: () => showAccessCodeSheet(context),
                  )),
              if (state.error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, color: kdError, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Saldo token dan riwayat belum bisa dimuat.',
                          style: Brand.text(13, color: kdError),
                        ),
                      ),
                      TextButton(
                        onPressed: state.loading ? null : _refresh,
                        child: const Text('Coba lagi'),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: Row(children: [
                      const Flexible(child: KdSectionTitle('Asesmen Karier')),
                      const SizedBox(width: 8),
                      Semantics(
                        label: '${cards.length} tes',
                        excludeSemantics: true,
                        child: KdPill('${cards.length}'),
                      ),
                    ]),
                  ),
                  IconButton(
                    tooltip: 'Informasi kategori tes',
                    onPressed: () => _showInfoSheet(context),
                    icon: const Icon(Icons.info_outline_rounded,
                        color: Brand.blue),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              for (final (i, c) in cards.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Reveal(
                      order: i + 1,
                      child: i == 0 ? GuideTarget('kenali.tes', child: c) : c),
                ),
              if (testResults(state.history).firstOrNull case final latest?)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _LinkTile(
                    icon: Icons.insights_rounded,
                    title: 'Hasil terbaru: ${latest.riasecCode}',
                    subtitle:
                        'Tes ke-${testNumbers(state.history)[latest.id]} · '
                        '${historyDate(latest.startedAt)}',
                    onTap: () {
                      final route = routeForSession(latest.sessionStatus ?? '',
                          latest.testGoal ?? '', latest.sessionToken ?? '');
                      context.push(route ?? '/kenali/history');
                    },
                  ),
                ),
              const SizedBox(height: 6),
              Reveal(
                order: 3,
                child: GuideTarget('kenali.riwayat',
                    child: _LinkTile(
                        icon: Icons.history_rounded,
                        title: 'Lihat Riwayat',
                        subtitle: 'Hasil tes dan rekomendasi profesimu',
                        onTap: () => context.push('/kenali/history'))),
              ),
            ],
          ),
          onRefresh: _refresh,
        ));
  }

  Widget _page(Widget child, {RefreshCallback? onRefresh}) => BrandHeroPage(
        title: 'Kenali Diri',
        heading: 'Kenali potensi diri, temukan karier digital impian',
        pose: RexiPose.potensi,
        onBack: () => popOrGo(context, '/persona/result'),
        onRefresh: onRefresh,
        child: child,
      );

  void _showInfoSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const _InfoBottomSheet(),
    );
  }
}

/// Status membership dan saldo token (komponen "Status Membership").
/// [onAddToken] menampilkan baris "Tambah token" di bawah bar (Kenali Diri);
/// tanpa itu kartunya ringkas (Jejak Studi). Bar membuka halaman status.
class MembershipStatusCard extends StatelessWidget {
  final MembershipStatus? status;
  final int? tokenOwned;
  final VoidCallback? onAddToken;

  const MembershipStatusCard({
    super.key,
    required this.status,
    required this.tokenOwned,
    this.onAddToken,
  });

  @override
  Widget build(BuildContext context) {
    final bar = MembershipBar(
      status: status,
      tokens: tokenOwned,
      onTap: () => context.push('/club/status'),
    );
    if (onAddToken == null) {
      return DecoratedBox(
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16), boxShadow: kenaliShadow),
        child: bar,
      );
    }
    final caption = kenaliText.copyWith(
        fontSize: 12.5, color: AuthColors.body, height: 1.3);
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kenaliCardLine),
        boxShadow: kenaliShadow,
      ),
      child: Column(
        children: [
          bar,
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 2, 0, 2),
            // Teks besar: tombolnya turun ke baris sendiri.
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Ikigai butuh 3 token.', style: caption),
                  TextButton.icon(
                    onPressed: onAddToken,
                    icon:
                        const Icon(Icons.add_circle_outline_rounded, size: 18),
                    label: const Text('Tambah token'),
                    style: TextButton.styleFrom(
                      foregroundColor: AuthColors.blue,
                      textStyle: kenaliText.copyWith(
                          fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Warna label kategori tes. Teks gelap di atas latar muda supaya kontras
/// tetap cukup (PENGUAT hijau tosca tidak terbaca sebagai teks putih).
(Color fg, Color bg) _badgeTone(AssessmentBadgeType b) => switch (b) {
      AssessmentBadgeType.wajib => (
          const Color(0xFFB42318),
          const Color(0xFFFEECEB)
        ),
      AssessmentBadgeType.disarankan => (Brand.blue, Brand.tint),
      AssessmentBadgeType.penguat => (
          const Color(0xFF0F6F6A),
          const Color(0xFFE3F6F5)
        ),
    };

/// Kartu tes. Tes yang tersedia tampil dengan ubin RIASEC; tes yang belum
/// tersedia ([onTap] null) tampil ringkas.
class _AssessmentCard extends StatelessWidget {
  final String title;
  final String? description;
  final AssessmentBadgeType badge;
  final String price;

  /// Null = belum tersedia.
  final VoidCallback? onTap;

  const _AssessmentCard({
    required this.title,
    this.description,
    required this.badge,
    required this.price,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final (badgeFg, badgeBg) = _badgeTone(badge);
    final pills = Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        KdPill(badge.label, fg: badgeFg, bg: badgeBg),
        KdPill(price, fg: Brand.body, bg: Brand.canvas),
      ],
    );
    final content = enabled
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [Brand.tint, Brand.ice]),
                  borderRadius: BorderRadius.vertical(
                      top: Radius.circular(Brand.cardRadius)),
                ),
                child: Padding(
                    padding: EdgeInsets.fromLTRB(16, 18, 16, 18),
                    child: RiasecTileRow()),
              ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    pills,
                    const SizedBox(height: 10),
                    Text(title, style: Brand.title(18)),
                    if (description != null) ...[
                      const SizedBox(height: 4),
                      Text(description!, style: Brand.text(13.5)),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Flexible(
                          child: Text('Lihat detail tes',
                              style: Brand.text(14,
                                  color: Brand.blue, weight: FontWeight.w600)),
                        ),
                        const SizedBox(width: 6),
                        const Icon(Icons.arrow_forward_rounded,
                            size: 18, color: Brand.blue),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          )
        : Row(
            children: [
              const BrandIconTile(icon: Icons.work_outline_rounded),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Brand.text(15, weight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    pills,
                  ],
                ),
              ),
            ],
          );
    return Semantics(
      button: enabled,
      enabled: enabled,
      child: BrandCard(
        onTap: onTap,
        padding: enabled ? EdgeInsets.zero : const EdgeInsets.all(16),
        flat: !enabled,
        child: content,
      ),
    );
  }
}

class _LinkTile extends StatelessWidget {
  const _LinkTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: BrandCard(
        onTap: onTap,
        child: Row(
          children: [
            BrandIconTile(icon: icon),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: Brand.text(15,
                          color: Brand.ink, weight: FontWeight.w600)),
                  Text(subtitle, style: Brand.text(12.5)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Brand.blue),
          ],
        ),
      ),
    );
  }
}

/// Gerbang sebelum Kenali Diri terbuka (persona atau data pendidikan
/// belum ada). Satu Rexi, satu tombol.
class _GatePage extends StatelessWidget {
  final RexiPose pose;
  final String title;
  final String body;
  final String action;
  final VoidCallback onAction;

  const _GatePage({
    required this.pose,
    required this.title,
    required this.body,
    required this.action,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return RexiStagePage(
      pose: pose,
      onBack: () => popOrGo(context, '/persona/result'),
      bottom: KdButton(label: action, onPressed: onAction),
      child: Column(
        children: [
          Semantics(
            header: true,
            child: Text(title,
                textAlign: TextAlign.center, style: Brand.title(22)),
          ),
          const SizedBox(height: 8),
          Text(body, textAlign: TextAlign.center, style: Brand.text(14.5)),
        ],
      ),
    );
  }
}

class _InfoBottomSheet extends StatelessWidget {
  const _InfoBottomSheet();

  @override
  Widget build(BuildContext context) {
    Widget category(AssessmentBadgeType b, String text) {
      final (fg, bg) = _badgeTone(b);
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            KdPill(b.label, fg: fg, bg: bg),
            const SizedBox(height: 6),
            Text(text, style: Brand.text(14)),
          ],
        ),
      );
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 16, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const KdSheetTitle('Informasi Umum'),
            const SizedBox(height: 12),
            const KdSectionTitle('Tentang fitur'),
            const SizedBox(height: 6),
            Text(
                'Kenali Diri membantumu memahami minat dan arah kariermu '
                'lewat tes, lalu memberi rekomendasi profesi yang cocok.',
                style: Brand.text(14)),
            const SizedBox(height: 20),
            const KdSectionTitle('Kategori Tes'),
            const SizedBox(height: 6),
            Text(
                'Kategori membantu menentukan prioritas asesmen sesuai '
                'kebutuhanmu',
                style: Brand.text(14)),
            category(AssessmentBadgeType.wajib,
                'Perlu kamu selesaikan sesuai persona kariermu.'),
            category(AssessmentBadgeType.disarankan,
                'Sangat membantu untuk persona kariermu, tapi tidak wajib.'),
            category(AssessmentBadgeType.penguat,
                'Tes tambahan untuk melengkapi hasilmu.'),
          ],
        ),
      ),
    );
  }
}
