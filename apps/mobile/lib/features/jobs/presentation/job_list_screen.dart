import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/load_error_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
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
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The "Jobs" tab of both modes: what is open first, then the rest.
class JobListScreen extends ConsumerWidget {
  const JobListScreen({
    required this.isWorker,
    required this.onOpen,
    required this.onSignIn,
    required this.onOpenNotifications,
    this.onFindWorker,
    super.key,
  });

  final bool isWorker;
  final ValueChanged<String> onOpen;
  final VoidCallback onSignIn;
  final VoidCallback onOpenNotifications;

  /// Only for customers.
  final VoidCallback? onFindWorker;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final provider = isWorker
        ? receivedEnquiriesProvider
        : sentEnquiriesProvider;
    return Scaffold(
      appBar: BrandAppBar(
        title: l10n.navJobs,
        actions: <Widget>[
          NotificationBell(onOpen: onOpenNotifications),
          if (isWorker) ModePill(label: l10n.workerModeLabel),
        ],
      ),
      body: ref.watch(sessionProvider) is GuestSession
          ? MessageView(
              icon: Icons.receipt_long_outlined,
              message: l10n.jobsGuest,
              actionLabel: l10n.accountSignIn,
              onAction: onSignIn,
            )
          : ref
                .watch(provider)
                .when(
                  skipLoadingOnReload: true,
                  loading: () => const Padding(
                    padding: EdgeInsets.all(AppSpacing.screen),
                    child: SkeletonGroup(child: Skeleton(height: 170)),
                  ),
                  error: (Object error, StackTrace stack) => LoadErrorView(
                    message: failureMessage(l10n, error),
                    actionLabel: l10n.actionRetry,
                    onAction: () => ref.invalidate(provider),
                  ),
                  data: (List<Enquiry> items) => items.isEmpty
                      ? MessageView(
                          icon: Icons.receipt_long_outlined,
                          message: isWorker
                              ? l10n.jobsEmptyWorker
                              : l10n.jobsEmptyCustomer,
                          actionLabel: isWorker ? null : l10n.jobsFindWorker,
                          onAction: onFindWorker,
                        )
                      : _list(context, items),
                ),
    );
  }

  Widget _list(BuildContext context, List<Enquiry> items) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final DateTime now = DateTime.now();
    bool isOpen(Enquiry item) =>
        item.statusAt(now) == EnquiryStatus.pending || item.isActiveJob;

    return PageScroll(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.xs,
        AppSpacing.screen,
        AppSpacing.xl,
      ),
      children: <Widget>[
        // Answers of workers and new requests are worth a message.
        const PushPermissionCard(),
        for (final (String title, List<Enquiry> part)
            in <(String, List<Enquiry>)>[
              (l10n.jobsOpen, items.where(isOpen).toList()),
              (
                l10n.jobsEarlier,
                items.where((Enquiry item) => !isOpen(item)).toList(),
              ),
            ])
          if (part.isNotEmpty) ...<Widget>[
            SectionHeader(title, count: part.length),
            for (final Enquiry item in part)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: EnquirySlip(
                  key: ValueKey<String>(item.id),
                  enquiry: item,
                  isWorker: isWorker,
                  onTap: () => onOpen(item.id),
                ),
              ),
            const SizedBox(height: AppSpacing.md),
          ],
      ],
    );
  }
}
