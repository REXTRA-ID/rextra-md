import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/auth/presentation/legal_document_page.dart';

Future<List<Uri>> _pump(WidgetTester tester, LegalDocument doc,
    {Size size = const Size(393, 852), double text = 1}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final opened = <Uri>[];
  await tester.pumpWidget(MaterialApp(
    home: LegalDocumentPage(
        document: doc,
        openExternal: (uri) async {
          opened.add(uri);
          return true;
        }),
  ));
  await tester.pumpAndSettle();
  return opened;
}

/// Ketuk potongan [text] di dalam paragraf.
Future<void> _tapLink(WidgetTester tester, String text) async {
  TapGestureRecognizer? tap;
  for (final w in tester.widgetList<RichText>(find.byType(RichText))) {
    w.text.visitChildren((span) {
      if (tap == null &&
          span is TextSpan &&
          span.text == text &&
          span.recognizer is TapGestureRecognizer) {
        tap = span.recognizer! as TapGestureRecognizer;
      }
      return tap == null;
    });
  }
  expect(tap, isNotNull, reason: 'tautan "$text"');
  tap!.onTap!();
  await tester.pumpAndSettle();
}

void main() {
  for (final doc in LegalDocument.values) {
    for (final (size, text) in [
      (const Size(320, 640), 1.6),
      (const Size(393, 852), 1.0),
    ]) {
      testWidgets(
          '${doc.title}: semua bagian tampil di lebar ${size.width.toInt()}',
          (tester) async {
        await _pump(tester, doc, size: size, text: text);
        expect(tester.takeException(), isNull);
        final data =
            jsonDecode(File('assets/legal/${doc.name}.json').readAsStringSync())
                as Map;
        for (final s in data['bagian'] as List) {
          expect(find.text(s['judul'] as String), findsOneWidget);
        }
      });
    }
  }

  testWidgets('rujukan "bagian 2" menggulir ke bagiannya', (tester) async {
    await _pump(tester, LegalDocument.privasi);
    double top() => tester.getTopLeft(find.text('2. Data yang kami simpan')).dy;
    await tester.drag(
        find.byType(SingleChildScrollView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(top(), lessThan(0));
    await _tapLink(tester, 'bagian 2');
    expect(top(), inInclusiveRange(0, 300));
  });

  testWidgets('tautan antar dokumen dan ke luar aplikasi', (tester) async {
    final opened = await _pump(tester, LegalDocument.syarat);
    await _tapLink(tester, 'Hapus akun');
    expect(opened.single.path, '/hapus-akun');
    expect(opened.single.hasScheme, isTrue);
    await _tapLink(tester, 'WhatsApp 0813-3887-458');
    expect(opened.last.host, 'wa.me');
    await _tapLink(tester, 'Kebijakan Privasi');
    expect(find.text('1. Siapa kami'), findsOneWidget);
  });

  // Dijalankan sebelum merilis ke toko: RILIS=1 flutter test test/legal_document_test.dart
  final release = Platform.environment['RILIS'] == '1';
  for (final doc in LegalDocument.values) {
    test('${doc.title} tidak punya bagian yang belum diisi', () {
      expect(File('assets/legal/${doc.name}.json').readAsStringSync(),
          isNot(contains('Belum diisi')));
    },
        skip: release
            ? false
            : 'Isian menunggu keputusan pemilik; wajib lolos sebelum rilis.');
  }
}
