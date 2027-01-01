import 'dart:typed_data';

import 'package:flutter/material.dart';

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
    this.photo,
  });
  final MembershipStatus? status;

  /// JPEG foto profil; null menampilkan ikon orang.
  final Uint8List? photo;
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
    final icon = Icon(Icons.person_rounded,
        color: const Color(0xFF4F74B8), size: size * 0.56);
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
                child: photo == null
                    ? icon
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(
                            circle ? size : size * 0.25 - ring),
                        child: Image.memory(photo!,
                            key: const Key('profile-photo'),
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                            excludeFromSemantics: true,
                            errorBuilder: (_, __, ___) => icon),
                      ),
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

/// Benefit tiap paket Rextra Club, apa adanya dari slide "B2C Revenue
/// Strategy - REXTRA CLUB". Server mengirim daftar yang sama
/// (`plan_benefits`); ini dipakai bila server belum mengirimnya.
const planBenefits = <String, List<String>>{
  'Basic': [
    'Akses semua fitur utama aplikasi (Persona REXTRA, Kenali Diri, '
        'Eksplorasi Karier, CV Generator)',
    'Dapat 3 Token Rextra per bulan untuk menggunakan fitur berbasis AI',
    'Cocok untuk pengguna baru yang ingin mulai mengenali arah karier',
  ],
  'Plus': [
    'Akses penuh ke semua fitur aplikasi',
    'Dapat 5 Token Rextra per bulan untuk menggunakan fitur berbasis AI',
    'Prioritas dalam penggunaan fitur AI dan akses modul karier digital',
    'Ideal bagi pengguna yang ingin bimbingan lebih intensif',
  ],
  'Max': [
    'Akses premium dan tak terbatas ke seluruh fitur aplikasi',
    'Dapat 10 Token Rextra per bulan untuk menggunakan fitur berbasis AI',
    'Termasuk fitur lanjutan: laporan perkembangan karier adaptif dan sesi '
        'mentoring eksklusif',
    'Direkomendasikan bagi pengguna aktif yang ingin hasil maksimal dari '
        'fitur AI',
  ],
};

final _monthlyTokens =
    RegExp(r'^Dapat (\d+) token (?:AI|Rextra) per bulan', caseSensitive: false);

/// Benefit paket untuk durasi tertentu. Server masih menulis "token AI"; di
/// layar namanya selalu Token Rextra. Pada paket lebih dari sebulan, baris
/// "Dapat N token per bulan" menjadi jumlah yang diberikan sekaligus di awal.
List<String> benefitsForPeriod(List<String> benefits, int months) => [
      for (final b in benefits)
        b.replaceFirstMapped(
            _monthlyTokens,
            (m) => months > 1
                ? 'Dapat ${int.parse(m[1]!) * months} Token Rextra sekaligus di awal'
                : 'Dapat ${m[1]} Token Rextra per bulan'),
    ];

/// Label token paket: token tidak punya batas waktu.
String tokenLine(int tokens, int months) => months > 1
    ? '$tokens Token Rextra sekaligus di awal'
    : '$tokens Token Rextra';

/// Warna kartu paket di slide. Gradien biru ke toska; bagian atas cukup
/// gelap untuk teks putih (kontras ≥4,5:1), teks di bagian bawah selalu di
/// atas kotak putih.
({List<Color> card, Color ribbon, Color ribbonText}) _slideColors(
        String plan) =>
    switch (plan) {
      'Max' => (
          card: const [Color(0xFF0B2463), Color(0xFF12408F), Color(0xFF1597B0)],
          ribbon: const Color(0xFFB45309),
          ribbonText: Colors.white,
        ),
      'Basic' => (
          card: const [Color(0xFF1D4ED8), Color(0xFF1D63E0), Color(0xFF19A7C4)],
          ribbon: const Color(0xFF5F6370),
          ribbonText: Colors.white,
        ),
      _ => (
          card: const [Color(0xFF1D4ED8), Color(0xFF1D63E0), Color(0xFF19A7C4)],
          // Toska seperti slide; teks putih di atas toska tidak terbaca,
          // jadi teksnya biru tua (kontras ±8:1).
          ribbon: const Color(0xFF67E8F9),
          ribbonText: const Color(0xFF0B2463),
        ),
    };

/// Biru tua teks benefit di kotak putih.
const slideInk = Color(0xFF1E3A8A);

/// Kartu paket bergaya slide REXTRA Club: pita nama paket, emblem di sudut,
/// harga (opsional), dan benefit dalam kotak putih bercentang. Dipakai di
/// pemilihan paket dan bagian Hak Akses di status membership.
class PlanSlideCard extends StatelessWidget {
  const PlanSlideCard({
    super.key,
    required this.plan,
    required this.benefits,
    this.tag,
    this.header,
    this.footer,
    this.highlight = false,
  });

  final String plan;
  final List<String> benefits;

  /// Label kecil di bawah pita, mis. "Paket kamu saat ini".
  final String? tag;

  /// Isi di bagian atas kartu (teks putih), mis. harga dan token.
  final Widget? header;

  /// Isi di bawah benefit, mis. tombol pilih paket.
  final Widget? footer;

  /// Garis tepi putih tebal untuk paket yang sedang aktif.
  final bool highlight;

  static const _emblem = 76.0;
  static const _overlap = 24.0;

  @override
  Widget build(BuildContext context) {
    final colors = _slideColors(plan);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          margin: const EdgeInsets.only(top: _overlap),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: colors.card,
              stops: const [0, .4, 1],
            ),
            border: highlight
                ? Border.all(color: const Color(0xFFFFD166), width: 3)
                : null,
            boxShadow: const [
              BoxShadow(
                  color: Color(0x22102A5C),
                  blurRadius: 18,
                  offset: Offset(0, 8)),
            ],
          ),
          padding: const EdgeInsets.only(top: 18, bottom: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _Ribbon(
                      plan: plan,
                      color: colors.ribbon,
                      textColor: colors.ribbonText),
                  const SizedBox(width: _emblem + 16),
                ],
              ),
              if (tag != null && tag!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(tag!,
                          style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: slideInk)),
                    ),
                  ),
                ),
              if (header != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  child: header,
                ),
              const SizedBox(height: 8),
              for (final b in benefits)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 16, 0),
                  child: SlideBenefit(text: b),
                ),
              if (footer != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: footer,
                ),
            ],
          ),
        ),
        Positioned(
          top: 0,
          right: 14,
          child: Image.asset(planStyle(plan).emblem,
              width: _emblem, height: _emblem, excludeFromSemantics: true),
        ),
      ],
    );
  }
}

class _Ribbon extends StatelessWidget {
  const _Ribbon(
      {required this.plan, required this.color, required this.textColor});
  final String plan;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) => Flexible(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 7, 16, 7),
          decoration: BoxDecoration(
            color: color,
            borderRadius:
                const BorderRadius.horizontal(right: Radius.circular(6)),
          ),
          child: Text.rich(
            TextSpan(children: [
              TextSpan(
                  text: plan.toUpperCase(),
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              const TextSpan(text: ' PLAN'),
            ]),
            semanticsLabel: '$plan Plan',
            style: _white.copyWith(
                fontSize: 17, letterSpacing: .3, color: textColor),
          ),
        ),
      );
}

/// Satu benefit: kotak putih dengan lingkaran centang di tepi kiri.
class SlideBenefit extends StatelessWidget {
  const SlideBenefit({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Stack(
        alignment: Alignment.centerLeft,
        children: [
          Container(
            margin: const EdgeInsets.only(left: 14),
            padding: const EdgeInsets.fromLTRB(24, 11, 12, 11),
            constraints: const BoxConstraints(minHeight: 48),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .95),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(text,
                style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    height: 1.4,
                    fontWeight: FontWeight.w600,
                    color: slideInk)),
          ),
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF1D4ED8), width: 2),
            ),
            child: const Icon(Icons.check_rounded,
                size: 18, color: Color(0xFF1D4ED8)),
          ),
        ],
      );
}
