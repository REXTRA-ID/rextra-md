import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/core/router.dart';

void main() {
  test('router mendaftarkan rute Rencana Karier, Portofolio, dan Hadiah', () {
    final paths = router.configuration.routes
        .whereType<GoRoute>()
        .map((r) => r.path)
        .toSet();
    for (final p in [
      '/rencana-karier',
      '/rencana-karier/buat',
      '/portofolio/tambah',
      '/portofolio/semester/:id',
      '/portofolio/kegiatan/:id',
      '/hadiah',
      '/hadiah/peringkat',
      '/kamus-karier/:slug',
      '/club/free-trial',
      '/club/status',
      '/club/plans',
      '/club/checkout',
      '/club/payment/:id',
      '/profil/tautan',
      '/umur',
      '/profil/ai',
      '/profil/hapus-akun',
      '/cv',
      '/cv/buat',
      '/cv/foto',
      '/cv/:id',
    ]) {
      expect(paths, contains(p));
    }
  });
}
