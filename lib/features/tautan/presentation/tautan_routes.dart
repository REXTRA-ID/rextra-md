import 'package:go_router/go_router.dart';

import '../../foto_profil/profile_photo_page.dart';
import '../../profil_studi/lengkapi_profil_page.dart';
import 'tautan_page.dart';

final tautanRoutes = <RouteBase>[
  GoRoute(
    path: '/profil/lengkapi',
    builder: (_, s) => LengkapiProfilPage(
        // Hanya dua tujuan setelah login yang dikenal.
        next: switch (s.uri.queryParameters['next']) {
      '/home' => '/home',
      '/persona/welcome' => '/persona/welcome',
      _ => null,
    }),
  ),
  GoRoute(
      path: '/profil/foto',
      builder: (_, s) =>
          ProfilePhotoPage(recover: s.uri.queryParameters['pulihkan'] == '1')),
  GoRoute(path: '/profil/tautan', builder: (_, __) => const TautanPage()),
];
