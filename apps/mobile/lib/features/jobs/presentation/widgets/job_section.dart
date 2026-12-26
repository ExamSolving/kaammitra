import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/jobs/application/job_providers.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/booking.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/job_texts.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/widgets/job_actions.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/widgets/job_contact_card.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/widgets/job_timeline.dart';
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
    super.key,
  });

  final Enquiry enquiry;
  final bool isWorker;
  final VoidCallback? onBookAgain;

  /// Opens the review with the chosen stars, or with null to change it. Only
  /// for customers.
  final ValueChanged<int?>? onReview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return ref
        .watch(bookingProvider(enquiry.id))
        .when(
          skipLoadingOnReload: true,
          loading: () => const SkeletonGroup(child: Skeleton(height: 160)),
          error: (Object error, StackTrace stack) => MessageView(
            icon: Icons.cloud_off_outlined,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Semantics(
          liveRegion: true,
          child: Text(
            jobExplanation(context, enquiry, booking, isWorker: isWorker),
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
        gap,
        if (onReview != null && booking.status == BookingStatus.completed)
          JobReview(
            reviewId: booking.reviewId,
            completedAt: booking.completedAt,
            onWrite: onReview,
          ),
        JobActions(
          enquiry: enquiry,
          booking: booking,
          isWorker: isWorker,
          onBookAgain: onBookAgain,
        ),
        gap,
        if (booking.status != BookingStatus.cancelled) ...<Widget>[
          JobContactCard(enquiry: enquiry, isWorker: isWorker),
          gap,
        ],
        JobTimeline(booking: booking),
      ],
    );
  }
}
