import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/load_error_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/application/selected_area_controller.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/catalogue/presentation/area_bar.dart';
import 'package:kaammitra_mobile/features/discovery/application/results_controller.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/worker_order.dart';
import 'package:kaammitra_mobile/features/discovery/presentation/widgets/worker_card.dart';
import 'package:kaammitra_mobile/features/support/application/support_providers.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Workers for one service who come to the chosen place.
class ResultsScreen extends ConsumerStatefulWidget {
  const ResultsScreen({
    required this.serviceId,
    required this.onChooseArea,
    required this.onOpenWorker,
    required this.onBack,
    super.key,
  });

  final String serviceId;
  final VoidCallback onChooseArea;
  final ValueChanged<String> onOpenWorker;
  final VoidCallback onBack;

  @override
  ConsumerState<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends ConsumerState<ResultsScreen> {
  WorkerSort _sort = WorkerSort.recommended;
  WorkerFilter _filter = const WorkerFilter();

  Future<void> _refresh(ServiceArea? area) async {
    if (area == null) {
      return;
    }
    final WorkerQuery query = (serviceId: widget.serviceId, areaId: area.id);
    try {
      ref.invalidate(resultsProvider(query));
      await ref.read(resultsProvider(query).future);
    } on Object {
      // The page shows the message.
    }
  }

  String _sortName(AppLocalizations l10n, WorkerSort sort) => switch (sort) {
    WorkerSort.recommended => l10n.findSortRecommended,
    WorkerSort.nearest => l10n.findSortNearest,
    WorkerSort.rating => l10n.findSortRating,
    WorkerSort.price => l10n.findSortPrice,
  };

  Future<void> _chooseSort(WorkerQuery query, {required bool hasRating}) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final WorkerSort? sort = await showOptionSheet<WorkerSort>(
      context,
      title: l10n.findSort,
      selected: _sort,
      options: <SheetOption<WorkerSort>>[
        for (final WorkerSort value in WorkerSort.values)
          // Without any review this order would mean nothing.
          if (value != WorkerSort.rating || hasRating)
            SheetOption<WorkerSort>(
              value: value,
              label: _sortName(l10n, value),
              icon: switch (value) {
                WorkerSort.recommended => Icons.thumb_up_outlined,
                WorkerSort.nearest => Icons.near_me_outlined,
                WorkerSort.rating => Icons.star_outline,
                WorkerSort.price => Icons.currency_rupee,
              },
            ),
      ],
    );
    if (sort == null || !mounted) {
      return;
    }
    setState(() => _sort = sort);
    if (sort != WorkerSort.recommended) {
      unawaited(ref.read(resultsProvider(query).notifier).loadMore(all: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String language = Localizations.localeOf(context).languageCode;
    final ServiceArea? area = ref.watch(selectedAreaProvider);
    final String service =
        (ref.watch(activeServicesProvider).value ?? const <ServiceCategory>[])
            .where((ServiceCategory item) => item.id == widget.serviceId)
            .firstOrNull
            ?.name
            .resolve(language) ??
        '';

    return Scaffold(
      appBar: BrandAppBar(title: service, onBack: widget.onBack),
      body: RefreshIndicator(
        onRefresh: () => _refresh(area),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.xs,
            AppSpacing.screen,
            AppSpacing.xl,
          ),
          children: <Widget>[
            AreaBar(onTap: widget.onChooseArea),
            const SizedBox(height: AppSpacing.md),
            if (area == null)
              MessageView(
                icon: Icons.location_on_outlined,
                message: l10n.findChooseArea,
                actionLabel: l10n.areaChoose,
                onAction: widget.onChooseArea,
              )
            else
              ..._results(l10n, area, service),
          ],
        ),
      ),
    );
  }

  List<Widget> _results(
    AppLocalizations l10n,
    ServiceArea area,
    String service,
  ) {
    final WorkerQuery query = (serviceId: widget.serviceId, areaId: area.id);
    return ref
        .watch(resultsProvider(query))
        .when(
          skipLoadingOnReload: true,
          loading: () => const <Widget>[
            SkeletonGroup(
              child: Column(
                children: <Widget>[
                  Skeleton(height: 150),
                  SizedBox(height: AppSpacing.md),
                  Skeleton(height: 150),
                  SizedBox(height: AppSpacing.md),
                  Skeleton(height: 150),
                ],
              ),
            ),
          ],
          error: (Object error, StackTrace stack) => <Widget>[
            LoadErrorView(
              message: failureMessage(l10n, error),
              actionLabel: l10n.actionRetry,
              onAction: () => ref.invalidate(resultsProvider(query)),
            ),
          ],
          data: (WorkerResults results) => results.workers.isEmpty
              ? <Widget>[
                  MessageView(
                    icon: Icons.person_search_outlined,
                    message: l10n.findNone(service),
                    actionLabel: l10n.findOtherArea,
                    onAction: widget.onChooseArea,
                  ),
                ]
              : _list(l10n, query, area, results),
        );
  }

  List<Widget> _list(
    AppLocalizations l10n,
    WorkerQuery query,
    ServiceArea area,
    WorkerResults results,
  ) {
    final Object? failure = results.failure;
    final bool hasRating = results.workers.any(
      (ListedWorker worker) => worker.rating.count > 0,
    );
    final Set<String> blocked = ref.watch(blockedIdsProvider);
    final List<ListedWorker> shown = arrangeWorkers(
      <ListedWorker>[
        for (final ListedWorker worker in results.workers)
          if (!blocked.contains(worker.id)) worker,
      ],
      sort: _sort,
      filter: _filter,
      place: area.centroid,
      now: DateTime.now(),
    );

    Widget chip(String label, {required bool isOn, required WorkerFilter to}) =>
        FilterChip(
          label: Text(label),
          selected: isOn,
          onSelected: (bool _) => setState(() => _filter = to),
        );

    return <Widget>[
      // One line that moves sideways, so the workers stay in view.
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(
          spacing: AppSpacing.sm,
          children: <Widget>[
            ActionChip(
              avatar: const Icon(Icons.swap_vert),
              label: Text(_sortName(l10n, _sort)),
              tooltip: l10n.findSort,
              onPressed: () =>
                  unawaited(_chooseSort(query, hasRating: hasRating)),
            ),
            chip(
              l10n.findAvailable,
              isOn: _filter.isAvailable,
              to: _filter.copyWith(isAvailable: !_filter.isAvailable),
            ),
            chip(
              l10n.findExperienced(WorkerFilter.experiencedYears),
              isOn: _filter.isExperienced,
              to: _filter.copyWith(isExperienced: !_filter.isExperienced),
            ),
            if (hasRating)
              chip(
                l10n.findWellRated,
                isOn: _filter.isWellRated,
                to: _filter.copyWith(isWellRated: !_filter.isWellRated),
              ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      for (final ListedWorker worker in shown)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: WorkerCard(
            key: ValueKey<String>(worker.id),
            worker: worker,
            onTap: () => widget.onOpenWorker(worker.id),
          ),
        ),
      if (shown.isEmpty)
        MessageView(
          icon: Icons.filter_alt_off_outlined,
          message: l10n.findNoneFiltered,
          actionLabel: l10n.findClearFilters,
          onAction: () => setState(() => _filter = const WorkerFilter()),
        ),
      if (failure != null)
        Text(
          failureMessage(l10n, failure),
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: context.palette.error),
        ),
      if (results.hasMore)
        AppButton(
          label: l10n.findMore,
          kind: AppButtonKind.secondary,
          isLoading: results.isLoadingMore,
          onPressed: () =>
              unawaited(ref.read(resultsProvider(query).notifier).loadMore()),
        )
      else if (shown.isNotEmpty)
        Text(
          l10n.findEnd,
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: context.palette.inkMuted),
        ),
    ];
  }
}
