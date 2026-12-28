import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/core/design/widgets/load_error_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/core/utils/rating_totals.dart';
import 'package:kaammitra_mobile/features/reviews/application/review_providers.dart';
import 'package:kaammitra_mobile/features/reviews/domain/entities/review.dart';
import 'package:kaammitra_mobile/features/reviews/presentation/widgets/rating_summary.dart';
import 'package:kaammitra_mobile/features/reviews/presentation/widgets/reply_sheet.dart';
import 'package:kaammitra_mobile/features/reviews/presentation/widgets/review_card.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// All reviews of a worker, also by number of stars.
class ReviewList extends ConsumerStatefulWidget {
  const ReviewList({
    required this.workerId,
    required this.totals,
    required this.onReport,
    this.isOwn = false,
    super.key,
  });

  final String workerId;
  final RatingTotals totals;

  /// Tells the team about one review.
  final ValueChanged<String> onReport;

  /// The worker reads the own reviews and may answer.
  final bool isOwn;

  @override
  ConsumerState<ReviewList> createState() => _ReviewListState();
}

class _ReviewListState extends ConsumerState<ReviewList> {
  int? _stars;

  Future<void> _reply(Review review) async {
    if (await showReplySheet(context, review.id) && mounted) {
      ref.invalidate(reviewListProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (widget.totals.count == 0) {
      return MessageView(
        icon: Icons.star_border,
        message: widget.isOwn ? l10n.reviewsNoneOwn : l10n.ratingNone,
      );
    }
    final provider = reviewListProvider((
      workerId: widget.workerId,
      stars: _stars,
    ));
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.xs,
        AppSpacing.screen,
        AppSpacing.xl,
      ),
      children: <Widget>[
        RatingSummary(totals: widget.totals),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: <Widget>[
            ChoiceChip(
              label: Text(l10n.reviewsFilterAll),
              selected: _stars == null,
              onSelected: (_) => setState(() => _stars = null),
            ),
            for (int stars = 5; stars >= 1; stars--)
              if ((widget.totals.byStars[stars] ?? 0) > 0)
                ChoiceChip(
                  label: Text('$stars ★'),
                  tooltip: l10n.starsOf(stars),
                  selected: _stars == stars,
                  onSelected: (_) => setState(() => _stars = stars),
                ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        ...ref
            .watch(provider)
            .when(
              skipLoadingOnReload: true,
              loading: () => const <Widget>[
                SkeletonGroup(child: Skeleton(height: 140)),
              ],
              error: (Object error, StackTrace stack) => <Widget>[
                LoadErrorView(
                  message: failureMessage(l10n, error),
                  actionLabel: l10n.actionRetry,
                  onAction: () => ref.invalidate(provider),
                ),
              ],
              data: (LoadedReviews loaded) => <Widget>[
                for (final Review review in loaded.reviews)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: ReviewCard(
                      review: review,
                      footer: Wrap(
                        spacing: AppSpacing.sm,
                        children: <Widget>[
                          if (widget.isOwn && review.canReply)
                            AppButton(
                              label: l10n.reviewReply,
                              kind: AppButtonKind.text,
                              isExpanded: false,
                              onPressed: () => unawaited(_reply(review)),
                            ),
                          AppButton(
                            label: l10n.reportReviewTitle,
                            kind: AppButtonKind.text,
                            isExpanded: false,
                            onPressed: () => widget.onReport(review.id),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (loaded.failure case final Object failure)
                  FieldError(failureMessage(l10n, failure)),
                if (loaded.next != null)
                  AppButton(
                    label: l10n.findMore,
                    kind: AppButtonKind.secondary,
                    isLoading: loaded.isLoadingMore,
                    onPressed: () =>
                        unawaited(ref.read(provider.notifier).loadMore()),
                  ),
              ],
            ),
      ],
    );
  }
}
