import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/core/brand/brand.dart';
import 'package:rextra_app/features/auth/data/auth_service.dart';
import 'package:rextra_app/features/club/data/checkout_repository.dart';
import 'package:rextra_app/features/club/data/club_repository.dart';
import 'package:rextra_app/features/club/presentation/membership_widgets.dart';
import 'package:rextra_app/features/home/presentation/profile_tab_view.dart';
import 'package:rextra_app/features/kenalidiri/data/career_profile_api.dart';
import 'package:rextra_app/features/kenalidiri/kenalidiri_controller.dart';
import 'package:rextra_app/features/persona/data/persona_repository.dart';
import 'package:rextra_app/features/persona/domain/persona_models.dart';
import 'package:rextra_app/features/persona/presentation/providers/persona_provider.dart';

import 'support/fake_adapter.dart';
import 'support/fixed_persona.dart';

Future<void> _pump(WidgetTester tester, Map<String, dynamic> info,
    {FakeReply membership = const FakeReply(500, {}),
    double width = 393,
    int? tokens,
    List<Override> extra = const []}) async {
  tester.view.physicalSize = Size(width, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({
    'GET /auth/me': FakeReply(200, {
      'data': {'personal_info': info}
    }),
    'GET /persona': const FakeReply(200, {
      'data': {'persona_type': 'builder', 'missions': []}
    }),
    'GET /my/membership': membership,
    if (tokens != null)
      'GET /token/wallet/balance': FakeReply(200, {
        'data': {'balance': tokens}
      }),
  });
  final dio = fakeDio(adapter);
  final router = GoRouter(routes: [
    GoRoute(
        path: '/',
        builder: (_, __) => Scaffold(
            body: ProfileTabView(
                auth: AuthService(dio: dio),
                personaRepo: PersonaRepository(dio: dio)))),
    GoRoute(
        path: '/rencana-karier',
        builder: (_, __) => const Scaffold(body: Text('RENCANA'))),
    GoRoute(
        path: '/profil/lengkapi',
        builder: (_, __) => const Scaffold(body: Text('LENGKAPI'))),
    GoRoute(
        path: '/profil/tautan',
        builder: (_, __) => const Scaffold(body: Text('TAUTAN'))),
    GoRoute(
        path: '/profil/ai',
        builder: (_, __) => const Scaffold(body: Text('DATA AI'))),
    GoRoute(
        path: '/profil/hapus-akun',
        builder: (_, __) => const Scaffold(body: Text('HAPUS AKUN'))),
    GoRoute(
        path: '/token',
        builder: (_, __) => const Scaffold(body: Text('TOKEN'))),
    GoRoute(
        path: '/club/status',
        builder: (_, __) => const Scaffold(body: Text('CLUB'))),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      clubRepositoryProvider.overrideWithValue(ClubRepository(dio: dio)),
      checkoutRepositoryProvider
          .overrideWithValue(CheckoutRepository(dio: dio)),
      ...extra,
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
}

class _KenaliDiri extends KenaliDiriController {
  _KenaliDiri(KenaliDiriState initial)
      : super(CareerProfileApi(fakeDio(FakeAdapter({}))), PersonaState()) {
    state = initial;
  }
}

void main() {
  testWidgets('keluar: status misi akun ini tidak terbawa ke akun berikutnya',
      (tester) async {
    var created = 0;
    var kenali = 0;
    await _pump(tester, {
      'username': 'Budi'
    }, extra: [
      // Dibuat pertama: akun yang sedang masuk. Dibuat ulang: belum ada data.
      personaProvider.overrideWith((_) => FixedPersona(created++ == 0
          ? PersonaState(
              finalPersona: PersonaType.pathfinder,
              missionStatus: const {'career_plan_created': true})
          : PersonaState())),
      kenaliDiriProvider.overrideWith((_) => _KenaliDiri(kenali++ == 0
          ? const KenaliDiriState(balance: 7)
          : const KenaliDiriState())),
    ]);
    final container =
        ProviderScope.containerOf(tester.element(find.byType(ProfileTabView)));
    expect(container.read(personaProvider).missionStatus, isNotEmpty);
    expect(container.read(kenaliDiriProvider).balance, 7);
    await tester.ensureVisible(find.text('Keluar'));
    await tester.tap(find.text('Keluar'));
    // Keluar dari Firebase/Google tidak selesai di tes; yang dicek hanya
    // persona di memori dibuang begitu pengguna keluar.
    await tester.pump();
    expect(container.read(personaProvider).missionStatus, isEmpty);
    expect(container.read(kenaliDiriProvider).balance, isNull);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('menampilkan data akun, studi, dan persona', (tester) async {
    await _pump(tester, {
      'username': 'Budi Santoso',
      'email': 'budi@example.com',
      'phone_number': '081234567890',
      'role': 'USER',
      'institution': 'Universitas Gadjah Mada',
      'semester': 3,
    });
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.text('budi@example.com'), findsOneWidget);
    expect(find.text('081234567890'), findsOneWidget);
    expect(find.text('Universitas Gadjah Mada'), findsOneWidget);
    expect(find.text('Semester 3'), findsOneWidget);
    expect(find.text('Builder'), findsOneWidget);
    expect(find.text('USER'), findsNothing);
    await tester.scrollUntilVisible(find.text('Keluar'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Keluar'), findsOneWidget);
  });

  testWidgets('saldo Token Rextra tampil dan membuka halaman token',
      (tester) async {
    await _pump(tester, {'username': 'Budi'}, tokens: 42);
    expect(find.text('Saldo kamu 42 token'), findsOneWidget);
    await tester.tap(find.text('Token Rextra'));
    await tester.pumpAndSettle();
    expect(find.text('TOKEN'), findsOneWidget);
  });

  testWidgets('saldo gagal dimuat: tidak menulis angka', (tester) async {
    await _pump(tester, {'username': 'Budi'});
    expect(find.text('Lihat saldo dan beli token'), findsOneWidget);
  });

  testWidgets('akun lama tanpa data studi: baris kosong disembunyikan',
      (tester) async {
    await _pump(tester, {
      'username': 'Budi',
      'email': 'b@x.id',
      'phone_number': '0812',
      'institution': '',
      'semester': null,
    });
    expect(find.text('Institusi'), findsNothing);
    expect(find.textContaining('Semester'), findsNothing);
  });

  testWidgets('menu Rencana Karier membuka Rencana Karier', (tester) async {
    await _pump(tester, {'username': 'Budi', 'email': 'b@x.id'});
    await tester.tap(find.text('Rencana Karier'));
    await tester.pumpAndSettle();
    expect(find.text('RENCANA'), findsOneWidget);
  });

  testWidgets('menu Tautan Profesional membuka halaman tautan', (tester) async {
    await _pump(tester, {'username': 'Budi', 'email': 'b@x.id'});
    await tester.ensureVisible(find.text('Tautan Profesional'));
    await tester.tap(find.text('Tautan Profesional'));
    await tester.pumpAndSettle();
    expect(find.text('TAUTAN'), findsOneWidget);
  });

  testWidgets('Fitur AI dan datamu membuka halamannya', (tester) async {
    await _pump(tester, {'username': 'Budi', 'email': 'b@x.id'});
    await tester.ensureVisible(find.text('Fitur AI dan datamu'));
    await tester.tap(find.text('Fitur AI dan datamu'));
    await tester.pumpAndSettle();
    expect(find.text('DATA AI'), findsOneWidget);
  });

  testWidgets('Hapus Akun membuka halamannya', (tester) async {
    await _pump(tester, {'username': 'Budi', 'email': 'b@x.id'});
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus Akun'));
    await tester.pumpAndSettle();
    expect(find.text('HAPUS AKUN'), findsOneWidget);
  });

  testWidgets('menu Rextra Club menampilkan status dan membuka halaman status',
      (tester) async {
    await _pump(tester, {'username': 'Budi', 'email': 'b@x.id'},
        membership: FakeReply(200, fixture('club_membership_starter.json')));
    expect(find.text('Rextra Club'), findsOneWidget);
    expect(find.text('Starter - FREE TRIAL'), findsWidgets);
    await tester.tap(find.text('Rextra Club'));
    await tester.pumpAndSettle();
    expect(find.text('CLUB'), findsOneWidget);
  });

  testWidgets('bingkai foto profil mengikuti paket Plus', (tester) async {
    await _pump(tester, {'username': 'Budi'},
        membership: const FakeReply(200, {
          'success': true,
          'data': {'plan_name': 'Plus'},
        }));
    final box =
        tester.widget<Container>(find.byKey(const Key('membership-frame')));
    final g = (box.decoration as BoxDecoration).gradient as LinearGradient;
    expect(g.colors, planStyle('Plus').bar);
    expect(find.text('Plus - REXTRA CLUB'), findsWidgets);
  });

  testWidgets('membership gagal dimuat: menu Rextra Club tetap bisa dibuka',
      (tester) async {
    await _pump(tester, {'username': 'Budi'});
    expect(find.text('Rextra Club'), findsOneWidget);
    expect(find.text('Lihat status dan hak akses paketmu'), findsOneWidget);
    await tester.tap(find.text('Rextra Club'));
    await tester.pumpAndSettle();
    expect(find.text('CLUB'), findsOneWidget);
  });

  testWidgets('lebar 320 tanpa overflow', (tester) async {
    await _pump(tester,
        {'username': 'Budi Santoso Wicaksono Pratama', 'email': 'b@x.id'},
        membership: FakeReply(200, fixture('club_membership_starter.json')),
        width: 320);
    expect(tester.takeException(), isNull);
  });

  testWidgets('header Profil berwarna paket; tanpa status tetap biru',
      (tester) async {
    List<Color> header() {
      final box =
          tester.widget<Container>(find.byKey(const Key('profile-header')));
      return ((box.decoration as BoxDecoration).gradient as LinearGradient)
          .colors;
    }

    await _pump(tester, {'username': 'Budi'},
        membership: const FakeReply(200, {
          'success': true,
          'data': {'plan_name': 'Max'},
        }));
    expect(header(), planStyle('Max').bar);

    await tester.pumpWidget(const SizedBox());
    await _pump(tester, {'username': 'Budi'});
    expect(header(), Brand.pill.colors);
  });

  testWidgets('siswa: status, kelas dan jurusan, dan bisa diubah',
      (tester) async {
    final me = (fixture('me_study_sma.json') as Map)['data'] as Map;
    await _pump(tester, Map<String, dynamic>.from(me['personal_info'] as Map));
    expect(find.text('Siswa SMA/MA'), findsOneWidget);
    expect(find.text('Kelas 11 · IPA'), findsOneWidget);
    await tester.tap(find.text('Ubah Data Studi'));
    await tester.pumpAndSettle();
    expect(find.text('LENGKAPI'), findsOneWidget);
  });
}
