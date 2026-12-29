import 'package:go_router/go_router.dart';

import 'tautan_page.dart';

final tautanRoutes = <RouteBase>[
  GoRoute(path: '/profil/tautan', builder: (_, __) => const TautanPage()),
];
