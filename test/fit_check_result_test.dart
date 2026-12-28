import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/kenalidiri/data/career_profile_api.dart';
import 'package:rextra_app/features/kenalidiri/presentation/fit_check_result_page.dart';

import 'support/fake_adapter.dart';
import 'support/fixed_persona.dart';

/// Hasil Cek Kecocokan (Kenali Diri) menyelesaikan misi Uji Kecocokan.
Future<FakeAdapter> _pump(WidgetTester tester, FakeReply fit) async {
  tester.view.physicalSize = const Size(393, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({
    'GET /career-profile/result/fit-check/t': fit,
    'GET /career-profile/riasec/result/t':
        FakeReply(200, fixture('riasec_result.json')),
  });
  await tester.pumpWidget(ProviderScope(
    overrides: [
      careerProfileApiProvider
          .overrideWithValue(CareerProfileApi(fakeDio(adapter))),
      ...missionOverrides(adapter),
    ],
    child: const MaterialApp(home: FitCheckResultPage(token: 't')),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

void main() {
  testWidgets('hasil tampil: misi Uji Kecocokan selesai', (tester) async {
    final a = await _pump(tester, FakeReply(200, fixture('fit_check.json')));
    expect(find.text('Backend Systems Architect'), findsOneWidget);
    expect(sentMissions(a), ['profession_fit_checked']);
  });

  testWidgets('hasil gagal dimuat: misi belum selesai', (tester) async {
    final a = await _pump(tester, const FakeReply(500, {}));
    expect(sentMissions(a), isEmpty);
  });
}
