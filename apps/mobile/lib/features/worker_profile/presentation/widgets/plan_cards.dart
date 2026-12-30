import 'package:kaammitra_mobile/core/config/plan_settings.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/core/utils/money.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// One card for each plan. Prices appear only where plans can be paid.
class PlanCards extends StatelessWidget {
  const PlanCards({
    required this.offers,
    required this.durationDays,
    required this.selectedTier,
    required this.showsPrices,
    required this.onSelected,
    this.currentTier,
    super.key,
  });

  final List<PlanOffer> offers;

  /// Which period of the paid plans to show.
  final int durationDays;
  final String selectedTier;
  final bool showsPrices;

  /// What the worker has now, if that is worth saying.
  final String? currentTier;

  /// Null while something is saved.
  final ValueChanged<PlanOffer>? onSelected;

  /// The periods that can be bought, the shortest first.
  static List<int> durations(List<PlanOffer> offers) => <int>{
    for (final PlanOffer offer in offers)
      if (!offer.isFree) offer.durationDays,
  }.toList()..sort();

  @override
  Widget build(BuildContext context) => Column(
    spacing: AppSpacing.md,
    children: <Widget>[
      for (final PlanOffer offer in offers)
        if (offer.isFree || offer.durationDays == durationDays)
          _PlanCard(
            offer: offer,
            isSelected: offer.tier == selectedTier,
            isCurrent: offer.tier == currentTier,
            showsPrice: showsPrices,
            onTap: onSelected == null ? null : () => onSelected!(offer),
          ),
    ],
  );
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.offer,
    required this.isSelected,
    required this.isCurrent,
    required this.showsPrice,
    required this.onTap,
  });

  final PlanOffer offer;
  final bool isSelected;
  final bool isCurrent;
  final bool showsPrice;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final AppPalette palette = context.palette;
    final PlanLimits limits = offer.limits;
    final List<String> benefits = <String>[
      if (limits.hasAnyServices)
        l10n.planAllServices
      else if (limits.services == 1)
        l10n.planOneService
      else
        l10n.planManyServices(limits.services),
      if (limits.photos == 1)
        l10n.planOnePhoto
      else
        l10n.planManyPhotos(limits.photos),
      if (limits.hasAnyDistance)
        l10n.planAnyDistance
      else
        l10n.planReach(limits.radiusKm),
      if (limits.rankBoost > 0) l10n.planHigher,
    ];

    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        color: isSelected ? palette.orangeSoft : palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(
            color: isSelected ? AppColors.orange : palette.border,
            width: isSelected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.screen),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Text(
                            offer.name.resolve(
                              Localizations.localeOf(context).languageCode,
                            ),
                            style: text.titleLarge,
                          ),
                          if (isCurrent)
                            StatusPill(
                              label: l10n.planCurrent,
                              color: palette.success,
                              background: palette.successSoft,
                            ),
                        ],
                      ),
                    ),
                    if (showsPrice) ...<Widget>[
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          Text(
                            formatPaise(offer.pricePaise),
                            style: text.titleLarge?.copyWith(
                              color: palette.orangeDeep,
                            ),
                          ),
                          if (!offer.isFree)
                            Text(
                              l10n.planDays(offer.durationDays),
                              style: text.bodySmall?.copyWith(
                                color: palette.inkMuted,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: AppSpacing.md),
                    ],
                    Icon(
                      isSelected ? Icons.check_circle : Icons.circle_outlined,
                      color: isSelected
                          ? palette.orangeDeep
                          : palette.inputBorder,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                for (final String benefit in benefits)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.check, size: 18, color: palette.success),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: Text(benefit, style: text.bodyMedium)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
