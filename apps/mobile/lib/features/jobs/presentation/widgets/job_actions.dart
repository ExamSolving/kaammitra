import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/features/jobs/application/job_providers.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/booking.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/domain/repositories/job_repository.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/job_texts.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/widgets/job_sheets.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Every step that this person can take now. The backend has the same table
/// in functions/src/jobs/booking_rules.ts and decides.
class JobActions extends ConsumerStatefulWidget {
  const JobActions({
    required this.enquiry,
    required this.booking,
    required this.isWorker,
    this.onBookAgain,
    super.key,
  });

  final Enquiry enquiry;
  final Booking booking;
  final bool isWorker;

  /// Only for customers.
  final VoidCallback? onBookAgain;

  @override
  ConsumerState<JobActions> createState() => _JobActionsState();
}

class _JobActionsState extends ConsumerState<JobActions> {
  bool _isBusy = false;

  String get _id => widget.booking.id;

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
      final AppLocalizations l10n = AppLocalizations.of(context);
      showNotice(
        context,
        failure is DataFailure
            ? l10n.enquiryMissing
            : enquiryFailureMessage(l10n, failure),
      );
    }
  }

  Future<void> _finish() async {
    final FinalAmount? amount = await askFinalAmount(context);
    if (amount != null && mounted) {
      await _run(
        (JobRepository jobs) =>
            jobs.finishWork(_id, finalAmountPaise: amount.paise),
      );
    }
  }

  Future<void> _dispute() async {
    final Dispute? dispute = await askDispute(context);
    if (dispute != null && mounted) {
      await _run(
        (JobRepository jobs) =>
            jobs.dispute(_id, dispute.reason, note: dispute.note),
      );
    }
  }

  Future<void> _propose() async {
    final NewTime? time = await askNewTime(context);
    if (time != null && mounted) {
      await _run(
        (JobRepository jobs) => jobs.proposeTime(_id, time.day, time.slot),
      );
    }
  }

  Future<void> _cancel() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final DateTime now = DateTime.now();
    final bool isOver = widget.booking.isTimeOverAt(now);
    if (!isOver &&
        widget.booking.isLateToCancelAt(now) &&
        !await showConfirmDialog(
          context,
          title: l10n.jobLateTitle,
          body: l10n.jobLateBody,
          confirmLabel: l10n.jobCancel,
          isDestructive: true,
        )) {
      return;
    }
    if (!mounted) {
      return;
    }
    final BookingCancelReason? reason =
        await showOptionSheet<BookingCancelReason>(
          context,
          title: l10n.enquiryCancelTitle,
          options: <SheetOption<BookingCancelReason>>[
            for (final BookingCancelReason item
                in widget.isWorker
                    ? BookingCancelReason.forWorker
                    : BookingCancelReason.forCustomer)
              if (isOver || !item.isNoShow)
                SheetOption<BookingCancelReason>(
                  value: item,
                  label: bookingCancelText(l10n, item),
                ),
          ],
        );
    if (reason != null && mounted) {
      await _run((JobRepository jobs) => jobs.cancelBooking(_id, reason));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool isWorker = widget.isWorker;

    Widget button(
      String label,
      Future<void> Function() action, {
      AppButtonKind kind = AppButtonKind.primary,
      IconData? icon,
    }) => Padding(
      padding: EdgeInsets.only(
        top: kind == AppButtonKind.text ? AppSpacing.xs : 10,
      ),
      child: AppButton(
        label: label,
        icon: icon,
        kind: kind,
        // Only the main button shows progress.
        isLoading: _isBusy && kind == AppButtonKind.primary,
        onPressed: _isBusy ? null : () => unawaited(action()),
      ),
    );
    Widget report() =>
        button(l10n.jobReport, _dispute, kind: AppButtonKind.secondary);

    final TimeProposal? proposal = widget.booking.proposal;
    return Column(
      children: switch (widget.booking.status) {
        BookingStatus.confirmed => <Widget>[
          if (proposal != null) _proposalCard(context, proposal),
          if (isWorker)
            button(
              l10n.jobStart,
              () => _run((JobRepository jobs) => jobs.startWork(_id)),
              icon: Icons.handyman_outlined,
            ),
          button(
            l10n.jobNewTime,
            _propose,
            kind: AppButtonKind.secondary,
            icon: Icons.schedule,
          ),
          button(l10n.jobCancel, _cancel, kind: AppButtonKind.text),
        ],
        BookingStatus.inProgress => <Widget>[
          if (isWorker)
            button(l10n.jobFinish, _finish, icon: Icons.done_all)
          else
            report(),
        ],
        BookingStatus.awaitingConfirmation => <Widget>[
          if (!isWorker) ...<Widget>[
            button(
              l10n.jobConfirm,
              () => _run((JobRepository jobs) => jobs.confirmWork(_id)),
              icon: Icons.done_all,
            ),
            report(),
          ],
        ],
        BookingStatus.disputed => <Widget>[
          if (!isWorker)
            button(
              l10n.jobSettled,
              () => _run((JobRepository jobs) => jobs.confirmWork(_id)),
            ),
        ],
        BookingStatus.completed || BookingStatus.cancelled => <Widget>[
          if (widget.onBookAgain != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: AppButton(
                label: l10n.jobAgain,
                kind: AppButtonKind.secondary,
                icon: Icons.replay,
                onPressed: widget.onBookAgain,
              ),
            ),
        ],
      },
    );
  }

  Widget _proposalCard(BuildContext context, TimeProposal proposal) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final bool isOwn = (proposal.by == BookingSide.worker) == widget.isWorker;
    Future<void> answer({required bool isAccepted}) => _run(
      (JobRepository jobs) => jobs.answerProposal(_id, isAccepted: isAccepted),
    );

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: context.palette.warningSoft,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            isOwn
                ? l10n.jobProposalOwn
                : l10n.jobProposal(
                    widget.isWorker
                        ? widget.enquiry.customerName
                        : widget.enquiry.workerName,
                  ),
            style: text.bodyLarge,
          ),
          Text(
            '${dayText(context, proposal.day)} · '
            '${slotText(l10n, proposal.slot)}',
            style: text.titleMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          if (!isOwn)
            AppButton(
              label: l10n.jobProposalAccept,
              onPressed: _isBusy
                  ? null
                  : () => unawaited(answer(isAccepted: true)),
            ),
          AppButton(
            label: isOwn ? l10n.jobProposalBack : l10n.jobProposalRefuse,
            kind: AppButtonKind.text,
            onPressed: _isBusy
                ? null
                : () => unawaited(answer(isAccepted: false)),
          ),
        ],
      ),
    );
  }
}
