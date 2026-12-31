import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/auth/data/auth_service.dart';
import 'package:rextra_app/features/club/data/club_repository.dart';
import 'package:rextra_app/features/hapus_akun/delete_account_page.dart';

import 'support/fake_adapter.dart';

/// Tanpa penyimpanan aman, Firebase, dan Google, yang tidak ada di tes.
class _Auth extends AuthService {
  _Auth(FakeAdapter adapter) : super(dio: fakeDio(adapter));
  var ended = 0;

  @override
  Future<void> endLocalSession() async => ended++;
}

const _bill = 'Masih ada tagihan yang belum dibayar. Batalkan dulu di Riwayat '
    'Transaksi, lalu coba lagi.';

void main() {
  late FakeAdapter adapter;
  late _Auth auth;

  Future<void> open(WidgetTester tester, FakeReply reply,
      {Map<String, Object?> plan = const {'plan_name': 'Standard'},
      double width = 393,
      double scale = 1}) async {
    tester.view.physicalSize = Size(width, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    adapter = FakeAdapter({
      'DELETE /auth/me': reply,
      'GET /my/membership': FakeReply(200, {'success': true, 'data': plan}),
    });
    auth = _Auth(adapter);
    Widget page(String text) => Scaffold(body: Text(text));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        clubRepositoryProvider
            .overrideWithValue(ClubRepository(dio: fakeDio(adapter))),
      ],
      child: MaterialApp.router(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!),
        routerConfig: GoRouter(routes: [
          GoRoute(path: '/', builder: (_, __) => DeleteAccountPage(auth: auth)),
          GoRoute(path: '/login', builder: (_, __) => page('LOGIN')),
          GoRoute(
              path: '/club/transactions', builder: (_, __) => page('RIWAYAT')),
        ]),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> submit(WidgetTester tester, [String word = 'HAPUS']) async {
    await tester.enterText(find.byType(TextField), word);
    await tester.tap(find.text('Hapus Akun Permanen'));
    await tester.pumpAndSettle();
  }

  Iterable<Object?> sent() => [
        for (final (i, r) in adapter.requests.indexed)
          if (r.method == 'DELETE') adapter.bodies[i]
      ];

  testWidgets('tanpa mengetik HAPUS tidak ada yang dikirim', (tester) async {
    await open(tester, const FakeReply(200, {'success': true}));
    await submit(tester, 'ya');
    expect(find.text('Ketik HAPUS untuk melanjutkan.'), findsOneWidget);
    expect(sent(), isEmpty);
  });

  testWidgets('berhasil: sesi dibuang dan kembali ke halaman masuk',
      (tester) async {
    await open(tester, const FakeReply(200, {'success': true}));
    await submit(tester, 'hapus ');
    expect(sent(), [
      {'confirm': 'HAPUS'}
    ]);
    expect(auth.ended, 1);
    expect(find.text('LOGIN'), findsOneWidget);
    expect(find.text('Akunmu sudah dihapus.'), findsOneWidget);
  });

  testWidgets('tagihan aktif: tetap masuk, ada jalan ke Riwayat Transaksi',
      (tester) async {
    await open(
        tester, const FakeReply(409, {'success': false, 'error': _bill}));
    await submit(tester);
    expect(find.text(_bill), findsOneWidget);
    expect(adapter.requests.where((r) => r.path == '/my/membership'),
        hasLength(2));
    expect(auth.ended, 0);
    await tester.tap(find.text('Buka Riwayat Transaksi'));
    await tester.pumpAndSettle();
    expect(find.text('RIWAYAT'), findsOneWidget);
  });

  testWidgets('gangguan server atau koneksi: tetap masuk, bisa dicoba lagi',
      (tester) async {
    for (final (reply, message) in const [
      (
        FakeReply(500, {'error': 'x'}),
        'Akun belum terhapus. Coba lagi sebentar.'
      ),
      (
        FakeReply.offline(),
        'Belum ada jawaban dari server. Cek koneksimu, lalu coba lagi.'
      ),
    ]) {
      await open(tester, reply);
      await submit(tester);
      expect(find.text(message), findsOneWidget);
      expect(auth.ended, 0);
      expect(find.text('Hapus Akun Permanen'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('token ditolak: ke halaman masuk, bukan mengaku terhapus',
      (tester) async {
    await open(tester, const FakeReply(401, {'error': 'x'}));
    await submit(tester);
    expect(auth.ended, 1);
    expect(find.text('LOGIN'), findsOneWidget);
    expect(find.text('Akunmu sudah dihapus.'), findsNothing);
  });

  testWidgets('paket yang masih aktif disebut', (tester) async {
    await open(tester, const FakeReply(200, {}), plan: {
      'plan_name': 'Plus',
      'expired_at': '2090-03-05T05:00:00Z',
    });
    expect(
        find.text('Paket Plus yang aktif sampai 5 Maret 2090, token, dan poin, '
            'tanpa pengembalian dana'),
        findsOneWidget);
  });

  testWidgets('lebar 320 dengan huruf 2x tanpa overflow', (tester) async {
    await open(tester, const FakeReply(409, {'success': false, 'error': _bill}),
        width: 320, scale: 2);
    await tester.scrollUntilVisible(find.byType(TextField), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.enterText(find.byType(TextField), 'HAPUS');
    await tester.scrollUntilVisible(find.text('Hapus Akun Permanen'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(tester.takeException(), isNull);
  });
}
