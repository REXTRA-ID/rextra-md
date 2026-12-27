import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/kenalidiri/data/career_profile_api.dart';
import 'package:rextra_app/features/kenalidiri/presentation/recommendation_result_page.dart';

import 'support/fake_adapter.dart';

void main() {
  testWidgets('profesi rekomendasi bisa ditambahkan ke Rencana Karier',
      (tester) async {
    tester.view.physicalSize = const Size(393, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final adapter = FakeAdapter({
      'GET /career-profile/result/recommendation/t':
          FakeReply(200, fixture('recommendation.json')),
    });
    final router = GoRouter(initialLocation: '/rec', routes: [
      GoRoute(
          path: '/rec',
          builder: (_, __) => const RecommendationResultPage(token: 't')),
      GoRoute(
          path: '/rencana-karier/buat',
          builder: (_, s) =>
              Scaffold(body: Text('PLAN ${s.uri.queryParameters['posisi']}'))),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        careerProfileApiProvider
            .overrideWithValue(CareerProfileApi(fakeDio(adapter))),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
    final buttons = find.text('Tambahkan ke Rencana Karier');
    expect(buttons, findsNWidgets(2));
    await tester.tap(buttons.first);
    await tester.pumpAndSettle();
    expect(find.text('PLAN Backend Systems Architect'), findsOneWidget);
  });
}
