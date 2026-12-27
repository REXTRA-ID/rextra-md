import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../club/data/club_repository.dart';
import '../../persona/presentation/providers/persona_provider.dart';
import '../kenalidiri_controller.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import 'access_code_sheet.dart';
import 'kenali_hero.dart';

const _blue = Color(0xFF0057FF);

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

    if (_checking) {
      return Scaffold(
        backgroundColor: kenaliCanvas,
        appBar: _appBar(context),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    switch (state.gate) {
      case KenaliGate.needsPersona:
        return _GatePage(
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
        bannerAsset: 'assets/images/kenali_diri/Rectangle34624559.png',
        onTap: () => context.push('/kenali/info'),
      ),
      const _AssessmentCard(
        title: 'Tes Gaya Kerja',
        badge: AssessmentBadgeType.penguat,
        price: 'Segera hadir',
        onTap: null,
      ),
    ];

    return Scaffold(
      backgroundColor: kenaliCanvas,
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            KenaliHero(
              onBack: () => popOrGo(context, '/persona/result'),
              gradientHeight: 190,
              children: [
                const KenaliTagline(
                  title: 'Kenali potensi diri, temukan karier digital impian',
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: MembershipStatusCard(
                    plan: membershipLabel(
                        ref.watch(membershipStatusProvider).valueOrNull),
                    tokenOwned: state.balance,
                    onAddToken: () => showAccessCodeSheet(context),
                  ),
                ),
              ],
            ),
            if (state.error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 0),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline,
                        color: Color(0xFFB91C1C), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Saldo token dan riwayat belum bisa dimuat.',
                        style: kenaliText.copyWith(
                            color: const Color(0xFFB91C1C), fontSize: 13),
                      ),
                    ),
                    TextButton(
                      onPressed: state.loading ? null : _refresh,
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Semantics(
                            header: true,
                            child: Text(
                              'Asesmen Karier',
                              overflow: TextOverflow.ellipsis,
                              style: kenaliText.copyWith(
                                  fontSize: 18, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF1FF),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${cards.length}',
                            semanticsLabel: '${cards.length} tes',
                            style: kenaliText.copyWith(
                                color: AuthColors.blue,
                                fontSize: 13,
                                fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Informasi kategori tes',
                    onPressed: () => _showInfoSheet(context),
                    icon: const Icon(Icons.info_outline_rounded,
                        color: AuthColors.body),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            ...cards.map((c) => Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: c,
                )),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _HistoryTile(onTap: () => context.push('/kenali/history')),
            ),
          ],
        ),
      ),
    );
  }

  void _showInfoSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const _InfoBottomSheet(),
    );
  }
}

PreferredSizeWidget _appBar(BuildContext context) {
  return AuthAppBar(
    title: 'Kenali Diri',
    onBack: () => popOrGo(context, '/persona/result'),
  );
}

/// Status membership dan saldo token. [onAddToken] menampilkan tombol
/// "Tambah token" di bawah kartu (Kenali Diri); tanpa itu kartunya ringkas
/// (Jejak Studi).
class MembershipStatusCard extends StatelessWidget {
  /// Teks status, dari [membershipLabel].
  final String plan;
  final int? tokenOwned;
  final VoidCallback? onAddToken;

  const MembershipStatusCard({
    super.key,
    required this.plan,
    required this.tokenOwned,
    this.onAddToken,
  });

  @override
  Widget build(BuildContext context) {
    final caption =
        kenaliText.copyWith(fontSize: 12, color: AuthColors.body, height: 1.3);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kenaliCardLine),
        boxShadow: kenaliShadow,
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF1FF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.workspace_premium_rounded,
                      color: AuthColors.blue),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Status Membership', style: caption),
                      const SizedBox(height: 2),
                      Text(
                        plan,
                        style: kenaliText.copyWith(
                            fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: 36,
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  color: kenaliCardLine,
                ),
                Semantics(
                  container: true,
                  label: tokenOwned == null
                      ? 'Token: belum diketahui'
                      : 'Token: $tokenOwned',
                  excludeSemantics: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('Token', style: caption),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.toll_rounded,
                              color: AuthColors.blue, size: 20),
                          const SizedBox(width: 4),
                          Text(
                            tokenOwned?.toString() ?? '-',
                            style: kenaliText.copyWith(
                                fontSize: 18, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (onAddToken != null) ...[
            const Divider(height: 1, thickness: 1, color: kenaliCardLine),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 6, 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Ikigai butuh 3 token.',
                        style: caption.copyWith(fontSize: 12.5)),
                  ),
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
          ],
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
      AssessmentBadgeType.disarankan => (
          const Color(0xFF1450E3),
          const Color(0xFFEAF1FF)
        ),
      AssessmentBadgeType.penguat => (
          const Color(0xFF0F6F6A),
          const Color(0xFFE3F6F5)
        ),
    };

class _Pill extends StatelessWidget {
  const _Pill(this.text, {required this.fg, required this.bg});
  final String text;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(text,
          style: kenaliText.copyWith(
              color: fg, fontSize: 11.5, fontWeight: FontWeight.w700)),
    );
  }
}

/// Kartu tes. Tes yang tersedia tampil dengan ilustrasinya; tes yang belum
/// tersedia ([onTap] null) tampil ringkas tanpa ilustrasi.
class _AssessmentCard extends StatelessWidget {
  final String title;
  final String? description;
  final AssessmentBadgeType badge;
  final String price;

  /// Ilustrasi hanya untuk tes yang sudah bisa dikerjakan.
  final String? bannerAsset;

  /// Null = not available yet; the card is shown dimmed and does nothing.
  final VoidCallback? onTap;

  const _AssessmentCard({
    required this.title,
    this.description,
    required this.badge,
    required this.price,
    this.bannerAsset,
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
        _Pill(badge.label, fg: badgeFg, bg: badgeBg),
        _Pill(price,
            fg: enabled ? AuthColors.body : const Color(0xFF5B616B),
            bg: const Color(0xFFF1F3F6)),
      ],
    );
    final Widget content;
    if (enabled) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (bannerAsset != null)
            Image.asset(
              bannerAsset!,
              width: double.infinity,
              fit: BoxFit.fitWidth,
              excludeFromSemantics: true,
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                pills,
                const SizedBox(height: 10),
                Text(title,
                    style: kenaliText.copyWith(
                        fontSize: 17, fontWeight: FontWeight.w700)),
                if (description != null) ...[
                  const SizedBox(height: 4),
                  Text(description!,
                      style: kenaliText.copyWith(
                          fontSize: 13.5, height: 1.5, color: AuthColors.body)),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text('Lihat detail tes',
                        style: kenaliText.copyWith(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AuthColors.blue)),
                    const SizedBox(width: 4),
                    const Icon(Icons.arrow_forward_rounded,
                        size: 18, color: AuthColors.blue),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    } else {
      content = Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFF1F3F6),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.work_outline_rounded,
                  color: Color(0xFF5B616B)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: kenaliText.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AuthColors.body)),
                  const SizedBox(height: 6),
                  pills,
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Semantics(
      button: enabled,
      enabled: enabled,
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: kenaliCardLine),
        ),
        child: InkWell(onTap: onTap, child: content),
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: kenaliCardLine),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF1FF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child:
                    const Icon(Icons.history_rounded, color: AuthColors.blue),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Lihat Riwayat',
                        style: kenaliText.copyWith(
                            fontSize: 15, fontWeight: FontWeight.w700)),
                    Text('Hasil tes dan rekomendasi profesimu',
                        style: kenaliText.copyWith(
                            fontSize: 12.5, color: AuthColors.body)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AuthColors.ink),
            ],
          ),
        ),
      ),
    );
  }
}

/// Gerbang sebelum Kenali Diri terbuka (persona atau data pendidikan
/// belum ada). Satu ilustrasi gembok, satu tombol.
class _GatePage extends StatelessWidget {
  final String title;
  final String body;
  final String action;
  final VoidCallback onAction;

  const _GatePage({
    required this.title,
    required this.body,
    required this.action,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: _appBar(context),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
          children: [
            Image.asset(
              'assets/images/kenali_diri/PembatasanaksesfiturUntukPersona.png',
              height: 200,
              excludeFromSemantics: true,
            ),
            const SizedBox(height: 20),
            Semantics(
              header: true,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: kenaliText.copyWith(
                    fontSize: 20, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: kenaliText.copyWith(
                  fontSize: 14, height: 1.5, color: AuthColors.body),
            ),
            const SizedBox(height: 24),
            AuthPrimaryButton(label: action, onPressed: onAction),
          ],
        ),
      ),
    );
  }
}

class _InfoBottomSheet extends StatelessWidget {
  const _InfoBottomSheet();

  @override
  Widget build(BuildContext context) {
    Widget para(String t) => Align(
          alignment: Alignment.centerLeft,
          child: Text(t, style: const TextStyle(fontSize: 14, height: 1.5)),
        );
    Widget heading(String t) => Align(
          alignment: Alignment.centerLeft,
          child: Text(t,
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
        );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Icon(Icons.description, color: _blue),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Informasi Umum',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
                  ),
                ),
                IconButton(
                  tooltip: 'Tutup',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: 8),
            heading('Tentang fitur'),
            const SizedBox(height: 10),
            para('Kenali Diri membantumu memahami minat dan arah kariermu '
                'lewat tes, lalu memberi rekomendasi profesi yang cocok.'),
            const SizedBox(height: 16),
            heading('Kategori Tes'),
            const SizedBox(height: 8),
            para('Kategori membantu menentukan prioritas asesmen sesuai '
                'kebutuhanmu'),
            const SizedBox(height: 14),
            const _InfoChip(text: 'WAJIB', color: Color(0xFFE85050)),
            const SizedBox(height: 8),
            para('Perlu kamu selesaikan sesuai persona kariermu.'),
            const SizedBox(height: 14),
            const _InfoChip(text: 'DISARANKAN', color: _blue),
            const SizedBox(height: 8),
            para('Sangat membantu untuk persona kariermu, tapi tidak wajib.'),
            const SizedBox(height: 14),
            const _InfoChip(text: 'PENGUAT', color: Color(0xFF1FB9B2)),
            const SizedBox(height: 8),
            para('Tes tambahan untuk melengkapi hasilmu.'),
          ],
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final String text;
  final Color color;

  const _InfoChip({
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}
