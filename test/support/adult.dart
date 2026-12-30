import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rextra_app/features/umur/age_info.dart';

class _Adult extends AgeRepository {
  @override
  Future<AgeInfo> load() async => const AgeInfo(access: AiAccess.allowed);
}

/// Untuk tes fitur AI yang tidak menguji umur: penggunanya 18 tahun ke atas.
final adultOverride = ageRepositoryProvider.overrideWithValue(_Adult());

/// Memilih 15 Januari pada [year] di isian Tanggal Lahir.
Future<void> pickBirthDate(WidgetTester tester, int year) async {
  await tester.ensureVisible(find.byKey(const Key('tanggal-lahir')));
  await tester.tap(find.byKey(const Key('tanggal-lahir')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('$year'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('15'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}
