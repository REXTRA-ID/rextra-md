import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Tombol back milik HP. Halaman yang dibuka dengan `context.go` tidak punya
/// halaman sebelumnya; tanpa ini Android langsung menutup aplikasi.
///
/// Kalau targetSdk naik ke 36, Android tidak lagi bertanya ke sini kecuali
/// `android:enableOnBackInvokedCallback="false"` dipasang di manifest.
RouterConfig<Object> withPhoneBack(GoRouter router) => RouterConfig<Object>(
      routerDelegate: router.routerDelegate,
      routeInformationParser: router.routeInformationParser,
      routeInformationProvider: router.routeInformationProvider,
      backButtonDispatcher: _PhoneBack(router),
    );

class _PhoneBack extends RootBackButtonDispatcher {
  _PhoneBack(this.router);
  final GoRouter router;

  /// Di sini back menaruh aplikasi di latar belakang. Dua yang terakhir adalah
  /// langkah setelah masuk, yang tidak boleh terlewati.
  static const _first = {
    '/home',
    '/splash',
    '/onboarding',
    '/login',
    '/umur',
    '/profil/lengkapi',
    '/persona/welcome',
  };

  /// Bagian dari tes persona pertama.
  static const _personaSteps = {
    '/persona/info',
    '/persona/perkenalan',
    '/persona/intro',
    '/persona/quistionnaire',
  };

  @override
  Future<bool> didPopRoute() async {
    // Dialog, halaman yang ditumpuk, dan PopScope didahulukan.
    if (await super.didPopRoute()) return true;
    final matches = router.routerDelegate.currentConfiguration;
    if (matches.isEmpty) return false;
    final path = matches.last.matchedLocation;
    if (_first.contains(path)) return false;
    // Tanpa sesi, router mengarahkan /home ke /login.
    router.go(_personaSteps.contains(path) ? '/persona/welcome' : '/home');
    return true;
  }
}
