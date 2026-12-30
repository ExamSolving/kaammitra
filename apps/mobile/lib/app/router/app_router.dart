import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaammitra_mobile/app/presentation/account_blocked_screen.dart';
import 'package:kaammitra_mobile/app/presentation/account_screen.dart';
import 'package:kaammitra_mobile/app/presentation/gallery_screen.dart';
import 'package:kaammitra_mobile/app/presentation/not_found_screen.dart';
import 'package:kaammitra_mobile/app/presentation/start_screen.dart';
import 'package:kaammitra_mobile/app/presentation/status_screen.dart';
import 'package:kaammitra_mobile/app/presentation/update_screen.dart';
import 'package:kaammitra_mobile/app/providers/app_preferences_controller.dart';
import 'package:kaammitra_mobile/app/router/app_routes.dart';
import 'package:kaammitra_mobile/app/router/notification_target.dart';
import 'package:kaammitra_mobile/app/router/route_guard.dart';
import 'package:kaammitra_mobile/app/router/shells.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/services/installed_version.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/presentation/consent_screen.dart';
import 'package:kaammitra_mobile/features/auth/presentation/login_screen.dart';
import 'package:kaammitra_mobile/features/auth/presentation/welcome_screen.dart';
import 'package:kaammitra_mobile/features/catalogue/application/selected_area_controller.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';
import 'package:kaammitra_mobile/features/catalogue/presentation/area_picker_screen.dart';
import 'package:kaammitra_mobile/features/customer_home/presentation/customer_home_screen.dart';
import 'package:kaammitra_mobile/features/customer_profile/presentation/address_form_screen.dart';
import 'package:kaammitra_mobile/features/customer_profile/presentation/address_list_screen.dart';
import 'package:kaammitra_mobile/features/customer_profile/presentation/edit_name_screen.dart';
import 'package:kaammitra_mobile/features/discovery/presentation/results_screen.dart';
import 'package:kaammitra_mobile/features/discovery/presentation/saved_workers_screen.dart';
import 'package:kaammitra_mobile/features/discovery/presentation/worker_reviews_screen.dart';
import 'package:kaammitra_mobile/features/discovery/presentation/worker_screen.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/enquiry_form_screen.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/enquiry_screen.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/job_list_screen.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/job_map_screen.dart';
import 'package:kaammitra_mobile/features/legal/presentation/legal_screen.dart';
import 'package:kaammitra_mobile/features/notifications/domain/entities/app_notification.dart';
import 'package:kaammitra_mobile/features/notifications/presentation/notifications_screen.dart';
import 'package:kaammitra_mobile/features/reviews/presentation/review_form_screen.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/report.dart';
import 'package:kaammitra_mobile/features/support/presentation/ask_screen.dart';
import 'package:kaammitra_mobile/features/support/presentation/blocked_screen.dart';
import 'package:kaammitra_mobile/features/support/presentation/delete_account_screen.dart';
import 'package:kaammitra_mobile/features/support/presentation/help_screen.dart';
import 'package:kaammitra_mobile/features/support/presentation/report_screen.dart';
import 'package:kaammitra_mobile/features/support/presentation/ticket_screen.dart';
import 'package:kaammitra_mobile/features/worker_dashboard/presentation/worker_dashboard_screen.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/own_plan_screen.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/own_reviews_screen.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/worker_appeal_screen.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/worker_profile_screen.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/worker_section_screen.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/worker_submit_screen.dart';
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
      installedVersion: ref.read(installedVersionProvider),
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
            ) => CustomerShell(shell: shell, isTabPage: _isTabPage(state)),
        branches: <StatefulShellBranch>[
          _branch(
            AppRoutes.customerHome,
            Builder(
              builder: (BuildContext context) => CustomerHomeScreen(
                onChooseArea: () => unawaited(_chooseHomeArea(context, ref)),
                onOpenService: (String id) => context.go(AppRoutes.results(id)),
                onOpenWorker: (String id) =>
                    context.go(AppRoutes.homeWorker(id)),
                onOpenNotifications: () =>
                    context.push<void>(AppRoutes.notifications),
                onOpenJob: (String id) => context.go(AppRoutes.customerJob(id)),
              ),
            ),
            routes: <RouteBase>[_resultsRoute(ref), _workerRoute()],
          ),
          _branch(
            AppRoutes.customerJobs,
            _jobList(isWorker: false),
            routes: <RouteBase>[_jobRoute(isWorker: false)],
          ),
          _branch(
            AppRoutes.customerSaved,
            Builder(
              builder: (BuildContext context) => SavedWorkersScreen(
                onOpenWorker: (String id) =>
                    context.go(AppRoutes.savedWorker(id)),
                onSignIn: () => context.go(
                  AppRoutes.withReturn(
                    AppRoutes.login,
                    AppRoutes.customerSaved,
                  ),
                ),
              ),
            ),
            routes: <RouteBase>[_workerRoute()],
          ),
          _branch(
            AppRoutes.customerProfile,
            AccountScreen(
              title: (AppLocalizations l10n) => l10n.navProfile,
              location: AppRoutes.customerProfile,
            ),
            routes: _customerProfileRoutes,
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder:
            (
              BuildContext context,
              GoRouterState state,
              StatefulNavigationShell shell,
            ) => WorkerShell(shell: shell, isTabPage: _isTabPage(state)),
        branches: <StatefulShellBranch>[
          _branch(
            AppRoutes.workerDashboard,
            Builder(
              builder: (BuildContext context) => WorkerDashboardScreen(
                onOpenJob: (String id) => context.go(AppRoutes.workerJob(id)),
                onOpenProfile: () => context.go(AppRoutes.workerProfile),
                onOpenReviews: () => context.go(AppRoutes.workerReviews),
                onImprove: (WorkerSection section) =>
                    context.go(AppRoutes.workerEdit(section.name)),
                onOpenNotifications: () =>
                    context.push<void>(AppRoutes.notifications),
              ),
            ),
          ),
          _branch(
            AppRoutes.workerJobs,
            _jobList(isWorker: true),
            routes: <RouteBase>[_jobRoute(isWorker: true)],
          ),
          _branch(
            AppRoutes.workerProfile,
            Builder(
              builder: (BuildContext context) => WorkerProfileScreen(
                onOpenNotifications: () =>
                    context.push<void>(AppRoutes.notifications),
                onRegister: (WorkerSection step) =>
                    context.go(AppRoutes.workerRegister(step.name)),
                onSubmit: () => context.go(AppRoutes.workerSubmit),
                onEdit: (WorkerSection section) =>
                    context.go(AppRoutes.workerEdit(section.name)),
                onAppeal: () => context.go(AppRoutes.workerAppeal),
                onOpenReviews: () => context.go(AppRoutes.workerReviews),
                onOpenPlan: () => context.go(AppRoutes.workerPlan),
              ),
            ),
            routes: _workerProfileRoutes,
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

/// True for `/c/home` and the like, false for everything opened from there.
bool _isTabPage(GoRouterState state) => state.uri.pathSegments.length <= 2;

Future<ServiceArea?> _chooseArea(BuildContext context, String? selectedId) =>
    context.push<ServiceArea>(AppRoutes.chooseArea(selectedId));

Future<void> _report(
  BuildContext context,
  ReportTarget target,
  String id, {
  String? personId,
}) => context.push<void>(AppRoutes.report(target.name, id, personId: personId));

/// The place for searching workers, remembered on this phone.
Future<void> _chooseHomeArea(BuildContext context, Ref ref) async {
  final ServiceArea? area = await _chooseArea(
    context,
    ref.read(selectedAreaIdProvider),
  );
  if (area != null) {
    ref.read(selectedAreaIdProvider.notifier).select(area);
  }
}

/// A worker's page below the list it was opened from, so "back" returns there,
/// also after signing in.
GoRoute _workerRoute() => GoRoute(
  path: 'worker/:id',
  builder: (BuildContext context, GoRouterState state) => WorkerScreen(
    workerId: state.pathParameters['id']!,
    serviceId: state.uri.queryParameters['service'],
    onSignIn: () =>
        context.go(AppRoutes.withReturn(AppRoutes.login, _workerPage(state))),
    onEnquire: () => context.go(_workerPage(state, '/enquiry')),
    onOpenReviews: () => context.go(_workerPage(state, '/reviews')),
    onReport: () {
      final String id = state.pathParameters['id']!;
      unawaited(_report(context, ReportTarget.user, id, personId: id));
    },
    onBack: () => context.pop(),
  ),
  routes: <RouteBase>[
    GoRoute(
      path: 'reviews',
      builder: (BuildContext context, GoRouterState state) =>
          WorkerReviewsScreen(
            workerId: state.pathParameters['id']!,
            onReport: (String id) =>
                unawaited(_report(context, ReportTarget.review, id)),
            onBack: () => context.pop(),
          ),
    ),
    GoRoute(
      path: 'enquiry',
      builder: (BuildContext context, GoRouterState state) => EnquiryFormScreen(
        workerId: state.pathParameters['id']!,
        serviceId: state.uri.queryParameters['service'],
        repeatOf: state.uri.queryParameters['again'],
        onAddAddress: () => context.go(_workerPage(state, '/enquiry/address')),
        onSent: (String id) {
          final GoRouter router = GoRouter.of(context)
            // Leaves the form first, otherwise it would still be open in this
            // tab.
            ..go(_workerPage(state));
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => router.go(AppRoutes.customerJob(id)),
          );
        },
        onBack: () => context.pop(),
      ),
      routes: <RouteBase>[
        GoRoute(
          path: 'address',
          builder: (BuildContext context, GoRouterState state) =>
              AddressFormScreen(
                addressId: null,
                onChooseArea: (String? selectedId) =>
                    _chooseArea(context, selectedId),
                onDone: () => context.pop(),
              ),
        ),
      ],
    ),
  ],
);

/// The address of the worker's page itself, also while a page above it is
/// open, with an optional page above it.
String _workerPage(GoRouterState state, [String above = '']) {
  final String worker = '/worker/${state.pathParameters['id']}';
  final String path = state.uri.path;
  return state.uri
      .replace(
        path: path.substring(0, path.indexOf(worker) + worker.length) + above,
      )
      .toString();
}

Widget _jobList({required bool isWorker}) => Builder(
  builder: (BuildContext context) => JobListScreen(
    isWorker: isWorker,
    onOpen: (String id) => context.go(
      isWorker ? AppRoutes.workerJob(id) : AppRoutes.customerJob(id),
    ),
    onSignIn: () => context.go(
      AppRoutes.withReturn(
        AppRoutes.login,
        isWorker ? AppRoutes.workerJobs : AppRoutes.customerJobs,
      ),
    ),
    onFindWorker: isWorker ? null : () => context.go(AppRoutes.customerHome),
    onOpenNotifications: () => context.push<void>(AppRoutes.notifications),
  ),
);

GoRoute _jobRoute({required bool isWorker}) => GoRoute(
  path: ':id',
  builder: (BuildContext context, GoRouterState state) => EnquiryScreen(
    // A message can lead from one enquiry to another.
    key: ValueKey<String>(state.pathParameters['id']!),
    enquiryId: state.pathParameters['id']!,
    isWorker: isWorker,
    onOpenWorker: (String workerId, String serviceId) =>
        context.go(AppRoutes.resultWorker(serviceId, workerId)),
    onFindOthers: (String serviceId) =>
        context.go(AppRoutes.results(serviceId)),
    onBookAgain: isWorker
        ? null
        : (Enquiry enquiry) => context.go(
            AppRoutes.bookAgain(
              enquiryId: enquiry.id,
              serviceId: enquiry.serviceId,
              workerId: enquiry.workerId,
            ),
          ),
    onReport: (Enquiry enquiry) => unawaited(
      _report(
        context,
        ReportTarget.job,
        enquiry.id,
        personId: isWorker ? enquiry.customerId : enquiry.workerId,
      ),
    ),
    onReview: isWorker
        ? null
        : (int? stars) =>
              context.go(AppRoutes.review(state.pathParameters['id']!, stars)),
    onOpenMap: isWorker
        ? () => context.go(AppRoutes.jobMap(state.pathParameters['id']!))
        : null,
    onBack: () => context.pop(),
  ),
  routes: <RouteBase>[
    if (isWorker)
      GoRoute(
        path: 'map',
        builder: (BuildContext context, GoRouterState state) => JobMapScreen(
          jobId: state.pathParameters['id']!,
          onBack: () => context.pop(),
        ),
      )
    else
      GoRoute(
        path: 'review',
        builder: (BuildContext context, GoRouterState state) =>
            ReviewFormScreen(
              bookingId: state.pathParameters['id']!,
              stars: int.tryParse(state.uri.queryParameters['stars'] ?? ''),
              onDone: () => context.pop(),
            ),
      ),
  ],
);

GoRoute _resultsRoute(Ref ref) => GoRoute(
  path: 'search',
  builder: (BuildContext context, GoRouterState state) {
    final String serviceId = state.uri.queryParameters['service'] ?? '';
    return ResultsScreen(
      serviceId: serviceId,
      onChooseArea: () => unawaited(_chooseHomeArea(context, ref)),
      onOpenWorker: (String id) =>
          context.go(AppRoutes.resultWorker(serviceId, id)),
      onBack: () => context.pop(),
    );
  },
  routes: <RouteBase>[_workerRoute()],
);

final List<RouteBase> _customerProfileRoutes = <RouteBase>[
  GoRoute(
    path: 'name',
    builder: (BuildContext context, GoRouterState state) =>
        EditNameScreen(onDone: () => context.pop()),
  ),
  GoRoute(
    path: 'addresses',
    builder: (BuildContext context, GoRouterState state) => AddressListScreen(
      onAdd: () => context.go(AppRoutes.newAddress),
      onEdit: (String id) => context.go(AppRoutes.editAddress(id)),
      onBack: () => context.pop(),
    ),
    routes: <RouteBase>[
      for (final String path in <String>['new', ':id'])
        GoRoute(
          path: path,
          builder: (BuildContext context, GoRouterState state) =>
              AddressFormScreen(
                addressId: state.pathParameters['id'],
                onChooseArea: (String? selectedId) =>
                    _chooseArea(context, selectedId),
                onDone: () => context.pop(),
              ),
        ),
    ],
  ),
];

final List<RouteBase> _workerProfileRoutes = <RouteBase>[
  GoRoute(
    path: 'register/:section',
    builder: (BuildContext context, GoRouterState state) {
      final WorkerSection section = _section(state);
      final List<WorkerSection> steps = ProviderScope.containerOf(
        context,
      ).read(registrationStepsProvider);
      final int step = steps.indexOf(section);
      return WorkerSectionScreen(
        // Each step has its own form state.
        key: ValueKey<WorkerSection>(section),
        section: section,
        isRegistration: true,
        onChooseArea: (String? selectedId) => _chooseArea(context, selectedId),
        onDone: () => context.go(
          step + 1 < steps.length
              ? AppRoutes.workerRegister(steps[step + 1].name)
              : AppRoutes.workerSubmit,
        ),
        onBack: () => context.go(
          step > 0
              ? AppRoutes.workerRegister(steps[step - 1].name)
              : AppRoutes.workerProfile,
        ),
      );
    },
  ),
  GoRoute(
    path: 'submit',
    builder: (BuildContext context, GoRouterState state) => WorkerSubmitScreen(
      onOpenSection: (WorkerSection section) =>
          context.go(AppRoutes.workerRegister(section.name)),
      onDone: () => context.go(AppRoutes.workerProfile),
      onBack: () => context.go(AppRoutes.workerProfile),
    ),
  ),
  GoRoute(
    path: 'reviews',
    builder: (BuildContext context, GoRouterState state) => OwnReviewsScreen(
      onReport: (String id) =>
          unawaited(_report(context, ReportTarget.review, id)),
      onBack: () => context.go(AppRoutes.workerProfile),
    ),
  ),
  GoRoute(
    path: 'plan',
    builder: (BuildContext context, GoRouterState state) => OwnPlanScreen(
      onOpenHelp: () => context.push<void>(AppRoutes.help),
      onBack: () => context.go(AppRoutes.workerProfile),
    ),
  ),
  GoRoute(
    path: 'appeal',
    builder: (BuildContext context, GoRouterState state) => WorkerAppealScreen(
      onDone: () => context.go(AppRoutes.workerProfile),
      onBack: () => context.go(AppRoutes.workerProfile),
    ),
  ),
  GoRoute(
    path: 'edit/:section',
    builder: (BuildContext context, GoRouterState state) => WorkerSectionScreen(
      section: _section(state),
      isRegistration: false,
      onChooseArea: (String? selectedId) => _chooseArea(context, selectedId),
      onDone: () => context.go(AppRoutes.workerProfile),
      onBack: () => context.go(AppRoutes.workerProfile),
    ),
  ),
];

/// An unknown name in an old link opens the first part.
WorkerSection _section(GoRouterState state) =>
    WorkerSection.values.asNameMap()[state.pathParameters['section']] ??
    WorkerSection.basics;

StatefulShellBranch _branch(
  String path,
  Widget screen, {
  List<RouteBase> routes = const <RouteBase>[],
}) {
  return StatefulShellBranch(
    routes: <RouteBase>[
      GoRoute(
        path: path,
        builder: (BuildContext context, GoRouterState state) => screen,
        routes: routes,
      ),
    ],
  );
}

/// Screens outside the tabs: start-up problems, login, consent, messages and
/// place.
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
      builder: (BuildContext context, GoRouterState state) =>
          const UpdateRequiredScreen(),
    ),
    GoRoute(
      path: AppRoutes.login,
      builder: (BuildContext context, GoRouterState state) => LoginScreen(
        // The guard opens the home page when there is no return address.
        onCancel: () => context.go(
          AppRoutes.afterCancelledLogin(state.uri.queryParameters['from']),
        ),
        onTestAccount: (bool isWorker) => ref
            .read(appPreferencesProvider.notifier)
            .setMode(isWorker ? AppMode.worker : AppMode.customer),
      ),
    ),
    GoRoute(
      path: AppRoutes.welcome,
      builder: (BuildContext context, GoRouterState state) => WelcomeScreen(
        activeMode: ref.read(appPreferencesProvider).mode.name,
        onOpenNotice: (String id) => openNotice(context, id),
        onChooseArea: () => unawaited(_chooseHomeArea(context, ref)),
      ),
    ),
    GoRoute(
      path: AppRoutes.consent,
      builder: (BuildContext context, GoRouterState state) =>
          ConsentScreen(onOpenNotice: (String id) => openNotice(context, id)),
    ),
    GoRoute(
      path: AppRoutes.blocked,
      builder: (BuildContext context, GoRouterState state) =>
          AccountBlockedScreen(
            // The page with the support number is open to everybody.
            onOpenHelp: () => context.push<void>(AppRoutes.help),
          ),
    ),
    GoRoute(
      path: AppRoutes.notifications,
      builder: (BuildContext context, GoRouterState state) =>
          NotificationsScreen(
            onOpen: (AppNotification item) => openNotificationTarget(
              ref,
              GoRouter.of(context),
              item.kind,
              item.targetId,
            ),
            onSignIn: () => context.go(AppRoutes.login),
            onBack: () =>
                context.canPop() ? context.pop() : context.go(AppRoutes.start),
          ),
    ),
    GoRoute(
      path: AppRoutes.help,
      builder: (BuildContext context, GoRouterState state) => HelpScreen(
        onAsk: () => context.push<void>(AppRoutes.helpAsk),
        onOpenTicket: (String id) =>
            context.push<void>(AppRoutes.helpTicket(id)),
        onOpenBlocked: () => context.push<void>(AppRoutes.helpBlocked),
        onDeleteAccount: () => context.push<void>(AppRoutes.helpDelete),
        onBack: () => _leave(context),
      ),
      routes: <RouteBase>[
        GoRoute(
          path: 'ask',
          builder: (BuildContext context, GoRouterState state) => AskScreen(
            onSent: (String id) =>
                context.pushReplacement(AppRoutes.helpTicket(id)),
            onBack: () => _leave(context),
          ),
        ),
        GoRoute(
          path: 'ticket/:id',
          builder: (BuildContext context, GoRouterState state) => TicketScreen(
            ticketId: state.pathParameters['id']!,
            onBack: () => _leave(context),
          ),
        ),
        GoRoute(
          path: 'blocked',
          builder: (BuildContext context, GoRouterState state) =>
              BlockedScreen(onBack: () => _leave(context)),
        ),
        GoRoute(
          path: 'delete',
          builder: (BuildContext context, GoRouterState state) =>
              DeleteAccountScreen(onBack: () => _leave(context)),
        ),
      ],
    ),
    GoRoute(
      path: '/report/:target/:id',
      builder: (BuildContext context, GoRouterState state) => ReportScreen(
        target:
            ReportTarget.values.asNameMap()[state.pathParameters['target']] ??
            ReportTarget.job,
        targetId: state.pathParameters['id']!,
        personId: state.uri.queryParameters['person'],
        onSignIn: () => context.go(AppRoutes.login),
        onDone: () => _leave(context),
      ),
    ),
    GoRoute(
      path: AppRoutes.area,
      builder: (BuildContext context, GoRouterState state) => AreaPickerScreen(
        selectedId: state.uri.queryParameters['selected'],
        onDone: (ServiceArea? area) =>
            context.canPop() ? context.pop(area) : context.go(AppRoutes.start),
      ),
    ),
    GoRoute(
      path: '${AppRoutes.legalPrefix}:id',
      builder: (BuildContext context, GoRouterState state) => LegalScreen(
        noticeId: state.pathParameters['id']!,
        onBack: () =>
            context.canPop() ? context.pop() : context.go(AppRoutes.start),
      ),
    ),
  ];
}

/// Closes a page of both modes. Opened from a message, there may be nothing
/// below it.
void _leave(BuildContext context) =>
    context.canPop() ? context.pop() : context.go(AppRoutes.start);
