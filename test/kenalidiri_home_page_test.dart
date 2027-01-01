import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/panduan/guide_content.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/club/data/club_repository.dart';
import 'package:rextra_app/features/kenalidiri/data/career_profile_api.dart';
import 'package:rextra_app/features/kenalidiri/presentation/kenalidiri_home_page.dart';
import 'package:rextra_app/features/persona/domain/persona_models.dart';
import 'package:rextra_app/features/persona/presentation/providers/persona_provider.dart';

import 'support/fake_adapter.dart';
import 'support/fixed_persona.dart';
import 'support/guide.dart';

Future<void> _pump(
  WidgetTester tester,
  PersonaState persona, {
  Map<String, FakeReply> replies = const {},
}) async {
  tester.view.physicalSize = const Size(393 * 3, 2400 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  Widget page(String t) => Scaffold(body: Text(t));
  final router = GoRouter(initialLocation: '/kenali', routes: [
    GoRoute(path: '/kenali', builder: (_, __) => const KenaliDiriHomePage()),
    GoRoute(path: '/kenali/info', builder: (_, __) => page('INFO PAGE')),
    GoRoute(
        path: '/kenali/result/personality/:token',
        builder: (_, s) => page('HASIL ${s.pathParameters['token']}')),
    GoRoute(path: '/persona/welcome', builder: (_, __) => page('PERSONA')),
    GoRoute(path: '/jejak-studi', builder: (_, __) => page('JEJAK STUDI')),
    GoRoute(path: '/token', builder: (_, __) => page('TOKEN PAGE')),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      personaProvider.overrideWith((ref) => FixedPersona(persona)),
      careerProfileApiProvider
          .overrideWithValue(CareerProfileApi(fakeDio(FakeAdapter(replies)))),
      clubRepositoryProvider.overrideWithValue(
          ClubRepository(dio: fakeDio(FakeAdapter(replies)))),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('tanpa persona: gerbang persona menuju tes persona',
      (tester) async {
    await _pump(tester, personaState(null));
    expect(find.text('Kenali persona kariermu dulu'), findsOneWidget);
    expect(find.text('Selesaikan tes persona dulu untuk membuka Kenali Diri.'),
        findsOneWidget);
    await tester.tap(find.text('Mulai Tes Persona'));
    await tester.pumpAndSettle();
    expect(find.text('PERSONA'), findsOneWidget);
  });

  testWidgets('tanpa data pendidikan: gerbang menuju Jejak Studi',
      (tester) async {
    await _pump(tester, personaState(PersonaType.builder));
    expect(find.text('Lengkapi data pendidikan'), findsOneWidget);
    expect(find.text('Simpan data pendidikanmu di Jejak Studi dulu.'),
        findsOneWidget);
    await tester.tap(find.text('Buka Jejak Studi'));
    await tester.pumpAndSettle();
    expect(find.text('JEJAK STUDI'), findsOneWidget);
  });

  testWidgets('terbuka: saldo asli, harga jujur, kartu tes buka info',
      (tester) async {
    await _pump(
      tester,
      personaState(PersonaType.pathfinder, education: true),
      replies: {
        'GET /token/wallet/balance': FakeReply(200, {
          'success': true,
          'data': {'balance': 7}
        }),
        'GET /kenali-diri/history': const FakeReply(200, {'data': []}),
        'GET /my/membership':
            FakeReply(200, fixture('club_membership_starter.json')),
      },
    );
    expect(find.text('Starter - FREE TRIAL'), findsOneWidget);
    expect(find.textContaining('REXTRA CLUB'), findsNothing);
    expect(find.text('7'), findsOneWidget);
    expect(find.bySemanticsLabel('Token: 7'), findsOneWidget);
    expect(find.text('RIASEC gratis · Ikigai 3 token'), findsOneWidget);
    expect(find.text('WAJIB'), findsOneWidget);
    expect(find.text('Segera hadir'), findsOneWidget);
    expect(find.textContaining('Lorem'), findsNothing);

    await tester.tap(find.text('Tes Gaya Kerja'));
    await tester.pumpAndSettle();
    expect(find.text('INFO PAGE'), findsNothing);

    await tester.tap(find.text('Tes Profil Karier'));
    await tester.pumpAndSettle();
    expect(find.text('INFO PAGE'), findsOneWidget);
  });

  testWidgets('hasil terbaru tampil dan bisa dibuka', (tester) async {
    Map<String, Object?> entry(int id, String status, String code) => {
          'id': id,
          'status': 'ongoing',
          'started_at': '2026-12-2${id}T08:00:00Z',
          'session_token': 't$id',
          'test_goal': 'RECOMMENDATION',
          'session_status': status,
          'riasec_code': code,
        };
    await _pump(
      tester,
      personaState(PersonaType.pathfinder, education: true),
      replies: {
        'GET /token/wallet/balance': const FakeReply(200, {
          'data': {'balance': 7}
        }),
        'GET /kenali-diri/history': FakeReply(200, [
          entry(1, 'completed', 'SEC'),
          entry(2, 'riasec_completed', 'IAS'),
        ]),
      },
    );
    expect(find.text('Hasil terbaru: IAS'), findsOneWidget);
    expect(find.textContaining('Tes ke-2'), findsOneWidget);
    await tester.tap(find.text('Hasil terbaru: IAS'));
    await tester.pumpAndSettle();
    expect(find.text('HASIL t2'), findsOneWidget);
  });

  testWidgets('kode akses: salah tampil di bawah kolom, benar menambah saldo',
      (tester) async {
    final replies = {
      'GET /token/wallet/balance': FakeReply(200, {
        'success': true,
        'data': {'balance': 0}
      }),
      'GET /kenali-diri/history': const FakeReply(200, {'data': []}),
      'POST /vouchers/redeem': FakeReply(404, fixture('error_404_code.json')),
    };
    await _pump(tester, personaState(PersonaType.builder, education: true),
        replies: replies);

    await tester.tap(find.text('Tambah token'));
    await tester.pumpAndSettle();
    expect(find.text('Masukkan kode akses dari REXTRA.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'salah');
    await tester.pump();
    await tester.tap(find.text('Pakai Kode'));
    await tester.pumpAndSettle();
    expect(find.text('Kode akses tidak ditemukan.'), findsOneWidget);
    expect(find.text('salah'), findsOneWidget);

    replies['POST /vouchers/redeem'] = FakeReply(200, fixture('redeem.json'));
    await tester.tap(find.text('Pakai Kode'));
    await tester.pumpAndSettle();
    expect(find.text('+5 token masuk. Saldo sekarang 5.'), findsOneWidget);
    expect(find.bySemanticsLabel('Token: 5'), findsOneWidget);
  });

  testWidgets('tambah token: tanpa kode akses bisa langsung beli token',
      (tester) async {
    await _pump(tester, personaState(PersonaType.builder, education: true),
        replies: {
          'GET /token/wallet/balance': const FakeReply(200, {
            'success': true,
            'data': {'balance': 0}
          }),
          'GET /kenali-diri/history': const FakeReply(200, {'data': []}),
        });
    await tester.tap(find.text('Tambah token'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tidak punya kode? Beli token'));
    await tester.pumpAndSettle();
    expect(find.text('TOKEN PAGE'), findsOneWidget);
    expect(find.text('Pakai Kode'), findsNothing);
  });

  for (final size in const [Size(393, 852), Size(320, 640)]) {
    testWidgets('Panduan Rexi di layar ${size.width.toInt()}', (tester) async {
      signInForGuide();
      await _pump(tester, personaState(PersonaType.builder, education: true));
      expect(await walkGuide(tester, GuideId.kenaliDiri, size: size),
          ['kenali.tes', 'kenali.kecocokan', 'kenali.token', 'kenali.riwayat']);
    });
  }
}
