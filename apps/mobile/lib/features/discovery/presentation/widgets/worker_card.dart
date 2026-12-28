import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_avatar.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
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
      color: context.palette.inkMuted,
    );
    final String language = Localizations.localeOf(context).languageCode;
    final List<ServiceCategory> services =
        ref.watch(activeServicesProvider).value ?? const <ServiceCategory>[];
    final String? distance = distanceText(
      l10n,
      worker,
      ref.watch(selectedAreaProvider)?.centroid,
    );
    final int? years = worker.experienceYears;

    return Semantics(
      button: true,
      child: AppCard(
        onTap: onTap,
        padding: EdgeInsets.zero,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  ExcludeSemantics(
                    child: AppAvatar(
                      name: worker.displayName,
                      photoPath: worker.thumbPath,
                      size: 76,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                worker.displayName,
                                style: text.titleMedium,
                              ),
                            ),
                            if (worker.isVerified)
                              Padding(
                                padding: const EdgeInsets.only(left: 5),
                                child: Icon(
                                  Icons.verified,
                                  size: 18,
                                  color: context.palette.primary,
                                  semanticLabel: l10n.verifiedBadge,
                                ),
                              ),
                          ],
                        ),
                        Text(
                          <String>[
                            serviceNamesOf(worker, services, language),
                            if (years != null) l10n.workerExperience(years),
                          ].where((String part) => part.isNotEmpty).join(' · '),
                          style: muted,
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: AppSpacing.md,
                          runSpacing: AppSpacing.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            RatingLabel(
                              rating: worker.rating.average,
                              count: worker.rating.count,
                            ),
                            if (distance != null)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(
                                    Icons.location_on_outlined,
                                    size: 16,
                                    color: context.palette.inkMuted,
                                  ),
                                  const SizedBox(width: 3),
                                  Flexible(child: Text(distance, style: muted)),
                                ],
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(indent: 14, endIndent: 14),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, AppSpacing.md),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Flexible(
                    child: Text(
                      priceFrom(l10n, worker),
                      style: text.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(child: AvailabilityPill(worker: worker)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Free, busy or away, with a dot in the matching colour.
class AvailabilityPill extends StatelessWidget {
  const AvailabilityPill({required this.worker, super.key});

  final ListedWorker worker;

  @override
  Widget build(BuildContext context) {
    final bool isAvailable =
        worker.availabilityAt(DateTime.now()) == WorkerAvailability.available;
    return StatusPill(
      label: availabilityText(context, worker),
      icon: isAvailable ? Icons.check_circle : Icons.schedule,
      color: isAvailable
          ? context.palette.success
          : context.palette.warningText,
      background: isAvailable
          ? context.palette.successSoft
          : context.palette.warningSoft,
    );
  }
}
