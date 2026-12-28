import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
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
          const SizedBox(height: AppSpacing.md),
          if (profile.isPaused)
            NoticeBox(
              icon: Icons.visibility_off_outlined,
              tone: NoticeTone.warning,
              message: l10n.workerPaused,
            )
          else ...<Widget>[
            _Choices(
              value: profile.availability,
              onChanged: _isBusy
                  ? null
                  : (Availability value) => unawaited(_set(value)),
            ),
            if (profile.availability == Availability.off && from != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  l10n.workerOffUntilDate(
                    MaterialLocalizations.of(context).formatMediumDate(from),
                  ),
                  style: text.bodyMedium?.copyWith(
                    color: context.palette.inkMuted,
                  ),
                ),
              ),
          ],
          const SizedBox(height: AppSpacing.xs),
          AppButton(
            label: profile.isPaused ? l10n.workerResume : l10n.workerPause,
            icon: profile.isPaused
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            kind: AppButtonKind.text,
            isLoading: _isBusy,
            onPressed: () => unawaited(_togglePause()),
          ),
        ],
      ),
    );
  }
}

/// The three states side by side, each in its own colour when it is on.
class _Choices extends StatelessWidget {
  const _Choices({required this.value, required this.onChanged});

  final Availability value;
  final ValueChanged<Availability>? onChanged;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: <Widget>[
          for (final Availability item in Availability.values)
            Expanded(
              child: switch (item) {
                Availability.available => _choice(
                  context,
                  item,
                  l10n.workerAvailable,
                  Icons.check_circle,
                  context.palette.success,
                  context.palette.successSoft,
                ),
                Availability.busy => _choice(
                  context,
                  item,
                  l10n.workerBusy,
                  Icons.timelapse,
                  context.palette.warningText,
                  context.palette.warningSoft,
                ),
                Availability.off => _choice(
                  context,
                  item,
                  l10n.workerOff,
                  Icons.event_busy_outlined,
                  context.palette.error,
                  context.palette.errorSoft,
                ),
              },
            ),
        ],
      ),
    );
  }

  Widget _choice(
    BuildContext context,
    Availability item,
    String label,
    IconData icon,
    Color color,
    Color background,
  ) {
    final bool isOn = item == value;
    return Semantics(
      button: true,
      selected: isOn,
      child: Material(
        color: isOn ? background : context.palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          side: BorderSide(
            color: isOn ? color : context.palette.border,
            width: isOn ? 1.8 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onChanged == null ? null : () => onChanged?.call(item),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  icon,
                  size: 22,
                  color: isOn ? color : context.palette.borderStrong,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: isOn ? color : context.palette.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
