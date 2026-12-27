import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/features/club/data/checkout_repository.dart';
import 'package:rextra_app/features/club/data/club_repository.dart';
import 'package:rextra_app/features/club/presentation/checkout_page.dart';
import 'package:rextra_app/features/club/presentation/membership_status_page.dart';
import 'package:rextra_app/features/club/presentation/payment_status_page.dart';
import 'package:rextra_app/features/club/presentation/plan_picker_page.dart';

import 'support/fake_adapter.dart';

/// Alur pembelian dengan halaman asli: status Standard -> pilih paket ->
/// checkout -> bayar -> lunas -> status menampilkan paket baru.
Future<FakeAdapter> _start(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 2400) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final pending = fixture('club_transaction_pending.json') as Map;
  final id = pending['data']['transaction_id'] as String;
  final adapter = FakeAdapter({
    'GET /my/membership':
        FakeReply(200, fixture('club_membership_standard.json')),
    'GET /my/membership/dashboard':
        FakeReply(200, fixture('club_dashboard_starter.json')),
    'GET /membership/plan': FakeReply(200, fixture('club_catalog.json')),
    'GET /checkout/channels':
        FakeReply(200, fixture('club_channels_sample.json')),
    'POST /checkout/initiate': FakeReply(200, {
      'success': true,
      'data': {'transaction_id': id, 'payment_url': '', 'total_amount': 300000},
    }),
    'GET /checkout/transaction/$id': FakeReply(200, pending),
  });
  final dio = fakeDio(adapter);
  final router = GoRouter(initialLocation: '/club/status', routes: [
    GoRoute(
        path: '/club/status', builder: (_, __) => const MembershipStatusPage()),
    GoRoute(path: '/club/plans', builder: (_, __) => const PlanPickerPage()),
    GoRoute(
        path: '/club/checkout',
        builder: (_, s) => CheckoutPage(
            planId: s.uri.queryParameters['plan']!,
            durationId: s.uri.queryParameters['duration']!)),
    GoRoute(
        path: '/club/payment/:id',
        builder: (_, s) =>
            PaymentStatusPage(transactionId: s.pathParameters['id']!)),
  ]);
  await tester.pumpWidget(ProviderScope(overrides: [
    clubRepositoryProvider.overrideWithValue(ClubRepository(dio: dio)),
    checkoutRepositoryProvider.overrideWithValue(CheckoutRepository(dio: dio)),
  ], child: MaterialApp.router(routerConfig: router)));
  await tester.pumpAndSettle();

  expect(find.text('STANDARD'), findsOneWidget);
  await tester.tap(find.text('Pilih Paket Rextra Club'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Tahunan'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Pilih Plus Plan'));
  await tester.tap(find.text('Pilih Plus Plan'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('QRIS'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, 'Bayar'));
  await tester.pumpAndSettle();
  expect(find.text('Menunggu pembayaran'), findsOneWidget);

  // Pembayaran masuk di server.
  adapter.replies
    ..['GET /checkout/transaction/$id'] =
        FakeReply(200, fixture('club_transaction_paid.json'))
    ..['GET /my/membership'] =
        FakeReply(200, fixture('club_membership_plus.json'))
    ..['GET /my/membership/dashboard'] =
        FakeReply(200, fixture('club_dashboard_plus.json'))
    ..['GET /membership/plan'] =
        FakeReply(200, fixture('club_catalog_plus.json'));
  await tester.tap(find.text('Cek status pembayaran'));
  await tester.pumpAndSettle();
  expect(find.text('Pembayaran berhasil'), findsOneWidget);
  return adapter;
}

void main() {
  testWidgets('lunas lalu Lihat status membership: status menampilkan Plus',
      (tester) async {
    await _start(tester);
    await tester.tap(find.text('Lihat status membership'));
    await tester.pumpAndSettle();
    expect(find.text('PLUS'), findsOneWidget);
    expect(find.text('STANDARD'), findsNothing);
    expect(find.text('Perpanjang atau ubah paket'), findsOneWidget);
  });

  testWidgets('lunas lalu tombol kembali: ke status yang sudah Plus',
      (tester) async {
    await _start(tester);
    await tester.tap(find.byTooltip('Kembali').first);
    await tester.pumpAndSettle();
    expect(find.text('PLUS'), findsOneWidget);
    expect(find.byType(PlanPickerPage), findsNothing);
  });
}
