import 'package:go_router/go_router.dart';

import '../../akses/plan_access.dart';
import '../../portfolio/presentation/activity_form_page.dart';
import 'catalog_detail_page.dart';
import 'eksplorasi_page.dart';
import 'exploration_detail_page.dart';
import 'exploration_form_page.dart';
import 'jelajah_page.dart';
import 'kalender_page.dart';

/// Rute Eksplorasi: Pantau Kegiatan dan Jelajah Kegiatan. Rute jelajah
/// ditulis sebelum `/eksplorasi/:id` supaya "jelajah" tidak dibaca sebagai id.
final eksplorasiRoutes = <RouteBase>[
  GoRoute(path: '/kalender', builder: (_, __) => const KalenderPage()),
  GoRoute(path: '/eksplorasi', builder: (_, __) => const EksplorasiPage()),
  GoRoute(
      path: '/eksplorasi/tambah',
      builder: (_, s) => PlanGate(
          feature: PlanFeature.activityTrack,
          fallback: '/eksplorasi',
          child: ExplorationFormPage(
              catalogItemId: s.uri.queryParameters['katalog']))),
  GoRoute(
      path: '/eksplorasi/jelajah',
      builder: (_, s) =>
          JelajahPage(focusSearch: s.uri.queryParameters['cari'] == '1')),
  GoRoute(
    path: '/eksplorasi/jelajah/:id',
    builder: (_, s) => CatalogDetailPage(itemId: s.pathParameters['id']!),
  ),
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
