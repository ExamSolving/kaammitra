import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaammitra_mobile/app/providers/app_preferences_controller.dart';
import 'package:kaammitra_mobile/app/router/app_routes.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

enum AppSection { jobs, saved, profile, dashboard, more }

/// Holds a tab until its module is built. Remove it when no tab uses it.
class ComingSoonScreen extends ConsumerWidget {
  const ComingSoonScreen({
    required this.section,
    this.showModeSwitch = false,
    super.key,
  });

  final AppSection section;
  final bool showModeSwitch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool isWorker =
        ref.watch(appPreferencesProvider).mode == AppMode.worker;
    final (String title, IconData icon) = switch (section) {
      AppSection.jobs => (l10n.navJobs, Icons.receipt_long_outlined),
      AppSection.saved => (l10n.navSaved, Icons.bookmark_border),
      AppSection.profile => (l10n.navProfile, Icons.person_outline),
      AppSection.dashboard => (l10n.navDashboard, Icons.dashboard_outlined),
      AppSection.more => (l10n.navMore, Icons.menu),
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: <Widget>[
          if (kDebugMode && showModeSwitch)
            IconButton(
              icon: const Icon(Icons.palette_outlined),
              tooltip: 'Component gallery',
              onPressed: () => context.push(AppRoutes.gallery),
            ),
          if (isWorker)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.screen),
              child: Text(
                l10n.workerModeLabel,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
        ],
      ),
      body: MessageView(
        icon: icon,
        message: l10n.comingSoonBody,
        actionLabel: showModeSwitch
            ? (isWorker
                  ? l10n.actionSwitchToCustomer
                  : l10n.actionSwitchToWorker)
            : null,
        onAction: showModeSwitch
            ? () => ref
                  .read(appPreferencesProvider.notifier)
                  .setMode(isWorker ? AppMode.customer : AppMode.worker)
            : null,
      ),
    );
  }
}
