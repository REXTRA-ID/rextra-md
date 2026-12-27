import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/home/data/home_repository.dart';
import 'package:rextra_app/features/home/presentation/home_page.dart';

import 'support/fake_adapter.dart';

Future<FakeAdapter> _pump(
    WidgetTester tester, Map<String, FakeReply> replies) async {
  final adapter = FakeAdapter(replies);
  final router = GoRouter(initialLocation: '/home', routes: [
    GoRoute(path: '/home', builder: (_, __) => const HomePage()),
    GoRoute(
        path: '/kenali',
        builder: (_, __) => const Scaffold(body: Text('KENALI'))),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      homeRepositoryProvider
          .overrideWithValue(HomeRepository(dio: fakeDio(adapter))),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

const _me = FakeReply(200, {
  'success': true,
  'data': {
    'personal_info': {'username': 'Adhitya Pratama'}
  },
});

void main() {
  testWidgets('nama dan poin dari server, tanpa bagian yang belum ada datanya',
      (tester) async {
    await _pump(tester, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(200, {
        'success': true,
        'data': {'current_poin_balance': 100},
      }),
    });
    expect(find.text('Adhitya Pratama'), findsOneWidget);
    expect(find.text('100 poin'), findsOneWidget);
    expect(find.text('1000'), findsNothing);
    expect(find.text('FREE'), findsNothing);
    for (final t in [
      'Enthusiast',
      'Eksplorasi',
      'Kalender',
      'Hadiah',
      'Kegiatan Terkini'
    ]) {
      expect(find.textContaining(t), findsNothing, reason: t);
    }
    expect(find.text('Kenali Diri'), findsOneWidget);
  });

  testWidgets('tanpa membership: chip poin disembunyikan, nama tetap tampil',
      (tester) async {
    await _pump(tester, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(404, {'success': false}),
    });
    expect(find.text('Adhitya Pratama'), findsOneWidget);
    expect(find.textContaining('poin'), findsNothing);
  });

  testWidgets('menu Kenali Diri membuka Kenali Diri', (tester) async {
    await _pump(tester, {
      'GET /auth/me': _me,
      'GET /my/membership': const FakeReply(404, {}),
    });
    await tester.tap(find.text('Kenali Diri'));
    await tester.pumpAndSettle();
    expect(find.text('KENALI'), findsOneWidget);
  });
}
