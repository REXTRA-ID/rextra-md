import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/club/presentation/free_trial_offer_page.dart';
import 'package:rextra_app/features/club/presentation/checkout_page.dart';
import 'package:rextra_app/features/club/presentation/membership_status_page.dart';
import 'package:rextra_app/features/club/presentation/payment_status_page.dart';
import 'package:rextra_app/features/club/presentation/club_intro_page.dart';
import 'package:rextra_app/features/club/presentation/token_page.dart';
import 'package:rextra_app/features/club/presentation/transaction_detail_page.dart';
import 'package:rextra_app/features/club/presentation/transaction_history_page.dart';
import 'package:rextra_app/features/club/data/transaction_models.dart';
import 'package:rextra_app/features/persona/presentation/persona_info_page.dart';
import 'package:rextra_app/features/persona/presentation/persona_intro_page.dart';
import 'package:rextra_app/features/persona/presentation/persona_quistionarre_page.dart';
import 'package:rextra_app/features/persona/presentation/persona_result_page.dart';
import 'package:rextra_app/features/persona/presentation/persona_outcome_page.dart';
import 'package:rextra_app/features/rencana_karier/presentation/rencana_karier_routes.dart';
import 'package:rextra_app/features/eksplorasi/presentation/eksplorasi_routes.dart';
import 'package:rextra_app/features/portfolio/presentation/portfolio_routes.dart';
import 'package:rextra_app/features/tautan/presentation/tautan_routes.dart';
import 'package:rextra_app/features/cv/presentation/cv_routes.dart';
import 'package:rextra_app/features/rewards/presentation/rewards_routes.dart';
import 'package:rextra_app/features/kamus_karier/presentation/kamus_routes.dart';
import 'package:rextra_app/features/persona/presentation/persona_welcome_page.dart';

// AUTH
import '../features/auth/presentation/forgot_password_pages.dart';
import '../features/auth/presentation/login_page.dart';
import '../features/auth/presentation/onboarding_pager.dart';
import '../features/auth/presentation/register_page.dart';
import '../features/auth/presentation/splash_page.dart';
import '../features/auth/presentation/verify_email_page.dart';
import '../features/auth/presentation/verification_result_page.dart';
import 'storage/secure_storage.dart';

// HOME (sementara)
import 'package:rextra_app/features/home/presentation/home_page.dart';

// PERSONA (Flow 2)

// KENALI DIRI
import '../features/kenalidiri/presentation/kenalidiri_home_page.dart';
import '../features/kenalidiri/presentation/kenalidiri_pages.dart';
import '../features/kenalidiri/presentation/kenalidiri_history_page.dart';
import '../features/kenalidiri/presentation/fit_check_result_page.dart';
import '../features/hapus_akun/delete_account_page.dart';
import '../features/umur/age_page.dart';
import '../features/umur/ai_data_page.dart';
import '../features/umur/ai_gate.dart';
import '../features/kenalidiri/presentation/ikigai_test_page.dart';
import '../features/kenalidiri/presentation/personality_result_page.dart';
import '../features/kenalidiri/presentation/profession_picker_page.dart';
import '../features/kenalidiri/presentation/recommendation_result_page.dart';
import '../features/kenalidiri/presentation/riasec_test_page.dart';

// JEJAK STUDI
import '../features/jejakstudi/presentation/education_detail_page.dart';
import '../features/jejakstudi/presentation/education_form_pages.dart';
import '../features/jejakstudi/presentation/jejak_studi_home_page.dart';
import '../features/jejakstudi/presentation/jejak_studi_success_page.dart';
import '../features/panduan/guide_content.dart';
import '../features/panduan/guide_pages.dart';
import '../features/persona/domain/persona_models.dart';

// Halaman yang tidak boleh diakses lagi kalau sesi login masih aktif —
// mencegah user "kembali" ke sini lewat tombol back browser setelah login.
const _authOnlyPaths = <String>{
  '/splash',
  '/onboarding',
  '/login',
  '/register',
};

// Halaman yang boleh diakses tanpa login. Selain daftar ini dianggap
// halaman yang butuh login (default-deny), supaya rute baru otomatis
// terlindungi tanpa perlu didaftarkan manual satu-satu.
const _publicPaths = <String>{
  '/splash',
  '/onboarding',
  '/login',
  '/register',
  '/verify',
  '/verifikasi-akun',
  '/forgot',
  '/forgot/sent',
  '/forgot/expired',
  '/forgot/new',
  '/forgot/success',
};

/// Navigator teratas; dipakai untuk dialog yang muncul di halaman mana pun.
final rootNavigatorKey = GlobalKey<NavigatorState>();

final router = GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: '/splash',
  redirect: (context, state) async {
    // Sesi habis 7 hari sejak login (AppSecureStorage.sessionDuration).
    final isLoggedIn = await AppSecureStorage.hasValidSession();
    final path = state.matchedLocation;

    if (isLoggedIn && _authOnlyPaths.contains(path)) {
      return '/home';
    }
    if (!isLoggedIn && !_publicPaths.contains(path)) {
      return '/login';
    }
    return null;
  },
  routes: [
    // --- Splash & onboarding ---
    GoRoute(path: '/splash', builder: (_, __) => const SplashPage()),
    GoRoute(path: '/onboarding', builder: (_, __) => const OnboardingPager()),

    // --- Auth ---
    GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
    GoRoute(path: '/register', builder: (_, __) => const RegisterPage()),
    GoRoute(
      path: '/verify',
      builder: (ctx, s) => VerifyEmailPage(
        email: s.uri.queryParameters['email'] ?? '',
        mode: s.uri.queryParameters['mode'] ?? 'sent', // sent|resent|expired
      ),
    ),
    GoRoute(
      path: '/verifikasi-akun',
      builder: (ctx, s) => VerificationResultPage(
        key: ValueKey(s.uri.query),
        token: s.uri.queryParameters['token'] ?? '',
      ),
    ),

    GoRoute(path: '/umur', builder: (_, __) => const AgePage()),

    // --- Forgot password flow ---
    GoRoute(
        path: '/forgot', builder: (_, __) => const ForgotPasswordRequestPage()),
    GoRoute(
      path: '/forgot/sent',
      builder: (_, s) =>
          ForgotPasswordSentPage(email: s.uri.queryParameters['email'] ?? ''),
    ),
    GoRoute(
      path: '/forgot/expired',
      builder: (_, s) => ForgotPasswordExpiredPage(
          email: s.uri.queryParameters['email'] ?? ''),
    ),
    GoRoute(
      path: '/forgot/new',
      builder: (_, s) =>
          // Kunci: tautan lain selagi halaman ini terbuka memuatnya ulang.
          NewPasswordPage(
              key: ValueKey(s.uri.query),
              token: s.uri.queryParameters['token'] ?? ''),
    ),
    GoRoute(
        path: '/forgot/success',
        builder: (_, __) => const PasswordResetSuccessPage()),

    // --- Persona (Flow 2) ---
    GoRoute(
        path: '/persona/welcome',
        builder: (_, __) => const PersonaWelcomePage()),
    GoRoute(
        path: '/persona/info',
        builder: (_, __) => const PersonaInfoDetailPage()),
    GoRoute(
        path: '/persona/intro', builder: (_, __) => const PersonaIntroPage()),
    // GoRoute(
    //   path: '/persona/step1',
    //   builder: (_, __) => const PersonaStepPage(
    //     step: 1,
    //     title: 'Tujuan Karier',
    //     bannerAsset: 'assets/images/tujuan.png',
    //     optYes: 'Iya, saya sudah punya',
    //     optNo: 'Tidak, Saya belum punya',
    //   ),
    // ),
    // GoRoute(
    //   path: '/persona/step2',
    //   builder: (_, s) {
    //     final tujuan = (s.extra is Map && (s.extra as Map)['tujuan'] == true);
    //     return PersonaStepPage(
    //       step: 2,
    //       title: 'Portofolio Karier',
    //       bannerAsset: 'assets/images/porto.png',
    //       optYes: 'Iya, saya sedang membangun portofolio',
    //       optNo: 'Tidak, saya belum punya',
    //       sebelumnyaTujuan: tujuan,
    //     );
    //   },
    // ),
    // GoRoute(
    //   path: '/persona/step3',
    //   builder: (_, s) {
    //     final m = (s.extra is Map) ? s.extra as Map : {};
    //     return PersonaStepPage(
    //       step: 3,
    //       title: 'Rekrutmen Kerja',
    //       bannerAsset: 'assets/images/rekrutmen.png',
    //       optYes: 'Iya, saya sedang ikut',
    //       optNo: 'Tidak, saya belum ikut',
    //       sebelumnyaTujuan: m['tujuan'] == true,
    //       sebelumnyaPorto:  m['porto']  == true,
    //     );
    //   },
    // ),
    // GoRoute(
    //   path: '/persona/result',
    //   builder: (_, s) {
    //     final type = (s.extra is Map && (s.extra as Map)['type'] is PersonaType)
    //         ? (s.extra as Map)['type'] as PersonaType
    //         : PersonaType.pathfinder;
    //     return PersonaResultPage(type: type);
    //   },
    // ),
    GoRoute(
      path: '/persona/quistionnaire',
      builder: (_, __) => const PersonaQuestionnairePage(),
    ),
    GoRoute(
      path: '/persona/reveal',
      builder: (_, __) => const PersonaOutcomePage(),
    ),
    GoRoute(
      path: '/club/free-trial',
      builder: (_, s) =>
          FreeTrialOfferPage(next: s.uri.queryParameters['next'] ?? '/home'),
    ),
    GoRoute(
      path: '/club/status',
      builder: (_, __) => const MembershipStatusPage(),
    ),
    GoRoute(
      path: '/club/plans',
      builder: (_, __) => const ClubPlansGate(),
    ),
    GoRoute(
      path: '/club/checkout',
      builder: (_, s) => CheckoutPage(
        planId: s.uri.queryParameters['plan'] ?? '',
        durationId: s.uri.queryParameters['duration'] ?? '',
        bundleId: s.uri.queryParameters['bundle'],
        promoCode: s.uri.queryParameters['promo'],
      ),
    ),
    GoRoute(
      path: '/club/transactions',
      builder: (_, s) => TransactionHistoryPage(
        initial: TransactionCategory.values.firstWhere(
            (c) => c.code == s.uri.queryParameters['category'],
            orElse: () => TransactionCategory.all),
      ),
    ),
    GoRoute(
      path: '/club/transactions/:id',
      builder: (_, s) =>
          TransactionDetailPage(transactionId: s.pathParameters['id']!),
    ),
    GoRoute(
      path: '/token',
      builder: (_, s) => TokenPage(
        bundleId: s.uri.queryParameters['bundle'],
        tokens: int.tryParse(s.uri.queryParameters['amount'] ?? ''),
        promoCode: s.uri.queryParameters['promo'],
      ),
    ),
    GoRoute(
      path: '/club/payment/:id',
      builder: (_, s) =>
          PaymentStatusPage(transactionId: s.pathParameters['id']!),
    ),
    ...rencanaKarierRoutes,
    ...portfolioRoutes,
    ...tautanRoutes,
    ...cvRoutes,
    ...eksplorasiRoutes,
    ...rewardsRoutes,
    ...kamusDetailRoutes,
    GoRoute(
      path: '/persona/result',
      builder: (_, __) => const PersonaResultPage(),
    ),

    // --- Placeholder Home (sementara)
    GoRoute(
      path: '/home',
      builder: (_, s) =>
          HomePage(initialTab: homeTabOf(s.uri.queryParameters['tab'])),
    ),

    // --- Kenali Diri
    GoRoute(path: '/kenali', builder: (_, __) => const KenaliDiriHomePage()),
    GoRoute(
        path: '/kenali/info', builder: (_, __) => const KenaliDiriInfoPage()),
    GoRoute(
        path: '/kenali/riasec-intro',
        builder: (_, __) => const RiasecIntroPage()),
    GoRoute(
        path: '/kenali/ikigai-intro',
        builder: (_, __) => const IkigaiIntroPage()),
    GoRoute(
        path: '/kenali/history',
        builder: (_, __) => const KenaliDiriHistoryPage()),
    GoRoute(
        path: '/kenali/fit-check/pick',
        builder: (_, __) => const ProfessionPickerPage()),
    GoRoute(
        path: '/kenali/riasec/:token',
        builder: (_, s) => RiasecTestPage(token: s.pathParameters['token']!)),
    GoRoute(
        path: '/kenali/result/personality/:token',
        builder: (_, s) =>
            PersonalityResultPage(token: s.pathParameters['token']!)),
    GoRoute(
        path: '/kenali/result/fit-check/:token',
        builder: (_, s) =>
            FitCheckResultPage(token: s.pathParameters['token']!)),
    GoRoute(
        path: '/kenali/ikigai/:token',
        builder: (_, s) => AiGate(
            fallback: '/kenali',
            child: IkigaiTestPage(token: s.pathParameters['token']!))),
    GoRoute(
        path: '/kenali/result/recommendation/:token',
        builder: (_, s) =>
            RecommendationResultPage(token: s.pathParameters['token']!)),

    // --- Jejak Studi (Figma TF4)
    GoRoute(
        path: '/jejak-studi', builder: (_, __) => const JejakStudiHomePage()),
    GoRoute(
      path: '/jejak-studi/ditempuh',
      builder: (_, s) => OngoingEducationFormPage(
          editId: s.uri.queryParameters['id'],
          planId: s.uri.queryParameters['rencana']),
    ),
    GoRoute(
      path: '/jejak-studi/rencana',
      builder: (_, s) =>
          PlannedEducationFormPage(editId: s.uri.queryParameters['id']),
    ),
    GoRoute(
      path: '/jejak-studi/selesai',
      builder: (_, s) => CompletedEducationFormPage(
        editId: s.uri.queryParameters['id'],
        fromOngoingId: s.uri.queryParameters['dari'],
      ),
    ),
    GoRoute(
      path: '/jejak-studi/detail/:id',
      builder: (_, s) => EducationDetailPage(id: s.pathParameters['id']!),
    ),
    GoRoute(
        path: '/jejak-studi/riwayat',
        builder: (_, __) => const EducationHistoryPage()),
    GoRoute(
        path: '/profil/hapus-akun',
        builder: (_, __) => const DeleteAccountPage()),
    GoRoute(path: '/profil/ai', builder: (_, __) => const AiDataPage()),
    GoRoute(path: '/profil/panduan', builder: (_, __) => const GuideListPage()),
    GoRoute(
      path: '/persona/perkenalan',
      builder: (_, s) =>
          GuideIntroPage(replay: s.uri.queryParameters['ulang'] == '1'),
    ),
    GoRoute(
      path: '/persona/naik/:to',
      redirect: (_, s) => upgradeGuide(
                  PersonaType.values.asNameMap()[s.pathParameters['to']]) ==
              null
          ? '/persona/result'
          : null,
      builder: (_, s) => GuideUpgradePage(
          to: PersonaType.values.byName(s.pathParameters['to']!)),
    ),
    GoRoute(
      path: '/jejak-studi/berhasil',
      builder: (_, s) => JejakStudiSuccessPage(
          deleted: s.uri.queryParameters['aksi'] == 'hapus'),
    ),
  ],
);
