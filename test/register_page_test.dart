import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/auth/data/auth_service.dart';
import 'package:rextra_app/features/auth/presentation/register_page.dart';

import 'support/adult.dart';
import 'support/fake_adapter.dart';

Future<FakeAdapter> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({
    'POST /auth/register': const FakeReply(200, {
      'success': true,
      'message': 'success register account',
      'data': {'id': 'u1'},
    }),
  });
  final router = GoRouter(initialLocation: '/register', routes: [
    GoRoute(
        path: '/register',
        builder: (_, __) =>
            RegisterPage(auth: AuthService(dio: fakeDio(adapter)))),
    GoRoute(
        path: '/verify',
        builder: (_, s) =>
            Scaffold(body: Text('VERIFY ${s.uri.queryParameters['email']}'))),
  ]);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.pumpAndSettle();
  return adapter;
}

Future<void> _type(WidgetTester tester, String label, String text) async {
  await tester.enterText(find.byKey(Key('register-$label')), text);
}

void main() {
  testWidgets('form mengikuti desain baru, tanpa tombol Google',
      (tester) async {
    await _pump(tester);
    for (final t in [
      'Daftar Akun',
      'Nama Lengkap',
      'Kamu seorang',
      'Siswa',
      'Mahasiswa',
      'Institusi Pendidikan',
      'Tanggal Lahir',
      'Alamat Email',
      'Nomor HP',
      'Kata Sandi',
      'Konfirmasi Kata Sandi',
    ]) {
      expect(find.text(t), findsWidgets, reason: t);
    }
    expect(find.text('Google'), findsNothing);
    // Semester ditanya di Lengkapi Profil, bukan di sini.
    expect(find.text('Semester'), findsNothing);
    // Status ditanya sebelum institusi.
    expect(tester.getTopLeft(find.text('Kamu seorang')).dy,
        lessThan(tester.getTopLeft(find.text('Institusi Pendidikan')).dy));
  });

  testWidgets('mengirim status dan institusi ke backend', (tester) async {
    final adapter = await _pump(tester);
    await _type(tester, 'name', 'Budi Santoso');
    await _type(tester, 'institution', 'Universitas Gadjah Mada');
    await _type(tester, 'email', 'budi@example.com');
    await _type(tester, 'phone', '081234567890');
    await _type(tester, 'password', 'Rahasia123');
    await _type(tester, 'confirm', 'Rahasia123');

    await tester.tap(find.text('Siswa'));
    await tester.pumpAndSettle();
    expect(find.text('Nama Sekolah'), findsOneWidget);
    await tester.tap(find.text('Mahasiswa'));
    await tester.pumpAndSettle();
    expect(find.text('Nama Kampus'), findsOneWidget);
    final year = DateTime.now().year - 20;
    await pickBirthDate(tester, year);

    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Daftar'));
    await tester.pumpAndSettle();

    final body = adapter.bodies.single as Map;
    expect(body['institution'], 'Universitas Gadjah Mada');
    expect(body['study_status'], 'mahasiswa');
    expect(body['birth_date'], '$year-01-15');
    expect(body.containsKey('semester'), isFalse);
    expect(body['email'], 'budi@example.com');
    expect(find.text('VERIFY budi@example.com'), findsOneWidget);
  });

  testWidgets('di bawah 18 tahun tidak bisa mendaftar', (tester) async {
    final adapter = await _pump(tester);
    for (final (key, text) in [
      ('name', 'Budi Santoso'),
      ('institution', 'SMAN 1'),
      ('email', 'budi@example.com'),
      ('phone', '081234567890'),
      ('password', 'Rahasia123'),
      ('confirm', 'Rahasia123'),
    ]) {
      await _type(tester, key, text);
    }
    await tester.tap(find.text('Siswa'));
    await tester.pumpAndSettle();
    await pickBirthDate(tester, DateTime.now().year - 16);
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Daftar'));
    await tester.pumpAndSettle();
    expect(find.text('REXTRA untuk usia 18 tahun ke atas'), findsOneWidget);
    expect(adapter.requests, isEmpty);
  });

  testWidgets('siswa atau mahasiswa wajib dipilih', (tester) async {
    final adapter = await _pump(tester);
    await _type(tester, 'name', 'Budi Santoso');
    await _type(tester, 'institution', 'UGM');
    await _type(tester, 'email', 'budi@example.com');
    await _type(tester, 'phone', '081234567890');
    await _type(tester, 'password', 'Rahasia123');
    await _type(tester, 'confirm', 'Rahasia123');
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Daftar'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih siswa atau mahasiswa'), findsOneWidget);
    expect(find.text('Tanggal lahir wajib diisi'), findsOneWidget);
    expect(adapter.requests, isEmpty);
  });

  testWidgets('syarat dan privasi bisa dibuka dari halaman daftar',
      (tester) async {
    await _pump(tester);
    for (final (key, title, line) in [
      ('register-terms', 'Syarat dan Ketentuan', 'Satu akun dipakai oleh'),
      ('register-privacy', 'Kebijakan Privasi', 'Kami tidak menjual data Anda'),
    ]) {
      final link = find.byKey(Key(key));
      await tester.ensureVisible(link);
      expect(tester.getSize(link).height, greaterThanOrEqualTo(44));
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(find.text(title), findsWidgets);
      expect(find.textContaining(line, findRichText: true), findsOneWidget);
      expect(find.textContaining('sedang disiapkan'), findsNothing);
      await tester.tap(find.byTooltip('Tutup'));
      await tester.pumpAndSettle();
      expect(find.text('Daftar Akun'), findsOneWidget);
    }
  });

  testWidgets('kolom kosong di atas tetap diperiksa dari tombol paling bawah',
      (tester) async {
    final adapter = await _pump(tester);
    // Ukuran HP: Nama sudah jauh di atas layar saat tombol Daftar terlihat.
    tester.view.physicalSize = const Size(393, 700);
    await tester.pumpAndSettle();
    Future<void> show(Finder f) async {
      await tester.scrollUntilVisible(f, 120,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
    }

    Future<void> fill(String key, String text) async {
      await show(find.byKey(Key('register-$key')));
      await _type(tester, key, text);
    }

    await show(find.text('Mahasiswa'));
    await tester.tap(find.text('Mahasiswa'));
    await tester.pumpAndSettle();
    await fill('institution', 'UGM');
    await show(find.text('Tanggal Lahir'));
    await pickBirthDate(tester, DateTime.now().year - 20);
    await fill('email', 'budi@example.com');
    await fill('phone', '081234567890');
    await fill('password', 'Rahasia123');
    await fill('confirm', 'Rahasia123');
    await show(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await show(find.widgetWithText(ElevatedButton, 'Daftar'));
    await tester.tap(find.widgetWithText(ElevatedButton, 'Daftar'));
    await tester.pumpAndSettle();

    expect(adapter.requests, isEmpty,
        reason: 'nama kosong tidak boleh dikirim');
    // Halaman kembali ke kolom yang salah supaya pesannya terlihat.
    final error = tester.getRect(find.text('Nama wajib diisi'));
    expect(error.top, greaterThan(0));
    expect(error.bottom, lessThan(700));
  });
}
