import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/core/brand/brand.dart';
import 'package:rextra_app/core/brand/brand_ribbon.dart';
import 'package:rextra_app/core/brand/brand_widgets.dart';

void main() {
  for (final (w, h, scale) in [
    (393.0, 852.0, 1.0),
    (360.0, 640.0, 1.3),
    (320.0, 568.0, 1.6),
  ]) {
    testWidgets('BrandHeroPage muat di $w x $h, teks $scale', (tester) async {
      tester.view.physicalSize = Size(w, h);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(MaterialApp(
        home: BrandHeroPage(
          heading: 'Senang bertemu lagi, Sobat REXTRA!',
          message: 'Masuk untuk melanjutkan persiapan karier digitalmu.',
          pose: RexiPose.kunci,
          onBack: () {},
          child: const Text('Isi'),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byTooltip('Kembali'), findsOneWidget);
      // Judul tidak pernah tertimpa Rexi.
      final rexi = find.byType(Rexi);
      if (rexi.evaluate().isNotEmpty) {
        expect(
            tester
                .getRect(find.text('Senang bertemu lagi, Sobat REXTRA!'))
                .right,
            lessThanOrEqualTo(tester.getRect(rexi).left));
      }
    });
  }

  testWidgets('RibbonProgress menyebut langkahnya', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(const MaterialApp(
        home: Center(child: RibbonProgress(step: 2, total: 4))));
    expect(find.bySemanticsLabel('Langkah 2 dari 4'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('RibbonStop: ruas berwarna hanya sesudah perhentian selesai',
      (tester) async {
    Future<bool> colored({required bool done, bool previous = false}) async {
      await tester.pumpWidget(MaterialApp(
        home: Align(
          child: RibbonStop(
              number: 2,
              done: done,
              previousDone: previous,
              child: const SizedBox(height: 120, width: 100)),
        ),
      ));
      return tester
          .widgetList<DecoratedBox>(find.descendant(
              of: find.byType(RibbonStop), matching: find.byType(DecoratedBox)))
          .any((d) => (d.decoration as BoxDecoration).gradient != null);
    }

    expect(await colored(done: true), isTrue);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(await colored(done: false, previous: true), isFalse);
    expect(find.text('2'), findsOneWidget);
    // Ruas dari perhentian selesai di atasnya sampai ke titik ini.
    expect(
        find.descendant(
            of: find.byType(RibbonStop),
            matching: find.byWidgetPredicate(
                (w) => w is ColoredBox && w.color == Brand.blue)),
        findsOneWidget);
  });
}
