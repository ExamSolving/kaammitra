import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/utils/rating_totals.dart';
import 'package:kaammitra_mobile/features/reviews/presentation/widgets/stars.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The average, and how many people gave which rating.
class RatingSummary extends StatelessWidget {
  const RatingSummary({required this.totals, super.key});

  final RatingTotals totals;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    return AppCard(
      child: Row(
        children: <Widget>[
          Column(
            children: <Widget>[
              Text(
                totals.average.toStringAsFixed(1),
                style: text.headlineMedium?.copyWith(
                  fontSize: 38,
                  height: 44 / 38,
                ),
              ),
              Stars(count: totals.average.round(), size: 16),
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.reviewCount(totals.count),
                style: text.bodyMedium?.copyWith(
                  color: context.palette.inkMuted,
                ),
              ),
            ],
          ),
          const SizedBox(width: AppSpacing.xl),
          Expanded(
            child: Column(
              children: <Widget>[
                for (int stars = 5; stars >= 1; stars--)
                  _Bar(
                    stars: stars,
                    count: totals.byStars[stars] ?? 0,
                    all: totals.count,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.stars, required this.count, required this.all});

  final int stars;
  final int count;
  final int all;

  @override
  Widget build(BuildContext context) {
    final TextStyle? style = Theme.of(context).textTheme.bodyMedium;
    return Semantics(
      label: '${AppLocalizations.of(context).starsOf(stars)}: $count',
      excludeSemantics: true,
      child: Row(
        children: <Widget>[
          SizedBox(width: 14, child: Text('$stars', style: style)),
          const Icon(Icons.star_rounded, size: 14, color: AppColors.amber),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.input),
              child: LinearProgressIndicator(
                value: all == 0 ? 0 : count / all,
                minHeight: 7,
                color: AppColors.amber,
                backgroundColor: context.palette.border,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          SizedBox(
            width: 28,
            child: Text('$count', style: style, textAlign: TextAlign.end),
          ),
        ],
      ),
    );
  }
}
