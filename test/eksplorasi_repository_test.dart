import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/eksplorasi/data/exploration_repository.dart';

import 'support/fake_adapter.dart';

Map _data(String f) => (fixture(f) as Map)['data'] as Map;

ExplorationActivity _act(String id, ActivityStatus status,
        List<(String, String?, StageStatus)> stages) =>
    ExplorationActivity(
      id: id,
      name: 'Kegiatan $id',
      type: 'Magang/KP',
      status: status,
      hasSelection: true,
      stages: [
        for (final (name, date, st) in stages)
          ExplorationStage(
              name: name,
              date: date == null ? null : DateTime.parse(date),
              status: st),
      ],
    );

void main() {
  test('jenis kegiatan dari server: grup, seleksi, kategori portofolio', () {
    final types = (fixture('exploration_types.json') as Map)['data'] as List;
    final parsed = types.cast<Map>().map(ExplorationType.fromJson).toList();
    expect(parsed, hasLength(11));
    final magang = parsed.firstWhere((t) => t.name == 'Magang/KP');
    expect(magang.hasSelection, isTrue);
    expect(magang.group, 'Rekrutmen Kerja');
    expect(magang.portfolioCategory, 'Magang');
    expect(parsed.firstWhere((t) => t.name == 'Organisasi').portfolioCategory,
        isNull);
  });

  test('kegiatan dari server: tahapan berurutan, tanggal, status', () {
    final a =
        ExplorationActivity.fromJson(_data('exploration_activity_done.json'));
    expect(a.status, ActivityStatus.done);
    expect(a.stages.map((s) => s.name).first, 'Pendaftaran');
    expect(a.stages[2].date, DateTime(2026, 1, 15));
    expect(a.stages.every((s) => s.status == StageStatus.passed), isTrue);
    expect(a.startDate, DateTime(2026, 2, 1));
    expect(a.portfolioActivityId, isNull);
  });

  test('isian dikirim dengan nama kunci server; tahapan null tidak dikirim',
      () {
    final input = ExplorationInput(
        name: 'Kursus SQL',
        type: 'Kursus',
        status: ActivityStatus.ongoing,
        startDate: DateTime(2027, 1, 5));
    final j = input.toJson();
    expect(j['start_date'], '2027-01-05');
    expect(j['end_date'], '');
    expect(j['status'], 'ongoing');
    expect(j.containsKey('stages'), isFalse);
    final withStages = input.copyWithStages([
      ExplorationStage(
          name: 'Tes', date: DateTime(2027, 2, 1), status: StageStatus.failed)
    ]).toJson();
    expect(withStages['stages'], [
      {'name': 'Tes', 'date': '2027-02-01', 'status': 'failed'}
    ]);
  });

  test('tenggat terdekat: tahap menunggu mulai hari ini, kegiatan aktif saja',
      () {
    final today = DateTime(2027, 1, 10);
    final list = [
      _act('a', ActivityStatus.ongoing, [
        ('Pendaftaran', '2027-01-05', StageStatus.waiting), // sudah lewat
        ('Tes', '2027-01-20', StageStatus.waiting),
        ('Wawancara', '2027-01-12', StageStatus.passed), // sudah lolos
      ]),
      _act('b', ActivityStatus.planned, [
        ('Pendaftaran', '2027-01-10', StageStatus.waiting), // hari ini
        ('Pengumuman', null, StageStatus.waiting), // tanpa tanggal
      ]),
      _act('c', ActivityStatus.canceled, [
        ('Tes', '2027-01-11', StageStatus.waiting), // kegiatan dibatalkan
      ]),
    ];
    final d = upcomingDeadlines(list, today);
    expect(d.map((x) => '${x.activity.id}:${x.stage.name}:${x.daysLeft}'),
        ['b:Pendaftaran:0', 'a:Tes:10']);
    expect(deadlineLabel(0), 'Hari ini');
    expect(deadlineLabel(1), 'Besok');
    expect(deadlineLabel(10), '10 hari lagi');
  });

  test('kalender: tahap bertanggal dari kegiatan aktif, per hari, urut', () {
    final cal = stagesByDay([
      _act('a', ActivityStatus.ongoing, [
        ('Pendaftaran', '2026-12-20', StageStatus.passed),
        ('Tes', '2026-12-30', StageStatus.waiting),
        ('Wawancara', null, StageStatus.waiting),
      ]),
      _act('b', ActivityStatus.planned,
          [('Pendaftaran', '2026-12-30', StageStatus.waiting)]),
      _act('c', ActivityStatus.done,
          [('Tes', '2026-12-30', StageStatus.passed)]),
      _act('d', ActivityStatus.canceled,
          [('Tes', '2026-12-31', StageStatus.waiting)]),
    ]);
    expect(cal.keys, [DateTime(2026, 12, 20), DateTime(2026, 12, 30)]);
    expect([
      for (final e in cal[DateTime(2026, 12, 30)]!)
        '${e.activity.id} ${e.stage.name}'
    ], [
      'a Tes',
      'b Pendaftaran'
    ]);
    expect(
        cal[DateTime(2026, 12, 20)]!.single.stage.status, StageStatus.passed);
  });

  test('kalender: tanggal berjam tetap masuk ke harinya', () {
    final cal = stagesByDay([
      ExplorationActivity(
        id: 'x',
        name: 'X',
        type: 'Kompetisi',
        status: ActivityStatus.ongoing,
        hasSelection: true,
        stages: [
          ExplorationStage(
              name: 'Final',
              date: DateTime(2027, 1, 3, 15, 30),
              status: StageStatus.waiting),
        ],
      ),
    ]);
    expect(cal.keys, [DateTime(2027, 1, 3)]);
  });
}
