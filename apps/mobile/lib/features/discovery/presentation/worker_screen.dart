import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_avatar.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_photo.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/list_rows.dart';
import 'package:kaammitra_mobile/core/design/widgets/load_error_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/photo_viewer.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/design/widgets/trust_labels.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/core/utils/money.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/application/selected_area_controller.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/discovery/application/discovery_providers.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/worker_details.dart';
import 'package:kaammitra_mobile/features/discovery/presentation/widgets/contact_bar.dart';
import 'package:kaammitra_mobile/features/discovery/presentation/widgets/save_worker_button.dart';
import 'package:kaammitra_mobile/features/discovery/presentation/widgets/worker_card.dart';
import 'package:kaammitra_mobile/features/discovery/presentation/worker_texts.dart';
import 'package:kaammitra_mobile/features/reviews/presentation/widgets/worker_reviews.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Everything a customer should know before calling.
class WorkerScreen extends ConsumerWidget {
  const WorkerScreen({
    required this.workerId,
    required this.onSignIn,
    required this.onEnquire,
    required this.onOpenReviews,
    required this.onReport,
    required this.onBack,
    this.serviceId,
    super.key,
  });

  final String workerId;

  /// What the customer searched for. Null when opened from another list.
  final String? serviceId;
  final VoidCallback onSignIn;

  /// Opens the form for an enquiry.
  final VoidCallback onEnquire;

  /// Opens all reviews.
  final VoidCallback onOpenReviews;

  /// Opens the form for a report, also for blocking.
  final VoidCallback onReport;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<ListedWorker?> state = ref.watch(workerProvider(workerId));
    final ListedWorker? worker = state.value;

    return Scaffold(
      appBar: BrandAppBar(
        title: worker?.displayName ?? '',
        actions: <Widget>[
          if (worker != null)
            SaveWorkerButton(worker: worker, onSignIn: onSignIn),
        ],
        onBack: onBack,
      ),
      body: state.when(
        skipLoadingOnReload: true,
        loading: () => const Padding(
          padding: EdgeInsets.all(AppSpacing.screen),
          child: SkeletonGroup(child: Skeleton(height: 240)),
        ),
        error: (Object error, StackTrace stack) => LoadErrorView(
          message: failureMessage(l10n, error),
          actionLabel: l10n.actionRetry,
          onAction: () => ref.invalidate(workerProvider(workerId)),
        ),
        data: (ListedWorker? worker) => worker == null
            ? MessageView(
                icon: Icons.person_off_outlined,
                message: l10n.findWorkerGone,
                actionLabel: l10n.actionBack,
                onAction: onBack,
              )
            : _content(context, ref, worker),
      ),
    );
  }

  Widget _content(BuildContext context, WidgetRef ref, ListedWorker worker) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String language = Localizations.localeOf(context).languageCode;
    final List<ServiceCategory> services =
        ref.watch(activeServicesProvider).value ?? const <ServiceCategory>[];
    final String wanted = serviceId ?? worker.serviceIds.firstOrNull ?? '';
    final int? radius = worker.radiusKm;
    final double? response = worker.responseRate;
    String price(int? paise) =>
        paise == null ? l10n.workerPriceAsk : formatPaise(paise);

    return PageBody(
      bottom: ContactBar(
        worker: worker,
        serviceName:
            services
                .where((ServiceCategory item) => item.id == wanted)
                .firstOrNull
                ?.name
                .resolve(language) ??
            '',
        onSignIn: onSignIn,
        onEnquire: onEnquire,
      ),
      child: PageScroll(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.xs,
          AppSpacing.screen,
          AppSpacing.xl,
        ),
        children: <Widget>[
          _Header(
            worker: worker,
            services: serviceNamesOf(worker, services, language),
          ),
          const SizedBox(height: AppSpacing.md),
          _KeyFigures(worker: worker),
          const SizedBox(height: AppSpacing.md),
          _Prices(
            visit: price(worker.visitChargePaise),
            starting: price(worker.startingPricePaise),
          ),
          FormSection(
            title: l10n.findAbout,
            note: worker.about.isEmpty ? null : worker.about,
            icon: Icons.person_outline,
            children: <Widget>[
              for (final (IconData icon, String label, String value)
                  in <(IconData, String, String)>[
                    if (worker.languages.isNotEmpty)
                      (
                        Icons.translate,
                        l10n.findLanguages,
                        languagesText(worker.languages),
                      ),
                    if (worker.hours.isNotEmpty)
                      (
                        Icons.schedule,
                        l10n.workerStepHours,
                        hoursTextOf(context, worker.hours),
                      ),
                    if (radius != null)
                      (
                        Icons.map_outlined,
                        l10n.findReach,
                        l10n.findReachKm(radius),
                      ),
                    if (response != null)
                      (
                        Icons.bolt,
                        l10n.findResponse,
                        l10n.findResponseRate((response * 100).round()),
                      ),
                  ])
                InfoRow(icon: icon, label: label, value: value),
            ],
          ),
          _WorkPhotos(workerId: worker.id),
          WorkerReviews(
            workerId: worker.id,
            totals: worker.rating,
            onOpenAll: onOpenReviews,
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: l10n.reportOrBlock,
            kind: AppButtonKind.text,
            icon: Icons.flag_outlined,
            onPressed: onReport,
          ),
        ],
      ),
    );
  }
}

/// Rating and experience at a glance.
class _KeyFigures extends StatelessWidget {
  const _KeyFigures({required this.worker});

  final ListedWorker worker;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final int? years = worker.experienceYears;
    Widget figure(IconData icon, Color color, String value, String label) =>
        Expanded(
          child: Column(
            children: <Widget>[
              Icon(icon, size: 24, color: color),
              const SizedBox(height: AppSpacing.xs),
              Text(value, style: text.titleMedium, textAlign: TextAlign.center),
              Text(
                label,
                style: text.labelMedium?.copyWith(
                  color: context.palette.inkMuted,
                  fontWeight: FontWeight.w500,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        );
    final int count = worker.rating.count;
    return AppCard(
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            figure(
              Icons.star_rounded,
              AppColors.amber,
              count == 0
                  ? l10n.ratingNone
                  : worker.rating.average.toStringAsFixed(1),
              count == 0 ? l10n.reviewsTitle : l10n.reviewCount(count),
            ),
            if (years != null) ...<Widget>[
              const VerticalDivider(width: AppSpacing.lg),
              figure(
                Icons.workspace_premium_outlined,
                context.palette.primary,
                l10n.workerExperience(years),
                l10n.findExperience,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Photo, name and trust: who this is.
class _Header extends ConsumerWidget {
  const _Header({required this.worker, required this.services});

  final ListedWorker worker;
  final String services;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final TextStyle? muted = text.bodyMedium?.copyWith(
      color: context.palette.inkMuted,
    );
    final String language = Localizations.localeOf(context).languageCode;
    final String? distance = distanceText(
      l10n,
      worker,
      ref.watch(selectedAreaProvider)?.centroid,
    );

    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AppAvatar(
            name: worker.displayName,
            photoPath: worker.photoPath,
            size: 96,
          ),
          const SizedBox(width: AppSpacing.screen),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(worker.displayName, style: text.titleLarge),
                Text(services, style: muted),
                if (worker.isVerified)
                  InkWell(
                    onTap: () => unawaited(_explain(context)),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                      child: VerifiedBadge(),
                    ),
                  ),
                AvailabilityPill(worker: worker),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  <String>[
                    worker.areaName.resolve(language),
                    ?distance,
                  ].where((String part) => part.isNotEmpty).join(' · '),
                  style: muted,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Says what staff checked, and what nobody can promise.
  static Future<void> _explain(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return showInfoDialog(
      context,
      title: l10n.verifiedTitle,
      body: l10n.verifiedBody,
    );
  }
}

/// The two prices side by side, and that they are only a start.
class _Prices extends StatelessWidget {
  const _Prices({required this.visit, required this.starting});

  final String visit;
  final String starting;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    Widget price(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: text.bodyMedium?.copyWith(color: context.palette.inkMuted),
          ),
          const SizedBox(height: 2),
          Text(value, style: text.titleMedium),
        ],
      ),
    );
    return FormSection(
      title: l10n.findPrices,
      icon: Icons.payments_outlined,
      children: <Widget>[
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              price(l10n.findVisitCharge, visit),
              const VerticalDivider(width: AppSpacing.xl),
              price(l10n.workerStartingPrice, starting),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        NoticeBox(
          icon: Icons.info_outline,
          tone: NoticeTone.neutral,
          message: l10n.findPriceNote,
        ),
      ],
    );
  }
}

/// Hidden while there are no photos, and when they cannot be loaded.
class _WorkPhotos extends ConsumerWidget {
  const _WorkPhotos({required this.workerId});

  final String workerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<WorkerPhoto> photos =
        ref.watch(workerPhotosProvider(workerId)).value ??
        const <WorkerPhoto>[];
    if (photos.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SizedBox(height: AppSpacing.md),
        SectionHeader(l10n.findPhotos),
        GridView.count(
          crossAxisCount: 3,
          mainAxisSpacing: AppSpacing.sm,
          crossAxisSpacing: AppSpacing.sm,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: <Widget>[
            for (final (int index, WorkerPhoto photo) in photos.indexed)
              Semantics(
                button: true,
                child: InkWell(
                  onTap: () => unawaited(
                    showPhotos(
                      context,
                      paths: <String>[
                        for (final WorkerPhoto photo in photos) photo.path,
                      ],
                      first: index,
                      label: l10n.photoWork,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.input),
                    child: AppPhoto(
                      path: photo.thumbPath,
                      semanticLabel: l10n.photoWork,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
