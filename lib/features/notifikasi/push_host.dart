import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/photo/photo_return.dart';
import '../../core/storage/secure_storage.dart';
import '../club/data/checkout_repository.dart';
import 'push.dart';

final pushSessionProvider =
    Provider<Future<bool> Function()>((_) => AppSecureStorage.hasValidSession);

/// Mendaftarkan HP setelah masuk, membuka halaman dari notifikasi yang
/// diketuk, dan menampilkan kabar yang datang saat aplikasi terbuka. Juga
/// membuka kembali halaman foto setelah aplikasi mati di tengah memilih foto.
class PushHost extends ConsumerStatefulWidget {
  const PushHost({super.key, required this.router, required this.child});
  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<PushHost> createState() => _PushHostState();
}

class _PushHostState extends ConsumerState<PushHost> {
  final _subs = <StreamSubscription<Object?>>[];

  /// Menunggu pengguna sampai di Beranda (setelah splash atau masuk).
  String? _pending;
  String _path = '';

  @override
  void initState() {
    super.initState();
    widget.router.routerDelegate.addListener(_moved);
    _resumePhoto();
    final push = ref.read(pushMessagingProvider);
    if (push.projectId == null) return;
    _subs
      ..add(push.opened.listen(_open))
      ..add(push.foreground.listen(_show));
    push.launchRoute().then((r) {
      if (!mounted || pushRoute(r) == null) return;
      _pending = r;
      if (_path == '/home') _openPending();
    }).catchError((Object e) => debugPrint('Notifikasi: $e'));
  }

  /// Kembali ke halaman foto kalau aplikasi mati saat kamera terbuka.
  Future<void> _resumePhoto() async {
    final route = await PhotoReturn.take();
    if (route == null || !await ref.read(pushSessionProvider)()) return;
    if (!mounted) return;
    _pending = route;
    if (_path == '/home') _openPending();
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_moved);
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  void _moved() {
    final matches = widget.router.routerDelegate.currentConfiguration;
    if (matches.isEmpty) return;
    final path = matches.last.matchedLocation;
    if (path == _path) return;
    final fromOutside = _path.isEmpty ||
        const {'/splash', '/login', '/profil/lengkapi', '/persona/result'}
            .contains(_path);
    _path = path;
    if (path != '/home') return;
    if (fromOutside) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(pushProvider.notifier).refresh();
      });
    }
    _openPending();
  }

  void _openPending() {
    final route = _pending;
    if (route == null) return;
    _pending = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.router.push(route);
    });
  }

  Future<void> _open(String? raw) async {
    final route = pushRoute(raw);
    if (route == null) return;
    // Sesi masuk hanya berlaku satu jam, jadi sering sudah habis.
    if (!await ref.read(pushSessionProvider)()) {
      _pending = route;
      if (mounted) widget.router.go('/login');
      return;
    }
    if (!mounted || _refreshOpenPage(route)) return;
    if (_path.isEmpty || _path == '/splash') {
      _pending = route;
    } else {
      widget.router.push(route);
    }
  }

  /// Halamannya sudah terbuka: cukup dimuat ulang.
  bool _refreshOpenPage(String? route) {
    if (route == null || route != _path) return false;
    if (route.startsWith('/club/payment/')) {
      ref.invalidate(clubPaymentProvider(route.split('/').last));
    }
    return true;
  }

  void _show(PushNotice n) {
    if (_refreshOpenPage(pushRoute(n.route))) return;
    final route = pushRoute(n.route);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 8),
      persist: false,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(n.title, style: const TextStyle(fontWeight: FontWeight.w600)),
          if (n.body.isNotEmpty) Text(n.body),
        ],
      ),
      action: route == null
          ? null
          : SnackBarAction(label: 'Buka', onPressed: () => _open(route)),
    ));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
