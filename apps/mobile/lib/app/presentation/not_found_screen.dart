import 'package:go_router/go_router.dart';
import 'package:kaammitra_mobile/app/router/app_routes.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: MessageView(
          icon: Icons.explore_off_outlined,
          message: l10n.pageNotFound,
          actionLabel: l10n.navHome,
          // The guard sends the person to the home of their mode.
          onAction: () => context.go(AppRoutes.start),
        ),
      ),
    );
  }
}
