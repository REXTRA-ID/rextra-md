import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/auth/data/auth_service.dart';
import 'package:rextra_app/features/auth/presentation/login_page.dart';
import 'package:rextra_app/features/persona/data/persona_repository.dart';
import 'package:rextra_app/features/persona/domain/persona_models.dart';
import 'package:rextra_app/features/persona/presentation/providers/persona_provider.dart';

import 'support/fake_adapter.dart';

/// Login yang selalu berhasil tanpa menyentuh server atau penyimpanan.
class _OkAuth extends AuthService {
  _OkAuth() : super(dio: fakeDio(FakeAdapter({})));
  _OkAuth.withMe(FakeReply me)
      : super(dio: fakeDio(FakeAdapter({'GET /auth/me': me})));
  @override
  Future<void> login({required String email, required String password}) async {}
}

/// Persona yang sudah tersimpan di server (atau belum, kalau null).
class _ExistingPersona extends PersonaNotifier {
  _ExistingPersona(this.type);
  final PersonaType? type;
  @override
  Future<PersonaStatus?> fetchExistingPersona() async => type == null
      ? null
      : PersonaStatus(type: type!, completedMissions: 2, totalMissions: 5);
}

Future<void> _login(WidgetTester tester, PersonaType? existing,
    {FakeReply? me}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  Widget page(String t) => Scaffold(body: Text(t));
  final router = GoRouter(initialLocation: '/login', routes: [
    GoRoute(
        path: '/login',
        builder: (_, __) =>
            LoginPage(auth: me == null ? _OkAuth() : _OkAuth.withMe(me))),
    GoRoute(
        path: '/profil/lengkapi',
        builder: (_, s) => page('LENGKAPI ${s.uri.queryParameters['next']}')),
    GoRoute(path: '/umur', builder: (_, __) => page('UMUR')),
    GoRoute(path: '/home', builder: (_, __) => page('HOME')),
    GoRoute(path: '/persona/result', builder: (_, __) => page('PERSONA')),
    GoRoute(path: '/persona/welcome', builder: (_, __) => page('WELCOME')),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      personaProvider.overrideWith((_) => _ExistingPersona(existing)),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextFormField).at(0), 'a@b.co');
  await tester.enterText(find.byType(TextFormField).at(1), 'rahasia123');
  await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk'));
  await tester.pumpAndSettle();
}

Future<FakeAdapter> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({});
  final router = GoRouter(initialLocation: '/login', routes: [
    GoRoute(
        path: '/login',
        builder: (_, __) =>
            LoginPage(auth: AuthService(dio: fakeDio(adapter)))),
    GoRoute(
        path: '/forgot',
        builder: (_, __) => const Scaffold(body: Text('FORGOT'))),
    GoRoute(
        path: '/register',
        builder: (_, __) => const Scaffold(body: Text('REGISTER'))),
  ]);
  await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)));
  await tester.pumpAndSettle();
  return adapter;
}

void main() {
  testWidgets('kolom kosong tidak dikirim', (tester) async {
    final adapter = await _pump(tester);
    expect(find.text('Masuk Akun'), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Email wajib diisi'), findsOneWidget);
    expect(find.text('Kata sandi wajib diisi'), findsOneWidget);
    expect(adapter.requests, isEmpty);
  });

  testWidgets('tautan Lupa Kata Sandi dan Daftar', (tester) async {
    await _pump(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Lupa Kata Sandi?'));
    await tester.pumpAndSettle();
    expect(find.text('FORGOT'), findsOneWidget);
  });

  testWidgets('tautan Daftar Disini membuka pendaftaran', (tester) async {
    await _pump(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Daftar Disini'));
    await tester.pumpAndSettle();
    expect(find.text('REGISTER'), findsOneWidget);
  });

  testWidgets('sudah punya persona: setelah login langsung ke dashboard',
      (tester) async {
    await _login(tester, PersonaType.builder);
    expect(find.text('HOME'), findsOneWidget);
    expect(find.text('PERSONA'), findsNothing);
  });

  testWidgets('belum punya persona: setelah login mulai tes persona',
      (tester) async {
    await _login(tester, null);
    expect(find.text('WELCOME'), findsOneWidget);
  });

  testWidgets('data studi belum lengkap: ke Lengkapi Profil dulu',
      (tester) async {
    final me = FakeReply(200, fixture('me_study_incomplete.json'));
    await _login(tester, null, me: me);
    expect(find.text('LENGKAPI /persona/welcome'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await _login(tester, PersonaType.builder, me: me);
    expect(find.text('LENGKAPI /home'), findsOneWidget);
  });

  testWidgets('data studi lengkap: tidak ditanya lagi', (tester) async {
    await _login(tester, PersonaType.builder,
        me: FakeReply(200, fixture('me_study_sma.json')));
    expect(find.text('HOME'), findsOneWidget);
  });

  for (final access in ['birth_date_required', 'age_restricted']) {
    testWidgets('$access: ke layar umur sebelum yang lain', (tester) async {
      await _login(tester, null,
          me: FakeReply(200, {
            'data': {
              'personal_info': {'study_complete': false, 'ai_access': access}
            }
          }));
      expect(find.text('UMUR'), findsOneWidget);
    });
  }
}
