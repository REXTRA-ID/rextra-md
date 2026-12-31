import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/session_ended.dart';
import '../../../core/storage/secure_storage.dart';
import '../../kenalidiri/kenalidiri_controller.dart' show forgetAccount;
import '../data/auth_service.dart';

/// Mengakhiri sesi di halaman mana pun pengguna berada: ke halaman masuk saat
/// server menolak tokennya, dan kembali ke splash saat aplikasi tidak dipakai
/// selama [AppSecureStorage.idleLimit].
class SessionHost extends ConsumerStatefulWidget {
  const SessionHost({
    super.key,
    required this.router,
    required this.child,
    this.dio,
    this.auth,
    this.currentToken = AppSecureStorage.readToken,
  });

  final GoRouter router;
  final Widget child;

  /// Untuk tes; tanpa ini memakai klien bersama dan [AuthService] biasa.
  final Dio? dio;
  final AuthService? auth;
  final Future<String?> Function() currentToken;

  @override
  ConsumerState<SessionHost> createState() => _SessionHostState();
}

class _SessionHostState extends ConsumerState<SessionHost> {
  late final Dio _dio = widget.dio ?? ApiClient.dio;
  late final AuthService _auth = widget.auth ?? AuthService();
  late final _interceptor =
      SessionEndedInterceptor(currentToken: widget.currentToken, onEnded: _end);

  late final AppLifecycleListener _lifecycle;
  late final Timer _ticker;
  DateTime? _lastUsed;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _dio.interceptors.add(_interceptor);
    _lifecycle = AppLifecycleListener(onResume: () => _checkIdle(using: true));
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) => _checkIdle());
    HardwareKeyboard.instance.addHandler(_onKey);
    _checkIdle(using: true);
  }

  @override
  void dispose() {
    _dio.interceptors.remove(_interceptor);
    _lifecycle.dispose();
    _ticker.cancel();
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent _) {
    _used();
    return false;
  }

  /// Sentuhan atau ketikan. Disimpan paling sering tiap setengah menit.
  void _used() {
    final last = _lastUsed;
    if (last == null) return; // pemeriksaan saat dibuka belum selesai
    final idle = AppSecureStorage.now().difference(last);
    if (idle > AppSecureStorage.idleLimit) {
      _checkIdle(using: true);
    } else if (idle >= const Duration(seconds: 30)) {
      _markUsed();
    }
  }

  void _markUsed() {
    _lastUsed = AppSecureStorage.now();
    AppSecureStorage.markUsed().ignore();
  }

  /// [using]: aplikasi baru dibuka atau disentuh, jadi hitungannya diulang.
  Future<void> _checkIdle({bool using = false}) async {
    if (_checking) return;
    _checking = true;
    try {
      if (await AppSecureStorage.isIdle()) {
        await _endIdle();
      } else if (using) {
        _markUsed();
      }
    } catch (e) {
      debugPrint('Memeriksa sesi: $e');
    } finally {
      _checking = false;
    }
  }

  Future<void> _endIdle() async {
    final token = await widget.currentToken();
    if (token == null) return;
    AppSecureStorage.idleEnded = true;
    await _auth.endLocalSession();
    _auth.endServerSession(token).ignore();
    if (!mounted) return;
    _lastUsed = AppSecureStorage.now();
    widget.router.go('/splash');
    forgetAccount(ref);
  }

  Future<void> _end() async {
    await _auth.endLocalSession();
    if (!mounted) return;
    widget.router.go('/login');
    forgetAccount(ref);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(
        content: Text('Sesimu sudah berakhir. Masuk lagi, ya.')));
  }

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _used(),
        onPointerSignal: (_) => _used(),
        child: widget.child,
      );
}
