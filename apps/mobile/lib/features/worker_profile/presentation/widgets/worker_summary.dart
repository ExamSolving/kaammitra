import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_photo.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/worker_labels.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// How customers will see the worker.
class WorkerSummary extends ConsumerWidget {
  const WorkerSummary({required this.profile, super.key});

  final WorkerProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final String language = Localizations.localeOf(context).languageCode;
    final int? years = profile.experienceYears;
    final ServiceArea? area = ref.watch(
      areaByIdProvider(profile.homeAreaId ?? ''),
    );

    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.input),
            child: SizedBox.square(
              dimension: 80,
              child: AppPhoto(
                path: profile.photoPath,
                semanticLabel: l10n.photoOwnTitle,
                icon: Icons.person_outline,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.screen),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(profile.displayName, style: text.titleLarge),
                Text(
                  serviceNames(ref, profile.serviceIds, language),
                  style: text.bodyLarge,
                ),
                Text(
                  <String>[
                    if (years != null) l10n.workerExperience(years),
                    ?area?.name.resolve(language),
                  ].join(' · '),
                  style: text.bodyMedium?.copyWith(color: AppColors.inkMuted),
                ),
                Text(
                  '${l10n.workerStartingPrice}: '
                  '${priceText(l10n, profile.startingPricePaise)}',
                  style: text.bodyMedium?.copyWith(color: AppColors.inkMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Names in the order the worker chose, main service first.
String serviceNames(WidgetRef ref, List<String> ids, String language) {
  final List<ServiceCategory> services =
      ref.watch(activeServicesProvider).value ?? const <ServiceCategory>[];
  return <String>[
    for (final String id in ids)
      for (final ServiceCategory service in services)
        if (service.id == id) service.name.resolve(language),
  ].join(', ');
}
