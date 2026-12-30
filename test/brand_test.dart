import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/core/brand/brand.dart';
import 'package:rextra_app/core/brand/brand_widgets.dart';
import 'package:rextra_app/features/auth/presentation/widgets/auth_kit.dart';
import 'package:rextra_app/features/jejakstudi/presentation/widgets/js_widgets.dart';
import 'package:rextra_app/features/kenalidiri/presentation/kenali_widgets.dart';

double _lum(Color c) => c.computeLuminance();
double _contrast(Color a, Color b) {
  final x = _lum(a), y = _lum(b);
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

void main() {
  test('warna teks merek terbaca di atas latarnya (≥4,5:1)', () {
    for (final (fg, bg) in [
      (Brand.ink, Brand.canvas),
      (Brand.body, Brand.canvas),
      (Brand.body, Brand.ice),
      (Brand.blue, Brand.canvas),
      (Brand.blue, Brand.tint),
      (Colors.white, Brand.blue),
      (Brand.onBlue, Brand.blue),
      (AuthColors.hint, Colors.white),
      (AuthColors.error, Colors.white),
      (AuthColors.error, Brand.canvas),
    ]) {
      expect(_contrast(fg, bg), greaterThanOrEqualTo(4.5),
          reason: '$fg di $bg');
    }
    // Kepala halaman terang (bukan navy); teks putih terbaca di 80% pertama,
    // tempat judul dan ikon berada.
    const bar = Brand.bar;
    expect(bar.colors.first.computeLuminance(), greaterThan(0.09));
    Color barAt(double t) {
      final i = bar.stops!.lastIndexWhere((s) => s <= t);
      return Color.lerp(bar.colors[i], bar.colors[i + 1],
          (t - bar.stops![i]) / (bar.stops![i + 1] - bar.stops![i]))!;
    }

    for (final c in [
      for (var t = 0.0; t <= 0.8; t += 0.1) barAt(t),
      ...Brand.pill.colors
    ]) {
      expect(_contrast(Colors.white, c), greaterThanOrEqualTo(4.5),
          reason: '$c');
    }
  });

  test('sapaan mengikuti jam', () {
    String at(int h) => greetingAt(DateTime(2027, 1, 1, h));
    expect(at(5), 'Selamat pagi');
    expect(at(10), 'Selamat pagi');
    expect(at(11), 'Selamat siang');
    expect(at(15), 'Selamat sore');
    expect(at(18), 'Selamat malam');
    expect(at(2), 'Selamat malam');
  });

  testWidgets('semua app bar bersama memakai kepala merek', (tester) async {
    for (final bar in <PreferredSizeWidget Function(BuildContext)>[
      (_) => AuthAppBar(title: 'Judul', onBack: () {}),
      (c) => kdAppBar(c, 'Judul'),
      (c) => jsAppBar(c, title: 'Judul'),
    ]) {
      await tester.pumpWidget(
          MaterialApp(home: Builder(builder: (c) => Scaffold(appBar: bar(c)))));
      expect(find.byType(BrandAppBar), findsOneWidget);
      expect(find.byTooltip('Kembali'), findsOneWidget);
      final style = tester.widget<Text>(find.text('Judul')).style!;
      expect(style.color, Colors.white);
      expect(style.fontFamily, Brand.display);
      expect(tester.widget<AppBar>(find.byType(AppBar)).systemOverlayStyle,
          SystemUiOverlayStyle.light);
    }
  });

  testWidgets('judul panjang di layar 320 dengan teks besar tidak meluap',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
            child: Scaffold(
                appBar: AuthAppBar(
                    title: 'Ringkasan Pembelian Paket', onBack: () {})))));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Reveal: animasi sekali jalan, langsung tampil bila dikurangi',
      (tester) async {
    Widget app(bool reduce) => MaterialApp(
        home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduce),
            child: Reveal(
                key: ValueKey(reduce), order: 3, child: const Text('isi'))));
    double opacity() => tester
        .widget<Opacity>(
            find.ancestor(of: find.text('isi'), matching: find.byType(Opacity)))
        .opacity;
    await tester.pumpWidget(app(false));
    expect(opacity(), 0);
    await tester.pumpAndSettle();
    expect(opacity(), 1);
    await tester.pumpWidget(app(true));
    expect(opacity(), 1);
  });

  testWidgets('Rexi melompat saat diketuk lalu diam', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Center(child: Rexi(RexiPose.sapa, height: 80))));
    await tester.pumpAndSettle();
    final before = tester.getCenter(find.byType(Image));
    await tester.tap(find.byType(Rexi));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.getCenter(find.byType(Image)).dy, lessThan(before.dy));
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.byType(Image)), before);
  });
}
