import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_text_field.dart';
import 'package:kaammitra_mobile/core/utils/contact_details.dart';
import 'package:kaammitra_mobile/features/reviews/application/review_providers.dart';
import 'package:kaammitra_mobile/features/reviews/domain/entities/review.dart';
import 'package:kaammitra_mobile/features/reviews/presentation/review_texts.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The worker's one answer. True when it was sent.
Future<bool> showReplySheet(BuildContext context, String reviewId) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (BuildContext context) => _ReplySheet(reviewId: reviewId),
    ) ??
    false;

class _ReplySheet extends ConsumerStatefulWidget {
  const _ReplySheet({required this.reviewId});

  final String reviewId;

  @override
  ConsumerState<_ReplySheet> createState() => _ReplySheetState();
}

class _ReplySheetState extends ConsumerState<_ReplySheet> {
  final TextEditingController _text = TextEditingController();
  bool _isBusy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_text.text.trim().length < 2 || hasContactDetails(_text.text)) {
      setState(
        () => _error = _text.text.trim().length < 2
            ? l10n.reviewReplyEmpty
            : l10n.workerAboutError,
      );
      return;
    }
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      await ref
          .read(reviewRepositoryProvider)
          .reply(widget.reviewId, _text.text);
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _error = reviewFailureMessage(l10n, error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screen,
        0,
        AppSpacing.screen,
        AppSpacing.xl + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        children: <Widget>[
          AppTextField(
            label: l10n.reviewReplyLabel,
            helper: l10n.reviewReplyHelper,
            controller: _text,
            maxLines: 3,
            maxLength: ReviewRules.maxReply,
            error: _error,
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: l10n.reviewReplySend,
            isLoading: _isBusy,
            onPressed: () => unawaited(_send()),
          ),
        ],
      ),
    );
  }
}
