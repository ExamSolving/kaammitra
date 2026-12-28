import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/support/application/support_providers.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/account_deletion.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Says when the account will be deleted, and how to keep it. Hidden while
/// nothing is planned.
class DeletionCard extends ConsumerStatefulWidget {
  const DeletionCard({super.key});

  @override
  ConsumerState<DeletionCard> createState() => _DeletionCardState();
}

class _DeletionCardState extends ConsumerState<DeletionCard> {
  bool _isBusy = false;

  Future<void> _cancel() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    setState(() => _isBusy = true);
    String notice = l10n.deleteCancelled;
    try {
      await ref.read(supportRepositoryProvider).cancelDeletion();
    } on Object catch (error) {
      notice = failureMessage(l10n, error);
    }
    if (mounted) {
      setState(() => _isBusy = false);
      showNotice(context, notice);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AccountDeletion? deletion = ref.watch(accountDeletionProvider).value;
    if (deletion == null) {
      return const SizedBox.shrink();
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppCard(
        borderColor: context.palette.error,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              l10n.deletePlanned(
                MaterialLocalizations.of(
                  context,
                ).formatMediumDate(deletion.scheduledFor.toLocal()),
              ),
              style: text.titleMedium?.copyWith(color: context.palette.error),
            ),
            if (deletion.waitsForJobs) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.deleteWaitsForJobs, style: text.bodyLarge),
            ],
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: l10n.deleteKeep,
              isLoading: _isBusy,
              onPressed: () => unawaited(_cancel()),
            ),
          ],
        ),
      ),
    );
  }
}
