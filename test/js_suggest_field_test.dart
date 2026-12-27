import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/jejakstudi/presentation/widgets/js_widgets.dart';

void main() {
  for (final platform in [TargetPlatform.linux, TargetPlatform.android]) {
    testWidgets('memilih saran dengan klik mengisi field (${platform.name})',
        (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      final controller = TextEditingController();
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: JsSuggestField(
            controller: controller,
            hint: 'Masukkan nama perguruan tinggi',
            suggestions: kUniversitySuggestions,
          ),
        ),
      ));
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(find.text('Universitas Gadjah Mada'), findsOneWidget);

      final kind = platform == TargetPlatform.android
          ? PointerDeviceKind.touch
          : PointerDeviceKind.mouse;
      // Seperti di browser: ada frame di antara tombol ditekan dan dilepas.
      final gesture = await tester.startGesture(
          tester.getCenter(find.text('Universitas Gadjah Mada')),
          kind: kind);
      await tester.pump(const Duration(milliseconds: 80));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(controller.text, 'Universitas Gadjah Mada');
      expect(find.text('Universitas Indonesia'), findsNothing,
          reason: 'daftar tertutup setelah memilih');
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
