import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/kamus_karier/data/kamus_repository.dart';
import 'package:rextra_app/features/kamus_karier/domain/fit_explanation.dart';

import 'support/fake_adapter.dart';

ProfessionFit _fit(String name) =>
    ProfessionFit.fromJson((fixture(name) as Map)['data'] as Map);

ProfessionFit _make(String user, String prof, FitLevel level, FitCondition cond,
        String ud, String pd,
        {List<String> uo = const [], List<String> po = const []}) =>
    ProfessionFit(
      slug: 'x',
      name: 'Data Analyst',
      hasRiasecCode: true,
      userCode: user,
      professionCode: prof,
      result: FitResult(
          level: level,
          condition: cond,
          userDominant: ud,
          professionDominant: pd,
          dominantDistance: 0,
          userOnly: uo,
          professionOnly: po),
    );

void main() {
  group('KamusRepository kecocokan', () {
    test('riasecProfile: belum tes → null, sudah tes → kode', () async {
      final none = KamusRepository(
          dio: fakeDio(FakeAdapter({
        'GET /jelajah-profesi/riasec-profile':
            FakeReply(200, fixture('kamus_riasec_profile_none.json')),
      })));
      expect(await none.riasecProfile(), isNull);
      final some = KamusRepository(
          dio: fakeDio(FakeAdapter({
        'GET /jelajah-profesi/riasec-profile':
            FakeReply(200, fixture('kamus_riasec_profile.json')),
      })));
      expect(await some.riasecProfile(), 'IR');
    });

    test('fit membaca hasil asli dari server', () async {
      final repo = KamusRepository(
          dio: fakeDio(FakeAdapter({
        'GET /jelajah-profesi/professions/backend-engineer/fit':
            FakeReply(200, fixture('kamus_fit_medium.json')),
      })));
      final f = await repo.fit('backend-engineer');
      expect(f.name, 'Backend Engineer');
      expect(f.hasRiasecCode, isTrue);
      expect(f.userCode, 'IR');
      expect(f.professionCode, 'RI');
      expect(f.result!.level, FitLevel.medium);
      expect(f.result!.condition, FitCondition.adjacentDominant);
      expect(f.result!.userDominant, 'I');
      expect(f.result!.professionDominant, 'R');
    });

    test('fit tanpa tes: result null', () {
      final f = _fit('kamus_fit_no_riasec.json');
      expect(f.hasRiasecCode, isFalse);
      expect(f.professionCode, 'RI');
      expect(f.result, isNull);
    });

    test('fit 404 → Profesi tidak ditemukan.', () async {
      final repo = KamusRepository(
          dio: fakeDio(FakeAdapter({
        'GET /jelajah-profesi/professions/x/fit':
            const FakeReply(404, {'success': false}),
      })));
      await expectLater(
          repo.fit('x'),
          throwsA(isA<KamusException>().having(
              (e) => e.message, 'message', 'Profesi tidak ditemukan.')));
    });
  });

  group(
      'explainFit (format RFS: label, arti, alasan, implikasi, tindak lanjut)',
      () {
    test('Tinggi identik', () {
      final e = explainFit(_fit('kamus_fit_high.json'))!;
      expect(e.label, 'Kecocokan Tinggi');
      expect(
          e.summary,
          contains(
              'Profil karier kamu berkode IR dan profesi Backend Systems Architect juga berkode IR'));
      expect(e.reasons, contains('Huruf dominan sama (I).'));
      expect(e.reasons, contains('Komposisi huruf sama (I, R).'));
      expect(e.followUps, hasLength(3));
      expect(e.implication, contains('layak diprioritaskan'));
    });

    test('Tinggi, urutan huruf kedua dan ketiga beda', () {
      final e = explainFit(_make('IRC', 'ICR', FitLevel.high,
          FitCondition.sameComposition, 'I', 'I'))!;
      expect(e.reasons.last, contains('urutan huruf kedua dan ketiga'));
      expect(e.summary, contains('berkode ICR'));
    });

    test('Sedang A: huruf pendukung yang berbeda disebut', () {
      final e = explainFit(_make(
          'IRC', 'IRE', FitLevel.medium, FitCondition.sameDominant, 'I', 'I',
          uo: ['C'], po: ['E']))!;
      expect(e.label, 'Kecocokan Sedang');
      expect(
          e.reasons, ['Huruf dominan sama (I).', 'Komposisi huruf berbeda.']);
      expect(e.summary, contains('C ada di profil karier kamu'));
      expect(e.summary, contains('E ada di profesi'));
      expect(e.followUps[1], contains('E'));
    });

    test('Sedang A: kode pengguna lebih pendek', () {
      final e = explainFit(_make(
          'I', 'IC', FitLevel.medium, FitCondition.sameDominant, 'I', 'I',
          po: ['C']))!;
      expect(e.summary, contains('profesi ini juga menonjolkan C'));
    });

    test('Sedang B: dominan bertetangga', () {
      final e = explainFit(_fit('kamus_fit_medium.json'))!;
      expect(e.reasons, contains('Komposisi huruf sama (I, R).'));
      expect(e.reasons.last, contains('bertetangga'));
      expect(
          e.summary, contains('I pada profil karier kamu dan R pada profesi'));
    });

    test('Rendah jauh: menjelaskan fokus aktivitas tiap huruf', () {
      final e = explainFit(_fit('kamus_fit_low.json'))!;
      expect(e.label, 'Kecocokan Rendah');
      expect(e.summary, contains('analitis dan eksploratif (I)'));
      expect(e.summary, contains('persuasif dan kepemimpinan (E)'));
      expect(e.implication, contains('bukan larangan'));
    });

    test('Rendah: dominan bertetangga tapi komposisi beda', () {
      final e = explainFit(_make('RI', 'IA', FitLevel.low,
          FitCondition.compositionDiffers, 'R', 'I'))!;
      expect(e.reasons, contains('Komposisi huruf tidak sama.'));
    });

    test('tanpa hasil → null', () {
      expect(explainFit(_fit('kamus_fit_no_riasec.json')), isNull);
    });
  });
}
