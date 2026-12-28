import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/load_error_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/discovery/application/discovery_providers.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/jobs/application/job_providers.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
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
    this.repeatOf,
    super.key,
  });

  final String workerId;

  /// What the customer searched for. Null when opened from another list.
  final String? serviceId;

  /// The ID of an earlier enquiry, to fill in the same work again.
  final String? repeatOf;
  final VoidCallback onAddAddress;
  final ValueChanged<String> onSent;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? repeatOf = this.repeatOf;
    final AsyncValue<Enquiry?> earlier = repeatOf == null
        ? const AsyncData<Enquiry?>(null)
        : ref.watch(enquiryProvider(repeatOf));
    const Widget waiting = Padding(
      padding: EdgeInsets.all(AppSpacing.screen),
      child: SkeletonGroup(child: Skeleton(height: 240)),
    );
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
            loading: () => waiting,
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
                : earlier.isLoading && !earlier.hasValue && !earlier.hasError
                ? waiting
                : EnquiryForm(
                    worker: worker,
                    serviceId: worker.serviceIds.contains(serviceId)
                        ? serviceId!
                        : worker.serviceIds.firstOrNull ?? '',
                    description: earlier.value?.description ?? '',
                    isRepeat: repeatOf != null,
                    onAddAddress: onAddAddress,
                    onSent: onSent,
                  ),
          ),
    );
  }
}
