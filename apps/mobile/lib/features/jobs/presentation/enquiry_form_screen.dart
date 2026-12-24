import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/discovery/application/discovery_providers.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/widgets/enquiry_form.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Loads the worker, so that the form itself always has its values.
class EnquiryFormScreen extends ConsumerWidget {
  const EnquiryFormScreen({
    required this.workerId,
    required this.serviceId,
    required this.onAddAddress,
    required this.onSent,
    required this.onBack,
    super.key,
  });

  final String workerId;

  /// What the customer searched for. Null when opened from another list.
  final String? serviceId;
  final VoidCallback onAddAddress;
  final ValueChanged<String> onSent;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: BrandAppBar(
        title: l10n.enquirySend,
        // During the last look this returns to the details.
        onBack: () => unawaited(Navigator.of(context).maybePop()),
      ),
      body: ref
          .watch(workerProvider(workerId))
          .when(
            skipLoadingOnReload: true,
            loading: () => const Padding(
              padding: EdgeInsets.all(AppSpacing.screen),
              child: SkeletonGroup(child: Skeleton(height: 240)),
            ),
            error: (Object error, StackTrace stack) => MessageView(
              icon: Icons.cloud_off_outlined,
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
                : EnquiryForm(
                    worker: worker,
                    serviceId: worker.serviceIds.contains(serviceId)
                        ? serviceId!
                        : worker.serviceIds.firstOrNull ?? '',
                    onAddAddress: onAddAddress,
                    onSent: onSent,
                  ),
          ),
    );
  }
}
