import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_photo.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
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
        error: (Object error, StackTrace stack) => MessageView(
          icon: Icons.cloud_off_outlined,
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
    final int? years = worker.experienceYears;
    final int? radius = worker.radiusKm;
    final double? response = worker.responseRate;
    String price(int? paise) =>
        paise == null ? l10n.workerPriceAsk : formatPaise(paise);

    return Column(
      children: <Widget>[
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.screen),
            children: <Widget>[
              _Header(
                worker: worker,
                services: serviceNamesOf(worker, services, language),
              ),
              const SizedBox(height: AppSpacing.md),
              _Facts(
                title: l10n.findPrices,
                note: l10n.findPriceNote,
                facts: <(String, String)>[
                  (l10n.findVisitCharge, price(worker.visitChargePaise)),
                  (l10n.workerStartingPrice, price(worker.startingPricePaise)),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              _Facts(
                title: l10n.findAbout,
                note: worker.about.isEmpty ? null : worker.about,
                facts: <(String, String)>[
                  if (years != null)
                    (l10n.findExperience, l10n.workerExperience(years)),
                  if (worker.languages.isNotEmpty)
                    (l10n.findLanguages, languagesText(worker.languages)),
                  if (worker.hours.isNotEmpty)
                    (l10n.workerStepHours, hoursTextOf(context, worker.hours)),
                  if (radius != null)
                    (l10n.findReach, l10n.findReachKm(radius)),
                  if (response != null)
                    (
                      l10n.findResponse,
                      l10n.findResponseRate((response * 100).round()),
                    ),
                ],
              ),
              WorkerReviews(
                workerId: worker.id,
                totals: worker.rating,
                onOpenAll: onOpenReviews,
              ),
              _WorkPhotos(workerId: worker.id),
              const SizedBox(height: AppSpacing.xl),
              AppButton(
                label: l10n.reportOrBlock,
                kind: AppButtonKind.text,
                icon: Icons.flag_outlined,
                onPressed: onReport,
              ),
            ],
          ),
        ),
        ContactBar(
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
      ],
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.worker, required this.services});

  final ListedWorker worker;
  final String services;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final TextStyle? muted = text.bodyMedium?.copyWith(
      color: AppColors.inkMuted,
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
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.input),
            child: SizedBox.square(
              dimension: 104,
              child: AppPhoto(
                path: worker.photoPath,
                semanticLabel: worker.displayName,
                icon: Icons.person_outline,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.screen),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(worker.displayName, style: text.titleLarge),
                Text(services, style: text.bodyLarge),
                if (worker.isVerified)
                  InkWell(
                    onTap: () => unawaited(_explain(context)),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                      child: VerifiedBadge(),
                    ),
                  ),
                RatingLabel(
                  rating: worker.rating.average,
                  count: worker.rating.count,
                ),
                Text(
                  <String>[
                    worker.areaName.resolve(language),
                    ?distance,
                  ].where((String part) => part.isNotEmpty).join(' · '),
                  style: muted,
                ),
                Text(availabilityText(context, worker), style: muted),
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

class _Facts extends StatelessWidget {
  const _Facts({required this.title, required this.facts, this.note});

  final String title;
  final String? note;
  final List<(String, String)> facts;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final String? note = this.note;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: text.titleMedium),
          if (note != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(note, style: text.bodyLarge),
          ],
          for (final (String label, String value) in facts) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            Text(
              label,
              style: text.bodyMedium?.copyWith(color: AppColors.inkMuted),
            ),
            Text(value, style: text.bodyLarge),
          ],
        ],
      ),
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
        const SizedBox(height: AppSpacing.xl),
        Text(l10n.findPhotos, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: AppSpacing.md),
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
