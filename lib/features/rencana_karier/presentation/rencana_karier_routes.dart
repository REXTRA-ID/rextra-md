import '../../akses/plan_access.dart';
import 'package:go_router/go_router.dart';

import 'career_plan_form_page.dart';
import 'career_plan_roadmap_page.dart';
import 'career_plan_success_page.dart';
import 'rencana_karier_page.dart';

/// Semua rute fitur Rencana Karier. `/rencana-karier/buat` harus didaftarkan
/// sebelum `/rencana-karier/:id`.
final rencanaKarierRoutes = <RouteBase>[
  GoRoute(
      path: '/rencana-karier', builder: (_, __) => const RencanaKarierPage()),
  GoRoute(
    path: '/rencana-karier/buat',
    builder: (_, s) => PlanGate(
        feature: PlanFeature.careerPlan,
        fallback: '/rencana-karier',
        child: CareerPlanFormPage(
            initialPosition: s.uri.queryParameters['posisi'])),
  ),
  GoRoute(
    path: '/rencana-karier/berhasil',
    builder: (_, s) =>
        CareerPlanSuccessPage(planId: s.uri.queryParameters['id']),
  ),
  GoRoute(
    path: '/rencana-karier/:id',
    builder: (_, s) => CareerPlanRoadmapPage(planId: s.pathParameters['id']!),
  ),
  GoRoute(
    path: '/rencana-karier/:id/ubah',
    builder: (_, s) => CareerPlanFormPage(planId: s.pathParameters['id']),
  ),
];
