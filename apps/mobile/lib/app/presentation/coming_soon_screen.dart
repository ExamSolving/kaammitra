import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaammitra_mobile/app/providers/app_preferences_controller.dart';
import 'package:kaammitra_mobile/app/router/app_routes.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/features/notifications/presentation/widgets/notification_bell.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

enum AppSection { jobs, dashboard }

/// Holds a tab until its module is built. Remove it when no tab uses it.
class ComingSoonScreen extends ConsumerWidget {
  const ComingSoonScreen({required this.section, super.key});

  final AppSection section;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool isWorker =
        ref.watch(appPreferencesProvider).mode == AppMode.worker;
    final (String title, IconData icon) = switch (section) {
      AppSection.jobs => (l10n.navJobs, Icons.receipt_long_outlined),
      AppSection.dashboard => (l10n.navDashboard, Icons.dashboard_outlined),
    };

    return Scaffold(
      appBar: BrandAppBar(
        title: title,
        actions: <Widget>[
          NotificationBell(
            onOpen: () => context.push<void>(AppRoutes.notifications),
          ),
          if (isWorker) ModePill(label: l10n.workerModeLabel),
        ],
      ),
      body: MessageView(icon: icon, message: l10n.comingSoonBody),
    );
  }
}
