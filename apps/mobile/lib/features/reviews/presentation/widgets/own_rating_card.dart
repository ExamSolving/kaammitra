import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/trust_labels.dart';
import 'package:kaammitra_mobile/core/utils/rating_totals.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Leads a worker to the own reviews. Hidden while there are none.
class OwnRatingCard extends StatelessWidget {
  const OwnRatingCard({required this.totals, required this.onOpen, super.key});

  final RatingTotals totals;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => totals.count == 0
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: AppCard(
            onTap: onOpen,
            child: Row(
              children: <Widget>[
                IconBadge(
                  icon: Icons.star_rounded,
                  size: 46,
                  color: AppColors.amber,
                  background: context.palette.warningSoft,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        AppLocalizations.of(context).reviewsOwn,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      RatingLabel(rating: totals.average, count: totals.count),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: context.palette.inkMuted),
              ],
            ),
          ),
        );
}
