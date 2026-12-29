import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/nav_utils.dart';
import '../../auth/presentation/widgets/auth_kit.dart';
import '../../persona/domain/persona_models.dart';
import '../../persona/presentation/providers/persona_provider.dart';
import '../data/club_repository.dart';
import 'plan_picker_page.dart';

const _text = TextStyle(fontFamily: 'Poppins', color: AuthColors.ink);
const _gold = Color(0xFFE0A100);

/// Penanda lokal bahwa onboarding REXTRA CLUB sudah dilihat.
const clubIntroSeenKey = 'club_intro_seen';

/// Onboarding hanya untuk pembelian pertama: belum pernah membayar paket
/// REXTRA CLUB (masih Standard atau Starter) dan belum pernah melihatnya.
bool shouldShowClubIntro(MembershipStatus? status, {required bool seen}) =>
    status != null && status.paidCycleCount == 0 && !seen;

class ClubIntroSlide {
  final String title;
  final String body;
  final String cta;

  /// Paket yang direkomendasikan di layar ini; null bila tidak ada.
  final String? plan;
  const ClubIntroSlide(this.title, this.body, this.cta, {this.plan});
}

const _plans = ['Basic', 'Plus', 'Max'];

ClubIntroSlide? _recommendation(PersonaType? persona) => switch (persona) {
      PersonaType.pathfinder => const ClubIntroSlide(
          'Sebagai Pathfinder, Basic Plan paling pas untukmu',
          'Saat ini kamu sedang fokus menemukan arah dan menyusun rencana '
              'karier. Karena itu, Basic Plan sudah cocok untuk mendukung '
              'kebutuhanmu di fase ini. Kalau ingin sekalian siap untuk fase '
              'berikutnya, kamu juga bisa memilih Plus atau Max Plan.',
          'Oke, paham. Lanjutkan',
          plan: 'Basic'),
      PersonaType.builder => const ClubIntroSlide(
          'Sebagai Builder, Plus Plan paling sesuai untukmu',
          'Saat ini kamu sedang fokus membangun portofolio dan personal '
              'branding. Karena itu, Plus Plan paling pas untuk mendukung '
              'perkembanganmu di fase ini. Kalau ingin dukungan yang paling '
              'lengkap hingga tahap akhir, kamu juga bisa memilih Max Plan.',
          'Oke, paham. Lanjutkan',
          plan: 'Plus'),
      PersonaType.achiever => const ClubIntroSlide(
          'Sebagai Achiever, Max Plan paling direkomendasikan untukmu',
          'Saat ini kamu sudah berada di fase melamar dan menghadapi seleksi. '
              'Karena itu, Max Plan menjadi pilihan paling tepat untuk '
              'mendukungmu dengan benefit yang paling lengkap.',
          'Oke, paham. Lanjutkan',
          plan: 'Max'),
      null => null,
    };

/// Layar carousel sesuai Brief Onboard; layar rekomendasi hanya ada bila
/// persona user diketahui.
List<ClubIntroSlide> clubIntroSlides(PersonaType? persona) => [
      const ClubIntroSlide(
          'Hai, Sobat Rextra! Yuk, kenalan dulu dengan REXTRA CLUB',
          'REXTRA CLUB adalah layanan keanggotaan resmi REXTRA yang membuka '
              'akses ke layanan AI dan benefit eksklusif untuk membantu kamu '
              'mempersiapkan karier digital dengan lebih terarah dan matang.',
          'Lanjutkan'),
      const ClubIntroSlide(
          'REXTRA CLUB hadir dengan tiga pilihan paket membership',
          'Setiap paket dirancang dengan benefit dan durasi berlangganan yang '
              'berbeda, supaya kamu bisa memilih dukungan yang paling sesuai '
              'dengan kebutuhan dan fase persiapan kariermu saat ini.',
          'Lanjutkan'),
      if (_recommendation(persona) case final r?) r,
      const ClubIntroSlide(
          'Saatnya melangkah menuju karier digital impianmu',
          'Apa pun pilihanmu, REXTRA CLUB siap mendukung persiapan kariermu '
              'melalui layanan eksklusif REXTRA berbasis teknologi AI, agar '
              'langkahmu menuju karier impian semakin terarah, optimal, dan '
              'penuh percaya diri.',
          'Lihat Paket'),
    ];

class ClubIntroPage extends StatefulWidget {
  const ClubIntroPage({super.key, required this.persona, required this.onDone});
  final PersonaType? persona;

  /// Dipanggil lewat "Lewati" atau "Lihat Paket".
  final VoidCallback onDone;

  @override
  State<ClubIntroPage> createState() => _ClubIntroPageState();
}

class _ClubIntroPageState extends State<ClubIntroPage> {
  final _pages = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int i) => _pages.animateToPage(i,
      duration: const Duration(milliseconds: 280), curve: Curves.easeOut);

  @override
  Widget build(BuildContext context) {
    final slides = clubIntroSlides(widget.persona);
    final slide = slides[_index];
    final last = _index == slides.length - 1;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AuthAppBar(
            title: 'REXTRA CLUB',
            onBack: () => _index > 0
                ? _go(_index - 1)
                : popOrGo(context, '/club/status')),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Row(
                  children: [
                    for (var i = 0; i < slides.length; i++) ...[
                      if (i > 0) const SizedBox(width: 6),
                      Expanded(
                        child: AnimatedContainer(
                          key: const Key('intro-step'),
                          duration: const Duration(milliseconds: 200),
                          height: 4,
                          decoration: BoxDecoration(
                            color: i <= _index
                                ? AuthColors.blue
                                : const Color(0xFFDCE3F0),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _pages,
                  onPageChanged: (i) => setState(() => _index = i),
                  children: [
                    for (final (i, s) in slides.indexed)
                      _SlideView(
                          slide: s, step: i, last: i == slides.length - 1),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Row(
                  children: [
                    if (_index == 0) ...[
                      Expanded(
                        child: TextButton(
                          onPressed: widget.onDone,
                          style: TextButton.styleFrom(
                            foregroundColor: AuthColors.body,
                            minimumSize: const Size(0, 48),
                            textStyle: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 15,
                                fontWeight: FontWeight.w600),
                          ),
                          child: const Text('Lewati'),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed: last ? widget.onDone : () => _go(_index + 1),
                        style: FilledButton.styleFrom(
                          backgroundColor: AuthColors.blue,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 48),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          textStyle: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 15,
                              fontWeight: FontWeight.w600),
                        ),
                        child: Text(slide.cta, textAlign: TextAlign.center),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView(
      {required this.slide, required this.step, required this.last});
  final ClubIntroSlide slide;
  final int step;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final Widget art = switch (step) {
      0 => const _Emblem(icon: Icons.workspace_premium_rounded),
      _ when last => const _Emblem(icon: Icons.rocket_launch_rounded),
      _ => _Tiers(recommended: slide.plan),
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
      children: [
        art,
        const SizedBox(height: 28),
        Text(slide.title,
            textAlign: TextAlign.center,
            style: _text.copyWith(
                fontSize: 20, height: 1.35, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        Text(slide.body,
            textAlign: TextAlign.center,
            style: _text.copyWith(
                fontSize: 14, height: 1.6, color: AuthColors.body)),
      ],
    );
  }
}

/// Lencana besar: simbol akses dan pencapaian REXTRA CLUB.
class _Emblem extends StatelessWidget {
  const _Emblem({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          width: 148,
          height: 148,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0057FF), Color(0xFF002A80)],
            ),
          ),
          child: Icon(icon, size: 76, color: _gold),
        ),
      );
}

/// Tiga tingkat paket; lencana makin besar seiring tingkatnya.
class _Tiers extends StatelessWidget {
  const _Tiers({required this.recommended});
  final String? recommended;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (i, p) in _plans.indexed) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(child: _tier(p, i)),
          ],
        ],
      );

  Widget _tier(String plan, int level) {
    final on = plan == recommended;
    final dim = recommended != null && !on;
    return Container(
      key: on ? const Key('intro-recommended') : null,
      padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
      decoration: BoxDecoration(
        color: on ? const Color(0xFFEEF3FF) : const Color(0xFFF5F7FB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: on ? AuthColors.blue : AuthColors.line, width: on ? 2 : 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.workspace_premium_rounded,
              size: 36 + level * 10.0,
              color: dim ? const Color(0xFFB8C2D6) : _gold),
          const SizedBox(height: 6),
          Text(plan,
              style: _text.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: dim ? AuthColors.body : AuthColors.ink)),
          if (on) ...[
            const SizedBox(height: 4),
            Text('Untukmu',
                style: _text.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AuthColors.blue)),
          ],
        ],
      ),
    );
  }
}

final _introSeenProvider = FutureProvider.autoDispose<bool>((_) async {
  final sp = await SharedPreferences.getInstance();
  return sp.getBool(clubIntroSeenKey) ?? false;
});

/// Halaman `/club/plans`: onboarding dulu bila pembelian pertama, lalu
/// halaman penawaran paket.
class ClubPlansGate extends ConsumerStatefulWidget {
  const ClubPlansGate({super.key});

  @override
  ConsumerState<ClubPlansGate> createState() => _ClubPlansGateState();
}

class _ClubPlansGateState extends ConsumerState<ClubPlansGate> {
  bool _done = false;

  Future<void> _finish() async {
    setState(() => _done = true);
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(clubIntroSeenKey, true);
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return const PlanPickerPage();
    final status = ref.watch(membershipStatusProvider);
    final seen = ref.watch(_introSeenProvider);
    if (status.isLoading || seen.isLoading) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (shouldShowClubIntro(status.valueOrNull,
        seen: seen.valueOrNull ?? true)) {
      return ClubIntroPage(
          persona: ref.watch(personaProvider).finalPersona, onDone: _finish);
    }
    return const PlanPickerPage();
  }
}
