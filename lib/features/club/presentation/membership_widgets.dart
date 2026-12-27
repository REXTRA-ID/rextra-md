import 'package:flutter/material.dart';

import '../../auth/presentation/widgets/auth_kit.dart';
import '../data/club_repository.dart';

const _img = 'assets/images/club';

/// Tampilan per paket dari "Komponen Kamus Karir" (Status Membership dan
/// Banner Membership KK). Warna latar digelapkan dari desain supaya teks
/// putih tetap terbaca (kontras minimal 4,5:1 untuk teks kecil).
class PlanStyle {
  final String emblem;
  final String art;
  final String eyebrow;
  final List<Color> bar;
  final List<Color> banner;
  const PlanStyle({
    required this.emblem,
    required this.art,
    required this.eyebrow,
    required this.bar,
    required this.banner,
  });
}

const _bronze = PlanStyle(
  // Desain memakai emblem perunggu yang sama untuk Standard dan Starter.
  emblem: '$_img/emblem_starter.png',
  art: '$_img/art_starter.png',
  eyebrow: 'NON CLUB',
  bar: [Color(0xFF8C6A4C), Color(0xFF69431E)],
  banner: [Color(0xFF8E6B55), Color(0xFFC6AA9B)],
);

PlanStyle planStyle(String? planName) => switch (planName) {
      'Starter' => const PlanStyle(
          emblem: '$_img/emblem_starter.png',
          art: '$_img/art_starter.png',
          eyebrow: 'FREE TRIAL',
          bar: [Color(0xFF8C6A4C), Color(0xFF69431E)],
          banner: [Color(0xFF8E6B55), Color(0xFFC6AA9B)],
        ),
      'Basic' => const PlanStyle(
          emblem: '$_img/emblem_basic.png',
          art: '$_img/art_basic.png',
          eyebrow: 'REXTRA CLUB',
          bar: [Color(0xFF6F717D), Color(0xFF52545F)],
          banner: [Color(0xFF6E6E77), Color(0xFFC1C2C6)],
        ),
      'Plus' => const PlanStyle(
          emblem: '$_img/emblem_pro.png',
          art: '$_img/art_pro.png',
          eyebrow: 'REXTRA CLUB',
          bar: [Color(0xFF0070D0), Color(0xFF0052A8)],
          banner: [Color(0xFF0068C0), Color(0xFF76D6F0)],
        ),
      'Max' => const PlanStyle(
          emblem: '$_img/emblem_max.png',
          art: '$_img/art_max.png',
          eyebrow: 'REXTRA CLUB',
          bar: [Color(0xFFA06C00), Color(0xFF7A5000)],
          banner: [Color(0xFF9C6A08), Color(0xFFF5CD6E)],
        ),
      _ => _bronze,
    };

const _white = TextStyle(fontFamily: 'Poppins', color: Colors.white);

/// Ikon token heksagon dari desain.
class TokenIcon extends StatelessWidget {
  const TokenIcon({super.key, this.size = 22});
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset('$_img/token.png',
      width: size, height: size, excludeFromSemantics: true);
}

/// Komponen "Status Membership": emblem, nama paket, dan token dimiliki.
class MembershipBar extends StatelessWidget {
  const MembershipBar({
    super.key,
    required this.status,
    required this.tokens,
    this.onTap,
  });

  final MembershipStatus? status;
  final int? tokens;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final style = planStyle(status?.planName);
    final caption = _white.copyWith(fontSize: 11, height: 1.3);
    return Material(
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: style.bar,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
            child: Row(
              children: [
                Image.asset(status == null ? _bronze.emblem : style.emblem,
                    width: 40, height: 40, excludeFromSemantics: true),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Status Membership', style: caption),
                      const SizedBox(height: 2),
                      Text(
                        membershipLabel(status),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: _white.copyWith(
                            fontSize: 13.5,
                            height: 1.25,
                            fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Semantics(
                  container: true,
                  label: tokens == null
                      ? 'Token: belum diketahui'
                      : 'Token: $tokens',
                  excludeSemantics: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('Token Dimiliki', style: caption),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const TokenIcon(size: 22),
                          const SizedBox(width: 6),
                          Text(tokens?.toString() ?? '-',
                              style: _white.copyWith(
                                  fontSize: 17, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Komponen "Banner Membership KK": banner besar paket dengan emblem.
class MembershipBanner extends StatelessWidget {
  const MembershipBanner({
    super.key,
    required this.status,
    required this.tokens,
    required this.onBack,
  });

  final MembershipStatus status;
  final int tokens;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final style = planStyle(status.planName);
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: style.banner,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: 0,
              right: 0,
              bottom: 0,
              child: Image.asset(style.art,
                  fit: BoxFit.fitHeight, excludeFromSemantics: true),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconButton(
                    onPressed: onBack,
                    tooltip: 'Kembali',
                    icon: const Icon(Icons.arrow_back_ios_new_rounded,
                        color: Colors.white, size: 20),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(style.eyebrow,
                            style: _white.copyWith(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                letterSpacing: .4)),
                        Text(status.planName.toUpperCase(),
                            style: _white.copyWith(
                                fontSize: 28,
                                height: 1.25,
                                fontWeight: FontWeight.w800)),
                        const SizedBox(height: 10),
                        Semantics(
                          container: true,
                          label: 'Token: $tokens',
                          excludeSemantics: true,
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(4, 4, 16, 4),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: .22),
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(
                                  color: Colors.white.withValues(alpha: .5)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const TokenIcon(size: 30),
                                const SizedBox(width: 8),
                                Text('$tokens',
                                    style: _white.copyWith(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Foto profil berbingkai warna paket membership, dengan emblem paket di
/// sudut. Bingkai netral tanpa emblem selama status belum diketahui.
class MembershipAvatar extends StatelessWidget {
  const MembershipAvatar({
    super.key,
    required this.status,
    this.size = 52,
    this.circle = false,
  });
  final MembershipStatus? status;
  final double size;
  final bool circle;

  static const _neutral = [Color(0xFFBFD3F5), Color(0xFFB3E8EE)];

  @override
  Widget build(BuildContext context) {
    final s = status;
    final style = s == null ? null : planStyle(s.planName);
    final ring = size * 0.06;
    BoxDecoration shape(Gradient g, double inset) => circle
        ? BoxDecoration(gradient: g, shape: BoxShape.circle)
        : BoxDecoration(
            gradient: g,
            borderRadius: BorderRadius.circular(size * 0.25 - inset));
    final emblem = size * 0.42;
    return Semantics(
      container: true,
      label: s == null ? null : 'Status membership: ${membershipLabel(s)}',
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              key: const Key('membership-frame'),
              width: size,
              height: size,
              padding: EdgeInsets.all(ring),
              decoration: shape(
                  LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: style?.bar ?? _neutral,
                  ),
                  0),
              child: DecoratedBox(
                decoration: shape(
                    const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFE3EEFF), Color(0xFFD3F5F8)],
                    ),
                    ring),
                child: Icon(Icons.person_rounded,
                    color: const Color(0xFF4F74B8), size: size * 0.56),
              ),
            ),
            if (style != null)
              Positioned(
                right: -emblem * 0.2,
                bottom: -emblem * 0.2,
                child: Image.asset(style.emblem,
                    width: emblem,
                    height: emblem,
                    fit: BoxFit.contain,
                    excludeFromSemantics: true),
              ),
          ],
        ),
      ),
    );
  }
}

/// Nama paket dengan emblemnya, untuk baris info profil di latar putih.
class MembershipPlanTag extends StatelessWidget {
  const MembershipPlanTag({super.key, required this.status, this.color});
  final MembershipStatus status;

  /// Warna teks; bawaan warna gelap paket untuk latar putih.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = planStyle(status.planName);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(style.emblem,
            width: 16, height: 16, excludeFromSemantics: true),
        const SizedBox(width: 4),
        Flexible(
          child: Text(status.planName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  // Warna gelap paket: kontras ≥4,5:1 di atas putih.
                  color: color ?? style.bar.last)),
        ),
      ],
    );
  }
}

/// Benefit tiap paket Rextra Club, dari slide "B2C Revenue Strategy -
/// REXTRA CLUB". Dipakai di pemilihan paket dan, selama hak akses dari
/// server belum diisi, di halaman status membership.
const planBenefits = <String, List<String>>{
  'Basic': [
    'Akses semua fitur utama aplikasi (Persona REXTRA, Kenali Diri, '
        'Eksplorasi Karier, CV Generator)',
    'Cocok untuk pengguna baru yang ingin mulai mengenali arah karier',
  ],
  'Plus': [
    'Akses penuh ke semua fitur aplikasi',
    'Prioritas dalam penggunaan fitur AI dan akses modul karier digital',
    'Ideal bagi pengguna yang ingin bimbingan lebih intensif',
  ],
  'Max': [
    'Akses premium dan tak terbatas ke seluruh fitur aplikasi',
    'Termasuk fitur lanjutan: laporan perkembangan karier adaptif dan sesi '
        'mentoring eksklusif',
    'Direkomendasikan bagi pengguna aktif yang ingin hasil maksimal dari '
        'fitur AI',
  ],
};

/// Daftar benefit paket dengan ikon centang berwarna paket.
class PlanBenefitList extends StatelessWidget {
  const PlanBenefitList({super.key, required this.plan, required this.color});
  final String plan;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final b in planBenefits[plan] ?? const <String>[])
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.check_circle_rounded, size: 20, color: color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(b,
                        style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            height: 1.45,
                            color: AuthColors.body)),
                  ),
                ],
              ),
            ),
        ],
      );
}
