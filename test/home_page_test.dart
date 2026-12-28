import 'package:flutter/material.dart';
import 'dart:ui' show Tristate;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/club/data/club_repository.dart';
import 'package:rextra_app/features/club/presentation/membership_widgets.dart';
import 'package:rextra_app/features/home/data/home_repository.dart';
import 'package:rextra_app/features/home/presentation/home_page.dart';
import 'package:rextra_app/features/kamus_karier/data/kamus_repository.dart';
import 'package:rextra_app/features/persona/domain/persona_models.dart';
import 'package:rextra_app/features/portfolio/data/portfolio_repository.dart';
import 'package:rextra_app/features/persona/presentation/providers/persona_provider.dart';

import 'support/fake_adapter.dart';
import 'support/fixed_persona.dart';

Future<FakeAdapter> _pump(WidgetTester tester, Map<String, FakeReply> replies,
    {PersonaType? persona}) async {
  tester.view.physicalSize = const Size(393, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter(replies);
  final router = GoRouter(initialLocation: '/home', routes: [
    GoRoute(path: '/home', builder: (_, __) => const HomePage()),
    GoRoute(
        path: '/kenali',
        builder: (_, __) => const Scaffold(body: Text('KENALI'))),
    GoRoute(
        path: '/eksplorasi',
        builder: (_, __) => const Scaffold(body: Text('EKSPLORASI'))),
    GoRoute(
        path: '/hadiah',
        builder: (_, __) => const Scaffold(body: Text('HADIAH'))),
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
    for (final t in ['Adhitya Pratama', 'Builder', 'Plus', '3 poin']) {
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
    expect(tester.widget<Text>(find.text('Adhitya Pratama')).style?.color,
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

  testWidgets('menu yang belum ada fiturnya memberi tahu segera hadir',
      (tester) async {
    await _pump(tester, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(404, {}),
    });
    for (final t in ['Kalender']) {
      await tester.tap(find.text(t));
      await tester.pumpAndSettle();
      expect(find.textContaining('segera hadir'), findsWidgets, reason: t);
      ScaffoldMessenger.of(tester.element(find.byType(HomePage)))
          .removeCurrentSnackBar();
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const Key('home-search')));
    await tester.pumpAndSettle();
    expect(find.textContaining('segera hadir'), findsWidgets);
  });

  testWidgets('menu Eksplorasi membuka Pantau Kegiatan', (tester) async {
    await _pump(tester, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(404, {}),
    });
    await tester.tap(find.text('Eksplorasi'));
    await tester.pumpAndSettle();
    expect(find.text('EKSPLORASI'), findsOneWidget);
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
    expect(find.text('Hasil CV ATS Profesional'), findsOneWidget);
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
}
