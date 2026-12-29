import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/club/data/checkout_repository.dart';
import 'package:rextra_app/features/club/data/club_repository.dart';
import 'package:rextra_app/features/club/presentation/club_intro_page.dart';
import 'package:rextra_app/features/persona/domain/persona_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_adapter.dart';

/// Onboarding REXTRA CLUB untuk pembelian pertama (Brief Onboard):
/// carousel 4 layar sebelum halaman penawaran paket.

MembershipStatus _status(String plan, {int paid = 0}) =>
    MembershipStatus.fromJson({'plan_name': plan, 'paid_cycle_count': paid});

Future<void> _pumpIntro(WidgetTester tester,
    {PersonaType? persona, VoidCallback? onDone, double width = 393}) async {
  tester.view.physicalSize = Size(width, 800) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
      home: ClubIntroPage(persona: persona, onDone: onDone ?? () {})));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  group('Siapa yang melihat', () {
    test('belum pernah membeli paket dan belum pernah melihat', () {
      expect(shouldShowClubIntro(_status('Standard'), seen: false), isTrue);
      expect(shouldShowClubIntro(_status('Starter'), seen: false), isTrue);
    });

    test('sudah pernah membeli, sudah melihat, atau status gagal dimuat', () {
      // Kembali ke Standard setelah masa paket habis tetap bukan pembelian
      // pertama.
      expect(shouldShowClubIntro(_status('Standard', paid: 1), seen: false),
          isFalse);
      expect(
          shouldShowClubIntro(_status('Plus', paid: 1), seen: false), isFalse);
      expect(shouldShowClubIntro(_status('Standard'), seen: true), isFalse);
      expect(shouldShowClubIntro(null, seen: false), isFalse);
    });
  });

  group('Isi carousel', () {
    test('rekomendasi paket mengikuti persona', () {
      expect(clubIntroSlides(PersonaType.pathfinder)[2].title,
          'Sebagai Pathfinder, Basic Plan paling pas untukmu');
      expect(clubIntroSlides(PersonaType.builder)[2].title,
          'Sebagai Builder, Plus Plan paling sesuai untukmu');
      expect(clubIntroSlides(PersonaType.achiever)[2].title,
          'Sebagai Achiever, Max Plan paling direkomendasikan untukmu');
      expect(clubIntroSlides(PersonaType.builder)[2].plan, 'Plus');
    });

    test('tanpa persona: layar rekomendasi dilewati', () {
      final slides = clubIntroSlides(null);
      expect(slides, hasLength(3));
      expect(slides.last.title,
          'Saatnya melangkah menuju karier digital impianmu');
    });
  });

  group('Halaman', () {
    testWidgets('empat layar sampai Lihat Paket', (tester) async {
      var done = 0;
      await _pumpIntro(tester,
          persona: PersonaType.achiever, onDone: () => done++, width: 320);
      expect(
          find.text('Hai, Sobat Rextra! Yuk, kenalan dulu dengan '
              'REXTRA CLUB'),
          findsOneWidget);
      expect(find.byKey(const Key('intro-step')), findsNWidgets(4));
      expect(find.text('Lewati'), findsOneWidget);
      // White label on the blue button; the app theme would make it blue.
      final cta = tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Lanjutkan'));
      expect(cta.style?.foregroundColor?.resolve({}), Colors.white);
      await _tap(tester, 'Lanjutkan');
      expect(
          find.text('REXTRA CLUB hadir dengan tiga pilihan paket membership'),
          findsOneWidget);
      expect(find.text('Lewati'), findsNothing);
      for (final p in ['Basic', 'Plus', 'Max']) {
        expect(find.text(p), findsOneWidget);
      }
      await _tap(tester, 'Lanjutkan');
      expect(
          find.text(
              'Sebagai Achiever, Max Plan paling direkomendasikan untukmu'),
          findsOneWidget);
      expect(find.byKey(const Key('intro-recommended')), findsOneWidget);
      await _tap(tester, 'Oke, paham. Lanjutkan');
      expect(find.text('Saatnya melangkah menuju karier digital impianmu'),
          findsOneWidget);
      expect(done, 0);
      await _tap(tester, 'Lihat Paket');
      expect(done, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Lewati langsung selesai', (tester) async {
      var done = 0;
      await _pumpIntro(tester, onDone: () => done++);
      expect(find.byKey(const Key('intro-step')), findsNWidgets(3));
      await _tap(tester, 'Lewati');
      expect(done, 1);
    });

    testWidgets('tombol kembali membuka layar sebelumnya', (tester) async {
      await _pumpIntro(tester, persona: PersonaType.builder);
      await _tap(tester, 'Lanjutkan');
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      expect(find.text('Lewati'), findsOneWidget);
    });
  });

  group('Gerbang halaman paket', () {
    Future<void> pumpGate(WidgetTester tester, Map<String, Object> prefs,
        {int paid = 0}) async {
      SharedPreferences.setMockInitialValues(prefs);
      tester.view.physicalSize = const Size(393, 800) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final membership = Map<String, dynamic>.from(
          fixture('club_membership_standard.json') as Map);
      membership['data'] = {
        ...(membership['data'] as Map),
        'paid_cycle_count': paid
      };
      final dio = fakeDio(FakeAdapter({
        'GET /my/membership': FakeReply(200, membership),
        'GET /membership/plan': FakeReply(200, fixture('club_catalog.json')),
      }));
      final router = GoRouter(initialLocation: '/club/plans', routes: [
        GoRoute(path: '/club/plans', builder: (_, __) => const ClubPlansGate()),
      ]);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          clubRepositoryProvider.overrideWithValue(ClubRepository(dio: dio)),
          checkoutRepositoryProvider
              .overrideWithValue(CheckoutRepository(dio: dio)),
        ],
        child: MaterialApp.router(routerConfig: router),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('pembelian pertama: onboarding dulu, sekali saja',
        (tester) async {
      await pumpGate(tester, {});
      expect(find.text('Lewati'), findsOneWidget);
      await _tap(tester, 'Lewati');
      expect(find.text('Pilih Paket Rextra Club'), findsOneWidget);
      final sp = await SharedPreferences.getInstance();
      expect(sp.getBool(clubIntroSeenKey), isTrue);
    });

    testWidgets('sudah pernah melihat: langsung ke paket', (tester) async {
      await pumpGate(tester, {clubIntroSeenKey: true});
      expect(find.text('Lewati'), findsNothing);
      expect(find.text('Pilih Paket Rextra Club'), findsOneWidget);
    });

    testWidgets('sudah pernah membeli: langsung ke paket', (tester) async {
      await pumpGate(tester, {}, paid: 2);
      expect(find.text('Lewati'), findsNothing);
      expect(find.text('Pilih Paket Rextra Club'), findsOneWidget);
    });
  });
}
