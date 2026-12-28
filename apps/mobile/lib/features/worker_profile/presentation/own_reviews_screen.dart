import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/load_error_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/reviews/presentation/widgets/review_list.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The worker's own reviews, with the possibility to answer.
class OwnReviewsScreen extends ConsumerWidget {
  const OwnReviewsScreen({
    required this.onReport,
    required this.onBack,
    super.key,
  });

  final ValueChanged<String> onReport;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: BrandAppBar(title: l10n.reviewsOwn, onBack: onBack),
      body: ref
          .watch(ownWorkerProvider)
          .when(
            skipLoadingOnReload: true,
            loading: () => const Padding(
              padding: EdgeInsets.all(AppSpacing.screen),
              child: SkeletonGroup(child: Skeleton(height: 200)),
            ),
            error: (Object error, StackTrace stack) => LoadErrorView(
              message: failureMessage(l10n, error),
              actionLabel: l10n.actionRetry,
              onAction: () => ref.invalidate(ownWorkerProvider),
            ),
            data: (WorkerProfile? profile) => profile == null
                ? MessageView(
                    icon: Icons.star_border,
                    message: l10n.reviewsNoneOwn,
                  )
                : ReviewList(
                    workerId: profile.uid,
                    totals: profile.rating,
                    onReport: onReport,
                    isOwn: true,
                  ),
          ),
    );
  }
}
