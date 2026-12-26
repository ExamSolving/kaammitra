import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/report.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/support_ticket.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';

String reasonText(AppLocalizations l10n, ReportReason reason) =>
    switch (reason) {
      ReportReason.safety => l10n.reportSafety,
      ReportReason.fraud => l10n.reportFraud,
      ReportReason.fakeProfile => l10n.reportFakeProfile,
      ReportReason.abuse => l10n.reportAbuse,
      ReportReason.noShow => l10n.reportNoShow,
      ReportReason.privateDetails => l10n.reportPrivateDetails,
      ReportReason.fakeReview => l10n.reportFakeReview,
      ReportReason.other => l10n.reportOther,
    };

String categoryText(AppLocalizations l10n, SupportCategory category) =>
    switch (category) {
      SupportCategory.account => l10n.supportAccount,
      SupportCategory.workerProfile => l10n.supportWorkerProfile,
      SupportCategory.job => l10n.supportJob,
      SupportCategory.app => l10n.supportApp,
      SupportCategory.privacy => l10n.supportPrivacy,
      SupportCategory.other => l10n.supportOther,
    };

String ticketStatusText(AppLocalizations l10n, SupportStatus status) =>
    switch (status) {
      SupportStatus.open => l10n.supportStatusOpen,
      SupportStatus.waitingUser => l10n.supportStatusAnswered,
      SupportStatus.resolved => l10n.supportStatusClosed,
    };

/// More helpful than the general message where the reason is known.
String supportFailureMessage(AppLocalizations l10n, Object error) =>
    switch (error) {
      ConflictFailure(:final List<String> fields)
          when fields.contains('openTickets') =>
        l10n.supportTooManyOpen,
      ConflictFailure(:final List<String> fields)
          when fields.contains('targetId') =>
        l10n.reportOwn,
      DataFailure() => l10n.reportGone,
      _ => failureMessage(l10n, error),
    };
