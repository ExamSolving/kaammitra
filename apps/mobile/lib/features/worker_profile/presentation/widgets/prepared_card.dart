import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_avatar.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/prepared_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/worker_summary.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Offers the profile that staff prepared for this phone number.
class PreparedCard extends ConsumerStatefulWidget {
  const PreparedCard({required this.prepared, super.key});

  final PreparedProfile prepared;

  @override
  ConsumerState<PreparedCard> createState() => _PreparedCardState();
}

class _PreparedCardState extends ConsumerState<PreparedCard> {
  bool _isBusy = false;

  /// The screen changes by itself as soon as the profile exists.
  Future<void> _claim() async {
    setState(() => _isBusy = true);
    try {
      await ref.read(workerRepositoryProvider).claimPrepared();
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
    final String language = Localizations.localeOf(context).languageCode;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.screen),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l10n.workerPreparedTitle, style: text.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(l10n.workerPreparedBody, style: text.bodyLarge),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                AppAvatar(name: widget.prepared.displayName, size: 52),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(widget.prepared.displayName, style: text.titleLarge),
                      Text(
                        serviceNames(ref, widget.prepared.serviceIds, language),
                        style: text.bodyLarge?.copyWith(
                          color: context.palette.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: l10n.workerPreparedUse,
              isLoading: _isBusy,
              onPressed: () => unawaited(_claim()),
            ),
          ],
        ),
      ),
    );
  }
}
