import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rextra_app/core/firebase/firebase_setup.dart';
import 'package:rextra_app/core/live/live_updates.dart';
import 'package:rextra_app/features/club/data/checkout_repository.dart';
import 'package:rextra_app/features/club/data/club_repository.dart';
import 'package:rextra_app/features/club/presentation/payment_status_page.dart';
import 'package:rextra_app/features/club/presentation/token_page.dart';
import 'package:rextra_app/features/kenalidiri/data/career_profile_api.dart';
import 'package:rextra_app/features/kenalidiri/kenalidiri_controller.dart';
import 'package:rextra_app/features/persona/domain/persona_models.dart';
import 'package:rextra_app/firebase_options.dart';

import 'support/fake_adapter.dart';
import 'support/fixed_persona.dart';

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
  test('Android memakai project Firestore, login Google tetap di project lama',
      () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final live = liveOptions('rextra-environment');
    expect(live?.projectId, 'rextra-environment');
    expect(live?.appId, contains(':android:'));
    expect(
        DefaultFirebaseOptions.androidGoogleLogin.projectId, 'try-oauth-73caf');
    expect(googleServerClientId, startsWith('176034778877-'));
    expect(liveOptions('project-lain'), isNull);

    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(liveOptions('rextra-environment'), isNull);
  });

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
    final api = await _open(tester, const TokenPage(), docs: docs, replies: {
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

  test('saldo kartu dibaca dari server, bukan dari dokumen', () async {
    const key = 'GET /token/wallet/balance';
    FakeReply saldo(int n) => FakeReply(200, {
          'success': true,
          'data': {'balance': n}
        });
    final adapter = FakeAdapter({
      key: saldo(57),
      'GET /career-profile/history':
          const FakeReply(200, {'success': true, 'data': []}),
    });
    final c = KenaliDiriController(CareerProfileApi(fakeDio(adapter)),
        personaState(PersonaType.pathfinder));
    addTearDown(c.dispose);
    // Dokumen tertinggal masih berisi 62.
    await c.balanceChanged(62);
    expect(c.state.balance, 57);
    expect(_calls(adapter, key), 1);

    await c.balanceChanged(57);
    expect(_calls(adapter, key), 1, reason: 'saldo sama tidak dimuat ulang');

    adapter.replies[key] = const FakeReply.offline();
    await c.balanceChanged(40);
    expect(c.state.balance, 57);
    expect(c.state.error, isNull);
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
