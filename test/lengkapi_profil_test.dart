import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/auth/data/auth_service.dart';
import 'package:rextra_app/features/profil_studi/lengkapi_profil_page.dart';

import 'support/fake_adapter.dart';

FakeReply _info(Map<String, Object?> study) => FakeReply(200, {
      'data': {
        'personal_info': {'study_complete': false, ...study}
      }
    });

Future<FakeAdapter> _pump(WidgetTester tester, FakeReply me,
    {FakeReply save = const FakeReply(200, {'success': true}),
    String? next = '/home',
    Size size = const Size(393, 1200),
    double text = 1}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final adapter = FakeAdapter({'GET /auth/me': me, 'PUT /auth/me/study': save});
  final router = GoRouter(routes: [
    GoRoute(
        path: '/',
        builder: (_, __) => LengkapiProfilPage(
            auth: AuthService(dio: fakeDio(adapter)), next: next)),
    GoRoute(
        path: '/home', builder: (_, __) => const Scaffold(body: Text('HOME'))),
  ]);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.pumpAndSettle();
  return adapter;
}

Future<void> _choose(WidgetTester tester, String key, String option) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Simpan'));
  await tester.tap(find.text('Simpan'));
  await tester.pumpAndSettle();
}

Object? _sent(FakeAdapter a) =>
    a.bodies[a.requests.indexWhere((r) => r.method == 'PUT')];
bool _wasSent(FakeAdapter a) => a.requests.any((r) => r.method == 'PUT');

void main() {
  testWidgets('kolom muncul setelah tujuan dipilih', (tester) async {
    await _pump(tester, _info({'study_status': 'siswa'}));
    for (final t in ['Semester', 'Kelas', 'Jurusan']) {
      expect(find.text(t), findsNothing);
    }
    await tester.tap(find.text('Mahasiswa'));
    await tester.pumpAndSettle();
    expect(find.text('Semester'), findsOneWidget);
    expect(find.text('Kelas'), findsNothing);
    await tester.tap(find.text('Siswa SMA/MA'));
    await tester.pumpAndSettle();
    expect(find.text('Semester'), findsNothing);
    expect(find.text('Kelas'), findsOneWidget);
    expect(find.text('Jurusan'), findsOneWidget);
  });

  testWidgets('SMA: kelas dan jurusan terkirim, institusi terisi dari daftar',
      (tester) async {
    final a = await _pump(
        tester, FakeReply(200, fixture('me_study_incomplete.json')));
    await tester.tap(find.text('Siswa SMA/MA'));
    await tester.pumpAndSettle();
    await _choose(tester, 'studi-kelas-sma', 'Kelas 12');
    await _choose(tester, 'studi-jurusan-sma', 'IPS');
    await _save(tester);
    expect(_sent(a), {
      'study_status': 'siswa',
      'school_type': 'sma',
      'institution': 'SMAN 1',
      'grade': 12,
      'major': 'IPS',
    });
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('mahasiswa: hanya semester terkirim', (tester) async {
    final a = await _pump(tester, _info({'institution': 'UGM', 'semester': 3}));
    await tester.tap(find.text('Mahasiswa'));
    await tester.pumpAndSettle();
    await _save(tester);
    expect(_sent(a),
        {'study_status': 'mahasiswa', 'institution': 'UGM', 'semester': 3});
  });

  testWidgets('kelas 13 SMK dikosongkan saat pindah ke SMA', (tester) async {
    final a = await _pump(tester, _info({'institution': 'SMKN 2'}));
    await tester.tap(find.text('Siswa SMK'));
    await tester.pumpAndSettle();
    await _choose(tester, 'studi-kelas-smk', 'Kelas 13');
    await tester.tap(find.text('Siswa SMA/MA'));
    await tester.pumpAndSettle();
    await _choose(tester, 'studi-jurusan-sma', 'IPA');
    await _save(tester);
    expect(find.text('Pilih kelas kamu'), findsOneWidget);
    expect(_wasSent(a), isFalse);
  });

  testWidgets('yang kosong diberi pesan dan tidak dikirim', (tester) async {
    final a = await _pump(tester, _info({}));
    await _save(tester);
    expect(find.text('Pilih salah satu'), findsOneWidget);
    await tester.tap(find.text('Siswa SMK'));
    await tester.pumpAndSettle();
    await _save(tester);
    expect(find.text('Nama sekolah wajib diisi'), findsOneWidget);
    expect(find.text('Pilih kelas kamu'), findsOneWidget);
    expect(find.text('Jurusan wajib diisi'), findsOneWidget);
    expect(_wasSent(a), isFalse);
  });

  testWidgets('gagal menyimpan: isian tetap dan ada pesan', (tester) async {
    await _pump(tester, _info({'institution': 'UGM', 'semester': 3}),
        save: const FakeReply(500, {}));
    await tester.tap(find.text('Mahasiswa'));
    await tester.pumpAndSettle();
    await _save(tester);
    expect(find.textContaining('Profil belum tersimpan'), findsOneWidget);
    expect(find.text('UGM'), findsOneWidget);
  });

  testWidgets('gagal memuat: coba lagi atau nanti saja', (tester) async {
    await _pump(tester, const FakeReply(500, {}));
    expect(find.text('Coba lagi'), findsOneWidget);
    expect(find.text('Simpan'), findsNothing);
    await tester.tap(find.text('Nanti saja'));
    await tester.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('dibuka dari app: ada Kembali, tanpa Nanti saja', (tester) async {
    await _pump(tester, _info({}), next: null);
    expect(find.byTooltip('Kembali'), findsOneWidget);
    expect(find.text('Nanti saja'), findsNothing);
  });

  testWidgets('layar 320 dengan teks 1,6× tidak meluap', (tester) async {
    await _pump(tester, _info({}), size: const Size(320, 700), text: 1.6);
    await tester.tap(find.text('Siswa SMK'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
