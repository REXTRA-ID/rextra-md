import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/rencana_karier/data/career_plan_repository.dart';

import 'support/fake_adapter.dart';

void main() {
  test('membaca daftar rencana dari respons asli backend', () async {
    final repo = CareerPlanRepository(dio: fakeDio(FakeAdapter({
      'GET /career-plans': FakeReply(200, fixture('career_plans.json')),
    })));
    final plans = await repo.list();
    expect(plans, hasLength(1));
    final p = plans.single;
    expect(p.studyProgram, 'Sistem Informasi');
    expect(p.level, 'S1');
    expect(p.graduationYear, 2026);
    expect(p.goalTerm, GoalTerm.medium);
    expect(p.targetPositions, ['UI/UX Designer']);
    expect(p.industries, ['Startup']);
  });

  test('menyimpan rencana baru dengan nama kolom backend', () async {
    final adapter = FakeAdapter({
      'POST /career-plans': FakeReply(200, {
        'success': true,
        'data': (fixture('career_plans.json') as Map)['data'][0],
      }),
    });
    final repo = CareerPlanRepository(dio: fakeDio(adapter));
    await repo.create(const CareerPlanInput(
      name: 'Budi',
      studyProgram: 'SI',
      level: 'S1',
      graduationYear: 2026,
      goalTerm: GoalTerm.long,
      careerFields: ['Teknologi'],
      targetPositions: ['UI/UX Designer'],
      skills: ['Figma'],
      industries: ['Startup'],
    ));
    final body = adapter.bodies.single as Map;
    expect(body['study_program'], 'SI');
    expect(body['graduation_year'], 2026);
    expect(body['goal_term'], 'long');
    expect(body['target_positions'], ['UI/UX Designer']);
  });

  test('pesan error backend diteruskan', () async {
    final repo = CareerPlanRepository(dio: fakeDio(FakeAdapter({
      'POST /career-plans': const FakeReply(400, {
        'success': false,
        'message': 'failed create career plan',
        'error': 'target_positions: at least one entry',
      }),
    })));
    expect(
      () => repo.create(const CareerPlanInput(
          name: 'a',
          studyProgram: 'b',
          level: 'S1',
          graduationYear: 2026,
          goalTerm: GoalTerm.short,
          careerFields: [],
          targetPositions: [],
          skills: [],
          industries: [])),
      throwsA(isA<CareerPlanException>()
          .having((e) => e.message, 'message', contains('target_positions'))),
    );
  });
}
