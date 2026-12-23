import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaammitra_mobile/app/presentation/account_screen.dart';
import 'package:kaammitra_mobile/app/presentation/coming_soon_screen.dart';
import 'package:kaammitra_mobile/app/presentation/gallery_screen.dart';
import 'package:kaammitra_mobile/app/presentation/not_found_screen.dart';
import 'package:kaammitra_mobile/app/presentation/start_screen.dart';
import 'package:kaammitra_mobile/app/presentation/status_screen.dart';
import 'package:kaammitra_mobile/app/providers/app_preferences_controller.dart';
import 'package:kaammitra_mobile/app/router/app_routes.dart';
import 'package:kaammitra_mobile/app/router/route_guard.dart';
import 'package:kaammitra_mobile/app/router/shells.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/presentation/consent_screen.dart';
import 'package:kaammitra_mobile/features/auth/presentation/login_screen.dart';
import 'package:kaammitra_mobile/features/auth/presentation/welcome_screen.dart';
import 'package:kaammitra_mobile/features/catalogue/presentation/area_picker_screen.dart';
import 'package:kaammitra_mobile/features/customer_home/presentation/customer_home_screen.dart';
import 'package:kaammitra_mobile/features/legal/presentation/legal_screen.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final ValueNotifier<int> refresh = ValueNotifier<int>(0);
  ref.listen(appPreferencesProvider, (_, _) => refresh.value++);
  ref.listen(appConfigProvider, (_, _) => refresh.value++);
  ref.listen(sessionProvider, (_, _) => refresh.value++);

  final GoRouter router = GoRouter(
    initialLocation: AppRoutes.start,
    refreshListenable: refresh,
    redirect: (BuildContext context, GoRouterState state) => resolveRedirect(
      uri: state.uri,
      preferences: ref.read(appPreferencesProvider),
      config: ref.read(appConfigProvider),
      session: ref.read(sessionProvider),
    ),
    errorBuilder: (BuildContext context, GoRouterState state) =>
        const NotFoundScreen(),
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.start,
        builder: (BuildContext context, GoRouterState state) =>
            const StartScreen(),
      ),
      ..._accountRoutes(ref),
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
          _branch(
            AppRoutes.customerHome,
            Builder(
              builder: (BuildContext context) => CustomerHomeScreen(
                onChooseArea: () =>
                    unawaited(context.push<void>(AppRoutes.area)),
              ),
            ),
          ),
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
            AccountScreen(
              title: (AppLocalizations l10n) => l10n.navProfile,
              location: AppRoutes.customerProfile,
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
            AccountScreen(
              title: (AppLocalizations l10n) => l10n.navMore,
              location: AppRoutes.workerMore,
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

/// Screens outside the tabs: start-up problems, login, consent and place.
List<RouteBase> _accountRoutes(Ref ref) {
  void openNotice(BuildContext context, String noticeId) =>
      unawaited(context.push<void>(AppRoutes.legal(noticeId)));

  return <RouteBase>[
    GoRoute(
      path: AppRoutes.maintenance,
      builder: (BuildContext context, GoRouterState state) => StatusScreen(
        icon: Icons.build_outlined,
        message: AppLocalizations.of(context).maintenanceBody,
      ),
    ),
    GoRoute(
      path: AppRoutes.update,
      builder: (BuildContext context, GoRouterState state) => StatusScreen(
        icon: Icons.system_update_outlined,
        message: AppLocalizations.of(context).updateBody,
      ),
    ),
    GoRoute(
      path: AppRoutes.login,
      builder: (BuildContext context, GoRouterState state) => LoginScreen(
        // The guard opens the home page when there is no return address.
        onCancel: () =>
            context.go(state.uri.queryParameters['from'] ?? AppRoutes.start),
      ),
    ),
    GoRoute(
      path: AppRoutes.welcome,
      builder: (BuildContext context, GoRouterState state) => WelcomeScreen(
        activeMode: ref.read(appPreferencesProvider).mode.name,
        onOpenNotice: (String id) => openNotice(context, id),
      ),
    ),
    GoRoute(
      path: AppRoutes.consent,
      builder: (BuildContext context, GoRouterState state) =>
          ConsentScreen(onOpenNotice: (String id) => openNotice(context, id)),
    ),
    GoRoute(
      path: AppRoutes.blocked,
      builder: (BuildContext context, GoRouterState state) => StatusScreen(
        icon: Icons.pause_circle_outline,
        message: AppLocalizations.of(context).errorAccountBlocked,
        actionLabel: AppLocalizations.of(context).accountSignOut,
        onAction: () => unawaited(ref.read(authRepositoryProvider).signOut()),
      ),
    ),
    GoRoute(
      path: AppRoutes.area,
      builder: (BuildContext context, GoRouterState state) => AreaPickerScreen(
        onDone: () => context.canPop()
            ? context.pop()
            : context.go(AppRoutes.start),
      ),
    ),
    GoRoute(
      path: '${AppRoutes.legalPrefix}:id',
      builder: (BuildContext context, GoRouterState state) => LegalScreen(
        noticeId: state.pathParameters['id']!,
        onBack: () => context.canPop()
            ? context.pop()
            : context.go(AppRoutes.start),
      ),
    ),
  ];
}
