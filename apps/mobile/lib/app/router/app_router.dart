import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaammitra_mobile/app/presentation/coming_soon_screen.dart';
import 'package:kaammitra_mobile/app/presentation/gallery_screen.dart';
import 'package:kaammitra_mobile/app/presentation/not_found_screen.dart';
import 'package:kaammitra_mobile/app/presentation/start_screen.dart';
import 'package:kaammitra_mobile/app/providers/app_preferences_controller.dart';
import 'package:kaammitra_mobile/app/router/app_routes.dart';
import 'package:kaammitra_mobile/app/router/route_guard.dart';
import 'package:kaammitra_mobile/app/router/shells.dart';
import 'package:kaammitra_mobile/features/customer_home/presentation/customer_home_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final ValueNotifier<int> refresh = ValueNotifier<int>(0);
  ref.listen(appPreferencesProvider, (_, _) => refresh.value++);

  final GoRouter router = GoRouter(
    initialLocation: AppRoutes.start,
    refreshListenable: refresh,
    redirect: (BuildContext context, GoRouterState state) => resolveRedirect(
      location: state.uri.path,
      preferences: ref.read(appPreferencesProvider),
    ),
    errorBuilder: (BuildContext context, GoRouterState state) =>
        const NotFoundScreen(),
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.start,
        builder: (BuildContext context, GoRouterState state) =>
            const StartScreen(),
      ),
      if (kDebugMode)
        GoRoute(
          path: AppRoutes.gallery,
          builder: (BuildContext context, GoRouterState state) =>
              const GalleryScreen(),
        ),
      StatefulShellRoute.indexedStack(
        builder:
            (
              BuildContext context,
              GoRouterState state,
              StatefulNavigationShell shell,
            ) => CustomerShell(shell: shell),
        branches: <StatefulShellBranch>[
          _branch(AppRoutes.customerHome, const CustomerHomeScreen()),
          _branch(
            AppRoutes.customerJobs,
            const ComingSoonScreen(section: AppSection.jobs),
          ),
          _branch(
            AppRoutes.customerSaved,
            const ComingSoonScreen(section: AppSection.saved),
          ),
          _branch(
            AppRoutes.customerProfile,
            const ComingSoonScreen(
              section: AppSection.profile,
              showModeSwitch: true,
            ),
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder:
            (
              BuildContext context,
              GoRouterState state,
              StatefulNavigationShell shell,
            ) => WorkerShell(shell: shell),
        branches: <StatefulShellBranch>[
          _branch(
            AppRoutes.workerDashboard,
            const ComingSoonScreen(section: AppSection.dashboard),
          ),
          _branch(
            AppRoutes.workerJobs,
            const ComingSoonScreen(section: AppSection.jobs),
          ),
          _branch(
            AppRoutes.workerProfile,
            const ComingSoonScreen(section: AppSection.profile),
          ),
          _branch(
            AppRoutes.workerMore,
            const ComingSoonScreen(
              section: AppSection.more,
              showModeSwitch: true,
            ),
          ),
        ],
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

StatefulShellBranch _branch(String path, Widget screen) {
  return StatefulShellBranch(
    routes: <RouteBase>[
      GoRoute(
        path: path,
        builder: (BuildContext context, GoRouterState state) => screen,
      ),
    ],
  );
}
