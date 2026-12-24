import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_review.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/worker_labels.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Why the profile is hidden, until when, and what the worker can do.
class SuspensionCard extends ConsumerStatefulWidget {
  const SuspensionCard({
    required this.review,
    required this.onAppeal,
    super.key,
  });

  final WorkerReview review;
  final VoidCallback onAppeal;

  @override
  ConsumerState<SuspensionCard> createState() => _SuspensionCardState();
}

class _SuspensionCardState extends ConsumerState<SuspensionCard> {
  bool _isBusy = false;

  Future<void> _return() async {
    setState(() => _isBusy = true);
    try {
      await ref.read(workerRepositoryProvider).setPaused(isPaused: false);
    } on Object catch (error) {
      if (mounted) {
        showNotice(
          context,
          failureMessage(AppLocalizations.of(context), error),
        );
      }
    }
    if (mounted) {
      setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final WorkerReview review = widget.review;
    final DateTime? until = review.suspendedUntil;
    final bool hasServed = review.hasServed(DateTime.now());
    final String? answer = answerText(l10n, review);

    final String next = hasServed
        ? l10n.workerServed
        : switch (review.appeal) {
            Appeal.open => l10n.workerAppealOpen,
            Appeal.refused => l10n.workerAppealRefused,
            null when until != null => l10n.workerSuspendedUntil(
              MaterialLocalizations.of(context).formatMediumDate(until),
            ),
            null => l10n.workerSuspendedOpen,
          };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.pause_circle_outline, color: AppColors.error),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(l10n.workerBlockedTitle, style: text.titleMedium),
              ),
            ],
          ),
          if (answer != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(answer, style: text.bodyLarge),
          ],
          const SizedBox(height: AppSpacing.sm),
          Text(next, style: text.bodyLarge),
          if (hasServed) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: l10n.workerResume,
              isLoading: _isBusy,
              onPressed: () => unawaited(_return()),
            ),
          ] else if (review.canAppeal(DateTime.now())) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: l10n.workerAppeal,
              kind: AppButtonKind.secondary,
              onPressed: widget.onAppeal,
            ),
          ],
        ],
      ),
    );
  }
}
