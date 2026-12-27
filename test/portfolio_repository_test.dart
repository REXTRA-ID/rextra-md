import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/portfolio/data/portfolio_repository.dart';

import 'support/fake_adapter.dart';

void main() {
  final semId =
      (fixture('portfolio_semester_detail.json') as Map)['data']['id'];

  test('membaca semester, kegiatan, dan kategori dari respons asli', () async {
    final repo = PortfolioRepository(
        dio: fakeDio(FakeAdapter({
      'GET /portfolio/semesters':
          FakeReply(200, fixture('portfolio_semesters.json')),
      'GET /portfolio/semesters/$semId':
          FakeReply(200, fixture('portfolio_semester_detail.json')),
      'GET /portfolio/categories':
          FakeReply(200, fixture('portfolio_categories.json')),
    })));
    final list = await repo.semesters();
    expect(list.single.semester, 3);
    expect(list.single.status, SemesterStatus.ongoing);
    expect(list.single.activityCount, 1);

    final detail = await repo.semester(semId);
    final a = detail.activities.single;
    expect(a.name, 'HMSI ITS 2024');
    expect(a.category, 'Organisasi Intra Kampus');
    expect(a.isFinished, isTrue);
    expect(a.startDate, DateTime(2024, 1, 10));
    expect(a.endDate, DateTime(2024, 4, 16));

    expect(await repo.categories(), contains('Studi Independen'));
  });

  test('kegiatan dikirim dengan tanggal YYYY-MM-DD', () async {
    final adapter = FakeAdapter({
      'POST /portfolio/semesters/s1/activities': FakeReply(200, {
        'success': true,
        'data': (fixture('portfolio_semester_detail.json') as Map)['data']
            ['activities'][0],
      }),
    });
    await PortfolioRepository(dio: fakeDio(adapter)).createActivity(
      's1',
      ActivityInput(
        name: 'Bangkit',
        category: 'Studi Independen',
        isFinished: false,
        startDate: DateTime(2024, 2, 5),
        role: 'Cohort',
      ),
    );
    final body = adapter.bodies.single as Map;
    expect(body['start_date'], '2024-02-05');
    expect(body['end_date'], '');
    expect(body['is_finished'], false);
  });

  test('semester ganda: pesan error backend diteruskan', () async {
    final repo = PortfolioRepository(
        dio: fakeDio(FakeAdapter({
      'POST /portfolio/semesters': const FakeReply(409, {
        'success': false,
        'message': 'failed create portfolio semester',
        'error': 'portfolio semester already exist',
      }),
    })));
    expect(
        () => repo.createSemester(3, SemesterStatus.ongoing),
        throwsA(isA<PortfolioException>()
            .having((e) => e.message, 'message', contains('already exist'))));
  });

  group('isDoneOn: selesai hanya kalau tanggal selesai sudah lewat', () {
    PortfolioActivity act(bool finished, DateTime? end) => PortfolioActivity(
          id: 'a',
          semesterId: 's',
          name: 'n',
          category: 'Magang',
          isFinished: finished,
          startDate: DateTime(2026, 3, 5),
          endDate: end,
          role: 'r',
        );
    final now = DateTime(2026, 12, 27, 15, 30);

    test('ditandai selesai, berakhir Februari 2027: belum selesai', () {
      expect(act(true, DateTime(2027, 2, 27)).isDoneOn(now), isFalse);
    });
    test('ditandai selesai, berakhir hari ini: selesai', () {
      expect(act(true, DateTime(2026, 12, 27)).isDoneOn(now), isTrue);
    });
    test('ditandai selesai, berakhir kemarin: selesai', () {
      expect(act(true, DateTime(2026, 12, 26)).isDoneOn(now), isTrue);
    });
    test('ditandai belum selesai: belum selesai', () {
      expect(act(false, DateTime(2026, 1, 1)).isDoneOn(now), isFalse);
    });
  });
}
