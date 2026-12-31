import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/cv/domain/cv_quality.dart';
import 'package:rextra_app/features/laporan_ai/ai_report.dart';
import 'package:rextra_app/features/laporan_ai/ai_report_text.dart';

import 'support/fake_adapter.dart';

Future<FakeAdapter> _open(WidgetTester tester, FakeReply reply,
    {Size size = const Size(393, 852), double text = 1}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final adapter = FakeAdapter({'POST /ai-reports': reply});
  await tester.pumpWidget(ProviderScope(
    overrides: [
      aiReportRepositoryProvider
          .overrideWithValue(AiReportRepository(dio: fakeDio(adapter))),
    ],
    child: const MaterialApp(
        home: Scaffold(
            body: AiReportButton(
                feature: AiFeature.ikigai,
                reference: 'tok',
                content: 'Teks dari AI'))),
  ));
  await tester.tap(find.text('Laporkan hasil AI'));
  await tester.pumpAndSettle();
  return adapter;
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

const _ok = FakeReply(200, {
  'data': {'id': 'x'}
});

void main() {
  testWidgets('alasan wajib, lalu laporan terkirim beserta teks AI',
      (tester) async {
    final a = await _open(tester, _ok);
    expect(find.textContaining('ikut dikirim'), findsOneWidget);
    await _tap(tester, 'Kirim laporan');
    expect(find.text('Pilih alasannya dulu.'), findsOneWidget);
    expect(a.requests, isEmpty);
    await _tap(tester, 'Menyinggung atau berbahaya');
    expect(find.text('Pilih alasannya dulu.'), findsNothing);
    await _tap(tester, 'Kirim laporan');
    expect(a.bodies.single, {
      'feature': 'ikigai',
      'reference': 'tok',
      'reason': 'harmful',
      'note': '',
      'content': 'Teks dari AI',
    });
    expect(find.text('Kirim laporan'), findsNothing);
    expect(find.textContaining('Laporanmu terkirim'), findsOneWidget);
  });

  testWidgets('"Lainnya" harus dijelaskan', (tester) async {
    final a = await _open(tester, _ok);
    await _tap(tester, 'Lainnya');
    await _tap(tester, 'Kirim laporan');
    expect(find.text('Tulis dulu apa yang salah.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('ai-report-note')), ' Aneh ');
    await _tap(tester, 'Kirim laporan');
    expect((a.bodies.single as Map)['note'], 'Aneh');
  });

  testWidgets('koneksi putus: isian tetap dan bisa dikirim lagi',
      (tester) async {
    await _open(tester, const FakeReply.offline());
    await _tap(tester, 'Salah atau mengada-ada');
    await tester.enterText(find.byKey(const Key('ai-report-note')), 'Keliru');
    await _tap(tester, 'Kirim laporan');
    expect(find.textContaining('belum terkirim'), findsOneWidget);
    expect(find.text('Keliru'), findsOneWidget);
    expect(find.text('Kirim laporan'), findsOneWidget);
  });

  testWidgets('penolakan server ditampilkan apa adanya', (tester) async {
    await _open(
        tester,
        const FakeReply(400, {
          'message': 'failed send report',
          'error': 'Laporanmu hari ini sudah 20. Coba lagi besok.'
        }));
    await _tap(tester, 'Salah atau mengada-ada');
    await _tap(tester, 'Kirim laporan');
    expect(find.textContaining('Coba lagi besok'), findsOneWidget);
  });

  testWidgets('layar 320 dengan teks 1,6×', (tester) async {
    await _open(tester, _ok, size: const Size(320, 640), text: 1.6);
    await _tap(tester, 'Lainnya');
    expect(tester.takeException(), isNull);
  });

  test('laporan kualitas hanya memuat tulisan AI, bukan teks pengguna', () {
    const q = CvQuality(criteria: [
      CvCriterion(key: 'a', title: 'A', status: CvStatus.improve, issues: [
        CvIssue(text: 'Kurang jelas', before: 'teksku', suggestion: 'saran')
      ])
    ]);
    expect(qualityReportText(q), 'Kurang jelas\nsaran');
  });
}
