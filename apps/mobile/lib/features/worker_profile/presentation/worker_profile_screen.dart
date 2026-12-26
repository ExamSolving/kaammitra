import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/session.dart';
import 'package:kaammitra_mobile/features/notifications/presentation/widgets/notification_bell.dart';
import 'package:kaammitra_mobile/features/notifications/presentation/widgets/push_permission_card.dart';
import 'package:kaammitra_mobile/features/reviews/presentation/widgets/own_rating_card.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/prepared_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_review.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/availability_card.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/prepared_card.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/section_list.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/suspension_card.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/worker_summary.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/worker_labels.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The profile tab of worker mode: invitation, registration, state of the
/// check, and every part that can be changed.
class WorkerProfileScreen extends ConsumerWidget {
  const WorkerProfileScreen({
    required this.onRegister,
    required this.onSubmit,
    required this.onEdit,
    required this.onAppeal,
    required this.onOpenReviews,
    required this.onOpenNotifications,
    super.key,
  });

  /// Opens a step of the registration. Guests are asked to sign in first.
  final ValueChanged<WorkerSection> onRegister;
  final VoidCallback onSubmit;
  final ValueChanged<WorkerSection> onEdit;
  final VoidCallback onAppeal;
  final VoidCallback onOpenReviews;
  final VoidCallback onOpenNotifications;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final Widget invitation = MessageView(
      icon: Icons.handyman_outlined,
      message: l10n.workerIntroBody,
      actionLabel: l10n.workerRegister,
      onAction: () => onRegister(WorkerSection.basics),
    );
    return Scaffold(
      appBar: BrandAppBar(
        title: l10n.navProfile,
        actions: <Widget>[
          NotificationBell(onOpen: onOpenNotifications),
          ModePill(label: l10n.workerModeLabel),
        ],
      ),
      body: switch (ref.watch(sessionProvider)) {
        GuestSession() => invitation,
        SessionProblem(:final Object error) => MessageView(
          icon: Icons.cloud_off_outlined,
          message: failureMessage(l10n, error),
        ),
        SessionLoading() || SignedInSession() =>
          ref
              .watch(ownWorkerProvider)
              .when(
                skipLoadingOnReload: true,
                loading: () => const Padding(
                  padding: EdgeInsets.all(AppSpacing.screen),
                  child: SkeletonGroup(child: Skeleton(height: 120)),
                ),
                error: (Object error, StackTrace stack) => MessageView(
                  icon: Icons.cloud_off_outlined,
                  message: failureMessage(l10n, error),
                  actionLabel: l10n.actionRetry,
                  onAction: () => ref.invalidate(ownWorkerProvider),
                ),
                data: (WorkerProfile? profile) => profile == null
                    ? _Invitation(child: invitation)
                    : _content(profile),
              ),
      },
    );
  }

  Widget _content(WorkerProfile profile) {
    final WorkerSection? next = nextRegistrationStep(profile);
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screen),
      children: <Widget>[
        WorkerSummary(profile: profile),
        const SizedBox(height: AppSpacing.md),
        _StatusCard(
          profile: profile,
          onContinue: next == null ? onSubmit : () => onRegister(next),
          onAppeal: onAppeal,
        ),
        const SizedBox(height: AppSpacing.md),
        OwnRatingCard(totals: profile.rating, onOpen: onOpenReviews),
        // After sending the profile there is something to wait for.
        if (profile.verification != Verification.draft)
          const PushPermissionCard(),
        if (!profile.isBlocked) ...<Widget>[
          if (profile.verification == Verification.approved) ...<Widget>[
            AvailabilityCard(profile: profile),
            const SizedBox(height: AppSpacing.md),
          ],
          SectionList(
            profile: profile,
            sections: WorkerSection.values,
            onOpen: onEdit,
          ),
        ],
      ],
    );
  }
}

/// Staff may have prepared a profile for this phone number.
class _Invitation extends ConsumerWidget {
  const _Invitation({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<PreparedProfile?> state = ref.watch(
      preparedProfileProvider,
    );
    final PreparedProfile? prepared = state.value;
    if (prepared != null) {
      return PreparedCard(prepared: prepared);
    }
    // After an error the normal registration is still possible.
    return state.isLoading && !state.hasError
        ? const Padding(
            padding: EdgeInsets.all(AppSpacing.screen),
            child: SkeletonGroup(child: Skeleton(height: 120)),
          )
        : child;
  }
}

/// One sentence about where the profile stands, and the next step if any.
class _StatusCard extends ConsumerWidget {
  const _StatusCard({
    required this.profile,
    required this.onContinue,
    required this.onAppeal,
  });

  final WorkerProfile profile;
  final VoidCallback onContinue;
  final VoidCallback onAppeal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final WorkerReview review =
        ref.watch(ownReviewProvider).value ?? const WorkerReview();
    final String? answer = answerText(l10n, review);
    final bool isComplete = nextRegistrationStep(profile) == null;
    if (profile.isBlocked) {
      return SuspensionCard(review: review, onAppeal: onAppeal);
    }

    final (
      IconData icon,
      Color color,
      String title,
      String body,
    ) = switch (profile.verification) {
      Verification.draft => (
        Icons.edit_note,
        AppColors.warningText,
        l10n.workerDraftTitle,
        isComplete ? l10n.workerDraftReady : l10n.workerDraftBody,
      ),
      Verification.submitted => (
        Icons.hourglass_top,
        AppColors.primary,
        l10n.workerSubmittedTitle,
        l10n.workerSubmittedBody,
      ),
      Verification.changesRequested => (
        Icons.error_outline,
        AppColors.warningText,
        l10n.workerChangesTitle,
        answer ?? l10n.workerChangesBody,
      ),
      Verification.approved => (
        Icons.verified_outlined,
        AppColors.success,
        l10n.workerApprovedTitle,
        review.hasPendingChanges
            ? l10n.workerPending
            : <String>[
                if (review.reasonCode != null) l10n.workerChangeRefused,
                answer ?? l10n.workerApprovedBody,
              ].join('\n'),
      ),
      Verification.rejected => (
        Icons.cancel_outlined,
        AppColors.error,
        l10n.workerRejectedTitle,
        <String>[?answer, l10n.workerRejectedBody].join('\n'),
      ),
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, color: color),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(title, style: text.titleMedium)),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(body, style: text.bodyLarge),
          if (profile.canSubmit) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: isComplete ? l10n.workerSubmitTitle : l10n.workerContinue,
              onPressed: onContinue,
            ),
          ],
        ],
      ),
    );
  }
}
