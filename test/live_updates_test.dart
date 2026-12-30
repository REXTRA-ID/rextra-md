import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/core/live/live_updates.dart';
import 'package:rextra_app/features/club/data/checkout_repository.dart';
import 'package:rextra_app/features/club/data/club_repository.dart';
import 'package:rextra_app/features/club/presentation/payment_status_page.dart';
import 'package:rextra_app/features/club/presentation/token_page.dart';

import 'support/fake_adapter.dart';

final _pending = fixture('club_transaction_pending.json') as Map;
final _id = _pending['data']['transaction_id'] as String;
final _payment = 'GET /checkout/transaction/$_id';

Map _paid() => {
      ..._pending,
      'data': {..._pending['data'] as Map, 'payment_status': 'paid'},
    };

Future<FakeAdapter> _open(WidgetTester tester, Widget page,
    {required StreamController<Map<String, dynamic>?> docs,
    Map<String, FakeReply> replies = const {}}) async {
  tester.view.physicalSize = const Size(393, 2400) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final adapter = FakeAdapter({_payment: FakeReply(200, _pending), ...replies});
  final dio = fakeDio(adapter);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      clubRepositoryProvider.overrideWithValue(ClubRepository(dio: dio)),
      checkoutRepositoryProvider
          .overrideWithValue(CheckoutRepository(dio: dio)),
      liveDocProvider.overrideWith((ref, path) => docs.stream),
    ],
    child: MaterialApp.router(
        routerConfig:
            GoRouter(routes: [GoRoute(path: '/', builder: (_, __) => page)])),
  ));
  await tester.pumpAndSettle();
  return adapter;
}

int _calls(FakeAdapter a, String key) =>
    a.requests.where((r) => '${r.method} ${r.path}'.startsWith(key)).length;

void main() {
  testWidgets('halaman bayar berubah jadi lunas tanpa diketuk', (tester) async {
    final docs = StreamController<Map<String, dynamic>?>.broadcast();
    addTearDown(docs.close);
    final api =
        await _open(tester, PaymentStatusPage(transactionId: _id), docs: docs);
    expect(find.text('Cek status pembayaran'), findsOneWidget);
    expect(_calls(api, _payment), 1);

    docs.add({'status': 'pending'});
    await tester.pumpAndSettle();
    expect(_calls(api, _payment), 1, reason: 'status sama tidak dimuat ulang');

    docs.add(null);
    docs.addError(Exception('putus'));
    await tester.pumpAndSettle();
    expect(find.text('Cek status pembayaran'), findsOneWidget);

    api.replies[_payment] = FakeReply(200, _paid());
    docs.add({'status': 'paid'});
    await tester.pumpAndSettle();
    expect(_calls(api, _payment), 2);
    expect(find.text('Cek status pembayaran'), findsNothing);
  });

  testWidgets('saldo token ikut berubah saat dompet berubah', (tester) async {
    const key = 'GET /token/wallet/balance';
    FakeReply saldo(int n) => FakeReply(200, {
          'success': true,
          'data': {'balance': n}
        });
    final docs = StreamController<Map<String, dynamic>?>.broadcast();
    addTearDown(docs.close);
    final api = await _open(tester, const TokenPage(),
        docs: docs, replies: {
      key: saldo(12),
      'GET /checkout/token-options':
          FakeReply(200, fixture('token_options.json')),
      'GET /token/wallet/history':
          FakeReply(200, fixture('token_wallet_history.json')),
    });
    expect(find.text('12'), findsOneWidget);

    docs.add({'balance': 12});
    await tester.pumpAndSettle();
    expect(_calls(api, key), 1);

    api.replies[key] = saldo(62);
    docs.add({'balance': 62});
    await tester.pumpAndSettle();
    expect(find.text('62'), findsOneWidget);
  });

  test('tanpa Firebase tidak ada permintaan sesi', () async {
    final adapter = FakeAdapter({});
    final c = ProviderContainer(overrides: [
      liveDioProvider.overrideWithValue(fakeDio(adapter)),
    ]);
    addTearDown(c.dispose);
    expect(await c.read(liveSessionProvider.future), isNull);
    expect(adapter.requests, isEmpty);
  });
}
