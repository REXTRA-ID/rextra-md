import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Mengecilkan layar ke ukuran HP setelah formulir diisi, menggulir ke
/// [button], lalu mengetuknya. Kolom paling atas sudah di luar layar saat itu.
Future<void> submitFromBottom(WidgetTester tester, Finder button,
    {double height = 600}) async {
  FocusManager.instance.primaryFocus?.unfocus();
  tester.view.physicalSize = Size(393, height);
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(button, 200,
      scrollable: find.byType(Scrollable).first);
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

/// Pesan galat harus terlihat, bukan sekadar ada di pohon widget.
void expectOnScreen(WidgetTester tester, String text, {double height = 600}) {
  final rect = tester.getRect(find.text(text));
  expect(rect.top, greaterThan(0), reason: '"$text" di atas layar');
  expect(rect.bottom, lessThan(height), reason: '"$text" di bawah layar');
}
