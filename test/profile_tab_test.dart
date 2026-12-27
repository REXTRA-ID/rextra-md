import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/auth/data/auth_service.dart';
import 'package:rextra_app/features/home/presentation/profile_tab_view.dart';
import 'package:rextra_app/features/persona/data/persona_repository.dart';

import 'support/fake_adapter.dart';

Future<void> _pump(WidgetTester tester, Map<String, dynamic> info) async {
  tester.view.physicalSize = const Size(393, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({
    'GET /auth/me': FakeReply(200, {
      'data': {'personal_info': info}
    }),
    'GET /persona': const FakeReply(200, {
      'data': {'persona_type': 'builder', 'missions': []}
    }),
  });
  final dio = fakeDio(adapter);
  final router = GoRouter(routes: [
    GoRoute(
        path: '/',
        builder: (_, __) => Scaffold(
            body: ProfileTabView(
                auth: AuthService(dio: dio),
                personaRepo: PersonaRepository(dio: dio)))),
    GoRoute(
        path: '/rencana-karier',
        builder: (_, __) => const Scaffold(body: Text('RENCANA'))),
  ]);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('menampilkan data akun, studi, dan persona', (tester) async {
    await _pump(tester, {
      'username': 'Budi Santoso',
      'email': 'budi@example.com',
      'phone_number': '081234567890',
      'role': 'USER',
      'institution': 'Universitas Gadjah Mada',
      'semester': 3,
    });
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.text('budi@example.com'), findsOneWidget);
    expect(find.text('081234567890'), findsOneWidget);
    expect(find.text('Universitas Gadjah Mada'), findsOneWidget);
    expect(find.text('Semester 3'), findsOneWidget);
    expect(find.text('Builder'), findsOneWidget);
    expect(find.text('USER'), findsNothing);
    expect(find.text('Keluar'), findsOneWidget);
  });

  testWidgets('akun lama tanpa data studi: baris kosong disembunyikan',
      (tester) async {
    await _pump(tester, {
      'username': 'Budi',
      'email': 'b@x.id',
      'phone_number': '0812',
      'institution': '',
      'semester': null,
    });
    expect(find.text('Institusi'), findsNothing);
    expect(find.textContaining('Semester'), findsNothing);
  });

  testWidgets('menu Rencana Karier membuka Rencana Karier', (tester) async {
    await _pump(tester, {'username': 'Budi', 'email': 'b@x.id'});
    await tester.tap(find.text('Rencana Karier'));
    await tester.pumpAndSettle();
    expect(find.text('RENCANA'), findsOneWidget);
  });
}
