import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_text_field.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/core/utils/text_search.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/application/selected_area_controller.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/catalogue/presentation/area_bar.dart';
import 'package:kaammitra_mobile/features/catalogue/presentation/service_tile.dart';
import 'package:kaammitra_mobile/features/discovery/application/discovery_providers.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/discovery/presentation/widgets/worker_card.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/widgets/active_job.dart';
import 'package:kaammitra_mobile/features/notifications/presentation/widgets/notification_bell.dart';
import 'package:kaammitra_mobile/features/support/application/support_providers.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class CustomerHomeScreen extends ConsumerStatefulWidget {
  const CustomerHomeScreen({
    required this.onChooseArea,
    required this.onOpenService,
    required this.onOpenWorker,
    required this.onOpenNotifications,
    required this.onOpenJob,
    super.key,
  });

  final VoidCallback onChooseArea;
  final ValueChanged<String> onOpenService;
  final ValueChanged<String> onOpenWorker;
  final VoidCallback onOpenNotifications;
  final ValueChanged<String> onOpenJob;

  @override
  ConsumerState<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends ConsumerState<CustomerHomeScreen> {
  String _query = '';

  /// This page stays open in the background, so the list needs a way to
  /// become new.
  Future<void> _refresh() async {
    final String? areaId = ref.read(selectedAreaProvider)?.id;
    if (areaId == null) {
      return;
    }
    try {
      ref.invalidate(nearbyWorkersProvider(areaId));
      await ref.read(nearbyWorkersProvider(areaId).future);
    } on Object {
      // The earlier list stays.
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final AsyncValue<List<ServiceCategory>> services = ref.watch(
      activeServicesProvider,
    );

    return Scaffold(
      appBar: BrandAppBar(
        actions: <Widget>[NotificationBell(onOpen: widget.onOpenNotifications)],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: SingleChildScrollView(
          // Pulling down also works when everything fits on the screen.
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.screen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              AreaBar(onTap: widget.onChooseArea),
              const SizedBox(height: AppSpacing.screen),
              BrandHero(title: l10n.homeHeroTitle, body: l10n.tagline),
              const SizedBox(height: AppSpacing.xl),
              Text(l10n.homeServicesTitle, style: text.titleLarge),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: l10n.serviceSearchLabel,
                hint: l10n.serviceSearchHint,
                onChanged: (String value) => setState(() => _query = value),
              ),
              const SizedBox(height: AppSpacing.screen),
              services.when(
                skipLoadingOnReload: true,
                loading: () => const SkeletonGroup(
                  child: _TileGrid(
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
                data: (List<ServiceCategory> items) => _services(l10n, items),
              ),
              ActiveJob(onOpen: widget.onOpenJob),
              _Nearby(onOpenWorker: widget.onOpenWorker),
              const SizedBox(height: AppSpacing.xl),
              Text(l10n.homeHowTitle, style: text.titleLarge),
              const SizedBox(height: AppSpacing.md),
              const _HowItWorks(),
              const SizedBox(height: AppSpacing.xl),
            ],
          ),
        ),
      ),
    );
  }

  Widget _services(AppLocalizations l10n, List<ServiceCategory> items) {
    if (items.isEmpty) {
      return MessageView(
        icon: Icons.handyman_outlined,
        message: l10n.homeServicesEmpty,
      );
    }
    final List<ServiceCategory> found = searchItems(
      _query,
      items,
      (ServiceCategory service) => service.searchTexts,
    );
    if (found.isEmpty) {
      return MessageView(icon: Icons.search_off, message: l10n.serviceNotFound);
    }
    return _TileGrid(
      tiles: <Widget>[
        for (final ServiceCategory service in found)
          ServiceTile(
            service: service,
            onTap: () => widget.onOpenService(service.id),
          ),
      ],
    );
  }
}

/// The best workers for the chosen place. Hidden while there is nothing to
/// show, so the page never looks broken.
class _Nearby extends ConsumerWidget {
  const _Nearby({required this.onOpenWorker});

  final ValueChanged<String> onOpenWorker;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? areaId = ref.watch(selectedAreaProvider)?.id;
    final Set<String> blocked = ref.watch(blockedIdsProvider);
    final List<ListedWorker> workers = <ListedWorker>[
      if (areaId != null)
        for (final ListedWorker worker
            in ref.watch(nearbyWorkersProvider(areaId)).value ??
                const <ListedWorker>[])
          if (!blocked.contains(worker.id)) worker,
    ];
    if (workers.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SizedBox(height: AppSpacing.xl),
        Text(
          AppLocalizations.of(context).findNearby,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        for (final ListedWorker worker in workers) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          WorkerCard(worker: worker, onTap: () => onOpenWorker(worker.id)),
        ],
      ],
    );
  }
}

const double _tileHeight = 124;

/// Rows of equal height. A last row with two or more tiles fills the width.
class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    // Larger text gets fewer, wider tiles, so words are not broken.
    final double textScale = MediaQuery.textScalerOf(context).scale(1);
    final int columns = switch (textScale) {
      > 1.7 => 1,
      > 1.25 => 2,
      _ => 3,
    };

    return Column(
      children: <Widget>[
        for (int start = 0; start < tiles.length; start += columns) ...<Widget>[
          if (start > 0) const SizedBox(height: AppSpacing.md),
          _row(start, columns),
        ],
      ],
    );
  }

  Widget _row(int start, int columns) {
    final List<Widget> items = tiles.skip(start).take(columns).toList();
    final int empty = items.length == 1 ? columns - 1 : 0;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < items.length + empty; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: AppSpacing.md),
            Expanded(
              child: i < items.length ? items[i] : const SizedBox.shrink(),
            ),
          ],
        ],
      ),
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<(IconData, String, String)> steps = <(IconData, String, String)>[
      (Icons.touch_app_outlined, l10n.howChooseTitle, l10n.howChooseBody),
      (Icons.verified_user_outlined, l10n.howTalkTitle, l10n.howTalkBody),
      (Icons.task_alt, l10n.howDoneTitle, l10n.howDoneBody),
    ];
    final TextTheme text = Theme.of(context).textTheme;

    return AppCard(
      child: Column(
        children: <Widget>[
          for (final (int index, (IconData, String, String) step)
              in steps.indexed) ...<Widget>[
            if (index > 0) const SizedBox(height: AppSpacing.screen),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                IconBadge(
                  icon: step.$1,
                  size: 44,
                  color: AppColors.orangeDeep,
                  background: AppColors.orangeSoft,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        step.$2,
                        style: text.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        step.$3,
                        style: text.bodyMedium?.copyWith(
                          color: AppColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
