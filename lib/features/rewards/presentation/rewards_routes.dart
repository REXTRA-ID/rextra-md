import 'package:go_router/go_router.dart';

import 'rewards_pages.dart';

final rewardsRoutes = <RouteBase>[
  GoRoute(path: '/hadiah', builder: (_, __) => const RewardsPage()),
  GoRoute(
      path: '/hadiah/peringkat', builder: (_, __) => const LeaderboardPage()),
];
