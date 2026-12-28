import 'package:go_router/go_router.dart';

import '../../portfolio/presentation/activity_form_page.dart';
import 'eksplorasi_page.dart';
import 'exploration_detail_page.dart';
import 'exploration_form_page.dart';

/// Rute Eksplorasi > Pantau Kegiatan.
final eksplorasiRoutes = <RouteBase>[
  GoRoute(path: '/eksplorasi', builder: (_, __) => const EksplorasiPage()),
  GoRoute(
      path: '/eksplorasi/tambah',
      builder: (_, __) => const ExplorationFormPage()),
  GoRoute(
    path: '/eksplorasi/:id',
    builder: (_, s) =>
        ExplorationDetailPage(activityId: s.pathParameters['id']!),
  ),
  GoRoute(
    path: '/eksplorasi/:id/edit',
    builder: (_, s) => ExplorationFormPage(activityId: s.pathParameters['id']),
  ),
  GoRoute(
    path: '/eksplorasi/:id/portofolio',
    builder: (_, s) => ActivityFormPage(explorationId: s.pathParameters['id']),
  ),
];
