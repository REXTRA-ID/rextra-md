import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/core/utils/external_link.dart';
import 'package:rextra_app/features/auth/data/auth_service.dart';
import 'package:rextra_app/features/auth/presentation/session_host.dart';
import 'package:rextra_app/features/club/data/club_repository.dart';
import 'package:rextra_app/features/hapus_akun/delete_account_page.dart';
import 'package:rextra_app/features/persona/data/persona_repository.dart';
import 'package:rextra_app/features/persona/domain/persona_models.dart';
import 'package:rextra_app/features/persona/presentation/providers/persona_provider.dart';
import 'package:rextra_app/features/umur/age_info.dart';
import 'package:rextra_app/features/umur/age_page.dart';

import 'support/adult.dart';
import 'support/fake_adapter.dart';

FakeReply _me(String access, [String born = '', bool study = true]) =>
    FakeReply(200, {
      'data': {
        'personal_info': {
          'study_complete': study,
          'birth_date': born,
          'ai_access': access,
        }
      }
    });

/// Jawaban pemeriksa umur di server.
FakeReply _closed(String code) =>
    FakeReply(403, {'success': false, 'message': 'umur', 'error_code': code});

class _Persona extends PersonaNotifier {
  _Persona(this.type);
  final PersonaType? type;
  @override
  Future<PersonaStatus?> fetchExistingPersona() async => type == null
      ? null
      : PersonaStatus(type: type!, completedMissions: 0, totalMissions: 5);
}

class _Auth extends AuthService {
  _Auth(FakeAdapter a) : super(dio: fakeDio(a));
  int logouts = 0;
  @override
  Future<void> logout() async => logouts++;
  @override
  Future<void> endLocalSession() async {}
}

void main() {
  final year = DateTime.now().year;
  late FakeAdapter adapter;
  late _Auth auth;
  late List<Uri> opened;
  late GoRouter router;

  Future<void> pump(WidgetTester tester, Map<String, FakeReply> replies,
      {String at = '/umur',
      PersonaType? persona = PersonaType.builder,
      Size size = const Size(393, 852),
      double text = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    adapter = FakeAdapter(replies);
    auth = _Auth(adapter);
    opened = [];
    final dio = fakeDio(adapter);
    Widget page(String t) => Scaffold(body: Text(t));
    router = GoRouter(initialLocation: at, routes: [
      GoRoute(path: '/umur', builder: (_, __) => AgePage(auth: auth)),
      GoRoute(path: '/home', builder: (_, __) => page('BERANDA')),
      GoRoute(path: '/login', builder: (_, __) => page('LOGIN')),
      GoRoute(path: '/persona/welcome', builder: (_, __) => page('PERSONA')),
      GoRoute(
          path: '/profil/lengkapi',
          builder: (_, s) => page('LENGKAPI ${s.uri.queryParameters['next']}')),
      GoRoute(
          path: '/profil/hapus-akun',
          builder: (_, __) => DeleteAccountPage(auth: auth)),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ageRepositoryProvider.overrideWithValue(AgeRepository(dio: dio)),
        personaProvider.overrideWith((_) => _Persona(persona)),
        clubRepositoryProvider.overrideWithValue(ClubRepository(dio: dio)),
        openExternalProvider.overrideWithValue((uri) async {
          opened.add(uri);
          return true;
        }),
      ],
      child: MaterialApp.router(
          routerConfig: router,
          builder: (_, child) => SessionHost(
              router: router,
              dio: dio,
              auth: auth,
              currentToken: () async => 'baru',
              child: child!)),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  int saves() => adapter.requests.where((r) => r.method == 'PUT').length;

  testWidgets('tanggal lahir dikonfirmasi dulu, lalu lanjut ke Beranda',
      (tester) async {
    await pump(tester, {
      'GET /auth/me': _me('birth_date_required'),
      'PUT /auth/me/birth-date': _me('consent_required', '${year - 20}-01-15'),
    });
    await tap(tester, 'Lanjut');
    expect(find.text('Tanggal lahir wajib diisi'), findsOneWidget);

    await pickBirthDate(tester, year - 20);
    await tap(tester, 'Lanjut');
    final age = ageOn(DateTime(year - 20, 1, 15), DateTime.now());
    expect(find.text('Lahir 15 Januari ${year - 20}?'), findsOneWidget);
    expect(find.textContaining('Umurmu $age tahun. Tanggal ini tidak bisa'),
        findsOneWidget);
    await tap(tester, 'Ubah');
    expect(saves(), 0);

    await tap(tester, 'Lanjut');
    adapter.replies['GET /auth/me'] =
        _me('consent_required', '${year - 20}-01-15');
    await tap(tester, 'Ya, simpan');
    expect(saves(), 1);
    expect(adapter.bodies.whereType<Map>().single,
        {'birth_date': '${year - 20}-01-15'});
    expect(find.text('BERANDA'), findsOneWidget);
  });

  testWidgets('sesudahnya tetap lewat persona dan Lengkapi Profil',
      (tester) async {
    await pump(tester, {'GET /auth/me': _me('allowed', '2000-01-15', false)},
        persona: null);
    expect(find.text('LENGKAPI /persona/welcome'), findsOneWidget);
  });

  testWidgets('di bawah 18 tahun bisa dipilih, lalu akunnya terkunci',
      (tester) async {
    await pump(tester, {
      'GET /auth/me': _me('birth_date_required'),
      'PUT /auth/me/birth-date': _me('age_restricted', '${year - 16}-01-15'),
    });
    await pickBirthDate(tester, year - 16);
    await tap(tester, 'Lanjut');
    await tap(tester, 'Ya, simpan');
    expect(find.text('REXTRA untuk usia 18 tahun ke atas'), findsOneWidget);
    expect(find.textContaining('15 Januari ${year + 2}'), findsOneWidget);
    expect(find.text('Lanjut'), findsNothing);
  });

  testWidgets('akun terkunci bisa keluar, menghapus akun, dan minta bantuan',
      (tester) async {
    await pump(
        tester, {'GET /auth/me': _me('age_restricted', '${year - 16}-01-15')});
    await tap(tester, 'Tanggal lahir salah? Hubungi Bantuan');
    expect(opened.single.host, 'wa.me');
    await tap(tester, 'Hapus Akun');
    expect(find.text('Akunmu akan dihapus permanen'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    await tap(tester, 'Keluar');
    expect(auth.logouts, 1);
    expect(find.text('LOGIN'), findsOneWidget);
  });

  testWidgets('akun terkunci benar-benar terhapus walau paketnya tertutup',
      (tester) async {
    await pump(
        tester,
        {
          'GET /auth/me': _me('age_restricted', '${year - 16}-01-15'),
          'GET /my/membership': _closed('E4034'),
          'DELETE /auth/me': const FakeReply(200, {'success': true}),
        },
        size: const Size(393, 1800));
    await tap(tester, 'Hapus Akun');
    expect(adapter.requests.map((r) => r.path), contains('/my/membership'));
    await tester.enterText(find.byType(TextField), 'HAPUS');
    await tap(tester, 'Hapus Akun Permanen');
    expect(adapter.requests.last.path, '/auth/me');
    expect(adapter.requests.last.method, 'DELETE');
    expect(find.text('LOGIN'), findsOneWidget);
  });

  testWidgets('tanpa internet: bukan pertanyaan umur, bisa dicoba lagi',
      (tester) async {
    await pump(tester, {'GET /auth/me': const FakeReply.offline()});
    expect(find.text('Kapan tanggal lahirmu?'), findsNothing);
    adapter.replies['GET /auth/me'] = _me('birth_date_required');
    await tap(tester, 'Coba lagi');
    expect(find.text('Kapan tanggal lahirmu?'), findsOneWidget);
  });

  testWidgets('gagal menyimpan: isian tetap', (tester) async {
    await pump(tester, {
      'GET /auth/me': _me('birth_date_required'),
      'PUT /auth/me/birth-date': const FakeReply.offline(),
    });
    await pickBirthDate(tester, year - 20);
    await tap(tester, 'Lanjut');
    await tap(tester, 'Ya, simpan');
    expect(find.textContaining('belum tersimpan'), findsOneWidget);
    expect(find.text('15-01-${year - 20}'), findsOneWidget);
  });

  testWidgets('sudah tersimpan dari perangkat lain: statusnya dibaca ulang',
      (tester) async {
    await pump(tester, {
      'GET /auth/me': _me('birth_date_required'),
      'PUT /auth/me/birth-date': const FakeReply(409, {}),
    });
    await pickBirthDate(tester, year - 20);
    await tap(tester, 'Lanjut');
    adapter.replies['GET /auth/me'] = _me('allowed', '2000-02-02');
    await tap(tester, 'Ya, simpan');
    expect(find.text('BERANDA'), findsOneWidget);
  });

  group('ditutup server saat sedang dipakai', () {
    Future<void> send(WidgetTester tester, {String token = 'baru'}) async {
      // Klien yang sama dengan SessionHost.
      final dio = tester.widget<SessionHost>(find.byType(SessionHost)).dio!;
      await tester.runAsync(() => dio.get<Object?>('/my/membership',
          options: Options(headers: {'Authorization': 'Bearer $token'})));
      await tester.pumpAndSettle();
    }

    for (final (code, access, text) in [
      ('E4033', 'birth_date_required', 'Kapan tanggal lahirmu?'),
      ('E4034', 'age_restricted', 'REXTRA untuk usia 18 tahun ke atas'),
    ]) {
      testWidgets('$code membuka layar umur', (tester) async {
        await pump(
            tester,
            {
              'GET /auth/me': _me(access),
              'GET /my/membership': _closed(code),
            },
            at: '/home');
        await send(tester);
        expect(find.text(text), findsOneWidget);
      });
    }

    testWidgets('403 lain, token lama, dan halaman hapus akun dibiarkan',
        (tester) async {
      await pump(
          tester,
          {
            'GET /auth/me': _me('age_restricted'),
            'GET /my/membership': _closed('E4032'),
          },
          at: '/home');
      await send(tester);
      expect(find.text('BERANDA'), findsOneWidget);
      adapter.replies['GET /my/membership'] = _closed('E4034');
      await send(tester, token: 'lama');
      expect(find.text('BERANDA'), findsOneWidget);
      router.go('/profil/hapus-akun');
      await tester.pumpAndSettle();
      await send(tester);
      expect(find.text('Akunmu akan dihapus permanen'), findsOneWidget);
    });
  });

  for (final access in ['birth_date_required', 'age_restricted']) {
    testWidgets('$access muat di layar kecil dengan teks besar',
        (tester) async {
      await pump(tester, {'GET /auth/me': _me(access, '${year - 16}-01-15')},
          size: const Size(320, 568), text: 2);
      expect(tester.takeException(), isNull);
    });
  }
}
