import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/load_error_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/discovery/application/discovery_providers.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/reviews/presentation/widgets/review_list.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// All reviews of a worker, for customers and guests.
class WorkerReviewsScreen extends ConsumerWidget {
  const WorkerReviewsScreen({
    required this.workerId,
    required this.onReport,
    required this.onBack,
    super.key,
  });

  final String workerId;
  final ValueChanged<String> onReport;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: BrandAppBar(title: l10n.reviewsTitle, onBack: onBack),
      body: ref
          .watch(workerProvider(workerId))
          .when(
            skipLoadingOnReload: true,
            loading: () => const Padding(
              padding: EdgeInsets.all(AppSpacing.screen),
              child: SkeletonGroup(child: Skeleton(height: 200)),
            ),
            error: (Object error, StackTrace stack) => LoadErrorView(
              message: failureMessage(l10n, error),
              actionLabel: l10n.actionRetry,
              onAction: () => ref.invalidate(workerProvider(workerId)),
            ),
            data: (ListedWorker? worker) => worker == null
                ? MessageView(
                    icon: Icons.person_off_outlined,
                    message: l10n.findWorkerGone,
                    actionLabel: l10n.actionBack,
                    onAction: onBack,
                  )
                : ReviewList(
                    workerId: workerId,
                    totals: worker.rating,
                    onReport: onReport,
                  ),
          ),
    );
  }
}
