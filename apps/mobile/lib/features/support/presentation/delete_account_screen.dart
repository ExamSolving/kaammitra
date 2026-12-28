import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/support/application/support_providers.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/account_deletion.dart';
import 'package:kaammitra_mobile/features/support/presentation/widgets/deletion_card.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Explains what is deleted and what stays, and starts the waiting time.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({required this.onBack, super.key});

  final VoidCallback onBack;

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  bool _isBusy = false;
  Object? _failure;

  Future<void> _request() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool isSure = await showConfirmDialog(
      context,
      title: l10n.deleteConfirmTitle,
      body: l10n.deleteWait(AccountDeletion.waitDays),
      confirmLabel: l10n.deleteAccount,
      isDestructive: true,
    );
    if (!isSure || !mounted) {
      return;
    }
    setState(() {
      _isBusy = true;
      _failure = null;
    });
    Object? failure;
    try {
      await ref.read(supportRepositoryProvider).requestDeletion();
    } on Object catch (error) {
      failure = error;
    }
    if (mounted) {
      setState(() {
        _isBusy = false;
        _failure = failure;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final AsyncValue<AccountDeletion?> state = ref.watch(
      accountDeletionProvider,
    );
    final Object? failure = _failure;
    return Scaffold(
      appBar: BrandAppBar(title: l10n.deleteAccount, onBack: widget.onBack),
      body: PageScroll(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.xs,
          AppSpacing.screen,
          AppSpacing.xl,
        ),
        children: <Widget>[
          const DeletionCard(),
          for (final (String title, String body) in <(String, String)>[
            (l10n.deleteGoneTitle, l10n.deleteGoneBody),
            (l10n.deleteStaysTitle, l10n.deleteStaysBody),
            (l10n.deleteJobsTitle, l10n.deleteJobsBody),
          ])
            FormSection(
              title: title,
              children: <Widget>[
                Text(
                  body,
                  style: text.bodyLarge?.copyWith(
                    color: context.palette.inkMuted,
                  ),
                ),
              ],
            ),
          if (failure != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: FieldError(failureMessage(l10n, failure)),
            ),
          // Hidden while loading, so nobody asks twice.
          if (!state.isLoading && state.value == null)
            AppButton(
              label: l10n.deleteAccount,
              kind: AppButtonKind.destructive,
              isLoading: _isBusy,
              onPressed: () => unawaited(_request()),
            ),
        ],
      ),
    );
  }
}
