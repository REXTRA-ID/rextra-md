import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/nav_utils.dart';
import '../../persona/presentation/providers/persona_provider.dart';
import '../kenalidiri_controller.dart';
import 'access_code_sheet.dart';

const _blue = Color(0xFF0057FF);
const _ink = Color(0xFF111827);
const _body = Color(0xFF374151);

class KenaliDiriHomePage extends ConsumerStatefulWidget {
  const KenaliDiriHomePage({super.key});

  @override
  ConsumerState<KenaliDiriHomePage> createState() =>
      _KenaliDiriHomePageState();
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
        backgroundColor: const Color(0xFFF3F4F6),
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
        bannerAsset: 'assets/images/kenali_diri/Frame1000004901.png',
        onTap: null,
      ),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      appBar: _appBar(context),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 20),
            children: [
              const SizedBox(height: 6),
              Image.asset(
                'assets/images/kenali_diri/BannerKenaliDiri.png',
                width: double.infinity,
                fit: BoxFit.fitWidth,
                alignment: Alignment.topCenter,
                excludeFromSemantics: true,
              ),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Semantics(
                  label: state.balance == null
                      ? 'Token: belum diketahui'
                      : 'Token: ${state.balance}',
                  excludeSemantics: true,
                  // No membership data in the backend yet; never claim PRO.
                  child: MembershipStatusCard(
                      isPro: false, tokenOwned: state.balance),
                ),
              ),
              if (state.error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 8, 0),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline,
                          color: Color(0xFFB91C1C), size: 20),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Saldo token dan riwayat belum bisa dimuat.',
                          style: TextStyle(
                              color: Color(0xFFB91C1C), fontSize: 13),
                        ),
                      ),
                      TextButton(
                        onPressed: state.loading ? null : _refresh,
                        child: const Text('Coba lagi'),
                      ),
                    ],
                  ),
                ),
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 8, top: 4),
                  child: TextButton.icon(
                    onPressed: () => showAccessCodeSheet(context),
                    icon: const Icon(Icons.add_circle_outline, size: 20),
                    label: const Text('Tambah token'),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          const Flexible(
                            child: Text(
                              'Asesmen Karier',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                color: _ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: _blue,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${cards.length}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Informasi kategori tes',
                      onPressed: () => _showInfoSheet(context),
                      icon: const Icon(Icons.info_outline,
                          color: Color(0xFF4B5563)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              ...cards.map((c) => Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: c,
                  )),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                child: SizedBox(
                  height: 58,
                  child: ElevatedButton(
                    onPressed: () => context.push('/kenali/history'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _blue,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      'Lihat Riwayat',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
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

PreferredSizeWidget _appBar(BuildContext context, {Color bg = const Color(0xFFF3F4F6)}) {
  return AppBar(
    backgroundColor: bg,
    surfaceTintColor: bg,
    elevation: 0,
    centerTitle: true,
    leading: IconButton(
      tooltip: 'Kembali',
      icon: const Icon(Icons.arrow_back_ios_new),
      onPressed: () => popOrGo(context, '/persona/result'),
    ),
    title: const Text(
      'KENALI DIRI',
      style: TextStyle(
        color: Color(0xFF1E63F6),
        fontSize: 24,
        fontWeight: FontWeight.w900,
      ),
    ),
  );
}

class MembershipStatusCard extends StatelessWidget {
  final bool isPro;
  final int? tokenOwned;

  const MembershipStatusCard({
    super.key,
    required this.isPro,
    required this.tokenOwned,
  });

  @override
  Widget build(BuildContext context) {
    const label = TextStyle(
        color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11.5);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 94),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          image: const DecorationImage(
            image: AssetImage('assets/images/kenali_diri/StatusMembership.png'),
            fit: BoxFit.fill,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 18, 10),
          child: Row(
            children: [
              Image.asset(
                isPro
                    ? 'assets/images/kenali_diri/Pro.png'
                    : 'assets/images/kenali_diri/Basic.png',
                width: 64,
                height: 64,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Status Membership', style: label),
                    const SizedBox(height: 4),
                    Text(
                      isPro ? 'PRO - REXTRA CLUB' : 'BASIC - REXTRA CLUB',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Token Dimiliki', style: label),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        'assets/images/kenali_diri/Group48098863.png',
                        width: 24,
                        height: 24,
                        fit: BoxFit.contain,
                        excludeFromSemantics: true,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        tokenOwned?.toString() ?? '-',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                        ),
                      ),
                    ],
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

class _AssessmentCard extends StatelessWidget {
  final String title;
  final String? description;
  final AssessmentBadgeType badge;
  final String price;
  final String bannerAsset;

  /// Null = not available yet; the card is shown dimmed and does nothing.
  final VoidCallback? onTap;

  const _AssessmentCard({
    required this.title,
    this.description,
    required this.badge,
    required this.price,
    required this.bannerAsset,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final card = Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: enabled ? const Color(0xFFBFD3FF) : const Color(0xFFE2E5EA),
            ),
            boxShadow: enabled
                ? const [
                    BoxShadow(
                        color: Color(0x1A0057FF),
                        blurRadius: 20,
                        offset: Offset(0, 8)),
                  ]
                : null,
          ),
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Opacity(
                  opacity: enabled ? 1 : 0.45,
                  child: Image.asset(
                    bannerAsset,
                    width: double.infinity,
                    height: 160,
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: badge.color,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      badge.label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: enabled ? _blue : const Color(0xFF9CA3AF),
                        width: 1.5,
                      ),
                    ),
                    child: Text(
                      price,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: enabled ? _blue : const Color(0xFF4B5563),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: enabled ? _ink : const Color(0xFF4B5563),
                ),
              ),
              if (description != null) ...[
                const SizedBox(height: 6),
                Text(
                  description!,
                  style:
                      const TextStyle(fontSize: 14, height: 1.5, color: _body),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return Semantics(
      button: enabled,
      enabled: enabled,
      child: card,
    );
  }
}

/// Figma "Fitur Kenali Diri Terkunci" layout, used for both gates.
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
      appBar: _appBar(context, bg: Colors.white),
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/kenali_diri/BackgroundAwan.png',
              fit: BoxFit.cover,
              excludeFromSemantics: true,
            ),
          ),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
              children: [
                Image.asset(
                  'assets/images/kenali_diri/PembatasanaksesfiturUntukPersona.png',
                  height: 280,
                  excludeFromSemantics: true,
                ),
                const SizedBox(height: 12),
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 26, fontWeight: FontWeight.w900, color: _ink),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  body,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, height: 1.5, color: _body),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  height: 58,
                  child: ElevatedButton(
                    onPressed: onAction,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _blue,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      action,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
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
