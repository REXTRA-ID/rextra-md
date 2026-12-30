import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/persona/data/persona_repository.dart';
import 'package:rextra_app/features/persona/domain/persona_models.dart';
import 'package:rextra_app/features/persona/presentation/persona_quistionarre_page.dart';
import 'package:rextra_app/features/persona/presentation/providers/persona_provider.dart';

import 'support/fake_adapter.dart';
import 'support/fixed_persona.dart';

/// Records the submitted answers instead of calling the backend.
class _RecordingPersona extends FixedPersona {
  _RecordingPersona() : super(personaState(null));
  PersonaAnswers? submitted;

  @override
  Future<void> submitAnswers(PersonaAnswers answers) async {
    submitted = answers;
    set(personaState(personaFor(answers)));
  }
}

PersonaAnswers _a(bool goal, bool portfolio, bool recruitment) =>
    PersonaAnswers(
      hasCareerGoal: goal,
      aspirations: const [],
      buildingPortfolio: portfolio,
      inRecruitmentProcess: recruitment,
    );

void main() {
  group('personaFor mengikuti aturan backend', () {
    test('semua Ya: Achiever', () {
      expect(personaFor(_a(true, true, true)), PersonaType.achiever);
    });
    test('semua Tidak: Pathfinder', () {
      expect(personaFor(_a(false, false, false)), PersonaType.pathfinder);
    });
    test('campuran: Builder', () {
      expect(personaFor(_a(true, false, false)), PersonaType.builder);
      expect(personaFor(_a(false, true, false)), PersonaType.builder);
      expect(personaFor(_a(true, true, false)), PersonaType.builder);
    });
  });

  test('createPersona mengirim 3 jawaban dan profesi impian', () async {
    final adapter = FakeAdapter({
      'POST /persona/create': const FakeReply(200, {'success': true}),
    });
    await PersonaRepository(dio: fakeDio(adapter)).createPersona(PersonaAnswers(
      hasCareerGoal: false,
      aspirations: const [' UI/UX Designer ', '', 'Data Analyst'],
      buildingPortfolio: true,
      inRecruitmentProcess: false,
    ));
    expect(adapter.requests.single.data, {
      'has_career_goal': false,
      'building_portofolio': true,
      'in_recruitment_process': false,
      'career_aspirations': ['UI/UX Designer', 'Data Analyst'],
    });
  });

  testWidgets('empat soal selalu ditanyakan, lalu ke hasil', (tester) async {
    final persona = _RecordingPersona();
    final router = GoRouter(initialLocation: '/q', routes: [
      GoRoute(path: '/q', builder: (_, __) => const PersonaQuestionnairePage()),
      GoRoute(
          path: '/persona/reveal',
          builder: (_, __) => const Scaffold(body: Text('HASIL'))),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [personaProvider.overrideWith((ref) => persona)],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();

    bool nextEnabled() =>
        tester
            .widget<ElevatedButton>(
                find.widgetWithText(ElevatedButton, 'Selanjutnya'))
            .onPressed !=
        null;
    Future<void> next() async {
      await tester.tap(find.widgetWithText(ElevatedButton, 'Selanjutnya'));
      await tester.pumpAndSettle();
    }

    expect(find.text('Bagaimana Rencana Kariermu?'), findsOneWidget);
    expect(nextEnabled(), isFalse);
    await tester.tap(find.text('Tidak'));
    await tester.pump();
    expect(nextEnabled(), isTrue);
    await next();

    // Soal 1 "Tidak" tetap lanjut ke profesi impian; boleh dikosongkan
    // ("maksimal 3"), tapi yang diisi ikut terkirim.
    expect(find.text('Apa Impian Karier Digitalmu?'), findsOneWidget);
    expect(nextEnabled(), isTrue);
    await tester.enterText(find.byType(TextField).at(0), 'UI/UX Designer');
    await tester.pump();
    await next();

    expect(find.textContaining('membangun portofolio'), findsOneWidget);
    await tester.tap(find.text('Ya'));
    await tester.pump();
    await next();

    expect(find.textContaining('magang/kerja profesional'), findsOneWidget);
    await tester.tap(find.text('Tidak'));
    await tester.pump();
    await next();

    expect(persona.submitted!.hasCareerGoal, isFalse);
    expect(persona.submitted!.aspirations, ['UI/UX Designer']);
    expect(persona.submitted!.buildingPortfolio, isTrue);
    expect(persona.submitted!.inRecruitmentProcess, isFalse);
    expect(find.text('HASIL'), findsOneWidget);
  });

  testWidgets('tombol kembali memperbaiki jawaban sebelumnya', (tester) async {
    final persona = _RecordingPersona();
    final router = GoRouter(initialLocation: '/q', routes: [
      GoRoute(path: '/q', builder: (_, __) => const PersonaQuestionnairePage()),
      GoRoute(
          path: '/persona/reveal',
          builder: (_, __) => const Scaffold(body: Text('HASIL'))),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [personaProvider.overrideWith((ref) => persona)],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
    Future<void> next() async {
      await tester.tap(find.widgetWithText(ElevatedButton, 'Selanjutnya'));
      await tester.pumpAndSettle();
    }

    await tester.tap(find.text('Tidak'));
    await tester.pump();
    await next(); // soal 2, dikosongkan
    await next(); // soal 3
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(find.text('Bagaimana Rencana Kariermu?'), findsOneWidget);
    await tester.tap(find.text('Ya'));
    await tester.pump();
    await next();
    await next();
    await tester.tap(find.text('Ya'));
    await tester.pump();
    await next();
    await tester.tap(find.text('Ya'));
    await tester.pump();
    await next();

    expect(persona.submitted!.hasCareerGoal, isTrue);
    expect(persona.submitted!.aspirations, isEmpty);
    expect(find.text('HASIL'), findsOneWidget);
    // Hasil menggantikan kuesioner: tidak bisa kembali lalu kirim ulang.
    expect(router.canPop(), isFalse);
  });
}
