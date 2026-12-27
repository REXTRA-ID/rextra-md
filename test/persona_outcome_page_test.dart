import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/persona/domain/persona_models.dart';
import 'package:rextra_app/features/persona/presentation/persona_outcome_page.dart';
import 'package:rextra_app/features/persona/presentation/providers/persona_provider.dart';

import 'support/fixed_persona.dart';

Future<void> _pump(WidgetTester tester, PersonaType type) async {
  final router = GoRouter(initialLocation: '/persona/reveal', routes: [
    GoRoute(
        path: '/persona/reveal',
        builder: (_, __) => const PersonaOutcomePage()),
    GoRoute(
        path: '/club/free-trial',
        builder: (_, s) =>
            Scaffold(body: Text('OFFER ${s.uri.queryParameters['next']}'))),
    GoRoute(
        path: '/kenali',
        builder: (_, __) => const Scaffold(body: Text('KENALI'))),
    GoRoute(
        path: '/persona/result',
        builder: (_, __) => const Scaffold(body: Text('MISI'))),
    GoRoute(
        path: '/rencana-karier',
        builder: (_, __) => const Scaffold(body: Text('RENCANA'))),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      personaProvider.overrideWith((ref) => FixedPersona(personaState(type))),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
}

void main() {
  final cases = {
    PersonaType.pathfinder: (
      'kamu adalah Pathfinder!',
      'Mulai dengan KENALI DIRI',
      'OFFER /kenali'
    ),
    PersonaType.builder: (
      'kamu adalah Builder!',
      'Buat Rencana Karier',
      'OFFER /rencana-karier'
    ),
    PersonaType.achiever: (
      'kamu adalah Achiever!',
      'Lihat Misi Persona',
      'OFFER /persona/result'
    ),
  };
  cases.forEach((type, c) {
    testWidgets('${type.name}: tombol lewat tawaran Free Trial ke tujuan',
        (tester) async {
      await _pump(tester, type);
      expect(find.textContaining(c.$1), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, c.$2));
      await tester.pumpAndSettle();
      expect(find.text(c.$3), findsWidgets);
    });
  });
}
