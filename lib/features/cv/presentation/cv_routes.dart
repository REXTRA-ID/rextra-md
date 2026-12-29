import 'package:go_router/go_router.dart';

import 'cv_create_page.dart';
import 'cv_editor_page.dart';
import 'cv_home_page.dart';
import 'cv_photo_page.dart';
import 'quality_page.dart';

final cvRoutes = <RouteBase>[
  GoRoute(path: '/cv', builder: (_, __) => const CvHomePage()),
  GoRoute(path: '/cv/buat', builder: (_, __) => const CvCreatePage()),
  GoRoute(path: '/cv/foto', builder: (_, __) => const CvPhotoPage()),
  GoRoute(
      path: '/cv/:id',
      builder: (_, s) => CvEditorPage(id: s.pathParameters['id']!)),
  GoRoute(
      path: '/cv/:id/kualitas',
      builder: (_, s) =>
          QualityPage(subject: CvSubject(s.pathParameters['id']!))),
];
