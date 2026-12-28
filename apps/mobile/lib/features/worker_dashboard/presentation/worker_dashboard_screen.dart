import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_avatar.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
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
                    child: SkeletonGroup(child: Skeleton(height: 180)),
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

    return PageScroll(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.xs,
        AppSpacing.screen,
        AppSpacing.xl,
      ),
      children: <Widget>[
        _Overview(
          profile: profile,
          waiting: waiting.length,
          current: current.length,
        ),
        const SizedBox(height: AppSpacing.md),
        const PushPermissionCard(),
        if (profile.isBlocked)
          AppCard(
            onTap: onOpenProfile,
            child: NoticeBox(
              icon: Icons.pause_circle_outline,
              tone: NoticeTone.error,
              message: l10n.workerBlockedTitle,
            ),
          )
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
            icon: Icons.mark_email_unread_outlined,
            items: waiting,
            onOpen: onOpenJob,
          ),
          _Part(
            title: l10n.dashboardUpcoming,
            empty: l10n.dashboardUpcomingEmpty,
            icon: Icons.event_available_outlined,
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

/// Who is working here, and the numbers of the day.
class _Overview extends StatelessWidget {
  const _Overview({
    required this.profile,
    required this.waiting,
    required this.current,
  });

  final WorkerProfile profile;
  final int waiting;
  final int current;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final TextStyle? soft = text.labelMedium?.copyWith(
      color: AppColors.onOrangeMuted,
      fontWeight: FontWeight.w500,
    );
    Widget figure(String value, String label) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            value,
            style: text.headlineMedium?.copyWith(
              fontSize: 26,
              height: 32 / 26,
              color: AppColors.onBrand,
            ),
          ),
          Text(label, style: soft),
        ],
      ),
    );
    return BrandPanel(
      isWorker: true,
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              AppAvatar(
                name: profile.displayName,
                photoPath: profile.photoPath,
                size: 52,
                isRound: true,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  profile.displayName,
                  style: text.titleLarge?.copyWith(color: AppColors.onBrand),
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
          const SizedBox(height: AppSpacing.screen),
          // The same is said by the titles and lists below.
          ExcludeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.md,
              children: <Widget>[
                figure('$waiting', l10n.enquiryStatusNew),
                figure('$current', l10n.jobsOpen),
                figure(
                  profile.rating.count == 0
                      ? '–'
                      : profile.rating.average.toStringAsFixed(1),
                  l10n.reviewsTitle,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Part extends StatelessWidget {
  const _Part({
    required this.title,
    required this.empty,
    required this.icon,
    required this.items,
    required this.onOpen,
  });

  final String title;
  final String empty;
  final IconData icon;
  final List<Enquiry> items;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.xl),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SectionHeader(title, count: items.isEmpty ? null : items.length),
        if (items.isEmpty)
          NoticeBox(icon: icon, tone: NoticeTone.neutral, message: empty),
        for (final (int index, Enquiry item) in items.indexed)
          Padding(
            padding: EdgeInsets.only(top: index == 0 ? 0 : AppSpacing.md),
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
    final TextTheme text = Theme.of(context).textTheme;
    return AppCard(
      color: context.palette.orangeSoft,
      borderColor: context.palette.orangeSoft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          IconBadge(
            icon: Icons.tips_and_updates_outlined,
            size: 46,
            background: context.palette.surface,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(l10n.tipTitle, style: text.titleMedium),
                Text(message, style: text.bodyMedium),
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: l10n.tipAction,
                  kind: AppButtonKind.secondary,
                  isExpanded: false,
                  onPressed: () => onImprove(section),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
