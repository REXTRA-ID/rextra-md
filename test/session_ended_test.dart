import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/auth/data/auth_service.dart';
import 'package:rextra_app/features/auth/presentation/session_host.dart';

import 'support/fake_adapter.dart';

/// Jawaban middleware backend untuk token yang sudah tidak berlaku.
const _ended = FakeReply(401, {
  'success': false,
  'message': 'failed to verify token',
  'error': 'Invalid or expired token',
  'error_code': 'E4010',
});

const _notice = 'Sesimu sudah berakhir. Masuk lagi, ya.';

void main() {
  late Dio dio;
  late FakeAdapter adapter;
  String? stored;
  late int endings, reads;

  /// Penyimpanan aman di HP lambat, dan tidak selalu sama lambatnya.
  late bool slow;

  Future<void> open(WidgetTester tester, Map<String, FakeReply> replies) async {
    stored = 'baru';
    endings = 0;
    reads = 0;
    slow = false;
    adapter = FakeAdapter(replies);
    dio = fakeDio(adapter);
    Widget page(String text) => Scaffold(body: Text(text));
    final router = GoRouter(initialLocation: '/home', routes: [
      GoRoute(path: '/home', builder: (_, __) => page('BERANDA')),
      GoRoute(path: '/login', builder: (_, __) => page('LOGIN')),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp.router(
        routerConfig: router,
        builder: (_, child) => SessionHost(
          router: router,
          dio: dio,
          currentToken: () async {
            final now = stored;
            if (slow) {
              await Future<void>.delayed(Duration(milliseconds: 10 * ++reads));
            }
            return now;
          },
          auth: _Auth(dio, () async {
            endings++;
            if (slow) await Future<void>.delayed(const Duration(seconds: 1));
            stored = null;
          }),
          child: child!,
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<List<Response>> send(WidgetTester tester, List<String> calls,
      {String token = 'baru'}) async {
    final answers = Future.wait([
      for (final c in calls)
        dio.request<Object?>(c.split(' ').last,
            options: Options(
                method: c.split(' ').first,
                headers: {'Authorization': 'Bearer $token'})),
    ]);
    await tester.pumpAndSettle();
    return answers;
  }

  testWidgets('sesi dimatikan server: sekali ke halaman masuk dengan kabar',
      (tester) async {
    await open(tester, {
      'GET /auth/me': _ended,
      'GET /my/membership': _ended,
      'GET /persona': _ended,
    });
    final answers = await send(
        tester, ['GET /auth/me', 'GET /my/membership', 'GET /persona']);
    // Halaman yang meminta tetap menerima jawabannya.
    expect(answers.map((r) => r.statusCode), everyElement(401));
    expect(endings, 1);
    expect(find.text('LOGIN'), findsOneWidget);
    expect(find.text(_notice), findsOneWidget);
  });

  testWidgets('penyimpanan lambat: tetap hanya sekali dikeluarkan',
      (tester) async {
    await open(tester, {'GET /auth/me': _ended});
    slow = true;
    await send(tester, List.filled(4, 'GET /auth/me'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(reads, 4);
    expect(endings, 1);
    expect(find.text('LOGIN'), findsOneWidget);
  });

  testWidgets('permintaan yang menganggap 401 sebagai galat juga dikenali',
      (tester) async {
    await open(tester, {'GET /auth/me': _ended});
    final failed = expectLater(
        dio.get<Object?>('/auth/me',
            options: Options(
                validateStatus: (s) => s == 200,
                headers: {'Authorization': 'Bearer baru'})),
        throwsA(isA<DioException>()));
    await tester.pumpAndSettle();
    await failed;
    expect(endings, 1);
    expect(find.text('LOGIN'), findsOneWidget);
  });

  testWidgets('jawaban telat untuk token lama tidak mengeluarkan login baru',
      (tester) async {
    await open(tester, {'GET /auth/me': _ended});
    await send(tester, ['GET /auth/me'], token: 'lama');
    expect(endings, 0);
    expect(find.text('BERANDA'), findsOneWidget);
  });

  testWidgets('401 yang bukan tentang sesi dibiarkan', (tester) async {
    await open(tester, {
      'POST /auth/change': const FakeReply(401, {
        'success': false,
        'message': 'failed change password',
        'error': 'Invalid or expired token',
        'error_code': 'E4010',
      }),
      'GET /career-profile/x':
          const FakeReply(401, {'detail': 'Not authenticated'}),
      'GET /cv': const FakeReply(200, {'message': 'failed to verify token'}),
    });
    await send(
        tester, ['POST /auth/change', 'GET /career-profile/x', 'GET /cv']);
    expect(endings, 0);
    expect(find.text('BERANDA'), findsOneWidget);
  });

  testWidgets('keluar dan hapus akun mengurus akhir sesinya sendiri',
      (tester) async {
    await open(tester, {
      'DELETE /auth/logout': _ended,
      'DELETE /auth/me': _ended,
    });
    await send(tester, ['DELETE /auth/logout', 'DELETE /auth/me']);
    expect(endings, 0);
  });
}

class _Auth extends AuthService {
  _Auth(Dio dio, this.onEnd) : super(dio: dio);
  final Future<void> Function() onEnd;

  @override
  Future<void> endLocalSession() => onEnd();
}
