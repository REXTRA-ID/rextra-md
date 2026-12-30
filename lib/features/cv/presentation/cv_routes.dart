import 'package:go_router/go_router.dart';

import '../../akses/plan_access.dart';
import '../../umur/ai_gate.dart';
import 'cv_create_page.dart';
import 'cv_editor_page.dart';
import 'cv_home_page.dart';
import 'cv_photo_page.dart';
import 'job_check_page.dart';
import 'job_fit_page.dart';
import 'quality_page.dart';
import 'tailor_page.dart';
import 'tailor_result_page.dart';

final cvRoutes = <RouteBase>[
  GoRoute(path: '/cv', builder: (_, __) => const CvHomePage()),
  GoRoute(
      path: '/cv/buat',
      builder: (_, __) => const AiGate(
          fallback: '/cv',
          child: PlanGate(
              feature: PlanFeature.cvDraft,
              fallback: '/cv',
              child: CvCreatePage()))),
  GoRoute(
      path: '/cv/foto',
      builder: (_, s) =>
          CvPhotoPage(recover: s.uri.queryParameters['pulihkan'] == '1')),
  GoRoute(
      path: '/cv/:id',
      builder: (_, s) => CvEditorPage(id: s.pathParameters['id']!)),
  GoRoute(
      path: '/cv/:id/kualitas',
      builder: (_, s) =>
          QualityPage(subject: CvSubject(s.pathParameters['id']!))),
  GoRoute(
      path: '/cv/:id/lowongan',
      builder: (_, s) => JobCheckPage(cvId: s.pathParameters['id']!)),
  GoRoute(
      path: '/cv/:id/lowongan/:check',
      builder: (_, s) => JobFitPage(
          cvId: s.pathParameters['id']!, checkId: s.pathParameters['check']!)),
  GoRoute(
      path: '/cv/:id/lowongan/:check/versi',
      builder: (_, s) => AiGate(
          fallback: '/cv/${s.pathParameters['id']}',
          child: PlanGate(
              feature: PlanFeature.cvTailored,
              fallback: '/cv/${s.pathParameters['id']}',
              child: TailorPage(
                  cvId: s.pathParameters['id']!,
                  checkId: s.pathParameters['check']!,
                  position:
                      int.tryParse(s.uri.queryParameters['posisi'] ?? '') ??
                          0)))),
  GoRoute(
      path: '/cv/:id/perubahan',
      builder: (_, s) => TailorResultPage(cvId: s.pathParameters['id']!)),
];
