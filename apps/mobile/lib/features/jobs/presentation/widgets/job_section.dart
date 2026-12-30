import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/load_error_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/jobs/application/job_providers.dart';
import 'package:kaammitra_mobile/features/jobs/application/location_share.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/booking.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/job_texts.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/widgets/job_actions.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/widgets/job_contact_card.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/widgets/job_progress.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/widgets/job_timeline.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/widgets/share_location_card.dart';
import 'package:kaammitra_mobile/features/reviews/presentation/widgets/job_review.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Everything about accepted work: state, next step, contact and history.
class JobSection extends ConsumerWidget {
  const JobSection({
    required this.enquiry,
    required this.isWorker,
    this.onBookAgain,
    this.onReview,
    this.onOpenMap,
    super.key,
  });

  final Enquiry enquiry;
  final bool isWorker;
  final VoidCallback? onBookAgain;

  /// Opens the review with the chosen stars, or with null to change it. Only
  /// for customers.
  final ValueChanged<int?>? onReview;

  /// Only for workers.
  final VoidCallback? onOpenMap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return ref
        .watch(bookingProvider(enquiry.id))
        .when(
          skipLoadingOnReload: true,
          loading: () => const SkeletonGroup(child: Skeleton(height: 160)),
          error: (Object error, StackTrace stack) => LoadErrorView(
            message: failureMessage(l10n, error),
            actionLabel: l10n.actionRetry,
            onAction: () => ref.invalidate(bookingProvider(enquiry.id)),
          ),
          data: (Booking? booking) => booking == null
              ? Text(l10n.enquiryMissing)
              : _content(context, booking),
        );
  }

  Widget _content(BuildContext context, Booking booking) {
    const Widget gap = SizedBox(height: AppSpacing.md);
    final ValueChanged<int?>? onReview = this.onReview;
    final (IconData icon, NoticeTone tone) = switch (booking.status) {
      BookingStatus.confirmed => (Icons.event_available, NoticeTone.info),
      BookingStatus.inProgress => (Icons.handyman_outlined, NoticeTone.info),
      BookingStatus.awaitingConfirmation => (
        Icons.help_outline,
        NoticeTone.warning,
      ),
      BookingStatus.completed => (Icons.task_alt, NoticeTone.success),
      BookingStatus.disputed => (Icons.error_outline, NoticeTone.error),
      BookingStatus.cancelled => (
        Icons.event_busy_outlined,
        NoticeTone.neutral,
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // State, meaning and next step belong together.
        AppCard(
          child: Column(
            children: <Widget>[
              if (booking.status != BookingStatus.cancelled) ...<Widget>[
                JobProgress(status: booking.status),
                const SizedBox(height: AppSpacing.screen),
              ],
              Semantics(
                liveRegion: true,
                child: NoticeBox(
                  icon: icon,
                  tone: tone,
                  message: jobExplanation(
                    context,
                    enquiry,
                    booking,
                    isWorker: isWorker,
                  ),
                ),
              ),
              JobActions(
                enquiry: enquiry,
                booking: booking,
                isWorker: isWorker,
                onBookAgain: onBookAgain,
              ),
            ],
          ),
        ),
        gap,
        if (onReview != null && booking.status == BookingStatus.completed)
          JobReview(
            reviewId: booking.reviewId,
            completedAt: booking.completedAt,
            onWrite: onReview,
          ),
        if (!isWorker && needsWay(booking.status)) ...<Widget>[
          ShareLocationCard(enquiry: enquiry),
          gap,
        ],
        if (booking.status != BookingStatus.cancelled) ...<Widget>[
          JobContactCard(
            enquiry: enquiry,
            isWorker: isWorker,
            needsWay: needsWay(booking.status),
            onOpenMap: onOpenMap,
          ),
          gap,
        ],
        JobTimeline(booking: booking),
      ],
    );
  }
}
