import 'package:go_router/go_router.dart';

import '../../cv/presentation/quality_page.dart';
import 'activity_detail_page.dart';
import 'activity_form_page.dart';
import 'activity_quality.dart';
import 'add_semester_page.dart';
import 'public_profile_page.dart';
import 'semester_detail_page.dart';

/// Rute fitur Portofolio. Daftar semesternya ada di tab Portofolio Beranda.
final portfolioRoutes = <RouteBase>[
  GoRoute(
      path: '/portofolio/publik',
      builder: (_, __) => const PublicProfilePage()),
  GoRoute(
      path: '/portofolio/tambah',
      builder: (_, s) => AddSemesterPage(
          returnCreated: s.uri.queryParameters['kembali'] == '1')),
  GoRoute(
    path: '/portofolio/semester/:id',
    builder: (_, s) => SemesterDetailPage(semesterId: s.pathParameters['id']!),
  ),
  GoRoute(
    path: '/portofolio/semester/:id/kegiatan/baru',
    builder: (_, s) => ActivityFormPage(semesterId: s.pathParameters['id']),
  ),
  GoRoute(
    path: '/portofolio/kegiatan/:id',
    builder: (_, s) => ActivityDetailPage(activityId: s.pathParameters['id']!),
  ),
  GoRoute(
    path: '/portofolio/kegiatan/:id/edit',
    builder: (_, s) => ActivityFormPage(activityId: s.pathParameters['id']),
  ),
  GoRoute(
    path: '/portofolio/kegiatan/:id/kualitas',
    builder: (_, s) =>
        QualityPage(subject: ActivitySubject(s.pathParameters['id']!)),
  ),
];
