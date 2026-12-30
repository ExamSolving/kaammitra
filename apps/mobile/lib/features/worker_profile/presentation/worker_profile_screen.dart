import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/list_rows.dart';
import 'package:kaammitra_mobile/core/design/widgets/load_error_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/session.dart';
import 'package:kaammitra_mobile/features/notifications/presentation/widgets/notification_bell.dart';
import 'package:kaammitra_mobile/features/notifications/presentation/widgets/push_permission_card.dart';
import 'package:kaammitra_mobile/features/reviews/presentation/widgets/own_rating_card.dart';
import 'package:kaammitra_mobile/features/worker_plan/domain/entities/plan_rights.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/prepared_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_review.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/availability_card.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/plan_texts.dart';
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
    required this.onOpenPlan,
    required this.onOpenNotifications,
    super.key,
  });

  /// Opens a step of the registration. Guests are asked to sign in first.
  final ValueChanged<WorkerSection> onRegister;
  final VoidCallback onSubmit;
  final ValueChanged<WorkerSection> onEdit;
  final VoidCallback onAppeal;
  final VoidCallback onOpenReviews;
  final VoidCallback onOpenPlan;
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
        SessionProblem(:final Object error) => LoadErrorView(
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
                error: (Object error, StackTrace stack) => LoadErrorView(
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
    return PageScroll(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.xs,
        AppSpacing.screen,
        AppSpacing.xl,
      ),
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
        if (!profile.isBlocked) _PlanRow(onOpen: onOpenPlan),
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
            sections: <WorkerSection>[
              for (final WorkerSection section in WorkerSection.values)
                // It has its own row above.
                if (section != WorkerSection.plan) section,
            ],
            onOpen: onEdit,
          ),
        ],
      ],
    );
  }
}

/// Appears when the free pilot is over.
class _PlanRow extends ConsumerWidget {
  const _PlanRow({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PlanRights? rights = ref.watch(ownPlanProvider).value;
    return rights == null || rights.state == PlanState.pilot
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: RowGroup(
              children: <Widget>[
                AppRow(
                  icon: Icons.workspace_premium_outlined,
                  label: AppLocalizations.of(context).planTitle,
                  body:
                      '${planName(context, rights)} · '
                      '${planUntil(context, rights)}',
                  onTap: onOpen,
                ),
              ],
            ),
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
    final WorkerReview review =
        ref.watch(ownReviewProvider).value ?? const WorkerReview();
    final String? answer = answerText(l10n, review);
    final bool isComplete = nextRegistrationStep(profile) == null;
    if (profile.isBlocked) {
      return SuspensionCard(review: review, onAppeal: onAppeal);
    }

    final (
      IconData icon,
      NoticeTone tone,
      String title,
      String body,
    ) = switch (profile.verification) {
      Verification.draft => (
        Icons.edit_note,
        NoticeTone.warning,
        l10n.workerDraftTitle,
        isComplete ? l10n.workerDraftReady : l10n.workerDraftBody,
      ),
      Verification.submitted => (
        Icons.hourglass_top,
        NoticeTone.info,
        l10n.workerSubmittedTitle,
        l10n.workerSubmittedBody,
      ),
      Verification.changesRequested => (
        Icons.error_outline,
        NoticeTone.warning,
        l10n.workerChangesTitle,
        answer ?? l10n.workerChangesBody,
      ),
      Verification.approved => (
        Icons.verified_outlined,
        NoticeTone.success,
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
        NoticeTone.error,
        l10n.workerRejectedTitle,
        <String>[?answer, l10n.workerRejectedBody].join('\n'),
      ),
    };

    final Widget state = NoticeBox(
      icon: icon,
      tone: tone,
      title: title,
      message: body,
    );
    return !profile.canSubmit
        ? state
        : AppCard(
            child: Column(
              children: <Widget>[
                state,
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: isComplete
                      ? l10n.workerSubmitTitle
                      : l10n.workerContinue,
                  onPressed: onContinue,
                ),
              ],
            ),
          );
  }
}
