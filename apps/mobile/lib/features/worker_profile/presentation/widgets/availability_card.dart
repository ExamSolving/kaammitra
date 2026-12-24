import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Available, busy or away. Also hides the profile for a longer break.
class AvailabilityCard extends ConsumerStatefulWidget {
  const AvailabilityCard({required this.profile, super.key});

  final WorkerProfile profile;

  @override
  ConsumerState<AvailabilityCard> createState() => _AvailabilityCardState();
}

class _AvailabilityCardState extends ConsumerState<AvailabilityCard> {
  bool _isBusy = false;

  Future<void> _run(Future<void> Function() change) async {
    setState(() => _isBusy = true);
    String message;
    try {
      await change();
      message = '';
    } on Object catch (error) {
      message = mounted
          ? failureMessage(AppLocalizations.of(context), error)
          : '';
    }
    if (mounted) {
      setState(() => _isBusy = false);
      if (message.isNotEmpty) {
        showNotice(context, message);
      }
    }
  }

  Future<void> _set(Availability value) async {
    DateTime? from;
    if (value == Availability.off) {
      final DateTime today = DateTime.now();
      from = await showDatePicker(
        context: context,
        helpText: AppLocalizations.of(context).workerOffUntil,
        initialDate: today.add(const Duration(days: 1)),
        firstDate: today.add(const Duration(days: 1)),
        lastDate: today.add(const Duration(days: 120)),
      );
      // Closing the calendar means: no change.
      if (from == null || !mounted) {
        return;
      }
    }
    await _run(
      () => ref
          .read(workerRepositoryProvider)
          .setAvailability(value, availableFrom: from),
    );
  }

  Future<void> _togglePause() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool isPaused = widget.profile.isPaused;
    if (!isPaused &&
        !await showConfirmDialog(
          context,
          title: l10n.workerPauseTitle,
          body: l10n.workerPauseBody,
          confirmLabel: l10n.workerPause,
        )) {
      return;
    }
    if (mounted) {
      await _run(
        () => ref.read(workerRepositoryProvider).setPaused(isPaused: !isPaused),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final WorkerProfile profile = widget.profile;
    final DateTime? from = profile.availableFrom;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l10n.workerAvailability, style: text.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          if (profile.isPaused)
            Text(
              l10n.workerPaused,
              style: text.bodyLarge?.copyWith(color: AppColors.warningText),
            )
          else ...<Widget>[
            Wrap(
              spacing: AppSpacing.sm,
              children: <Widget>[
                for (final Availability value in Availability.values)
                  ChoiceChip(
                    label: Text(switch (value) {
                      Availability.available => l10n.workerAvailable,
                      Availability.busy => l10n.workerBusy,
                      Availability.off => l10n.workerOff,
                    }),
                    selected: value == profile.availability,
                    onSelected: _isBusy
                        ? null
                        : (bool _) => unawaited(_set(value)),
                  ),
              ],
            ),
            if (profile.availability == Availability.off && from != null)
              Text(
                l10n.workerOffUntilDate(
                  MaterialLocalizations.of(context).formatMediumDate(from),
                ),
                style: text.bodyMedium?.copyWith(color: AppColors.inkMuted),
              ),
          ],
          AppButton(
            label: profile.isPaused ? l10n.workerResume : l10n.workerPause,
            kind: AppButtonKind.text,
            isLoading: _isBusy,
            onPressed: () => unawaited(_togglePause()),
          ),
        ],
      ),
    );
  }
}
