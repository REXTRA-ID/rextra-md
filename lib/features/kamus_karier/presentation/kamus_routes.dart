import 'package:go_router/go_router.dart';

import 'profession_detail_page.dart';

/// Detail profesi Kamus Karier. Daftarnya ada di tab Cari Beranda
/// (`/home?tab=kamus`).
final kamusDetailRoutes = <RouteBase>[
  GoRoute(
    path: '/kamus-karier/:slug',
    builder: (_, s) => ProfessionDetailPage(slug: s.pathParameters['slug']!),
  ),
];
