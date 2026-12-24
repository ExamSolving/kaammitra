import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/features/jobs/application/job_providers.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/domain/repositories/job_repository.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/job_texts.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// What can be done with an open enquiry. The page itself shows the result,
/// because it follows the saved state.
class EnquiryActions extends ConsumerStatefulWidget {
  const EnquiryActions({
    required this.enquiry,
    required this.isWorker,
    super.key,
  });

  final Enquiry enquiry;
  final bool isWorker;

  @override
  ConsumerState<EnquiryActions> createState() => _EnquiryActionsState();
}

class _EnquiryActionsState extends ConsumerState<EnquiryActions> {
  bool _isBusy = false;

  Future<void> _run(Future<void> Function(JobRepository jobs) action) async {
    setState(() => _isBusy = true);
    Object? failure;
    try {
      await action(ref.read(jobRepositoryProvider));
    } on Object catch (error) {
      failure = error;
    }
    if (!mounted) {
      return;
    }
    setState(() => _isBusy = false);
    if (failure != null) {
      showNotice(
        context,
        enquiryFailureMessage(AppLocalizations.of(context), failure),
      );
    }
  }

  Future<void> _accept() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool isConfirmed = await showConfirmDialog(
      context,
      title: l10n.enquiryAcceptTitle,
      body: l10n.enquiryAcceptBody,
      confirmLabel: l10n.enquiryAccept,
    );
    if (isConfirmed && mounted) {
      await _run((JobRepository jobs) => jobs.accept(widget.enquiry.id));
    }
  }

  Future<void> _decline() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final DeclineReason? reason = await showOptionSheet<DeclineReason>(
      context,
      title: l10n.enquiryDeclineTitle,
      options: <SheetOption<DeclineReason>>[
        for (final DeclineReason reason in DeclineReason.values)
          SheetOption<DeclineReason>(
            value: reason,
            label: declineText(l10n, reason),
          ),
      ],
    );
    if (reason != null && mounted) {
      await _run(
        (JobRepository jobs) => jobs.decline(widget.enquiry.id, reason),
      );
    }
  }

  Future<void> _cancel() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final CancelReason? reason = await showOptionSheet<CancelReason>(
      context,
      title: l10n.enquiryCancelTitle,
      options: <SheetOption<CancelReason>>[
        for (final CancelReason reason in CancelReason.values)
          SheetOption<CancelReason>(
            value: reason,
            label: cancelText(l10n, reason),
          ),
      ],
    );
    if (reason != null && mounted) {
      await _run(
        (JobRepository jobs) => jobs.cancel(widget.enquiry.id, reason),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (!widget.isWorker) {
      return AppButton(
        label: l10n.enquiryCancel,
        kind: AppButtonKind.secondary,
        isLoading: _isBusy,
        onPressed: () => unawaited(_cancel()),
      );
    }
    return Column(
      children: <Widget>[
        AppButton(
          label: l10n.enquiryAccept,
          icon: Icons.check,
          isLoading: _isBusy,
          onPressed: () => unawaited(_accept()),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppButton(
          label: l10n.enquiryDecline,
          kind: AppButtonKind.secondary,
          onPressed: _isBusy ? null : () => unawaited(_decline()),
        ),
      ],
    );
  }
}
