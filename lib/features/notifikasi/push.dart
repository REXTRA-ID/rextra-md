import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/network/api_client.dart';

/// Notifikasi yang datang saat aplikasi sedang terbuka.
class PushNotice {
  const PushNotice(this.title, this.body, this.route);
  final String title;
  final String body;
  final String? route;
}

abstract class PushMessaging {
  /// Project tempat token HP ini berlaku; null kalau tidak didukung.
  String? get projectId;
  Future<bool> allowed();
  Future<bool> ask();
  Future<String?> token();
  Future<void> forget();
  Stream<String> get tokenChanges;

  /// Notifikasi yang membuka aplikasi dari keadaan mati.
  Future<String?> launchRoute();
  Stream<String?> get opened;
  Stream<PushNotice> get foreground;
}

/// Baru Android: iOS butuh sertifikat Apple, web butuh service worker.
class FirebasePush implements PushMessaging {
  const FirebasePush();

  FirebaseMessaging get _fm => FirebaseMessaging.instance;

  @override
  String? get projectId => !kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android &&
          Firebase.apps.isNotEmpty
      ? Firebase.app().options.projectId
      : null;

  static bool _granted(NotificationSettings s) =>
      s.authorizationStatus == AuthorizationStatus.authorized;

  @override
  Future<bool> allowed() async => _granted(await _fm.getNotificationSettings());
  @override
  Future<bool> ask() async => _granted(await _fm.requestPermission());
  @override
  Future<String?> token() => _fm.getToken();
  @override
  Future<void> forget() => _fm.deleteToken();
  @override
  Stream<String> get tokenChanges => _fm.onTokenRefresh;
  @override
  Future<String?> launchRoute() async => _route(await _fm.getInitialMessage());
  @override
  Stream<String?> get opened =>
      FirebaseMessaging.onMessageOpenedApp.map(_route);
  @override
  Stream<PushNotice> get foreground => FirebaseMessaging.onMessage
      .where((m) => m.notification?.title != null)
      .map((m) => PushNotice(
          m.notification!.title!, m.notification!.body ?? '', _route(m)));

  static String? _route(RemoteMessage? m) => m?.data['route'] as String?;
}

final _routes = RegExp(
    r'^/(club/payment/[\w-]+|club/status|kalender|eksplorasi/[0-9a-f-]+)$');

/// [raw] kalau halaman itu boleh dibuka dari notifikasi.
String? pushRoute(String? raw) =>
    raw != null && _routes.hasMatch(raw) ? raw : null;

enum PushState {
  /// Server, project, atau perangkatnya belum mendukung.
  unavailable,
  off,
  on,
}

const _enabledKey = 'push_enabled';
const _timeout = Duration(seconds: 4);

final pushMessagingProvider =
    Provider<PushMessaging>((_) => const FirebasePush());
final pushDioProvider = Provider<Dio>((_) => ApiClient.dio);

final pushProvider = StateNotifierProvider<PushController, PushState>((ref) =>
    PushController(
        ref.watch(pushMessagingProvider), ref.watch(pushDioProvider)));

class PushController extends StateNotifier<PushState> {
  PushController(this._push, this._dio) : super(PushState.unavailable);
  final PushMessaging _push;
  final Dio _dio;
  StreamSubscription<String>? _changes;

  @override
  void dispose() {
    _changes?.cancel();
    super.dispose();
  }

  /// Dipanggil setiap kali seseorang masuk atau aplikasi dibuka. HP yang
  /// notifikasinya menyala didaftarkan lagi untuk akun yang sedang masuk.
  Future<void> refresh() async {
    var next = PushState.unavailable;
    try {
      final project = _push.projectId;
      if (project != null) {
        final res = await _dio.get('/push/config');
        final data = res.data is Map ? res.data['data'] : null;
        if (res.statusCode == 200 &&
            data is Map &&
            data['enabled'] == true &&
            data['project_id'] == project) {
          next = PushState.off;
          final sp = await SharedPreferences.getInstance();
          if (sp.getBool(_enabledKey) == true &&
              await _push.allowed() &&
              await _register()) {
            next = PushState.on;
          }
        }
      }
    } catch (e) {
      debugPrint('Notifikasi: $e');
    }
    if (mounted) state = next;
  }

  Future<bool> _register([String? changed]) async {
    final token = changed ?? await _push.token();
    if (token == null) return false;
    final res = await _dio.put('/push/device', data: {
      'token': token,
      'project_id': _push.projectId,
      'platform': 'android',
    });
    if (res.statusCode != 200) return false;
    _changes ??= _push.tokenChanges.listen((t) async {
      if (state != PushState.on) return;
      try {
        await _register(t);
      } catch (e) {
        debugPrint('Notifikasi: $e');
      }
    });
    return true;
  }

  /// Null kalau berhasil, selain itu penjelasan untuk pengguna.
  Future<String?> turnOn() async {
    try {
      if (!await _push.ask()) {
        return 'Notifikasi diblokir di HP ini. Buka Pengaturan HP, pilih '
            'aplikasi REXTRA, lalu izinkan notifikasi.';
      }
      if (await _register()) {
        final sp = await SharedPreferences.getInstance();
        await sp.setBool(_enabledKey, true);
        if (mounted) state = PushState.on;
        return null;
      }
    } catch (e) {
      debugPrint('Notifikasi: $e');
    }
    return 'Notifikasi belum bisa dinyalakan. Coba lagi sebentar lagi.';
  }

  Future<String?> turnOff() async {
    try {
      await _forget(_dio, _push);
      final sp = await SharedPreferences.getInstance();
      await sp.setBool(_enabledKey, false);
      if (mounted) state = PushState.off;
      return null;
    } catch (e) {
      debugPrint('Notifikasi: $e');
      return 'Notifikasi belum bisa dimatikan. Coba lagi sebentar lagi.';
    }
  }
}

/// Salah satu saja sudah cukup menghentikan notifikasi: server melupakan HP
/// ini, atau token HP ini dihapus. Gagal hanya kalau keduanya gagal.
Future<void> _forget(Dio dio, PushMessaging push) async {
  Object? serverError;
  try {
    final token = await push.token().timeout(_timeout);
    final res = await dio
        .delete('/push/device', data: {'token': token}).timeout(_timeout);
    if (res.statusCode != 200) serverError = 'HTTP ${res.statusCode}';
  } catch (e) {
    serverError = e;
  }
  try {
    await push.forget().timeout(_timeout);
  } catch (_) {
    if (serverError != null) rethrow;
  }
}

/// Saat keluar akun. Pilihan di HP ini diingat untuk masuk berikutnya.
Future<void> unregisterPush(Dio dio,
    [PushMessaging push = const FirebasePush()]) async {
  try {
    if (push.projectId == null) return;
    final sp = await SharedPreferences.getInstance();
    if (sp.getBool(_enabledKey) != true) return;
    await _forget(dio, push);
  } catch (e) {
    debugPrint('Notifikasi: $e');
  }
}
