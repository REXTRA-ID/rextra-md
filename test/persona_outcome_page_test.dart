import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/persona/domain/persona_models.dart';
import 'package:rextra_app/features/persona/presentation/persona_outcome_page.dart';
import 'package:rextra_app/features/persona/presentation/providers/persona_provider.dart';
import 'package:rextra_app/features/persona/presentation/rencana_karier_placeholder_page.dart';

import 'support/fixed_persona.dart';

Future<void> _pump(WidgetTester tester, PersonaType type) async {
  final router = GoRouter(initialLocation: '/persona/reveal', routes: [
    GoRoute(
        path: '/persona/reveal',
        builder: (_, __) => const PersonaOutcomePage()),
    GoRoute(
        path: '/kenali',
        builder: (_, __) => const Scaffold(body: Text('KENALI'))),
    GoRoute(
        path: '/persona/result',
        builder: (_, __) => const Scaffold(body: Text('MISI'))),
    GoRoute(
        path: '/rencana-karier',
        builder: (_, __) => const RencanaKarierPlaceholderPage()),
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
      'KENALI'
    ),
    PersonaType.builder: (
      'kamu adalah Builder!',
      'Buat Rencana Karier',
      'Rencana Karier'
    ),
    PersonaType.achiever: (
      'kamu adalah Achiever!',
      'Lihat Misi Persona',
      'MISI'
    ),
  };
  cases.forEach((type, c) {
    testWidgets('${type.name}: judul dan tombol ke tujuan yang benar',
        (tester) async {
      await _pump(tester, type);
      expect(find.textContaining(c.$1), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, c.$2));
      await tester.pumpAndSettle();
      expect(find.text(c.$3), findsWidgets);
    });
  });

  testWidgets('Rencana Karier sementara bukan jalan buntu', (tester) async {
    await _pump(tester, PersonaType.builder);
    await tester
        .tap(find.widgetWithText(ElevatedButton, 'Buat Rencana Karier'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Lihat Misi Persona'));
    await tester.pumpAndSettle();
    expect(find.text('MISI'), findsOneWidget);
  });
}
