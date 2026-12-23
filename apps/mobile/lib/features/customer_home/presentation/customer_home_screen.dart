import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/catalogue/presentation/service_tile.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class CustomerHomeScreen extends ConsumerWidget {
  const CustomerHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<List<ServiceCategory>> services = ref.watch(
      activeServicesProvider,
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.appName)),
      body: services.when(
        loading: () => const SkeletonGroup(
          child: _ServiceGrid(
            tiles: <Widget>[
              Skeleton(height: _tileHeight),
              Skeleton(height: _tileHeight),
              Skeleton(height: _tileHeight),
              Skeleton(height: _tileHeight),
              Skeleton(height: _tileHeight),
            ],
          ),
        ),
        error: (Object error, StackTrace stack) => MessageView(
          icon: Icons.cloud_off_outlined,
          message: failureMessage(l10n, error),
          actionLabel: l10n.actionRetry,
          onAction: () => ref.invalidate(activeServicesProvider),
        ),
        data: (List<ServiceCategory> items) => items.isEmpty
            ? MessageView(
                icon: Icons.handyman_outlined,
                message: l10n.homeServicesEmpty,
              )
            : _ServiceGrid(
                tiles: <Widget>[
                  for (final ServiceCategory service in items)
                    ServiceTile(service: service),
                ],
              ),
      ),
    );
  }
}

const double _tileHeight = 112;

class _ServiceGrid extends StatelessWidget {
  const _ServiceGrid({required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // Tiles grow in height, so Hindi and large text are never cut off.
        final int columns = constraints.maxWidth < 360 ? 2 : 3;
        final double available =
            constraints.maxWidth -
            AppSpacing.screen * 2 -
            AppSpacing.md * (columns - 1);
        final double width = (available / columns).floorToDouble();

        return SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                l10n.homeServicesTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.screen),
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.md,
                children: <Widget>[
                  for (final Widget tile in tiles)
                    SizedBox(width: width, child: tile),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
