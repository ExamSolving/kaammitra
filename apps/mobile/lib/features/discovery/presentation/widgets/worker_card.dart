import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_photo.dart';
import 'package:kaammitra_mobile/core/design/widgets/trust_labels.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/application/selected_area_controller.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/discovery/presentation/worker_texts.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// A worker in a list: enough to choose, one tap for more.
class WorkerCard extends ConsumerWidget {
  const WorkerCard({required this.worker, required this.onTap, super.key});

  final ListedWorker worker;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final TextStyle? muted = text.bodyMedium?.copyWith(
      color: AppColors.inkMuted,
    );
    final String language = Localizations.localeOf(context).languageCode;
    final List<ServiceCategory> services =
        ref.watch(activeServicesProvider).value ?? const <ServiceCategory>[];
    final String? distance = distanceText(
      l10n,
      worker,
      ref.watch(selectedAreaProvider)?.centroid,
    );
    final bool isAvailable =
        worker.availabilityAt(DateTime.now()) == WorkerAvailability.available;

    return Semantics(
      button: true,
      child: AppCard(
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.input),
              child: SizedBox.square(
                dimension: 72,
                child: ExcludeSemantics(
                  child: AppPhoto(
                    path: worker.thumbPath,
                    semanticLabel: worker.displayName,
                    icon: Icons.person_outline,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: AppSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(worker.displayName, style: text.titleMedium),
                      if (worker.isVerified) const VerifiedBadge(),
                    ],
                  ),
                  Text(
                    serviceNamesOf(worker, services, language),
                    style: muted,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.md,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      RatingLabel(
                        rating: worker.rating.average,
                        count: worker.rating.count,
                      ),
                      if (distance != null) Text(distance, style: muted),
                    ],
                  ),
                  Wrap(
                    spacing: AppSpacing.md,
                    children: <Widget>[
                      Text(
                        priceFrom(l10n, worker),
                        style: text.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        availabilityText(context, worker),
                        style: text.bodyMedium?.copyWith(
                          color: isAvailable
                              ? AppColors.success
                              : AppColors.warningText,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
