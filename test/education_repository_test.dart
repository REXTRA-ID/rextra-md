import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/cv/domain/cv_education.dart';
import 'package:rextra_app/features/jejakstudi/data/education_repository.dart';
import 'package:rextra_app/features/jejakstudi/domain/education_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_adapter.dart';

const _key = 'jejak_studi_v1_u1';

/// Bentuk yang ditulis aplikasi versi lama.
final _old = {
  'ongoing': {
    'id': '11',
    'level': 's1',
    'university': 'UGM',
    'faculty': 'Teknik',
    'program': 'Informatika',
    'start_date': '2024-08',
    'estimated_graduation': '2028-07',
    'current_semester': 5,
    'current_semester_start': '2026-08',
    'next_semester': 6,
    'next_semester_start': '2027-02',
    'gpa': 3.61,
    'is_final_semester': false,
  },
  'completed': [
    {
      'id': '12',
      'type': 'studentExchange',
      'level': 's1',
      'university': 'UGM',
      'program': 'Informatika',
      'start_date': '2025-02',
      'end_date': '2025-07',
      'exchange_program': 'IISMA',
      'host_university': 'NTU',
      'host_country': 'Singapura',
    },
  ],
};

FakeReply _ok(Object? data) => FakeReply(200, {'success': true, 'data': data});

final _empty = _ok({'ongoing': null, 'completed': [], 'planned': []});

FakeReply _results(String a, String b, [String? why]) => _ok([
      {'client_id': '11', 'result': a, 'message': why},
      {'client_id': '12', 'result': b},
    ]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeAdapter server;
  EducationRepository repo({String? user = 'u1'}) =>
      EducationRepository(dio: fakeDio(server), userId: () async => user);
  Future<Object?> stored([String key = _key]) async =>
      (await SharedPreferences.getInstance()).getString(key);
  List<String> calls() =>
      [for (final r in server.requests) '${r.method} ${r.path}'];

  setUp(() {
    SharedPreferences.setMockInitialValues({_key: jsonEncode(_old)});
    server = FakeAdapter({
      'GET /jejak-studi': _empty,
      'POST /jejak-studi/import': _results('imported', 'imported'),
    });
  });

  test('data lama dipindahkan lalu dihapus dari HP', () async {
    await repo().load();
    expect(calls(), [
      'GET /jejak-studi',
      'POST /jejak-studi/import',
      'GET /jejak-studi',
    ]);
    final sent = (server.bodies[1] as Map)['records'] as List;
    expect(sent.first, containsPair('client_id', '11'));
    expect(sent.first, containsPair('institution', 'UGM'));
    expect(sent.first, containsPair('end_date', '2028-07'));
    expect(sent.last, containsPair('host_institution', 'NTU'));
    expect(await stored(), isNull);

    server.requests.clear();
    await repo().load();
    expect(calls(), ['GET /jejak-studi']);
  });

  for (final (name, reply) in [
    ('offline', const FakeReply.offline()),
    ('server lama', const FakeReply(404, {'message': 'not found'})),
    ('server error', const FakeReply(500, {'success': false})),
  ]) {
    test('$name saat memuat: bukan data kosong, HP tidak disentuh', () async {
      server.replies['GET /jejak-studi'] = reply;
      await expectLater(repo().load(), throwsA(isA<EducationException>()));
      expect(calls(), ['GET /jejak-studi']);
      expect(await stored(), jsonEncode(_old));
    });

    test('$name saat impor: data lama tetap di HP dan terlihat', () async {
      server.replies['POST /jejak-studi/import'] = reply;
      final data = await repo().load();
      expect(data.local.map((l) => l.title),
          ['S1 - Informatika', 'Exchange - IISMA']);
      expect(await stored(), jsonEncode(_old));
    });
  }

  test('HP kedua: studi aktif di server menang, yang ditolak disimpan',
      () async {
    server.replies['POST /jejak-studi/import'] = _results(
        'conflict', 'exists', 'sudah ada pendidikan yang sedang ditempuh');
    final data = await repo().load();
    expect(data.local.single.problem, contains('sudah ada'));
    final kept = jsonDecode('${await stored()}') as Map;
    expect((kept['ongoing'] as Map)['id'], '11');
    expect(kept['completed'], isEmpty);
    expect(calls(), hasLength(2), reason: 'tidak ada yang berubah di server');

    await repo().discardLocal();
    expect(await stored(), isNull);
  });

  test('rekam yang sudah dihapus dari akun ikut hilang dari HP', () async {
    server.replies['POST /jejak-studi/import'] = _results('deleted', 'exists');
    expect((await repo().load()).local, isEmpty);
    expect(await stored(), isNull);
  });

  test('data tanpa akun dan data akun lain tidak ikut dikirim', () async {
    SharedPreferences.setMockInitialValues({
      'jejak_studi_v1_anon': jsonEncode(_old),
      'jejak_studi_v1_u2': jsonEncode(_old),
    });
    await repo().load();
    await repo(user: null).load();
    expect(calls().toSet(), {'GET /jejak-studi'});
    expect(await stored('jejak_studi_v1_u2'), isNotNull);
  });

  test('pesan: alasan penolakan ditampilkan, error teknis tidak', () async {
    Future<String> message(FakeReply r) async {
      server.replies['DELETE /jejak-studi/x'] = r;
      try {
        await repo().delete('x');
      } on EducationException catch (e) {
        return e.message;
      }
      return '';
    }

    expect(await message(const FakeReply(409, {'error': 'sudah ada'})),
        'Sudah ada.');
    expect(await message(const FakeReply(500, {'error': 'pq: deadlock'})),
        isNot(contains('pq')));
    expect(await message(const FakeReply.offline()), contains('koneksi'));
  });

  test('CV: sekolah tanpa jurusan dan IPK, rencana tidak ikut', () {
    final cv = cvEducationFrom(
        const EducationData(
          ongoing: OngoingEducation(
              id: 'o',
              level: EducationLevel.sma,
              university: 'SMAN 3',
              program: '',
              startDate: MonthYear(2024, 7),
              estimatedGraduation: MonthYear(2027, 5),
              grade: 12),
          planned: [
            PlannedEducation(
                id: 'p',
                level: EducationLevel.s1,
                startDate: MonthYear(2027, 8),
                endDate: MonthYear(2031, 7)),
          ],
        ),
        'id');
    expect(cv.single.level, 'SMA/MA');
    expect(cv.single.program, isEmpty);
    expect(cv.single.gpa, isEmpty);
  });
}
