import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../firebase_options.dart';
import '../config/env.dart';
import '../network/api_client.dart';

/// Pembaruan langsung lewat Firestore. Isi dokumen hanya tanda bahwa ada
/// perubahan; datanya tetap dibaca dari server REXTRA. Kalau Firestore mati
/// atau belum disiapkan, aplikasi berjalan seperti biasa tanpa pembaruan ini.
class LiveSession {
  const LiveSession(this.firestore, this.userId);
  final FirebaseFirestore firestore;
  final String userId;
}

/// Terpisah dari Firebase bawaan yang dipakai masuk dengan Google, supaya
/// kedua sesi tidak saling menimpa.
const _appName = 'langsung';

final liveDioProvider = Provider<Dio>((_) => ApiClient.dio);

final liveSessionProvider =
    FutureProvider.autoDispose<LiveSession?>((ref) async {
  if (Firebase.apps.isEmpty) return null;
  try {
    final res = await ref.watch(liveDioProvider).post('/realtime/session');
    final body = res.data;
    final data = body is Map ? body['data'] : null;
    if (res.statusCode != 200 || data is! Map || data['enabled'] != true) {
      return null;
    }
    final projectId = data['project_id'] as String;
    final userId = data['user_id'] as String;
    final app = await _app(projectId);
    if (app == null) return null;
    final auth = FirebaseAuth.instanceFor(app: app);
    if (auth.currentUser?.uid != userId) {
      await auth.signInWithCustomToken(data['token'] as String);
    }
    return LiveSession(FirebaseFirestore.instanceFor(app: app), userId);
  } catch (e) {
    debugPrint('Pembaruan langsung tidak aktif: $e');
    return null;
  }
});

/// REXTRA Android di project Firestore. Terpisah dari firebase_options.dart,
/// yang di HP memakai project login Google.
const _androidOptions = FirebaseOptions(
  apiKey: 'AIzaSyBryCCfNQeaihovfCSkvGz5u4J-yl015Xs',
  appId: '1:1012605951105:android:8b57a29b3572867d940180',
  messagingSenderId: '1012605951105',
  projectId: 'rextra-environment',
  storageBucket: 'rextra-environment.firebasestorage.app',
);

/// Opsi Firebase untuk project Firestore [projectId]; null kalau aplikasi ini
/// belum terdaftar di sana.
@visibleForTesting
FirebaseOptions? liveOptions(String projectId) {
  final options = DefaultFirebaseOptions.currentPlatform;
  if (options.projectId == projectId) return options;
  if (!kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      _androidOptions.projectId == projectId) {
    return _androidOptions;
  }
  return null;
}

Future<FirebaseApp?> _app(String projectId) async {
  for (final app in Firebase.apps) {
    if (app.name == _appName) {
      return app.options.projectId == projectId ? app : null;
    }
  }
  const host = Env.firebaseEmulatorHost;
  final options = host.isNotEmpty
      ? DefaultFirebaseOptions.currentPlatform.copyWith(projectId: projectId)
      : liveOptions(projectId);
  if (options == null) {
    debugPrint('Pembaruan langsung tidak aktif: aplikasi ini belum terdaftar '
        'di project $projectId.');
    return null;
  }
  final app = await Firebase.initializeApp(name: _appName, options: options);
  final firestore = FirebaseFirestore.instanceFor(app: app);
  // Status lama dari penyimpanan HP bisa menyesatkan.
  firestore.settings = const Settings(persistenceEnabled: false);
  if (host.isNotEmpty) {
    firestore.useFirestoreEmulator(host, 8085);
    await FirebaseAuth.instanceFor(app: app).useAuthEmulator(host, 9099);
  }
  return app;
}

/// Isi dokumen `users/{pengguna}/{path}`; null kalau dokumennya belum ada.
final liveDocProvider = StreamProvider.autoDispose
    .family<Map<String, dynamic>?, String>((ref, path) async* {
  final session = await ref.watch(liveSessionProvider.future);
  if (session == null) return;
  yield* session.firestore
      .doc('users/${session.userId}/$path')
      .snapshots()
      .map((d) => d.data());
});

/// Status pembayaran dari server: pending, paid, failed, expired, cancelled.
final livePaymentStatusProvider = Provider.autoDispose.family<String?, String>(
    (ref, id) => ref
        .watch(liveDocProvider('payments/$id'))
        .valueOrNull?['status'] as String?);

final liveBalanceProvider = Provider.autoDispose<int?>((ref) =>
    (ref.watch(liveDocProvider('live/wallet')).valueOrNull?['balance'] as num?)
        ?.toInt());

/// Dipanggil saat keluar akun.
Future<void> closeLiveSession() async {
  for (final app in Firebase.apps) {
    if (app.name == _appName) {
      await FirebaseAuth.instanceFor(app: app).signOut();
    }
  }
}
