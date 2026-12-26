import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/utils/rating_totals.dart';
import 'package:kaammitra_mobile/features/reviews/application/review_providers.dart';
import 'package:kaammitra_mobile/features/reviews/domain/entities/review.dart';
import 'package:kaammitra_mobile/features/reviews/presentation/widgets/rating_summary.dart';
import 'package:kaammitra_mobile/features/reviews/presentation/widgets/review_card.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The rating and the newest reviews, for the page of a worker. Hidden while
/// there are none.
class WorkerReviews extends ConsumerWidget {
  const WorkerReviews({
    required this.workerId,
    required this.totals,
    required this.onOpenAll,
    super.key,
  });

  final String workerId;
  final RatingTotals totals;
  final VoidCallback onOpenAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (totals.count == 0) {
      return const SizedBox.shrink();
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<Review> latest =
        ref.watch(latestReviewsProvider(workerId)).value ?? const <Review>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SizedBox(height: AppSpacing.xl),
        Text(l10n.reviewsTitle, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: AppSpacing.md),
        RatingSummary(totals: totals),
        for (final Review review in latest)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: ReviewCard(review: review),
          ),
        const SizedBox(height: AppSpacing.sm),
        AppButton(
          label: l10n.reviewsAll,
          kind: AppButtonKind.text,
          onPressed: onOpenAll,
        ),
      ],
    );
  }
}
