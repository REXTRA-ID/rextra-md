import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/panduan/guide_content.dart';
import 'package:rextra_app/features/panduan/guide_spotlight.dart';
import 'package:shared_preferences/shared_preferences.dart';

String fakeToken(String user) =>
    'h.${base64Url.encode(utf8.encode(jsonEncode({'user_id': user})))}.s';

/// Panduan Rexi hanya muncul untuk akun yang masuk; tes lain tidak punya
/// token, jadi tidak terganggu.
void signInForGuide({Set<String> seen = const {}, String user = 'akun-1'}) {
  FlutterSecureStorage.setMockInitialValues({'auth_token': fakeToken(user)});
  SharedPreferences.setMockInitialValues({'panduan2_$user': seen.toList()});
  addTearDown(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });
}

final guideCard = find.byKey(const Key('panduan-kartu'));

/// Menunggu jeda sebelum panduan muncul.
Future<void> waitGuide(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(GuideHost.settle);
  await tester.pumpAndSettle();
}

/// Huruf asli: huruf bawaan tes jauh lebih lebar, jadi ukuran kartu keliru.
Future<void> _loadFonts() async {
  for (final (family, files) in const [
    ('Poppins', ['Regular', 'Medium', 'SemiBold', 'Bold']),
    ('MontserratAlternates', ['SemiBold', 'Bold']),
  ]) {
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = File('assets/fonts/$family-$f.ttf').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
}

/// Menjalankan panduan [guide] sampai habis di layar seukuran HP. Setiap
/// langkah harus menyorot sesuatu yang terlihat, dengan kartu utuh di layar.
Future<List<String>> walkGuide(WidgetTester tester, GuideId guide,
    {Size size = const Size(393, 852)}) async {
  await tester.runAsync(_loadFonts);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  await waitGuide(tester);
  final ids = <String>[];
  while (guideCard.evaluate().isNotEmpty) {
    final step = guideSteps[guide]!.singleWhere(
        (s) => find
            .descendant(of: guideCard, matching: find.text(s.title))
            .evaluate()
            .isNotEmpty,
        orElse: () => throw TestFailure('langkah tidak dikenal di $guide'));
    expect(ids, isNot(contains(step.id)));
    ids.add(step.id);
    final screen = Offset.zero & size;
    final card = tester.getRect(guideCard);
    final hole = tester.getRect(find.byKey(const Key('panduan-sorotan')));
    final target = tester.getRect(
        find.byWidgetPredicate((w) => w is GuideTarget && w.id == step.target));
    expect(screen.contains(card.topLeft), isTrue, reason: '${step.id} $card');
    expect(card.bottom <= size.height, isTrue, reason: '${step.id} $card');
    expect(hole.height, greaterThan(20), reason: '${step.id} $hole');
    expect(hole.overlaps(target), isTrue, reason: '${step.id} $hole $target');
    expect(hole.overlaps(card), isFalse, reason: '${step.id} $hole $card');
    final text = tester.state<ScrollableState>(find
        .descendant(of: guideCard, matching: find.byType(Scrollable))
        .first);
    expect(text.position.maxScrollExtent, 0,
        reason: '${step.id} teks terpotong');
    // Langkah wajib ketuk tidak punya jalan lain.
    final next =
        find.descendant(of: guideCard, matching: find.byType(FilledButton));
    expect(next, step.tap == null ? findsOneWidget : findsNothing,
        reason: step.id);
    if (!skippableGuides.contains(guide))
      expect(find.text('Lewati'), findsNothing);
    await tester.tap(
        step.tap == null ? next : find.byKey(const Key('panduan-sorotan')));
    await tester.pumpAndSettle();
  }
  return ids;
}
