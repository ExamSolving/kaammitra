import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_text_field.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/firebase/backend_client.dart';
import 'package:kaammitra_mobile/core/utils/contact_details.dart';
import 'package:kaammitra_mobile/features/reviews/application/review_providers.dart';
import 'package:kaammitra_mobile/features/reviews/domain/entities/review.dart';
import 'package:kaammitra_mobile/features/reviews/presentation/review_texts.dart';
import 'package:kaammitra_mobile/features/reviews/presentation/widgets/stars.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Writes a review, or changes it once.
class ReviewFormScreen extends ConsumerWidget {
  const ReviewFormScreen({
    required this.bookingId,
    required this.stars,
    required this.onDone,
    super.key,
  });

  final String bookingId;

  /// Null to change the review that exists already.
  final int? stars;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final int? stars = this.stars;
    final AsyncValue<Review?>? saved = stars == null
        ? ref.watch(writtenReviewProvider(bookingId))
        : null;
    final Review? earlier = saved?.value;
    return Scaffold(
      appBar: BrandAppBar(title: l10n.reviewTitle, onBack: onDone),
      body: stars != null || earlier != null
          ? _Form(
              bookingId: bookingId,
              stars: earlier?.stars ?? stars ?? 0,
              tags: earlier?.tags ?? const <ReviewTag>[],
              comment: earlier?.comment ?? '',
              isChange: earlier != null,
              onDone: onDone,
            )
          : saved?.isLoading ?? false
          ? const Padding(
              padding: EdgeInsets.all(AppSpacing.screen),
              child: SkeletonGroup(child: Skeleton(height: 200)),
            )
          : MessageView(
              icon: Icons.star_border,
              message: l10n.enquiryMissing,
              actionLabel: l10n.actionBack,
              onAction: onDone,
            ),
    );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({
    required this.bookingId,
    required this.stars,
    required this.tags,
    required this.comment,
    required this.isChange,
    required this.onDone,
  });

  final String bookingId;
  final int stars;
  final List<ReviewTag> tags;
  final String comment;
  final bool isChange;
  final VoidCallback onDone;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final TextEditingController _comment = TextEditingController(
    text: widget.comment,
  );
  late int _stars = widget.stars.clamp(1, 5);
  late final Set<ReviewTag> _tags = widget.tags.toSet();
  bool _isBusy = false;

  /// The last sent content and its request ID.
  (String, String)? _attempt;
  String? _commentError;
  Object? _failure;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (hasContactDetails(_comment.text)) {
      setState(() => _commentError = l10n.workerAboutError);
      return;
    }
    // Sending the same again after a lost connection must not count as the
    // one change of a review, so it keeps its ID.
    final String content = '$_stars $_tags ${_comment.text}';
    final (String, String) attempt = _attempt?.$1 == content
        ? _attempt!
        : (content, newRequestId());
    _attempt = attempt;
    setState(() {
      _isBusy = true;
      _commentError = null;
      _failure = null;
    });
    try {
      final ReviewStatus status = await ref
          .read(reviewRepositoryProvider)
          .submit(
            ReviewDraft(
              bookingId: widget.bookingId,
              stars: _stars,
              tags: _tags.toList(),
              comment: _comment.text,
            ),
            requestId: attempt.$2,
          );
      if (mounted) {
        showNotice(
          context,
          status == ReviewStatus.held ? l10n.reviewHeld : l10n.reviewSaved,
        );
        widget.onDone();
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _failure = error;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final Object? failure = _failure;
    return PageBody(
      bottom: AppButton(
        label: l10n.reviewSend,
        isLoading: _isBusy,
        onPressed: () => unawaited(_send()),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.xs,
          AppSpacing.screen,
          AppSpacing.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            FormSection(
              children: <Widget>[
                Center(
                  child: Text(
                    l10n.reviewAsk,
                    style: text.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                StarPicker(
                  count: _stars,
                  onChanged: (int stars) => setState(() {
                    _stars = stars;
                    // Labels that do not fit the new rating disappear.
                    _tags.retainAll(ReviewTag.forStars(stars));
                  }),
                ),
                Center(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      starsText(l10n, _stars),
                      style: text.titleMedium,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Center(
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: <Widget>[
                      for (final ReviewTag tag in ReviewTag.forStars(_stars))
                        FilterChip(
                          label: Text(tagText(l10n, tag)),
                          selected: _tags.contains(tag),
                          onSelected: (bool isOn) => setState(
                            () => isOn ? _tags.add(tag) : _tags.remove(tag),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            FormSection(
              children: <Widget>[
                AppTextField(
                  label: l10n.reviewComment,
                  helper: l10n.reviewCommentHelper,
                  controller: _comment,
                  maxLines: 4,
                  maxLength: ReviewRules.maxComment,
                  error: _commentError,
                ),
              ],
            ),
            NoticeBox(
              icon: Icons.public,
              tone: NoticeTone.neutral,
              message: widget.isChange
                  ? l10n.reviewLastChange
                  : l10n.reviewPublic,
            ),
            if (failure != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.md),
                child: FieldError(reviewFailureMessage(l10n, failure)),
              ),
          ],
        ),
      ),
    );
  }
}
