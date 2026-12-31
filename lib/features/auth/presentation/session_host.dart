import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/session_ended.dart';
import '../../../core/storage/secure_storage.dart';
import '../../kenalidiri/kenalidiri_controller.dart' show forgetAccount;
import '../data/auth_service.dart';

/// Membawa pengguna ke halaman masuk saat server mengakhiri sesinya, di
/// halaman mana pun ia berada.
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

  @override
  void initState() {
    super.initState();
    _dio.interceptors.add(_interceptor);
  }

  @override
  void dispose() {
    _dio.interceptors.remove(_interceptor);
    super.dispose();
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
  Widget build(BuildContext context) => widget.child;
}
