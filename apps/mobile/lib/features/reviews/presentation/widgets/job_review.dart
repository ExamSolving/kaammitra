import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/features/reviews/application/review_providers.dart';
import 'package:kaammitra_mobile/features/reviews/domain/entities/review.dart';
import 'package:kaammitra_mobile/features/reviews/presentation/review_texts.dart';
import 'package:kaammitra_mobile/features/reviews/presentation/widgets/review_card.dart';
import 'package:kaammitra_mobile/features/reviews/presentation/widgets/stars.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// On the page of finished work: asks the customer, or shows the own review.
class JobReview extends StatelessWidget {
  const JobReview({
    required this.reviewId,
    required this.completedAt,
    required this.onWrite,
    super.key,
  });

  /// Null while there is no review.
  final String? reviewId;
  final DateTime? completedAt;

  /// Opens the form with the chosen stars, or with null to change the review.
  final ValueChanged<int?> onWrite;

  @override
  Widget build(BuildContext context) {
    final String? id = reviewId;
    if (id != null) {
      return _OwnReview(id: id, onChange: () => onWrite(null));
    }
    final DateTime? end = completedAt;
    if (end == null ||
        DateTime.now().difference(end).inDays >= ReviewRules.daysToReview) {
      return const SizedBox.shrink();
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppCard(
        child: Column(
          children: <Widget>[
            Text(
              l10n.reviewAsk,
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            StarPicker(count: 0, onChanged: onWrite),
          ],
        ),
      ),
    );
  }
}

class _OwnReview extends ConsumerWidget {
  const _OwnReview({required this.id, required this.onChange});

  final String id;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Review? review = ref.watch(writtenReviewProvider(id)).value;
    if (review == null) {
      return const SizedBox.shrink();
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? note = switch (review.status) {
      ReviewStatus.published => null,
      ReviewStatus.held => l10n.reviewHeld,
      ReviewStatus.removed => l10n.reviewRemoved(
        removeText(l10n, review.removeReason),
      ),
    };
    final bool canEdit = review.canEditAt(DateTime.now());
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: ReviewCard(
        review: review,
        title: l10n.reviewOwn,
        footer: note == null && !canEdit
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (note != null)
                    Text(
                      note,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: context.palette.warningText,
                      ),
                    ),
                  if (canEdit)
                    AppButton(
                      label: l10n.reviewChange,
                      kind: AppButtonKind.text,
                      isExpanded: false,
                      onPressed: onChange,
                    ),
                ],
              ),
      ),
    );
  }
}
