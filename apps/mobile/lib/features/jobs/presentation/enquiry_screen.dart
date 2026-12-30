import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_photo.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/load_error_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/photo_viewer.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/discovery/presentation/widgets/worker_card.dart';
import 'package:kaammitra_mobile/features/jobs/application/job_providers.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/job_texts.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/widgets/enquiry_actions.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/widgets/enquiry_slip.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/widgets/job_section.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// One enquiry and the work that follows from it, for the customer who sent it or the worker who got it.
class EnquiryScreen extends ConsumerWidget {
  const EnquiryScreen({
    required this.enquiryId,
    required this.isWorker,
    required this.onBack,
    this.onOpenWorker,
    this.onFindOthers,
    this.onBookAgain,
    this.onReview,
    this.onReport,
    this.onOpenMap,
    super.key,
  });

  final String enquiryId;
  final bool isWorker;
  final VoidCallback onBack;

  /// Only for customers, when this worker cannot come.
  final void Function(String workerId, String serviceId)? onOpenWorker;
  final ValueChanged<String>? onFindOthers;
  final ValueChanged<Enquiry>? onBookAgain;
  final ValueChanged<int?>? onReview;
  final ValueChanged<Enquiry>? onReport;

  /// Only for workers.
  final VoidCallback? onOpenMap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final Widget missing = MessageView(
      icon: Icons.receipt_long_outlined,
      message: l10n.enquiryMissing,
      actionLabel: l10n.actionBack,
      onAction: onBack,
    );
    return Scaffold(
      appBar: BrandAppBar(title: l10n.enquiryTitle, onBack: onBack),
      body: ref
          .watch(enquiryProvider(enquiryId))
          .when(
            skipLoadingOnReload: true,
            loading: () => const Padding(
              padding: EdgeInsets.all(AppSpacing.screen),
              child: SkeletonGroup(child: Skeleton(height: 200)),
            ),
            error: (Object error, StackTrace stack) =>
                error is PermissionFailure
                ? missing
                : LoadErrorView(
                    message: failureMessage(l10n, error),
                    actionLabel: l10n.actionRetry,
                    onAction: () => ref.invalidate(enquiryProvider(enquiryId)),
                  ),
            data: (Enquiry? enquiry) =>
                enquiry == null ? missing : _content(context, enquiry),
          ),
    );
  }

  Widget _content(BuildContext context, Enquiry enquiry) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final EnquiryStatus status = enquiry.statusAt(DateTime.now());
    final bool needsOther =
        !isWorker &&
        (status == EnquiryStatus.declined || status == EnquiryStatus.expired);
    return PageBody(
      bottom: status == EnquiryStatus.pending
          ? EnquiryActions(enquiry: enquiry, isWorker: isWorker)
          : null,
      child: PageScroll(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.xs,
          AppSpacing.screen,
          AppSpacing.xl,
        ),
        children: <Widget>[
          EnquirySlip(enquiry: enquiry, isWorker: isWorker),
          const SizedBox(height: AppSpacing.md),
          if (status == EnquiryStatus.accepted)
            JobSection(
              enquiry: enquiry,
              isWorker: isWorker,
              onBookAgain: onBookAgain == null
                  ? null
                  : () => onBookAgain?.call(enquiry),
              onReview: onReview,
              onOpenMap: onOpenMap,
            )
          else
            Semantics(
              liveRegion: true,
              child: NoticeBox(
                icon: status == EnquiryStatus.pending
                    ? Icons.schedule
                    : Icons.info_outline,
                tone: status == EnquiryStatus.pending
                    ? NoticeTone.warning
                    : NoticeTone.neutral,
                message: explanation(context, enquiry, isWorker: isWorker),
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          if (needsOther) ...<Widget>[
            _OtherWorkers(
              enquiry: enquiry,
              onOpenWorker: onOpenWorker,
              onFindOthers: onFindOthers,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(l10n.enquiryProblem, style: text.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(enquiry.description, style: text.bodyLarge),
                if (enquiry.photoPaths.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  _Photos(paths: enquiry.photoPaths),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: l10n.reportOrBlock,
            kind: AppButtonKind.text,
            icon: Icons.flag_outlined,
            onPressed: () => onReport?.call(enquiry),
          ),
        ],
      ),
    );
  }
}

class _Photos extends StatelessWidget {
  const _Photos({required this.paths});

  final List<String> paths;

  @override
  Widget build(BuildContext context) {
    final String label = AppLocalizations.of(context).enquiryPhoto;
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: <Widget>[
        for (final (int index, String path) in paths.indexed)
          Semantics(
            button: true,
            child: InkWell(
              onTap: () => unawaited(
                showPhotos(context, paths: paths, first: index, label: label),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.input),
                child: SizedBox.square(
                  dimension: 88,
                  child: AppPhoto(
                    path: Enquiry.smallPhoto(path),
                    semanticLabel: label,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The best next step when this worker cannot come.
class _OtherWorkers extends ConsumerWidget {
  const _OtherWorkers({
    required this.enquiry,
    required this.onOpenWorker,
    required this.onFindOthers,
  });

  final Enquiry enquiry;
  final void Function(String workerId, String serviceId)? onOpenWorker;
  final ValueChanged<String>? onFindOthers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<ListedWorker> workers =
        ref
            .watch(
              otherWorkersProvider((
                workerId: enquiry.workerId,
                serviceId: enquiry.serviceId,
                areaId: enquiry.areaId,
              )),
            )
            .value ??
        const <ListedWorker>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (workers.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: SectionHeader(l10n.enquiryOthers),
          ),
        for (final ListedWorker worker in workers)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: WorkerCard(
              worker: worker,
              onTap: () => onOpenWorker?.call(worker.id, enquiry.serviceId),
            ),
          ),
        AppButton(
          label: l10n.enquiryFindOthers,
          kind: workers.isEmpty
              ? AppButtonKind.primary
              : AppButtonKind.secondary,
          onPressed: () => onFindOthers?.call(enquiry.serviceId),
        ),
      ],
    );
  }
}
