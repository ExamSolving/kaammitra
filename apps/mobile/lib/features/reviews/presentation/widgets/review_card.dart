import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_avatar.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/core/localization/former_user.dart';
import 'package:kaammitra_mobile/features/reviews/domain/entities/review.dart';
import 'package:kaammitra_mobile/features/reviews/presentation/review_texts.dart';
import 'package:kaammitra_mobile/features/reviews/presentation/widgets/stars.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Stars, words and the worker's answer.
class ReviewCard extends StatelessWidget {
  const ReviewCard({required this.review, this.title, this.footer, super.key});

  final Review review;

  /// Replaces the name of the customer.
  final String? title;

  /// A state or a button below the review.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final TextStyle? muted = text.bodyMedium?.copyWith(
      color: context.palette.inkMuted,
    );
    final String name = nameOrFormer(l10n, review.customerName);
    final String? reply = review.reply;
    final Widget? footer = this.footer;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              AppAvatar(name: name, size: 42, isRound: true),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title ?? name, style: text.titleMedium),
                    Wrap(
                      spacing: AppSpacing.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Stars(count: review.stars, size: 16),
                        Text(
                          MaterialLocalizations.of(
                            context,
                          ).formatMediumDate(review.createdAt.toLocal()),
                          style: muted,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (review.tags.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final ReviewTag tag in review.tags)
                  StatusPill(
                    label: tagText(l10n, tag),
                    color: tag.isGood
                        ? context.palette.success
                        : context.palette.warningText,
                    background: tag.isGood
                        ? context.palette.successSoft
                        : context.palette.warningSoft,
                  ),
              ],
            ),
          ],
          if (review.comment.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            Text(review.comment, style: text.bodyLarge),
          ],
          if (reply != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: AppSpacing.md),
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: context.palette.canvas,
                borderRadius: BorderRadius.circular(AppRadius.input),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(l10n.reviewReplyTitle, style: muted),
                  Text(reply, style: text.bodyLarge),
                ],
              ),
            ),
          if (footer != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            footer,
          ],
        ],
      ),
    );
  }
}
