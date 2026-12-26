import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/session.dart';
import 'package:kaammitra_mobile/features/jobs/application/job_providers.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/widgets/enquiry_slip.dart';
import 'package:kaammitra_mobile/features/notifications/presentation/widgets/notification_bell.dart';
import 'package:kaammitra_mobile/features/notifications/presentation/widgets/push_permission_card.dart';
import 'package:kaammitra_mobile/features/reviews/presentation/widgets/own_rating_card.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/work_photo.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/availability_card.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The first page of the worker mode: what needs an answer, and what comes.
class WorkerDashboardScreen extends ConsumerWidget {
  const WorkerDashboardScreen({
    required this.onOpenJob,
    required this.onOpenProfile,
    required this.onImprove,
    required this.onOpenReviews,
    required this.onOpenNotifications,
    super.key,
  });

  final ValueChanged<String> onOpenJob;
  final VoidCallback onOpenProfile;
  final ValueChanged<WorkerSection> onImprove;
  final VoidCallback onOpenReviews;
  final VoidCallback onOpenNotifications;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    Widget toProfile(String message) => MessageView(
      icon: Icons.handyman_outlined,
      message: message,
      actionLabel: l10n.dashboardToProfile,
      onAction: onOpenProfile,
    );

    return Scaffold(
      appBar: BrandAppBar(
        title: l10n.navDashboard,
        actions: <Widget>[
          NotificationBell(onOpen: onOpenNotifications),
          ModePill(label: l10n.workerModeLabel),
        ],
      ),
      body: ref.watch(sessionProvider) is GuestSession
          ? toProfile(l10n.workerIntroBody)
          : ref
                .watch(ownWorkerProvider)
                .when(
                  skipLoadingOnReload: true,
                  loading: () => const Padding(
                    padding: EdgeInsets.all(AppSpacing.screen),
                    child: SkeletonGroup(child: Skeleton(height: 140)),
                  ),
                  error: (Object error, StackTrace stack) => MessageView(
                    icon: Icons.cloud_off_outlined,
                    message: failureMessage(l10n, error),
                    actionLabel: l10n.actionRetry,
                    onAction: () => ref.invalidate(ownWorkerProvider),
                  ),
                  data: (WorkerProfile? profile) => profile == null
                      ? toProfile(l10n.workerIntroBody)
                      : profile.verification == Verification.approved
                      ? _content(context, ref, profile)
                      : toProfile(l10n.dashboardNotLive),
                ),
    );
  }

  Widget _content(BuildContext context, WidgetRef ref, WorkerProfile profile) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<List<Enquiry>> state = ref.watch(
      receivedEnquiriesProvider,
    );
    final DateTime now = DateTime.now();
    final List<Enquiry> items = state.value ?? const <Enquiry>[];
    final Iterable<Enquiry> open = items.where(
      (Enquiry item) => item.statusAt(now) == EnquiryStatus.pending,
    );
    // Urgent work first; otherwise the newest is on top.
    final List<Enquiry> waiting = <Enquiry>[
      ...open.where((Enquiry item) => item.isUrgent),
      ...open.where((Enquiry item) => !item.isUrgent),
    ];
    final List<Enquiry> current =
        items.where((Enquiry item) => item.isActiveJob).toList()..sort(
          (Enquiry a, Enquiry b) => a.day == b.day
              ? a.slot.from.compareTo(b.slot.from)
              : a.day.compareTo(b.day),
        );

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screen),
      children: <Widget>[
        const PushPermissionCard(),
        if (profile.isBlocked)
          AppCard(onTap: onOpenProfile, child: Text(l10n.workerBlockedTitle))
        else
          AvailabilityCard(profile: profile),
        const SizedBox(height: AppSpacing.xl),
        if (state.hasError && !state.hasValue)
          MessageView(
            icon: Icons.cloud_off_outlined,
            message: failureMessage(l10n, state.error!),
            actionLabel: l10n.actionRetry,
            onAction: () => ref.invalidate(receivedEnquiriesProvider),
          )
        else ...<Widget>[
          _Part(
            title: l10n.dashboardNew,
            empty: l10n.dashboardNewEmpty,
            items: waiting,
            onOpen: onOpenJob,
          ),
          _Part(
            title: l10n.dashboardUpcoming,
            empty: l10n.dashboardUpcomingEmpty,
            items: current,
            onOpen: onOpenJob,
          ),
        ],
        OwnRatingCard(totals: profile.rating, onOpen: onOpenReviews),
        if (!profile.isBlocked) _Tip(profile: profile, onImprove: onImprove),
      ],
    );
  }
}

class _Part extends StatelessWidget {
  const _Part({
    required this.title,
    required this.empty,
    required this.items,
    required this.onOpen,
  });

  final String title;
  final String empty;
  final List<Enquiry> items;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: text.titleLarge),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(empty, style: text.bodyLarge),
            ),
          for (final Enquiry item in items)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: EnquirySlip(
                key: ValueKey<String>(item.id),
                enquiry: item,
                isWorker: true,
                onTap: () => onOpen(item.id),
              ),
            ),
        ],
      ),
    );
  }
}

/// At most one thing that would bring more work.
class _Tip extends ConsumerWidget {
  const _Tip({required this.profile, required this.onImprove});

  /// Counts in the ranking, see docs/decisions/0009.
  static const int _goodPhotoCount = 2;

  final WorkerProfile profile;
  final ValueChanged<WorkerSection> onImprove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<WorkPhoto>? photos = ref.watch(ownPhotosProvider).value;
    final String message;
    WorkerSection section = WorkerSection.work;
    if (photos != null && photos.length < _goodPhotoCount) {
      message = l10n.tipPhotos;
      section = WorkerSection.photos;
    } else if (profile.startingPricePaise == null) {
      message = l10n.tipPrice;
    } else if (profile.about.isEmpty) {
      message = l10n.tipAbout;
    } else {
      return const SizedBox.shrink();
    }
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l10n.tipTitle, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(message),
          AppButton(
            label: l10n.tipAction,
            kind: AppButtonKind.text,
            isExpanded: false,
            onPressed: () => onImprove(section),
          ),
        ],
      ),
    );
  }
}
