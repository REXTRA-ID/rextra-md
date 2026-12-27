import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/kamus_karier/data/kamus_repository.dart';

import 'support/fake_adapter.dart';

void main() {
  group('KamusRepository', () {
    test('categories dibaca dari respons asli', () async {
      final repo = KamusRepository(
          dio: fakeDio(FakeAdapter({
        'GET /jelajah-profesi/categories':
            FakeReply(200, fixture('kamus_categories.json')),
      })));
      final cats = await repo.categories();
      expect(cats, hasLength(10));
      expect(cats.first.id, 6);
      expect(cats.first.code, 'BUSINESS');
      expect(cats.first.name, 'Business');
    });

    test('professions mengirim filter dan membaca angka popularitas', () async {
      final adapter = FakeAdapter({
        'GET /jelajah-profesi/professions':
            FakeReply(200, fixture('kamus_professions.json')),
      });
      final page = await KamusRepository(dio: fakeDio(adapter))
          .professions(search: '  backend ', categoryId: 1, page: 2);

      final q = adapter.requests.single.queryParameters;
      expect(q['search'], 'backend');
      expect(q['main_category_id'], 1);
      expect(q['page'], 2);
      expect(q['limit'], KamusRepository.pageSize);

      expect(page.items, hasLength(5));
      expect(page.totalPages, 6);
      final p = page.items.first;
      expect(p.slug, 'backend-engineer');
      expect(p.name, 'Backend Engineer');
      expect(p.mainCategoryName, 'Engineering');
      expect(p.imageUrl, isNull);
      expect(p.planCount, 0);
      expect(p.favoriteCount, 0);
      expect(p.isFavorited, isFalse);
    });

    test('professions tanpa filter tidak mengirim parameter kosong', () async {
      final adapter = FakeAdapter({
        'GET /jelajah-profesi/professions':
            FakeReply(200, fixture('kamus_professions_empty.json')),
      });
      final page = await KamusRepository(dio: fakeDio(adapter)).professions();
      final q = adapter.requests.single.queryParameters;
      expect(q.containsKey('search'), isFalse);
      expect(q.containsKey('main_category_id'), isFalse);
      expect(page.items, isEmpty);
    });

    test('detail memisahkan keahlian utama dan pendukung', () async {
      final repo = KamusRepository(
          dio: fakeDio(FakeAdapter({
        'GET /jelajah-profesi/professions/backend-engineer':
            FakeReply(200, fixture('kamus_detail_full.json')),
      })));
      final d = await repo.detail('backend-engineer');
      expect(d.name, 'Backend Engineer');
      expect(d.mainCategoryName, 'Engineering');
      expect(d.riasecCode, 'RI');
      expect(d.planCount, 12);
      expect(d.favoriteCount, 7);
      expect(
          d.activities.first, startsWith('Merancang dan membangun REST API'));
      expect(d.mainSkills, contains('Golang'));
      expect(d.mainSkills, isNot(contains('Komunikasi')));
      expect(d.supportSkills, ['Komunikasi']);
      expect(d.tools, ['Docker']);
      expect(d.careerPaths.first.title, 'Junior Backend Engineer');
      expect(d.careerPaths.first.salaryMin, 6000000);
      expect(d.careerPaths.last.salaryMax, isNull);
      expect(d.marketInsights, hasLength(1));
      expect(d.studyPrograms, ['Teknik Informatika']);
    });

    test('detail 404 menjadi KamusException yang jelas', () async {
      final repo = KamusRepository(
          dio: fakeDio(FakeAdapter({
        'GET /jelajah-profesi/professions/x': const FakeReply(404, {
          'success': false,
          'message': 'failed',
          'error': 'profession not found'
        }),
      })));
      await expectLater(
          repo.detail('x'),
          throwsA(isA<KamusException>().having(
              (e) => e.message, 'message', 'Profesi tidak ditemukan.')));
    });

    test('tambah favorit yang sudah ada (409) dianggap berhasil', () async {
      final adapter = FakeAdapter({
        'POST /jelajah-profesi/favorites': const FakeReply(409, {
          'success': false,
          'error': 'profesi favorit already exist',
          'error_code': 'E4090'
        }),
      });
      await KamusRepository(dio: fakeDio(adapter)).setFavorite(4, true);
      expect(adapter.bodies.single, {'profession_id': 4});
    });

    test('hapus favorit memanggil DELETE dengan id profesi', () async {
      final adapter = FakeAdapter({
        'DELETE /jelajah-profesi/favorites/4':
            const FakeReply(200, {'success': true}),
      });
      await KamusRepository(dio: fakeDio(adapter)).setFavorite(4, false);
      expect(adapter.requests.single.method, 'DELETE');
    });

    test('favorit gagal karena server melempar KamusException', () async {
      final repo = KamusRepository(
          dio: fakeDio(FakeAdapter({
        'POST /jelajah-profesi/favorites':
            const FakeReply(500, {'success': false}),
      })));
      await expectLater(
          repo.setFavorite(4, true), throwsA(isA<KamusException>()));
    });
  });
}
