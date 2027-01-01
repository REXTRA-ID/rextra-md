import 'package:flutter/material.dart';
import 'dart:ui' show SemanticsAction, Tristate;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/panduan/guide_content.dart';
import 'package:rextra_app/features/panduan/guide_pages.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/core/brand/brand.dart';
import 'package:rextra_app/core/brand/brand_widgets.dart';
import 'package:rextra_app/features/club/data/checkout_repository.dart';
import 'package:rextra_app/features/club/data/club_repository.dart';
import 'package:rextra_app/features/club/presentation/membership_widgets.dart';
import 'package:rextra_app/features/eksplorasi/data/exploration_repository.dart';
import 'package:rextra_app/features/eksplorasi/presentation/eksplorasi_widgets.dart';
import 'package:rextra_app/features/home/data/home_repository.dart';
import 'package:rextra_app/features/home/presentation/home_page.dart';
import 'package:rextra_app/features/kamus_karier/data/kamus_repository.dart';
import 'package:rextra_app/features/persona/domain/persona_models.dart';
import 'package:rextra_app/features/portfolio/data/portfolio_repository.dart';
import 'package:rextra_app/features/persona/presentation/persona_result_page.dart';
import 'package:rextra_app/features/persona/presentation/providers/persona_provider.dart';

import 'support/fake_adapter.dart';
import 'support/fixed_persona.dart';
import 'support/guide.dart';

Future<FakeAdapter> _pump(WidgetTester tester, Map<String, FakeReply> replies,
    {PersonaType? persona, double width = 393}) async {
  tester.view.physicalSize = Size(width, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter(replies);
  final router = GoRouter(initialLocation: '/home', routes: [
    GoRoute(
        path: '/home',
        builder: (_, s) =>
            HomePage(initialTab: homeTabOf(s.uri.queryParameters['tab']))),
    GoRoute(
        path: '/kenali',
        builder: (_, __) => const Scaffold(body: Text('KENALI'))),
    GoRoute(
        path: '/eksplorasi',
        builder: (_, __) => const Scaffold(body: Text('EKSPLORASI'))),
    GoRoute(
        path: '/hadiah',
        builder: (_, __) => const Scaffold(body: Text('HADIAH'))),
    GoRoute(
        path: '/persona/result', builder: (_, __) => const PersonaResultPage()),
    GoRoute(path: '/profil/panduan', builder: (_, __) => const GuideListPage()),
    GoRoute(
        path: '/kalender',
        builder: (_, __) => const Scaffold(body: Text('KALENDER'))),
    GoRoute(
        path: '/eksplorasi/jelajah',
        builder: (_, s) => Scaffold(body: Text('JELAJAH ${s.uri.query}'))),
    GoRoute(
        path: '/eksplorasi/jelajah/:id',
        builder: (_, s) =>
            Scaffold(body: Text('KATALOG ${s.pathParameters['id']}'))),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      homeRepositoryProvider
          .overrideWithValue(HomeRepository(dio: fakeDio(adapter))),
      personaProvider.overrideWith((_) => FixedPersona(personaState(persona))),
      portfolioRepositoryProvider
          .overrideWithValue(PortfolioRepository(dio: fakeDio(adapter))),
      kamusRepositoryProvider
          .overrideWithValue(KamusRepository(dio: fakeDio(adapter))),
      clubRepositoryProvider
          .overrideWithValue(ClubRepository(dio: fakeDio(adapter))),
      checkoutRepositoryProvider
          .overrideWithValue(CheckoutRepository(dio: fakeDio(adapter))),
      explorationRepositoryProvider
          .overrideWithValue(ExplorationRepository(dio: fakeDio(adapter))),
      explorationTodayProvider.overrideWithValue(DateTime(2027, 1, 10)),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

const _me = FakeReply(200, {
  'success': true,
  'data': {
    'personal_info': {'username': 'Adhitya Pratama'}
  },
});

List<Color>? _frameColors(WidgetTester tester,
    [Key key = const Key('membership-frame')]) {
  final box = tester.widget<Container>(find.byKey(key));
  final g = (box.decoration as BoxDecoration).gradient as LinearGradient;
  return g.colors;
}

void main() {
  testWidgets('back HP di tab lain kembali ke Beranda dulu', (tester) async {
    await _pump(tester, {});
    HomeNavBar bar() => tester.widget(find.byKey(const Key('home-navbar')));
    bar().onSelected(1);
    await tester.pumpAndSettle();
    expect(bar().selectedIndex, 1);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(bar().selectedIndex, 0);
  });

  testWidgets(
      'saldo Token Rextra: disembunyikan bila gagal, segar saat kembali',
      (tester) async {
    FakeReply balance(int n) => FakeReply(200, {
          'data': {'balance': n}
        });
    final a = await _pump(tester, {});
    expect(find.byKey(const Key('home-tokens')), findsNothing);
    a.replies['GET /token/wallet/balance'] = balance(1250);
    Future<void> leaveAndReturn() async {
      GoRouter.of(tester.element(find.byType(HomePage)))
          .push('/kalender')
          .ignore();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    await leaveAndReturn();
    expect(find.text('1.250 Token Rextra'), findsOneWidget);
    // Draf CV memakai 5 token di halaman lain.
    a.replies['GET /token/wallet/balance'] = balance(1245);
    await leaveAndReturn();
    expect(find.text('1.245 Token Rextra'), findsOneWidget);
  });

  testWidgets('Beranda memakai kepala biru merek dengan sapaan dan nama',
      (tester) async {
    await _pump(tester, {'GET /auth/me': _me});
    expect(find.byType(AppBar), findsNothing);
    final head = find.byKey(const Key('home-header'));
    expect(find.descendant(of: head, matching: find.byType(BrandBackdrop)),
        findsOneWidget);
    expect(find.descendant(of: head, matching: find.textContaining('Selamat')),
        findsOneWidget);
    final name = tester.widget<Text>(
        find.descendant(of: head, matching: find.text('Adhitya Pratama')));
    expect(name.style?.color, Colors.white);
    expect(name.style?.fontFamily, Brand.display);
  });

  testWidgets('nama panjang di layar 320 dengan teks besar tidak meluap',
      (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(tester, persona: PersonaType.pathfinder, width: 320, {
      'GET /auth/me': const FakeReply(200, {
        'data': {
          'personal_info': {
            'username': 'Raden Adhitya Kusumaningrat Pratama',
            'study_status': 'mahasiswa',
            'study_complete': true
          }
        }
      }),
      'GET /my/membership': const FakeReply(200, {
        'success': true,
        'data': {'plan_name': 'Plus', 'current_poin_balance': 12000},
      }),
      'GET /exploration/catalog':
          FakeReply(200, fixture('exploration_catalog.json')),
    });
    expect(tester.takeException(), isNull);
    for (final t in ['Portofolio', 'Cari', 'Kegiatan', 'Profil']) {
      await tester.tap(find.descendant(
          of: find.byKey(const Key('home-navbar')), matching: find.text(t)));
      // Profil memuat akun lewat AuthService asli, jadi tidak pernah diam.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: t);
    }
  });

  testWidgets('poin di kepala membuka Hadiah', (tester) async {
    await _pump(tester, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(200, {
        'success': true,
        'data': {'plan_name': 'Plus', 'current_poin_balance': 3},
      }),
    });
    await tester.tap(find.text('3 poin'));
    await tester.pumpAndSettle();
    expect(find.text('HADIAH'), findsOneWidget);
  });

  testWidgets('tiap tab lain memakai kepala merek', (tester) async {
    await _pump(tester, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(404, {}),
    });
    for (final (tab, title) in [
      ('Portofolio', 'Portofolio'),
      ('Cari', 'Kamus Karier Digital'),
      ('Kegiatan', 'Pantau Kegiatan'),
      ('Profil', 'Profil'),
    ]) {
      await tester.tap(find.descendant(
          of: find.byKey(const Key('home-navbar')), matching: find.text(tab)));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(
          tester.widget<BrandTabPage>(find.byType(BrandTabPage)).title, title);
    }
  });

  testWidgets('kartu profil: paket dan warna bingkai mengikuti membership',
      (tester) async {
    await _pump(tester, persona: PersonaType.builder, {
      'GET /auth/me': _me,
      'GET /my/membership':
          FakeReply(200, fixture('club_membership_starter.json')),
    });
    expect(find.text('Starter'), findsOneWidget);
    expect(find.bySemanticsLabel('Status membership: Starter - FREE TRIAL'),
        findsOneWidget);
    expect(_frameColors(tester), planStyle('Starter').bar);
    expect(_frameColors(tester, const Key('profile-card-frame')),
        planStyle('Starter').bar);
  });

  testWidgets('kartu profil: latar ikut warna paket, teks putih',
      (tester) async {
    await _pump(tester, persona: PersonaType.builder, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(200, {
        'success': true,
        'data': {'plan_name': 'Plus', 'current_poin_balance': 3},
      }),
    });
    final card = tester
        .widget<Material>(find.descendant(
            of: find.byKey(const Key('profile-card-frame')),
            matching: find.byType(Material)))
        .color;
    expect(card, Colors.transparent);
    for (final t in ['Builder', 'Plus', '3 poin']) {
      expect(tester.widget<Text>(find.text(t)).style?.color, Colors.white,
          reason: t);
    }
  });

  testWidgets('kartu profil tanpa status: latar putih, teks gelap',
      (tester) async {
    await _pump(tester, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(500, {}),
    });
    expect(tester.widget<Text>(find.text('Profil kamu')).style?.color,
        isNot(Colors.white));
  });

  testWidgets('kartu profil paket Max memakai bingkai emas', (tester) async {
    await _pump(tester, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(200, {
        'success': true,
        'data': {'plan_name': 'Max', 'current_poin_balance': 5},
      }),
    });
    expect(find.text('Max'), findsOneWidget);
    expect(_frameColors(tester), planStyle('Max').bar);
    expect(_frameColors(tester, const Key('profile-card-frame')),
        planStyle('Max').bar);
  });

  testWidgets('membership gagal dimuat: bingkai netral tanpa label paket',
      (tester) async {
    await _pump(tester, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(500, {}),
    });
    for (final p in ['Standard', 'Starter', 'Basic', 'Plus', 'Max']) {
      expect(find.text(p), findsNothing, reason: p);
    }
    expect(_frameColors(tester), isNot(planStyle('Standard').bar));
    expect(_frameColors(tester, const Key('profile-card-frame')),
        isNot(planStyle('Standard').bar));
  });

  testWidgets('nama, persona dan poin dari server; tanpa data palsu',
      (tester) async {
    await _pump(tester, persona: PersonaType.builder, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(200, {
        'success': true,
        'data': {'current_poin_balance': 100},
      }),
    });
    expect(find.text('Adhitya Pratama'), findsOneWidget);
    expect(find.text('100 poin'), findsOneWidget);
    expect(find.text('1000'), findsNothing);
    expect(find.text('FREE'), findsNothing);
    expect(find.text('Builder'), findsOneWidget);
    expect(find.text('Enthusiast'), findsNothing);
    expect(find.textContaining('Digistar'), findsNothing);
    expect(find.textContaining('GRATIS'), findsNothing);
    for (final t in ['Kenali Diri', 'Eksplorasi', 'Kalender', 'Hadiah']) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    expect(find.text('Kegiatan Terkini'), findsOneWidget);
  });

  testWidgets('tanpa membership: chip poin disembunyikan, nama tetap tampil',
      (tester) async {
    await _pump(tester, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(404, {'success': false}),
    });
    expect(find.text('Adhitya Pratama'), findsOneWidget);
    expect(find.textContaining('poin'), findsNothing);
  });

  testWidgets('menu Kenali Diri membuka Kenali Diri', (tester) async {
    await _pump(tester, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(404, {}),
    });
    await tester.tap(find.text('Kenali Diri'));
    await tester.pumpAndSettle();
    expect(find.text('KENALI'), findsOneWidget);

    // Kembali dari Kenali Diri pulang ke dashboard, bukan ke halaman persona.
    final router = GoRouter.of(tester.element(find.text('KENALI')));
    expect(router.canPop(), isTrue);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('belum punya persona: label persona tidak ditampilkan',
      (tester) async {
    await _pump(tester, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(404, {}),
    });
    for (final t in ['Pathfinder', 'Builder', 'Achiever']) {
      expect(find.text(t), findsNothing, reason: t);
    }
  });

  testWidgets('menu Kalender membuka kalender tenggat', (tester) async {
    await _pump(tester, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(404, {}),
    });
    await tester.tap(find.text('Kalender'));
    await tester.pumpAndSettle();
    expect(find.text('KALENDER'), findsOneWidget);
  });

  testWidgets('kolom pencarian membuka Jelajah Kegiatan siap mengetik',
      (tester) async {
    await _pump(tester, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(404, {}),
    });
    await tester.tap(find.byKey(const Key('home-search')));
    await tester.pumpAndSettle();
    expect(find.text('JELAJAH cari=1'), findsOneWidget);
  });

  testWidgets('cari, banner, menu, dan navbar bisa diaktifkan pembaca layar',
      (tester) async {
    await _pump(tester, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(404, {}),
    });
    for (final label in [
      'Cari kegiatan',
      'REXTRA Eksplorasi',
      'Kalender',
      'Portofolio'
    ]) {
      final node = tester.getSemantics(
          find.bySemanticsLabel(RegExp('^${RegExp.escape(label)}')));
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue,
          reason: label);
    }
  });

  testWidgets('banner Eksplorasi membuka Jelajah Kegiatan', (tester) async {
    await _pump(tester, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(404, {}),
    });
    expect(find.text('SEGERA HADIR'), findsNothing);
    expect(find.textContaining('segera hadir'), findsNothing);
    await tester.tap(find.byKey(const Key('home-eksplorasi-banner')));
    await tester.pumpAndSettle();
    expect(find.text('JELAJAH '), findsOneWidget);
  });

  testWidgets('menu Eksplorasi pindah ke tab Kegiatan, bukan halaman terpisah',
      (tester) async {
    await _pump(tester, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(404, {}),
      'GET /exploration/activities':
          FakeReply(200, fixture('exploration_activities.json')),
    });
    await tester.tap(find.text('Eksplorasi'));
    await tester.pumpAndSettle();
    expect(find.text('EKSPLORASI'), findsNothing);
    expect(find.text('Magang Data Analyst'), findsWidgets);
    expect(find.byTooltip('Kembali'), findsNothing);
  });

  testWidgets('menu Hadiah membuka halaman Hadiah', (tester) async {
    await _pump(tester, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(404, {}),
    });
    await tester.tap(find.text('Hadiah'));
    await tester.pumpAndSettle();
    expect(find.text('HADIAH'), findsOneWidget);
  });

  testWidgets('tab Portofolio menampilkan portofolio dari server',
      (tester) async {
    await _pump(tester, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(404, {}),
      'GET /portfolio/semesters':
          FakeReply(200, fixture('portfolio_semesters.json')),
    });
    await tester.tap(find.text('Portofolio'));
    await tester.pumpAndSettle();
    expect(find.text('Semester 3'), findsOneWidget);
    expect(find.text('CV ATS dari Portofolio'), findsOneWidget);
  });

  testWidgets('navbar: tab aktif ditandai dan bisa diganti', (tester) async {
    await _pump(tester, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(404, {}),
    });
    final nav = find.byKey(const Key('home-navbar'));
    expect(nav, findsOneWidget);
    bool selected(String label) =>
        tester
            .getSemantics(find.descendant(of: nav, matching: find.text(label)))
            .flagsCollection
            .isSelected ==
        Tristate.isTrue;
    expect(selected('Beranda'), isTrue);
    expect(selected('Portofolio'), isFalse);
    await tester
        .tap(find.descendant(of: nav, matching: find.text('Portofolio')));
    await tester.pumpAndSettle();
    expect(selected('Portofolio'), isTrue);
    expect(selected('Beranda'), isFalse);
  });

  testWidgets('tab Kegiatan menampilkan Pantau Kegiatan, bukan Beranda',
      (tester) async {
    await _pump(tester, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(404, {}),
      'GET /exploration/activities':
          FakeReply(200, fixture('exploration_activities.json')),
    });
    final nav = find.byKey(const Key('home-navbar'));
    await tester.tap(find.descendant(of: nav, matching: find.text('Kegiatan')));
    await tester.pumpAndSettle();
    expect(find.text('Kegiatan Terkini'), findsNothing);
    expect(find.text('Magang Data Analyst'), findsWidgets);
    expect(find.text('Tambah Kegiatan'), findsOneWidget);
    // Tab utama: tanpa tombol kembali.
    expect(find.byTooltip('Kembali'), findsNothing);
  });

  test('tautan /home?tab=kegiatan membuka tab Kegiatan', () {
    expect(homeTabOf('kegiatan'), 3);
    expect(homeTabOf('portofolio'), 1);
  });

  testWidgets('misi Jelajah Profesi dari halaman misi membuka tab Cari',
      (tester) async {
    await _pump(tester, persona: PersonaType.pathfinder, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(404, {}),
      'GET /jelajah-profesi/categories':
          FakeReply(200, fixture('kamus_categories.json')),
      'GET /jelajah-profesi/professions':
          FakeReply(200, fixture('kamus_professions.json')),
    });
    GoRouter.of(tester.element(find.byType(HomePage))).go('/persona/result');
    await tester.pumpAndSettle();
    // Misi ketiga Pathfinder: Jelajah Profesi.
    final arrow = find.byIcon(Icons.keyboard_arrow_down_rounded).at(2);
    await tester.ensureVisible(arrow);
    await tester.tap(arrow);
    await tester.pumpAndSettle();
    final start = find.text('Kerjakan Misi');
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(find.text('Kamus Karier Digital'), findsOneWidget);
  });

  testWidgets('tab Cari membuka Kamus Karier tanpa app bar Beranda',
      (tester) async {
    await _pump(tester, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(404, {}),
      'GET /jelajah-profesi/categories':
          FakeReply(200, fixture('kamus_categories.json')),
      'GET /jelajah-profesi/professions':
          FakeReply(200, fixture('kamus_professions.json')),
    });
    final nav = find.byKey(const Key('home-navbar'));
    await tester.tap(find.descendant(of: nav, matching: find.text('Cari')));
    await tester.pumpAndSettle();
    expect(find.text('Kamus Karier Digital'), findsOneWidget);
    expect(find.text('Backend Engineer'), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
  });

  group('Kegiatan Terkini', () {
    testWidgets('menampilkan kegiatan katalog dan membuka detailnya',
        (tester) async {
      await _pump(tester, {
        'GET /auth/me': _me,
        'GET /exploration/catalog':
            FakeReply(200, fixture('exploration_catalog.json')),
      });
      expect(find.text('Segera hadir'), findsNothing);
      expect(find.text('Magang Data Analyst'), findsOneWidget);
      expect(find.text('PT Contoh'), findsOneWidget);
      await tester.ensureVisible(find.text('Magang Data Analyst'));
      await tester.tap(find.text('Magang Data Analyst'));
      await tester.pumpAndSettle();
      expect(find.text('KATALOG eee653dd-5525-4f6a-ad74-8105b6b81790'),
          findsOneWidget);
    });

    testWidgets('Lihat semua membuka Jelajah Kegiatan', (tester) async {
      await _pump(tester, {
        'GET /auth/me': _me,
        'GET /exploration/catalog':
            FakeReply(200, fixture('exploration_catalog.json')),
      });
      await tester.ensureVisible(find.text('Lihat semua'));
      await tester.tap(find.text('Lihat semua'));
      await tester.pumpAndSettle();
      expect(find.text('JELAJAH '), findsOneWidget);
    });

    testWidgets('katalog kosong: pesan jujur tanpa kartu contoh',
        (tester) async {
      await _pump(tester, {
        'GET /auth/me': _me,
        'GET /exploration/catalog':
            FakeReply(200, fixture('exploration_catalog_empty.json')),
      });
      expect(find.text('Segera hadir'), findsNothing);
      expect(find.text('Belum ada kegiatan dari mitra REXTRA saat ini.'),
          findsOneWidget);
      expect(find.text('Lihat semua'), findsNothing);
    });

    testWidgets('gagal dimuat: bisa coba lagi', (tester) async {
      final adapter = await _pump(tester, {
        'GET /auth/me': _me,
        'GET /exploration/catalog': const FakeReply(500, {}),
      });
      expect(find.text('Kegiatan belum bisa dimuat.'), findsOneWidget);
      adapter.replies['GET /exploration/catalog'] =
          FakeReply(200, fixture('exploration_catalog.json'));
      await tester.ensureVisible(find.text('Coba lagi'));
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();
      expect(find.text('Magang Data Analyst'), findsOneWidget);
    });
  });

  group('kartu tujuan', () {
    FakeReply me(Map<String, Object?> study) => FakeReply(200, {
          'data': {
            'personal_info': {'username': 'Adhitya', ...study}
          }
        });

    testWidgets('server lama tanpa data studi: tanpa kartu', (tester) async {
      await _pump(tester, {'GET /auth/me': _me});
      expect(find.byKey(const Key('home-goal-card')), findsNothing);
    });

    testWidgets('belum lengkap: ajakan melengkapi profil', (tester) async {
      await _pump(tester, {
        'GET /auth/me': FakeReply(200, fixture('me_study_incomplete.json')),
      });
      expect(find.text('Lengkapi profilmu'), findsOneWidget);
    });

    testWidgets('SMA ke Kenali Diri', (tester) async {
      await _pump(tester, {
        'GET /auth/me': FakeReply(200, fixture('me_study_sma.json')),
      });
      await tester.tap(find.text('Buka Kenali Diri'));
      await tester.pumpAndSettle();
      expect(find.text('KENALI'), findsOneWidget);
    });

    testWidgets('mahasiswa diajak ke Rencana Karier', (tester) async {
      await _pump(tester, {
        'GET /auth/me':
            me({'study_status': 'mahasiswa', 'study_complete': true}),
      });
      expect(find.text('Buka Rencana Karier'), findsOneWidget);
    });

    testWidgets('SMK membuka tab Kamus Karier', (tester) async {
      await _pump(tester, {
        'GET /auth/me': me({
          'study_status': 'siswa',
          'school_type': 'smk',
          'study_complete': true
        }),
      });
      await tester.tap(find.text('Buka Kamus Karier'));
      await tester.pumpAndSettle();
      expect(
          tester
              .widget<HomeNavBar>(find.byKey(const Key('home-navbar')))
              .selectedIndex,
          2);
    });
  });

  testWidgets('panduan Beranda ditutup dengan kembali, lanjut saat dibuka lagi',
      (tester) async {
    signInForGuide();
    await _pump(tester, {'GET /auth/me': _me}, persona: PersonaType.pathfinder);
    await waitGuide(tester);
    await tester.tap(find.byKey(const Key('panduan-sorotan')));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await waitGuide(tester);
    expect(guideCard, findsNothing);
    void go(int i) => tester
        .widget<HomeNavBar>(find.byKey(const Key('home-navbar')))
        .onSelected(i);
    go(4);
    await tester.pumpAndSettle();
    go(0);
    await tester.pumpAndSettle();
    await waitGuide(tester);
    expect(find.text('Empat pintu favoritku'), findsOneWidget);
  });

  for (final size in const [Size(393, 852), Size(320, 640)]) {
    testWidgets('Panduan Rexi di layar ${size.width.toInt()}', (tester) async {
      signInForGuide();
      await _pump(tester, {'GET /auth/me': _me},
          persona: PersonaType.pathfinder);
      expect(await walkGuide(tester, GuideId.beranda, size: size), [
        'beranda.profil',
        'beranda.menu',
        'beranda.navigasi',
        'beranda.tab_profil',
        'beranda.tab_cari'
      ]);
      expect(
          tester
              .widget<HomeNavBar>(find.byKey(const Key('home-navbar')))
              .selectedIndex,
          2);
    });
  }

  testWidgets('Panduan Rexi dibuka dari Profil: Beranda pindah ke tabnya',
      (tester) async {
    signInForGuide(seen: {
      for (final steps in guideSteps.values)
        for (final s in steps) s.id
    });
    await _pump(tester, {'GET /auth/me': _me}, persona: PersonaType.pathfinder);
    HomeNavBar bar() => tester.widget(find.byKey(const Key('home-navbar')));
    for (final (title, tab) in [
      ('Portofolio', 1),
      ('Kamus Karier', 2),
      ('Pantau Kegiatan', 3),
      ('Beranda', 0),
    ]) {
      bar().onSelected(4);
      await tester.pumpAndSettle();
      GoRouter.of(tester.element(find.byType(HomePage)))
          .push('/profil/panduan')
          .ignore();
      await tester.pumpAndSettle();
      final row = find.descendant(
          of: find.byType(GuideListPage), matching: find.text(title));
      await tester.ensureVisible(row);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.byType(GuideListPage), findsNothing);
      expect(bar().selectedIndex, tab, reason: title);
      await waitGuide(tester);
      if (tab == 0) {
        expect(find.text(guideSteps[GuideId.beranda]!.first.title),
            findsOneWidget);
      } else if (guideCard.evaluate().isNotEmpty) {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
    }
  });
}
