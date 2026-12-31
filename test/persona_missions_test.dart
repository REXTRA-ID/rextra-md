import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/persona/data/persona_repository.dart';
import 'package:rextra_app/features/persona/domain/persona_models.dart';
import 'package:rextra_app/features/persona/presentation/persona_missions.dart';
import 'package:rextra_app/features/persona/presentation/providers/persona_provider.dart';

import 'support/fake_adapter.dart';
import 'support/fixed_persona.dart';

const _put = 'PUT /persona/mission/complete';

ProviderContainer _container(FakeAdapter adapter, PersonaState persona) {
  final c = ProviderContainer(overrides: [
    personaRepositoryProvider
        .overrideWithValue(PersonaRepository(dio: fakeDio(adapter))),
    personaProvider.overrideWith((_) => FixedPersona(persona)),
  ]);
  addTearDown(c.dispose);
  return c;
}

List<Object?> _sentKeys(FakeAdapter a) => [
      for (var i = 0; i < a.requests.length; i++)
        if ('${a.requests[i].method} ${a.requests[i].path}' == _put)
          (a.bodies[i] as Map)['mission_key']
    ];

void main() {
  test('status misi dibaca dari mission_status, termasuk Uji Kecocokan',
      () async {
    final repo = PersonaRepository(
        dio: fakeDio(FakeAdapter({
      'GET /persona': FakeReply(200, fixture('persona_builder_upgraded.json')),
    })));
    final s = (await repo.getPersona())!;
    expect(s.type, PersonaType.builder);
    expect(s.missionStatus['profession_fit_checked'], isTrue);
    // Builder: lima misi selesai, misi Portofolio (5 kegiatan) belum.
    expect(s.completedMissions, 5);
    expect(s.totalMissions, 6);
  });

  test('mencatat misi: dikirim sekali, tanpa kenaikan persona', () async {
    final a = FakeAdapter(
        {_put: FakeReply(200, fixture('persona_mission_complete.json'))});
    final c = _container(a, personaState(PersonaType.pathfinder));
    await c
        .read(personaMissionsProvider)
        .complete('career_dictionary_accessed');
    expect(_sentKeys(a), ['career_dictionary_accessed']);
    expect(c.read(personaTransitionProvider), isNull);
  });

  test('misi yang sudah selesai tidak dikirim lagi', () async {
    final a = FakeAdapter(
        {_put: FakeReply(200, fixture('persona_mission_complete.json'))});
    final c = _container(
        a,
        PersonaState(
            finalPersona: PersonaType.pathfinder,
            missionStatus: const {'career_plan_created': true}));
    await c.read(personaMissionsProvider).complete('career_plan_created');
    expect(_sentKeys(a), isEmpty);
  });

  test('misi terakhir Pathfinder: kenaikan ke Builder diumumkan', () async {
    final a = FakeAdapter({
      _put: FakeReply(200, fixture('persona_mission_complete_upgrade.json'))
    });
    final c = _container(a, personaState(PersonaType.pathfinder));
    await c.read(personaMissionsProvider).complete('career_plan_created');
    final t = c.read(personaTransitionProvider)!;
    expect(t.to, PersonaType.builder);
    expect(t.message, startsWith('Selamat! Kamu sekarang adalah Builder.'));
  });

  test('gagal mencatat (mis. offline) tidak melempar galat', () async {
    final a = FakeAdapter({_put: const FakeReply(500, {})});
    final c = _container(a, personaState(PersonaType.pathfinder));
    await c.read(personaMissionsProvider).complete('career_plan_created');
    expect(c.read(personaTransitionProvider), isNull);
  });

  group('pengumuman naik persona', () {
    Future<ProviderContainer> pump(WidgetTester tester) async {
      final key = GlobalKey<NavigatorState>();
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final router = GoRouter(navigatorKey: key, routes: [
        GoRoute(
            path: '/',
            builder: (_, __) => const Scaffold(body: Text('HALAMAN'))),
        GoRoute(
            path: '/persona/naik/builder',
            builder: (_, __) => const Scaffold(body: Text('PANDUAN'))),
      ]);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp.router(
          routerConfig: router,
          builder: (_, child) =>
              PersonaUpgradeListener(navigatorKey: key, child: child!),
        ),
      ));
      return c;
    }

    const builder = PersonaTransition(
        from: PersonaType.pathfinder,
        to: PersonaType.builder,
        message: 'Selamat! Kamu sekarang adalah Builder. Saatnya membangun '
            'portofolio profesional!');

    testWidgets('pesan dari server tampil, Lihat yang Baru membuka panduan',
        (tester) async {
      final semantics = tester.ensureSemantics();
      final c = await pump(tester);
      c.read(personaTransitionProvider.notifier).state = builder;
      await tester.pumpAndSettle();
      expect(find.text('Kamu naik ke Builder'), findsOneWidget);
      expect(find.text(builder.message), findsOneWidget);
      // Halaman di bawahnya tidak dibacakan selama pengumuman tampil.
      final root = tester
          .binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!;
      final labels = <String>[];
      void walk(SemanticsNode n) {
        labels.add(n.label);
        n.visitChildren((c) {
          walk(c);
          return true;
        });
      }

      walk(root);
      expect(labels.join('|'), isNot(contains('HALAMAN')));
      expect(labels.join('|'), contains('Kamu naik ke Builder'));
      semantics.dispose();
      await tester.tap(find.text('Lihat yang Baru'));
      await tester.pumpAndSettle();
      expect(find.text('PANDUAN'), findsOneWidget);
      expect(c.read(personaTransitionProvider), isNull);
    });

    testWidgets('Nanti menutup pengumuman dan tetap di halaman',
        (tester) async {
      final c = await pump(tester);
      c.read(personaTransitionProvider.notifier).state = builder;
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nanti'));
      await tester.pumpAndSettle();
      expect(find.text('Kamu naik ke Builder'), findsNothing);
      expect(find.text('HALAMAN'), findsOneWidget);
      expect(c.read(personaTransitionProvider), isNull);
    });
  });

  group('misi Portofolio', () {
    test('baru 4 kegiatan: tidak dikirim', () async {
      final a = FakeAdapter(
          {_put: FakeReply(200, fixture('persona_mission_complete.json'))});
      final c = _container(a, personaState(PersonaType.builder));
      await c.read(personaMissionsProvider).completePortfolio(() async => 4);
      expect(_sentKeys(a), isEmpty);
    });

    test('5 kegiatan: dicatat dan kenaikan ke Achiever diumumkan', () async {
      final a = FakeAdapter({
        _put: FakeReply(200, fixture('persona_mission_complete_achiever.json'))
      });
      final c = _container(a, personaState(PersonaType.builder));
      await c.read(personaMissionsProvider).completePortfolio(() async => 5);
      expect(_sentKeys(a), [missionPortfolio]);
      expect(c.read(personaTransitionProvider)!.to, PersonaType.achiever);
    });

    test('sudah selesai: kegiatan tidak dihitung lagi', () async {
      final a = FakeAdapter({});
      final c = _container(
          a,
          PersonaState(
              finalPersona: PersonaType.achiever,
              missionStatus: const {missionPortfolio: true}));
      var counted = false;
      await c.read(personaMissionsProvider).completePortfolio(() async {
        counted = true;
        return 9;
      });
      expect(counted, isFalse);
      expect(a.requests, isEmpty);
    });
  });
}
